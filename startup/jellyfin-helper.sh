#!/bin/sh
#========================================================================
# jellyfin-helper.sh -- the root side of the Jellyfin add-on.
#
# Jellyfin has no openSUSE package. It runs as its project's own container
# image, in Podman, under one systemd unit (easynas-jellyfin.service). The
# page (jellyfin.pm) runs this with sudo, so every argument is checked here.
#
#   jellyfin-helper.sh status
#       volume=, version=, media= (one line each) and state=: idle,
#       downloading, moving or failed.
#   jellyfin-helper.sh media [<filesystem>/<volume>]...
#       The volumes Jellyfin may read, in place of the ones before. A running
#       Jellyfin is restarted.
#   jellyfin-helper.sh install <filesystem>
#       Keep Jellyfin on that filesystem, on a volume made for it: download it
#       there and turn it on. With Jellyfin already on another one, its library
#       moves (a library from before that is there is set aside, as
#       config.<date>). On the one it is on already, it is downloaded again.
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
# The volume it is kept on is <filesystem>/jellyfin, or one the admin picked (in
# the first version of this). It must be root's and writable by no one else,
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
STATE=${EASYNAS_JELLYFIN_STATE:-/run/easynas-jellyfin}
LOG=${EASYNAS_JELLYFIN_LOG:-/var/log/easynas/jellyfin.log}
DRI=${EASYNAS_DRI:-/dev/dri}

# A major version's tag: its updates come with "update", and the next major
# version, which converts the library for good, with an EasyNAS release.
IMAGE=docker.io/jellyfin/jellyfin:12
ACCOUNT=easynas-jellyfin
NAME=easynas-jellyfin
SERVICE=easynas-jellyfin.service
JOB=easynas-jellyfin-job.service

log() { echo "$(date '+%F %T') [jellyfin] $*" >> "$LOG"; }
die() { log "$*"; echo "$*" >&2; exit 1; }
usage() { echo "usage: jellyfin-helper.sh status|media|install|update ..." >&2; exit 2; }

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

set_state() { mkdir -p "$STATE" && echo "$1" > "$STATE/state"; }
busy()      { systemctl -q is-active "$JOB"; }
active()    { systemctl -q is-active "$SERVICE"; }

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

# The volume for Jellyfin on the filesystem $1, in $vol: the one it has there,
# or <filesystem>/jellyfin, made if it isn't there. A volume of that name that
# others can write in is someone's own: it is left alone, for jellyfin-2...
find_home() {
    vol=$(volume)
    if [ "${vol%%/*}" = "$1" ] && [ -d "$MNT/$vol" ]; then home_ok "$vol"; return; fi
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

# Queue a job in its own unit, so the page returns at once.
queue() {   # <state shown meanwhile> <command> [<argument>]
    busy && die "another download is still running"
    set_state "$1"; shift
    case "$0" in /*) self="$0" ;; *) self="$(pwd)/$0" ;; esac
    systemd-run --collect --quiet "--unit=$JOB" "$self" "$@" || { set_state failed; die "could not start the download"; }
}
job_failed() { set_state failed; die "$*"; }

pull() {   # <volume>: the newest image, and its version in $new_version
    log "downloading $IMAGE to $1"
    pod "$1" pull --quiet "$IMAGE" >> "$LOG" 2>&1 || return 1
    new_version=$(pod "$1" image inspect --format '{{index .Labels "org.opencontainers.image.version"}}' "$IMAGE" 2>/dev/null)
    log "Jellyfin ${new_version:-of unknown version} is there"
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
        failed) ;;
        *) s=idle ;;
    esac
    echo "volume=$(volume)"
    echo "version=$(version)"
    media | sed 's/^/media=/'
    echo "state=$s"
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
    [ $# -eq 1 ] && good_fs "$1" || usage
    busy && die "another download is still running"
    find_home "$1"
    old=$(volume)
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
    # A new one is turned on. One that only moves is left as it was: on or off.
    on=1
    if [ -n "$old" ] && [ -n "$(version)" ] && ! active; then on=0; fi
    new="$MNT/$1/jellyfin"
    if [ -n "$old" ] && [ "$old" != "$1" ]; then
        ( home_ok "$old" ) 2>/dev/null && src="$MNT/$old/jellyfin/config" || src=""
        systemctl stop "$SERVICE"
        # Copied, never moved: the old volume keeps its copy. One that is there
        # from an earlier move is older than this one. When the old volume is
        # gone, the library found on the new one is used.
        if [ -n "$src" ] && [ -d "$src" ] && [ ! -L "$src" ]; then
            aside=""
            if [ -n "$(ls -A "$new/config")" ]; then
                aside="$new/config.$(date +%Y%m%d-%H%M%S)"
                mv "$new/config" "$aside" && mkdir -m 700 "$new/config" || job_failed "cannot set the older library on $1 aside"
                log "an older library on $1 is now $aside"
            fi
            log "copying the library from $old to $1"
            cp -a "$src/." "$new/config/" || {
                rm -rf "$new/config"
                [ -z "$aside" ] || mv "$aside" "$new/config"
                [ "$on" = 0 ] || systemctl start "$SERVICE"
                job_failed "copying the library to $1 failed; Jellyfin stays on $old"
            }
            chown -hR "$(id -u "$ACCOUNT"):$(id -g "$ACCOUNT")" "$new/config"
        fi
        # The old volume's image is of no use any more.
        [ -z "$src" ] || pod "$old" image rm --all --force >> "$LOG" 2>&1
        set_state downloading
    fi
    save "$1" "" "$(media)"
    pull "$1" || job_failed "downloading Jellyfin failed"
    save "$1" "$new_version" "$(media)"
    if [ "$on" = 1 ]; then
        systemctl enable "$SERVICE" >> "$LOG" 2>&1
        systemctl restart "$SERVICE" || job_failed "Jellyfin did not start (see: journalctl -u $SERVICE)"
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
