#!/bin/sh
#========================================================================
# jellyfin-helper.sh -- the root side of the Jellyfin add-on.
#
# Jellyfin has no openSUSE package. It runs as its project's own container
# image, in Podman, under one systemd unit (easynas-jellyfin.service). The
# page (jellyfin.pm) runs this with sudo, so every argument is checked here.
#
#   jellyfin-helper.sh status
#       volume=, version=, media= (one line each), update= (the newer version
#       there is, none, or unknown) and state=: idle, downloading, moving,
#       failed, or full (it failed for lack of space).
#   jellyfin-helper.sh check
#       Ask the registry whether "update" would bring another image. Nothing is
#       downloaded. check_update.pl does this every 6 hours.
#   jellyfin-helper.sh clear
#       Forget that the last download or move failed: Jellyfin is used again.
#   jellyfin-helper.sh media [<filesystem>/<volume>]...
#       The volumes Jellyfin may read, in place of the ones before. A running
#       Jellyfin is restarted.
#   jellyfin-helper.sh install <filesystem>|<filesystem>/<volume>
#       Keep Jellyfin on that filesystem, on a volume made for it, or on that
#       volume: download it there and turn it on. With Jellyfin already on another one, it moves,
#       when it is off (else exit code 6) and fits (else 5): the old library and
#       image are deleted only when it was seen to start on the new one, and a
#       move that fails at any step leaves it where it was. It is off
#       afterwards too. (A library from before that is there is set
#       aside, as config.<date>.) On the one it is on already, it is downloaded
#       again.
#       Runs in its own unit (easynas-jellyfin-job), since it takes minutes.
#   jellyfin-helper.sh update
#       Download the newest image of the same major version, and restart
#       Jellyfin if it is another one. Also in its own unit.
#
#   For the units and the package: job-install, job-update, run, stop, remove.
#
# What is where: <volume>/jellyfin holds config (the library and accounts),
# cache, and containers (Podman's own storage with the image, about 2 GB; the
# system disk is small, and wiped by a firmware update). The settings are in
# /etc/easynas/jellyfin.conf, which is only ever read line by line and checked
# again, never sourced.
#
# What the container can do: it runs as the account easynas-jellyfin, with no
# capabilities, and sees its own two directories and the media volumes, which
# are read-only. It reads a volume with the rights of that volume's group, or
# of everyone. It is on the NAS's own network, so that players find it.
#
# The volume it is kept on is <filesystem>/jellyfin, or one the admin picked. It must be root's and writable by no one else,
# like the ones for containers and MariaDB: whoever can change the image there
# decides what root starts.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
set -u
umask 022
PATH=${EASYNAS_TEST_PATH:-/usr/sbin:/usr/bin:/sbin:/bin}
export PATH
# The paths can be pointed elsewhere for t/jellyfin-helper.t (sudo drops them).
MNT=${EASYNAS_MNT:-/mnt}
CONF=${EASYNAS_JELLYFIN_CONF:-/etc/easynas/jellyfin.conf}
# The newer version there is; empty when there is none (app_updates in easynas.pm).
NEWER=${CONF%.conf}.update
STATE=${EASYNAS_JELLYFIN_STATE:-/run/easynas-jellyfin}
LOG=${EASYNAS_JELLYFIN_LOG:-/var/log/easynas/jellyfin.log}
DRI=${EASYNAS_DRI:-/dev/dri}
SPARE=${EASYNAS_SPARE:-1073741824}
MOUNTINFO=${EASYNAS_MOUNTINFO:-/proc/self/mountinfo}

# A major version's tag: its updates come with "update", and the next major
# version, which converts the library for good, with an EasyNAS release.
IMAGE=docker.io/jellyfin/jellyfin:12
ACCOUNT=easynas-jellyfin
NAME=easynas-jellyfin
SERVICE=easynas-jellyfin.service
JOB=easynas-jellyfin-job.service

log() { echo "$(date '+%F %T') [jellyfin] $*" >> "$LOG"; }
die() { log "$*"; echo "$*" >&2; exit 1; }
usage() { echo "usage: jellyfin-helper.sh status|clear|check|media|install|update ..." >&2; exit 2; }

good_vol() {
    case "$1" in *'
'*) return 1 ;; esac
    echo "$1" | grep -Eq '^[A-Za-z0-9_-]+/[A-Za-z0-9_][A-Za-z0-9_.-]*$'
}

good_fs() { case "$1" in -*|*/*) return 1 ;; esac; good_vol "$1/x"; }

# A real directory (never a link) that belongs to whoever runs this (root) and
# that no one else can write in.
safe_dir() {
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    st=$(stat -c '%u %a' "$1" 2>/dev/null) || return 1
    [ "${st%% *}" = "$(id -u)" ] && [ $(( 0${st#* } & 0022 )) -eq 0 ]
}

# Where Jellyfin is kept. Exit code 3, so that the page can say what to do.
home_ok() {
    safe_dir "$MNT/${1%%/*}" && safe_dir "$MNT/$1" && return 0
    log "the volume $1 must belong to root and not be writable by others (Shared folders page: Only administrators)"
    echo "the volume must belong to root and not be writable by others" >&2
    exit 3
}
# A volume to play from: a real directory, in a filesystem only root can
# change (so that no one can swap it for a link).
media_ok() { safe_dir "$MNT/${1%%/*}" && [ -d "$MNT/$1" ] && [ ! -L "$MNT/$1" ]; }

# The group to read one with: its own, or "users" when its access list (the
# Shared folders page) lets all of them in; none when neither does.
media_group() {
    g=$(stat -c %g "$MNT/$1")
    [ "$g" = 0 ] || { echo "$g"; return; }
    g=$(getent group users | cut -d: -f3)
    [ -n "$g" ] && getfacl -n -p -c -E -- "$MNT/$1" 2>/dev/null | grep -q "^group:$g:r.x" && echo "$g"
}

setting()  { sed -n "s/^$1=//p" "$CONF" 2>/dev/null; }
volume()   { v=$(setting volume | head -n 1); [ -n "$v" ] && good_vol "$v" && echo "$v"; }
version()  { setting version | head -n 1 | grep -E '^[0-9][0-9A-Za-z.-]{0,30}$'; }
media()    { setting media | while IFS= read -r m; do good_vol "$m" && echo "$m"; done; }

# save <volume> <version> <media, one a line>
save() {
    t=$(mktemp "$CONF.XXXXXX") || die "cannot write $CONF"
    {
        echo "# EasyNAS Jellyfin: written by jellyfin-helper.sh"
        [ -z "$1" ] || echo "volume=$1"
        [ -z "$2" ] || echo "version=$2"
        [ -z "$3" ] || echo "$3" | sed 's/^/media=/'
    } > "$t" && chmod 644 "$t" && mv -f "$t" "$CONF" || { rm -f "$t"; die "cannot write $CONF"; }
}

# What "check" found: a version, or nothing when this is the newest.
set_newer() {
    t=$(mktemp "$NEWER.XXXXXX") || return 1
    { [ -z "$1" ] || echo "$1"; } > "$t" && chmod 644 "$t" && mv -f "$t" "$NEWER" || { rm -f "$t"; return 1; }
}
newer() {
    [ -f "$NEWER" ] && [ -n "$(version)" ] || { echo unknown; return; }
    [ -s "$NEWER" ] || { echo none; return; }
    head -n 1 "$NEWER" | grep -E '^[0-9][0-9A-Za-z.-]{0,30}$' || echo unknown
}

set_state() { mkdir -p "$STATE" && echo "$1" > "$STATE/state"; }
busy()      { systemctl -q is-active "$JOB"; }
active()    { systemctl -q is-active "$SERVICE"; }
# On, or being turned on or off.
is_on() {
    case "$(systemctl is-active "$SERVICE" 2>/dev/null)" in active|reloading|activating|deactivating) ;; *) return 1 ;; esac
}

# Podman with its storage on the volume $1, and nothing shared with another use
# of Podman on the NAS. (TMPDIR: it unpacks what it downloads there, not on the
# system disk.)
pod() {
    store="$MNT/$1/jellyfin"; shift
    TMPDIR="$store/tmp" podman --root "$store/containers" --runroot "$STATE/podman" \
        --tmpdir "$STATE/libpod" --storage-driver overlay "$@"
}
# The image before this one, once nothing runs from it.
tidy()     { pod "$1" image prune --force >> "$LOG" 2>&1; }
image_id() { pod "$1" image inspect --format '{{.Id}}' "$IMAGE" 2>/dev/null; }

# The volume for Jellyfin, in $vol: $1 when that is one, or its own on the
# filesystem $1: the one it has there, or <filesystem>/jellyfin, made if it isn't there. A volume of that name that
# others can write in is someone's own: it is left alone, for jellyfin-2...
find_home() {
    case "$1" in */*)
        vol=$1
        mountpoint -q "$MNT/${vol%%/*}" && [ -d "$MNT/$vol" ] || die "there is no volume $vol"
        home_ok "$vol"
        return ;;
    esac
    vol=$(volume)
    case "$vol" in "$1"/jellyfin|"$1"/jellyfin-[2-5])
        if [ -d "$MNT/$vol" ]; then home_ok "$vol"; return; fi ;;
    esac
    # (Not mounted, its directory would be the system disk.)
    safe_dir "$MNT/$1" && mountpoint -q "$MNT/$1" || die "$1 is not a filesystem that is mounted"
    for n in jellyfin jellyfin-2 jellyfin-3 jellyfin-4 jellyfin-5; do
        vol="$1/$n"
        safe_dir "$MNT/$vol" && return
        if [ -e "$MNT/$vol" ] || [ -L "$MNT/$vol" ]; then continue; fi
        btrfs subvolume create "$MNT/$vol" >> "$LOG" 2>&1 && chmod 755 "$MNT/$vol" || die "cannot make the volume $vol"
        log "made the volume $vol"
        return
    done
    die "no name is free for Jellyfin's volume on $1"
}

# The directories on the volume $1. The account's are its own (its id can
# change when EasyNAS is installed again); the rest is root's.
make_home() {
    home="$MNT/$1/jellyfin"
    uid=$(id -u "$ACCOUNT" 2>/dev/null) && gid=$(id -g "$ACCOUNT") || die "there is no account $ACCOUNT"
    if [ -e "$home" ] || [ -L "$home" ]; then
        safe_dir "$home" || die "$home is not a plain directory of root's"
    else
        mkdir "$home" || die "cannot make $home"
    fi
    chmod 755 "$home"
    for d in config cache containers tmp; do
        [ ! -L "$home/$d" ] || die "$home/$d is a link"
        [ -d "$home/$d" ] || mkdir "$home/$d" || die "cannot make $home/$d"
        chmod 700 "$home/$d"
    done
    for d in config cache; do
        [ "$(stat -c '%u:%g' "$home/$d")" = "$uid:$gid" ] || chown -hR "$uid:$gid" "$home/$d" || die "cannot set up $home/$d"
    done
}

clear_failed() { case "$(head -n 1 "$STATE/state" 2>/dev/null)" in failed|full) rm -f "$STATE/state" ;; esac; }

# Queue a job in its own unit, so the page returns at once.
queue() {   # <state shown meanwhile> <command> [<argument>]
    busy && die "another download is still running"
    set_state "$1"; shift
    case "$0" in /*) self="$0" ;; *) self="$(pwd)/$0" ;; esac
    systemd-run --collect --quiet "--unit=$JOB" "$self" "$@" || { set_state failed; die "could not start the download"; }
}
failure=failed
job_failed() { set_state "$failure"; die "$*"; }
# What a command said, for the log; the page says it when the space ran out.
said() {
    [ -z "$1" ] || echo "$1" >> "$LOG"
    case "$1" in *"o space left on device"*|*"isk quota exceeded"*) failure=full ;; esac
}

pull() {   # <volume>: the newest image, and its version in $new_version
    log "downloading $IMAGE to $1"
    out=$(pod "$1" pull --quiet "$IMAGE" 2>&1); rc=$?
    said "$out"
    [ "$rc" = 0 ] || return 1
    new_version=$(pod "$1" image inspect --format '{{index .Labels "org.opencontainers.image.version"}}' "$IMAGE" 2>/dev/null)
    log "Jellyfin ${new_version:-of unknown version} is there"
}

# How many bytes fit in a folder: what is free on its filesystem, and no more
# than its size limit leaves.
room() {
    free=$(df -B1 --output=avail "$1" 2>/dev/null | tail -n 1 | tr -dc 0-9)
    left=$(btrfs qgroup show -reF --raw "$1" 2>/dev/null | awk '$1 ~ /^0\// && $4 ~ /^[0-9]+$/ { print ($4 > $2) ? $4 - $2 : 0; exit }')
    [ -z "$left" ] || [ "$left" -ge "${free:-0}" ] || free=$left
    echo "${free:-0}"
}
# What moving Jellyfin from the volume $1 takes: its library (the cache doesn't
# move), and the image twice, since it is downloaded packed and then unpacked
# beside that. And 1 GB to spare: a btrfs that is nearly full can't use all that
# it says is free.
# (-x: a running container shows its files a second time, as a mount.)
need() {
    du -s -x -B1 "$MNT/$1/jellyfin/config" "$MNT/$1/jellyfin/containers" 2>/dev/null \
        | awk -v spare="$SPARE" '{ n += $1 } $2 ~ /containers$/ { n += $1 } END { printf "%.0f\n", n * 1.05 + spare }'
}
# Refuses with exit code 5 when Jellyfin on the volume $1 doesn't fit in $2.
must_fit() {
    needed=$(need "$1"); free=$(room "$2")
    [ "${needed:-0}" -le "$free" ] && return
    log "Jellyfin needs $needed bytes, and $2 has room for $free: not moved"
    echo "not enough space" >&2
    exit 5
}

# Podman can leave its storage in $1 mounted on itself.
unmount_store() {
    awk '{ print $5 }' "$MOUNTINFO" 2>/dev/null | grep -F "$1/containers/" | sort -r | while IFS= read -r m; do umount "$m"; done
}
mounted_in() { awk '{ print $5 }' "$MOUNTINFO" 2>/dev/null | grep -qF "$1/"; }

# Move Jellyfin, which is off, from $src (on the volume $old) to the volume
# $1: the image is downloaded there and the library copied, and the old ones are
# deleted when it was seen to start there.
move_home() {
    to="$MNT/$1/jellyfin"
    aside=""; copied=0
    # As it was before.
    back() {
        rm -rf "$to/config.new"
        if [ "$copied" = 1 ]; then
            rm -rf "$to/config"
            if [ -n "$aside" ]; then mv "$aside" "$to/config"; else mkdir -m 700 "$to/config"; fi
        fi
        # (Not while the old one runs from the same runroot.)
        if ! is_on; then
            pod "$vol_to" image rm --all --force >> "$LOG" 2>&1
            unmount_store "$to"
            # Nothing of it stays there, but for an older library.
            if ! mounted_in "$to"; then
                rm -rf "$to/containers" "$to/tmp"
                rmdir "$to/config" "$to/cache" "$to" 2>/dev/null
            fi
        fi
        job_failed "$1; Jellyfin stays on $old"
    }
    vol_to=$1
    pull "$1" || back "downloading Jellyfin failed"
    log "copying the library from $old to $1"
    rm -rf "$to/config.new"
    out=$(mkdir -m 700 "$to/config.new" 2>&1 && cp -a "$src/config/." "$to/config.new/" 2>&1); rc=$?
    said "$out"
    [ "$rc" = 0 ] && chown -hR "$(id -u "$ACCOUNT"):$(id -g "$ACCOUNT")" "$to/config.new" && sync -f "$to/config.new" \
      || back "copying the library to $1 failed"
    # (Turned on meanwhile, it has written to the old place.)
    is_on && back "Jellyfin was turned on meanwhile"
    # One that is there from an earlier time is older than this one.
    if ! rmdir "$to/config" 2>/dev/null; then
        aside="$to/config.$(date +%Y%m%d-%H%M%S)"
        mv "$to/config" "$aside" || back "cannot set the older library on $1 aside"
        log "an older library on $1 is now $aside"
    fi
    copied=1
    mv "$to/config.new" "$to/config" || back "cannot name the library on $1"
    save "$1" "$new_version" "$(media)"
    if ! systemctl start "$SERVICE"; then
        # (It would be tried again.)
        systemctl stop "$SERVICE"
        save "$old" "$old_version" "$(media)"
        back "Jellyfin did not start on $1 (see: journalctl -u $SERVICE)"
    fi
    if [ -n "$old_version" ]; then
        # It was off before the move, and is again.
        systemctl stop "$SERVICE"
    else
        # Its first download had failed: a new one is turned on.
        systemctl enable "$SERVICE" >> "$LOG" 2>&1
    fi
    set_newer ""
    # It ran on the new one: the old is not needed any more. Not with Podman,
    # which can run the new one from the same runroot. (An older library set
    # aside there stays.)
    unmount_store "$src"
    if mounted_in "$src"; then
        log "something is mounted in $src: the old files there stay"
    elif rm -rf "$src/config" "$src/cache" "$src/containers" "$src/tmp"; then
        rmdir "$src" 2>/dev/null
        log "Jellyfin was moved from $old"
    else
        log "the old files in $src could not be deleted"
    fi
}

cmd="${1:-}"
[ $# -gt 0 ] && shift

case "$cmd" in

status)
    [ $# -eq 0 ] || usage
    s=$(head -n 1 "$STATE/state" 2>/dev/null)
    case "$s" in
        # A job that was cut short leaves its state behind.
        downloading|moving) busy || s=failed ;;
        failed|full) ;;
        *) s=idle ;;
    esac
    echo "volume=$(volume)"
    echo "version=$(version)"
    media | sed 's/^/media=/'
    echo "update=$(newer)"
    echo "state=$s"
    ;;

clear)
    [ $# -eq 0 ] || usage
    clear_failed
    ;;

check)
    [ $# -eq 0 ] || usage
    vol=$(volume)
    [ -n "$vol" ] && [ -n "$(version)" ] && [ -d "$MNT/$vol/jellyfin/containers" ] || exit 1
    home_ok "$vol"
    busy && exit 1
    mkdir -p "$STATE" && answer=$(mktemp "$STATE/check.XXXXXX") || exit 1
    trap 'rm -f "$answer"' EXIT
    # The image's description. Its checksum is the image's id. (The page waits.)
    timeout 20 skopeo inspect --no-creds --config --raw "docker://$IMAGE" > "$answer" 2>> "$LOG" && [ -s "$answer" ] \
      || die "could not ask whether there is a newer Jellyfin"
    there=$(sha256sum < "$answer" | cut -d' ' -f1)
    here=$(image_id "$vol")
    [ -n "$here" ] && ! busy || exit 1
    if [ "${here#sha256:}" = "$there" ]; then
        set_newer "" || exit 1
    else
        v=$(sed -n 's/.*"org\.opencontainers\.image\.version" *: *"\([0-9][0-9A-Za-z.-]*\)".*/\1/p' "$answer" | head -n 1)
        # (No version in it: the major one.)
        set_newer "${v:-${IMAGE##*:}}" || exit 1
    fi
    ;;

media)
    list=""
    for m in "$@"; do
        good_vol "$m" || usage
        media_ok "$m" || die "no volume $m to read from"
        list="$list$m
"
    done
    # (The job writes the settings too.)
    busy && die "wait for the download to finish"
    save "$(volume)" "$(version)" "$(printf '%s' "$list" | sort -u)"
    log "media: $(media | tr '\n' ' ')"
    if active; then systemctl --no-block restart "$SERVICE" || die "could not restart Jellyfin"; fi
    ;;

install)
    [ $# -eq 1 ] || usage
    good_fs "$1" || good_vol "$1" || usage
    busy && die "another download is still running"
    # What this one says counts from here.
    clear_failed
    old=$(volume)
    # Does it move? Not onto the volume it is on, or its own on the filesystem
    # it is on.
    moves=0
    [ -n "$old" ] && [ -d "$MNT/$old/jellyfin/config" ] && moves=1
    case "$old" in "$1"|"$1"/jellyfin|"$1"/jellyfin-[2-5]) moves=0 ;; esac
    if [ "$moves" = 1 ] && is_on; then
        log "Jellyfin is on: nothing was moved"
        echo "turn Jellyfin off first" >&2
        exit 6
    fi
    # (Asked before a volume is made there, and again for that one's limit.)
    if [ "$moves" = 1 ] && mountpoint -q "$MNT/${1%%/*}"; then must_fit "$old" "$MNT/$1"; fi
    find_home "$1"
    [ "$moves" = 0 ] || must_fit "$old" "$MNT/$vol"
    if [ -n "$old" ] && [ "$old" != "$vol" ]; then queue moving job-install "$vol"; else queue downloading job-install "$vol"; fi
    ;;

update)
    [ $# -eq 0 ] || usage
    vol=$(volume); [ -n "$vol" ] || die "Jellyfin has no volume yet"
    home_ok "$vol"
    queue downloading job-update
    ;;

job-install)
    [ $# -eq 1 ] && good_vol "$1" || usage
    ( home_ok "$1" && make_home "$1" ) || job_failed "cannot use the volume $1"
    old=$(volume)
    old_version=$(version)
    # A new one is turned on. One that was there is left as it was: on or off.
    on=1
    if [ -n "$old" ] && [ -n "$old_version" ] && ! active; then on=0; fi
    src=""
    if [ -n "$old" ] && [ "$old" != "$1" ]; then
        ( home_ok "$old" ) 2>/dev/null && src="$MNT/$old/jellyfin"
        [ -n "$src" ] && [ -d "$src/config" ] && [ ! -L "$src/config" ] || src=""
    fi
    if [ -n "$src" ]; then
        is_on && job_failed "Jellyfin is on: nothing was moved"
        move_home "$1"
    else
        # Nothing to move. When the old volume is gone, the library found on
        # the new one is used.
        [ "$old" = "$1" ] || systemctl stop "$SERVICE"
        save "$1" "" "$(media)"
        pull "$1" || job_failed "downloading Jellyfin failed"
        save "$1" "$new_version" "$(media)"
        set_newer ""
        if [ "$on" = 1 ]; then
            systemctl enable "$SERVICE" >> "$LOG" 2>&1
            systemctl restart "$SERVICE" || job_failed "Jellyfin did not start (see: journalctl -u $SERVICE)"
        fi
    fi
    tidy "$1"
    rm -f "$STATE/state"
    ;;

job-update)
    vol=$(volume); [ -n "$vol" ] || job_failed "Jellyfin has no volume yet"
    ( home_ok "$vol" && make_home "$vol" ) || job_failed "cannot use the volume $vol"
    before=$(image_id "$vol")
    pull "$vol" || job_failed "downloading Jellyfin failed"
    save "$vol" "$new_version" "$(media)"
    set_newer ""
    if [ "$(image_id "$vol")" != "$before" ]; then
        systemctl try-restart "$SERVICE" || job_failed "Jellyfin did not start (see: journalctl -u $SERVICE)"
    fi
    tidy "$vol"
    rm -f "$STATE/state"
    ;;

run)
    # The unit's ExecStart. Podman tells systemd when the container is up.
    vol=$(volume); [ -n "$vol" ] || die "Jellyfin has no volume yet"
    home_ok "$vol"
    make_home "$vol"
    home="$MNT/$vol/jellyfin"
    set -- --name "$NAME" --replace --rm --detach --pull never \
        --cgroups split --sdnotify conmon --log-driver journald --no-healthcheck --stop-timeout 60 \
        --user "$uid:$gid" --cap-drop all --security-opt no-new-privileges \
        --network host --tz local \
        --volume "$home/config:/config" --volume "$home/cache:/cache"
    for m in $(media); do
        # One that isn't there is left out: an empty directory in its place
        # would make Jellyfin forget what was in it.
        media_ok "$m" || { log "no volume $m to read from; starting without it"; continue; }
        set -- "$@" --volume "$MNT/$m:/media/$m:ro"
        g=$(media_group "$m")
        [ -z "$g" ] || set -- "$@" --group-add "$g"
    done
    # A graphics chip that can convert video.
    for r in "$DRI"/renderD*; do
        [ -e "$r" ] || continue
        set -- "$@" --device "$DRI" --group-add "$(stat -c %g "$r")"
        break
    done
    TMPDIR="$home/tmp" exec podman --root "$home/containers" --runroot "$STATE/podman" \
        --tmpdir "$STATE/libpod" --storage-driver overlay run "$@" "$IMAGE"
    ;;

stop)
    # The unit's ExecStop and ExecStopPost.
    vol=$(volume); [ -n "$vol" ] || exit 0
    pod "$vol" rm --force --time 60 --ignore "$NAME" >/dev/null
    ;;

remove)
    # The package is being removed: the image goes, the library stays.
    rm -f "$NEWER"
    vol=$(volume); [ -n "$vol" ] || exit 0
    ( home_ok "$vol" ) 2>/dev/null || exit 0
    pod "$vol" image rm --all --force >> "$LOG" 2>&1
    save "$vol" "" "$(media)"
    ;;

*)
    usage
    ;;
esac
exit 0
