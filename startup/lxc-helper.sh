#!/bin/sh
#========================================================================
# lxc-helper.sh -- the root side of the LXC add-on (lxc.pm calls it with sudo,
# always with list arguments that lxc.pm has already validated; this script
# checks them again). Everything lxc.pm needs root for is a command here: it
# is the only thing sudo allows for LXC.
#
#   lxc-helper.sh list
#       The containers, as lxc-ls -f prints them (name, state, autostart, IP).
#   lxc-helper.sh stop <name>
#
#   lxc-helper.sh net
#       Turn on the lxcbr0 NAT bridge (lxc-net) and container autostart (lxc).
#       openSUSE's lxc points every new container at lxcbr0 but ships the
#       bridge switched off (USE_LXC_BRIDGE="false" in /etc/default/lxc), so
#       without this no container can start.
#   lxc-helper.sh apparmor
#       Load LXC's AppArmor profiles. The kernel has AppArmor on, so lxc-start
#       insists on the lxc-container-default-cgns profile, and these containers
#       are privileged, so running them unconfined is not an option. Only
#       LXC's own profiles are loaded; lxc.service does this at boot through a
#       drop-in.
#   lxc-helper.sh start <name>
#       Start a container, with the reason in lxc.log if it won't.
#   lxc-helper.sh create-bg <name> <dist> <release> <arch> <nat|lan> <0|1>
#       Check the arguments, then run "create" in its own transient unit
#       (easynas-lxc-create-<name>), so the page returns at once.
#   lxc-helper.sh create <name> <dist> <release> <arch> <nat|lan> <0|1>
#       Download an image from images.linuxcontainers.org and make a container
#       of it. Slow, so lxc.pm runs it in its own transient unit; progress is
#       /run/easynas-lxc/<name> ("creating", then gone, or "failed").
#       Only onto a volume: refused until "storage" has put /var/lib/lxc on
#       one and while that volume isn't mounted.
#   lxc-helper.sh delete <name>
#   lxc-helper.sh autostart <name> <0|1>
#   lxc-helper.sh storage <volume-path>
#       Keep containers on an EasyNAS volume, the way mariadb-storage.sh keeps
#       the database there: <volume>/lxc is bind-mounted onto /var/lib/lxc
#       (fstab, after the volume) so they survive a firmware update, which
#       wipes the system disk. Existing containers are moved there: all of
#       them must be stopped (else exit code 6) and fit (else 5). They are
#       copied, and the old ones deleted only when the new place is in use; a
#       move that fails at any step leaves them where they were.
#       When the volume's disks are missing the NAS starts without it
#       ("nofail", see fstab-nofail.pl) and lxc.service, which requires the
#       bind, doesn't.
#       There is no way back to the system disk; only to another volume.
#       Refused (exit code 4) while the filesystem they are on now isn't
#       mounted: they could not be copied.
#   lxc-helper.sh detach
#       Keep containers on no volume, as before the first one: only while there
#       are none. The volume can then be deleted, with its filesystem.
#       The volume (and the filesystem above it) must be root's and not
#       writable by anyone else: whoever can replace <volume>/lxc decides
#       which containers root starts, and a container's config can run
#       commands as root. Checked here, and again before every start and
#       create (Shared folders page: Only administrators).
#   lxc-helper.sh attach <name>
#       A root shell in a running container, on the caller's terminal: the
#       web terminal (lxc.pm) runs it on a pseudo-terminal it relays to the
#       browser over the web interface's own WebSocket.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
set -u
# The paths can be pointed elsewhere for t/lxc-helper.t (sudo drops them).
LXCPATH=${EASYNAS_LXCPATH:-/var/lib/lxc}
STATE=${EASYNAS_LXC_STATE:-/run/easynas-lxc}
LOG=${EASYNAS_LXC_LOG:-/var/log/easynas/lxc.log}
FSTAB=${EASYNAS_FSTAB:-/etc/fstab}
MNT=${EASYNAS_MNT:-/mnt}
MARKER="# easynas-lxc-storage"
DROPIN=${EASYNAS_LXC_DROPIN:-/etc/systemd/system/lxc.service.d/easynas-storage.conf}
NETCONF=${EASYNAS_LXC_NETCONF:-/etc/default/lxc-net}
AA_SYS=${EASYNAS_AA_SYS:-/sys/kernel/security/apparmor}
AA_PROFILES=${EASYNAS_AA_PROFILES:-/etc/apparmor.d/lxc-containers}

log() { echo "$(date '+%F %T') [lxc] $*" >> "$LOG"; }
die() { log "$*"; echo "$*" >&2; exit 1; }

good_name() { echo "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$'; }
need_name() { good_name "${1:-}" || die "bad container name"; }
exists()    { [ -f "$LXCPATH/$1/config" ]; }
running()   { [ "$(lxc-info -n "$1" -s -H 2>/dev/null)" = "RUNNING" ]; }
# None that runs, or is paused, starting or stopping.
all_stopped() {
    for c in $(lxc-ls -1 2>/dev/null); do
        [ "$(lxc-info -n "$c" -s -H 2>/dev/null)" = "STOPPED" ] || { log "$c is not stopped"; return 1; }
    done
}
# How many bytes fit in a folder: what is free on its filesystem ("limit": not
# asked, the copies share the space), and no more than its size limit leaves.
room() {
    free=$(df -B1 --output=avail "$1" 2>/dev/null | tail -n 1 | tr -dc 0-9)
    [ "${2:-}" != limit ] || free=9223372036854775807
    left=$(btrfs qgroup show -reF --raw "$1" 2>/dev/null | awk '$1 ~ /^0\// && $4 ~ /^[0-9]+$/ { print ($4 > $2) ? $4 - $2 : 0; exit }')
    [ -z "$left" ] || [ "$left" -ge "${free:-0}" ] || free=$left
    echo "${free:-0}"
}
# What a directory takes, and a bit more for what the filesystem adds.
need() { du -s -B1 "$1" 2>/dev/null | awk '{ printf "%.0f\n", $1 * 1.05 }'; }

# A real directory (never a link) that belongs to whoever runs this (root) and
# that no one else can write in.
safe_dir() {
    unsafe="$1"
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    st=$(stat -c '%u %a' "$1" 2>/dev/null) || return 1
    [ "${st%% *}" = "$(id -u)" ] && [ $(( 0${st#* } & 0022 )) -eq 0 ]
}
# <volume>/lxc, from our fstab line, or nothing; and the filesystem it is on.
source_now() { sed -n "s%^\([^ ]*\) $LXCPATH .*$MARKER%\1%p" "$FSTAB" 2>/dev/null | head -1; }
fs_of()      { rest_of=${1#"$MNT"/}; echo "$MNT/${rest_of%%/*}"; }

# The volume the containers are kept on, if there is one: it, its filesystem
# and the lxc directory in it must be safe_dir. (None yet: nothing to check;
# "create" refuses that on its own.)
storage_ok() {
    src=$(source_now)
    [ -n "$src" ] || return 0
    vol=$(dirname "$src")
    safe_dir "$src" && safe_dir "$vol" && safe_dir "$(dirname "$vol")"
}
# Exit code 3, so that the page can say what to do about it.
storage_die() {
    log "the containers' volume must belong to root and not be writable by others (Shared folders page: Only administrators); the one that isn't: $unsafe ($(stat -c 'owner %U, mode %a' "$unsafe" 2>/dev/null || echo missing))"
    echo "the containers' volume must belong to root and not be writable by others" >&2
    exit 3
}

# create's arguments: name dist release arch network autostart
check_create() {
    need_name "${1:-}"
    for part in "${2:-}" "${3:-}"; do
        echo "$part" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]*$' || die "bad image"
    done
    case "${4:-}" in amd64|arm64) ;; *) die "bad architecture" ;; esac
    case "${5:-}" in nat|lan) ;; *) die "bad network" ;; esac
    case "${6:-0}" in 0|1) ;; *) die "bad autostart" ;; esac
}

# The NAT bridge: lxcbr0 on 10.0.3.1/24 with dnsmasq for DHCP, as lxc-net sets
# it up. /etc/default/lxc sources /etc/default/lxc-net after its own "false".
net_up() {
    if ! grep -qs '^USE_LXC_BRIDGE="true"' "$NETCONF"; then
        sed -i '/^USE_LXC_BRIDGE=/d' "$NETCONF" 2>/dev/null
        echo 'USE_LXC_BRIDGE="true"' >> "$NETCONF"
        systemctl stop lxc-net.service 2>/dev/null
    fi
    systemctl enable lxc-net.service lxc.service >/dev/null 2>&1
    ip link show lxcbr0 >/dev/null 2>&1 || systemctl restart lxc-net.service
    ip link show lxcbr0 >/dev/null 2>&1
}

# LXC's container profile, loaded if the kernel has AppArmor and it isn't yet.
aa_loaded() { grep -qs '^lxc-container-default-cgns ' "$AA_SYS/profiles"; }
aa_up() {
    [ -d "$AA_SYS" ] || return 0
    aa_loaded && return 0
    apparmor_parser -r "$AA_PROFILES" >> "$LOG" 2>&1
    aa_loaded
}

cmd="${1:-}"
[ $# -gt 0 ] && shift
mkdir -p "$STATE" "$(dirname "$LOG")"

case "$cmd" in

net)
    net_up || die "the lxcbr0 bridge did not come up (see: journalctl -u lxc-net)"
    aa_up || die "could not load LXC's AppArmor profiles"
    # Now, not only from the next boot: it stops containers cleanly at shutdown.
    systemctl start lxc.service || log "lxc.service did not start"
    ;;

apparmor)
    aa_up || die "could not load LXC's AppArmor profiles"
    ;;

list)
    exec lxc-ls -f -F name,state,autostart,ipv4 2>/dev/null
    ;;

stop)
    name="${1:-}"; need_name "$name"
    lxc-stop -n "$name" || die "stopping $name failed"
    log "stopped $name"
    ;;

start)
    name="${1:-}"; need_name "$name"
    exists "$name" || die "no container $name"
    storage_ok || storage_die
    aa_up || die "could not load LXC's AppArmor profiles"
    if grep -Eqs '^[[:space:]]*lxc\.net\.[0-9]+\.link[[:space:]]*=[[:space:]]*lxcbr0' "$LXCPATH/$name/config"; then
        net_up || die "the lxcbr0 bridge did not come up (see: journalctl -u lxc-net)"
    fi
    lxc-start -n "$name" -d -o "$LOG" -l ERROR || die "starting $name failed"
    log "started $name"
    ;;

create-bg)
    [ $# -eq 6 ] || die "usage: create-bg <name> <dist> <release> <arch> <nat|lan> <0|1>"
    check_create "$@"
    exists "$1" && die "container $1 already exists"
    # (Said now, while the page is waiting; "create" checks it again.)
    if mountpoint -q "$LXCPATH"; then storage_ok || storage_die; fi
    case "$0" in /*) self="$0" ;; *) self="$(pwd)/$0" ;; esac
    exec systemd-run --collect --quiet "--unit=easynas-lxc-create-$1" "$self" create "$@"
    ;;

create)
    name="${1:-}"; dist="${2:-}"; rel="${3:-}"; arch="${4:-}"; net="${5:-}"; auto="${6:-0}"
    check_create "$name" "$dist" "$rel" "$arch" "$net" "$auto"
    exists "$name" && die "container $name already exists"
    # Never onto the system disk: not before a volume is set, and not while
    # it is missing (the bare mountpoint is the system disk).
    if ! grep -qs "$MARKER" "$FSTAB"; then
        echo failed > "$STATE/$name"; die "containers have no volume yet (lxc-helper.sh storage <volume>)"
    fi
    if ! mountpoint -q "$LXCPATH"; then
        mount "$LXCPATH" >> "$LOG" 2>&1
        mountpoint -q "$LXCPATH" || { echo failed > "$STATE/$name"; die "the containers' volume is not mounted on $LXCPATH"; }
    fi
    storage_ok || { echo failed > "$STATE/$name"; storage_die; }
    echo creating > "$STATE/$name"

    conf=$(mktemp) || die "mktemp failed"
    if [ "$net" = "lan" ]; then
        # Its own address from the LAN's DHCP, on the interface the default
        # route leaves by. (macvlan: the NAS itself can't reach it, the rest
        # of the LAN can.)
        link=$(ip -o route show default 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="dev"){print $(i+1); exit}}')
        [ -n "$link" ] || { rm -f "$conf"; echo failed > "$STATE/$name"; die "no default route to put the container on"; }
        printf 'lxc.net.0.type = macvlan\nlxc.net.0.macvlan.mode = bridge\nlxc.net.0.link = %s\n' "$link" > "$conf"
    else
        net_up || { rm -f "$conf"; echo failed > "$STATE/$name"; die "the lxcbr0 bridge did not come up"; }
        printf 'lxc.net.0.type = veth\nlxc.net.0.link = lxcbr0\n' > "$conf"
    fi
    printf 'lxc.net.0.flags = up\nlxc.net.0.hwaddr = 10:66:6a:xx:xx:xx\nlxc.start.auto = %s\n' "$auto" >> "$conf"

    log "creating $name from $dist $rel ($arch, $net network)"
    if lxc-create -n "$name" -f "$conf" -t download -- -d "$dist" -r "$rel" -a "$arch" >> "$LOG" 2>&1; then
        rm -f "$conf" "$STATE/$name"
        log "created $name"
    else
        rm -f "$conf"
        lxc-destroy -n "$name" >/dev/null 2>&1
        echo failed > "$STATE/$name"
        die "creating $name failed"
    fi
    ;;

delete)
    name="${1:-}"; need_name "$name"
    rm -f "$STATE/$name"            # a failed create leaves only this
    exists "$name" || exit 0
    lxc-destroy -n "$name" -f >> "$LOG" 2>&1 || die "deleting $name failed"
    log "deleted $name"
    ;;

autostart)
    name="${1:-}"; on="${2:-}"; need_name "$name"
    case "$on" in 0|1) ;; *) die "bad autostart" ;; esac
    exists "$name" || die "no container $name"
    cfg="$LXCPATH/$name/config"
    sed -i '/^[[:space:]]*lxc\.start\.auto[[:space:]]*=/d' "$cfg"
    echo "lxc.start.auto = $on" >> "$cfg"
    log "autostart of $name set to $on"
    ;;

storage)
    target="${1:-}"
    case "$target" in "$MNT"/*) ;; *) die "bad storage target (a volume, $MNT/<filesystem>/<volume>)" ;; esac
    rest=${target#"$MNT"/}
    echo "$rest" | grep -Eq '^[A-Za-z0-9_-]+/[A-Za-z0-9_][A-Za-z0-9_.-]*$' || die "bad storage target"
    [ -d "$target" ] || die "no volume $rest"
    safe_dir "$MNT/${rest%%/*}" && safe_dir "$target" || storage_die
    all_stopped || { echo "stop all containers first" >&2; exit 6; }
    grep -qs creating "$STATE"/* && die "a container is still being created"

    cur_src=$(source_now)
    if [ -n "$cur_src" ] && ! mountpoint -q "$(fs_of "$cur_src")"; then
        log "the containers are on $cur_src, and that filesystem is not mounted: nothing to copy them from"
        echo "the filesystem the containers are on is not mounted" >&2
        exit 4
    fi

    # What there is to move. Those on the volume from an earlier time are older
    # than the ones in use now, and are kept beside them, as lxc.<date>; without
    # any in use (a NAS that was installed again) they are the ones to go on with.
    dir="$target/lxc"
    livedir="$LXCPATH"
    [ -n "$cur_src" ] && [ -d "$cur_src" ] && livedir="$cur_src"
    move=0
    if [ "$livedir" != "$dir" ] && [ -n "$(ls -A "$livedir" 2>/dev/null)" ] \
       && { [ "$livedir" = "$cur_src" ] || [ -z "$(ls -A "$dir" 2>/dev/null)" ]; }; then
        move=1
        # (On one filesystem the copies share their space with the old ones.)
        same=""
        [ "$livedir" = "$cur_src" ] && [ "$(fs_of "$cur_src")" = "$MNT/${rest%%/*}" ] && same=limit
        needed=$(need "$livedir"); free=$(room "$target" $same)
        if [ "${needed:-0}" -gt "$free" ]; then
            log "the containers need $needed bytes, and $rest has room for $free: not moved"
            echo "not enough space" >&2
            exit 5
        fi
    fi

    # Everything that can refuse comes before anything changes: a refused or
    # failed move must leave the bind line (and the mount) as they were.
    if [ -e "$dir" ] || [ -L "$dir" ]; then
        safe_dir "$dir" || die "$dir is not a plain directory of root's"
    else
        mkdir "$dir" || die "cannot make $dir"
    fi
    chmod 755 "$dir"
    # The place they are shown at, which the package may not have made.
    if [ -L "$LXCPATH" ] || { [ -e "$LXCPATH" ] && [ ! -d "$LXCPATH" ]; }; then
        die "$LXCPATH is not a plain directory"
    fi
    mkdir -p "$LXCPATH" || die "cannot make $LXCPATH"

    # Copied before the bind line or the mount change, and named when it is
    # complete and on the disk.
    new="$target/lxc.new"
    aside=""
    # The volume as it was before this move.
    undo() {
        [ "$move" = 1 ] || return 0
        rm -rf "$new" "$dir"
        if [ -n "$aside" ]; then mv "$aside" "$dir"; else mkdir -m 755 "$dir"; fi
    }
    if [ "$move" = 1 ]; then
        log "copying containers from $livedir to $dir"
        rm -rf "$new"
        if ! { mkdir -m 755 "$new" && cp -a "$livedir/." "$new/" && sync -f "$new"; }; then
            rm -rf "$new"
            die "copy to $dir failed; the containers stay on $livedir"
        fi
        # (One started meanwhile has written to the old place.)
        all_stopped || { rm -rf "$new"; echo "stop all containers first" >&2; exit 6; }
        if ! rmdir "$dir" 2>/dev/null; then
            aside="$dir.$(date +%Y%m%d-%H%M%S)"
            mv "$dir" "$aside" || { rm -rf "$new"; die "cannot set the older containers in $dir aside"; }
            log "older containers on $rest are now $aside"
        fi
        mv "$new" "$dir" || { undo; die "cannot name $dir"; }
        chmod 755 "$dir"
    fi

    # The bind line there is now, kept whole so a failed move can put it back.
    old_line=$(grep -F "$MARKER" "$FSTAB" | head -1)
    if mountpoint -q "$LXCPATH"; then
        umount "$LXCPATH" || { undo; die "cannot unmount $LXCPATH (in use?)"; }
    fi
    sed -i "\%$MARKER%d" "$FSTAB"
    rm -f "$DROPIN"
    volmnt="$MNT/${rest%%/*}"
    printf '%s %s none bind,x-systemd.requires-mounts-for=%s,nofail,x-systemd.before=local-fs.target 0 0 %s\n' \
        "$dir" "$LXCPATH" "$volmnt" "$MARKER" >> "$FSTAB"
    mkdir -p "$(dirname "$DROPIN")"
    printf '[Unit]\nRequiresMountsFor=%s\n' "$LXCPATH" > "$DROPIN"
    systemctl daemon-reload
    if ! err=$(mount "$LXCPATH" 2>&1); then
        # Back to how it was: the old line, and the old volume shown again.
        sed -i "\%$MARKER%d" "$FSTAB"
        rm -f "$DROPIN"
        if [ -n "$old_line" ]; then
            printf '%s\n' "$old_line" >> "$FSTAB"
            printf '[Unit]\nRequiresMountsFor=%s\n' "$LXCPATH" > "$DROPIN"
        fi
        systemctl daemon-reload
        [ -z "$old_line" ] || mount "$LXCPATH" >> "$LOG" 2>&1
        undo
        die "bind mount of $dir on $LXCPATH failed: $err"
    fi
    # The new place is in use: the old one is not needed any more.
    if [ "$move" = 1 ] && [ "$livedir" = "$cur_src" ]; then
        if grep -qsF " $cur_src/" /proc/self/mountinfo; then
            log "something is mounted in $cur_src: the old containers there stay"
        elif rm -rf "$cur_src"; then
            log "the containers were moved from $cur_src"
        else
            log "the old containers in $cur_src could not be deleted"
        fi
    fi
    log "storage: $dir"
    ;;

detach)
    [ $# -eq 0 ] || die "detach takes nothing"
    src=$(source_now)
    [ -n "$src" ] || exit 0
    for c in "$LXCPATH"/*/config; do
        [ -e "$c" ] && die "there are still containers: delete them, or move them to another volume"
    done
    grep -qs creating "$STATE"/* && die "a container is still being created"
    if mountpoint -q "$LXCPATH"; then
        umount "$LXCPATH" || die "cannot unmount $LXCPATH (in use?)"
    fi
    sed -i "\%$MARKER%d" "$FSTAB"
    rm -f "$DROPIN"
    systemctl daemon-reload
    # Ours, and empty (rmdir removes nothing else).
    [ -L "$src" ] || rmdir "$src" 2>/dev/null
    log "storage: none any more (was $src)"
    ;;

attach)
    name="${1:-}"; need_name "$name"
    running "$name" || die "$name is not running. Start it, then open the terminal again."
    log "terminal opened to $name"
    exec lxc-attach -n "$name"
    ;;

*)
    echo "usage: lxc-helper.sh net|apparmor|list|stop|start|create-bg|create|delete|autostart|storage|detach|attach ..." >&2
    exit 2
    ;;
esac
exit 0
