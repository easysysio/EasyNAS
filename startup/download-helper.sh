#!/bin/sh
#========================================================================
# download-helper.sh -- the root side of the Download Station add-on.
#
# aria2 (openSUSE's package) downloads links (http, https, FTP), torrents and
# magnet links, as the account easynas-download, in easynas-download.service.
# The page (download.pm) talks to it over aria2's own interface on
# 127.0.0.1:6800, with the secret in /etc/easynas/download.secret, and runs
# this with sudo for what needs root, so every argument is checked here.
#
#   download-helper.sh status
#       volume=, max_active=, down_limit=, up_limit=, seed_ratio=, bt_port=
#       (one line each), and writable=yes|no: whether aria2 can write in the
#       volume.
#   download-helper.sh set <key>=<value>...
#       Change those settings (volume as <filesystem>/<volume>; the limits in
#       KiB/s, 0 for none; seed_ratio 0 to 10, 0 for no seeding). A running
#       Download Station is restarted: what was downloading goes on. Another
#       volume only while it is off (else exit code 6, and nothing is saved):
#       the unfinished downloads then start again in the new one.
#   download-helper.sh reset
#       Stop it and forget its settings and its list (a factory reset, or the
#       add-on removed). What was downloaded stays.
#
#   For the unit: prepare (its ExecStartPre, as root).
#
# aria2.conf (with the secret) is the account's own, read only: aria2 runs
# with the volume's group, not its own.
#
# Where it may write: only the volume picked here. The unit sees an empty /mnt
# with that one volume put back (a drop-in this writes), and aria2 runs with
# that volume's group as its own, so what it downloads belongs to the group
# (users, for a folder that everyone can open) and the NAS's users can
# move and delete it. The volume must be writable by its group, and not root's
# group.
#
# The settings are in /etc/easynas/download.conf, which is only ever read line
# by line and checked again, never sourced.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
set -u
umask 022
PATH=${EASYNAS_TEST_PATH:-/usr/sbin:/usr/bin:/sbin:/bin}
export PATH
# The paths can be pointed elsewhere for t/download-helper.t (sudo drops them).
MNT=${EASYNAS_MNT:-/mnt}
CONF=${EASYNAS_DOWNLOAD_CONF:-/etc/easynas/download.conf}
ARIA=${EASYNAS_DOWNLOAD_ARIA:-/etc/easynas/aria2.conf}
SECRET=${EASYNAS_DOWNLOAD_SECRET:-/etc/easynas/download.secret}
DROPIN=${EASYNAS_DOWNLOAD_DROPIN:-/etc/systemd/system/easynas-download.service.d}
HOME_DIR=${EASYNAS_DOWNLOAD_STATE:-/var/lib/easynas-download}
LOG=${EASYNAS_DOWNLOAD_LOG:-/var/log/easynas/download.log}

ACCOUNT=easynas-download
SERVICE=easynas-download.service
WEB_GROUP=easynas
RPC_PORT=6800

log() { echo "$(date '+%F %T') [download] $*" >> "$LOG" 2>/dev/null; }
die() { log "$*"; echo "$*" >&2; exit 1; }
usage() { echo "usage: download-helper.sh status|set|reset|prepare ..." >&2; exit 2; }

# On, or being turned on or off.
is_on() {
    case "$(systemctl is-active "$SERVICE" 2>/dev/null)" in active|reloading|activating|deactivating) ;; *) return 1 ;; esac
}

good_vol() {
    case "$1" in *'
'*) return 1 ;; esac
    echo "$1" | grep -Eq '^[A-Za-z0-9_][A-Za-z0-9_-]*/[A-Za-z0-9_][A-Za-z0-9_.-]*$'
}

# A real directory (never a link) that belongs to whoever runs this (root) and
# that no one else can write in.
safe_dir() {
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    st=$(stat -c '%u %a' "$1" 2>/dev/null) || return 1
    [ "${st%% *}" = "$(id -u)" ] && [ $(( 0${st#* } & 0022 )) -eq 0 ]
}

# A volume to download to: a real directory in a filesystem only root can
# change (so that no one can swap it for a link), writable by its group,
# which is not root's.
vol_ok() {
    good_vol "$1" && safe_dir "$MNT/${1%%/*}" && [ -d "$MNT/$1" ] && [ ! -L "$MNT/$1" ] || return 1
    st=$(stat -c '%g %a' "$MNT/$1" 2>/dev/null) || return 1
    [ "${st%% *}" != 0 ] && [ $(( 0${st#* } & 0020 )) -ne 0 ]
}

# The settings: each checked when read, the default when it isn't right.
setting() { sed -n "s/^$1=//p" "$CONF" 2>/dev/null | head -n 1; }
in_range() { case "$1" in ''|*[!0-9]*) return 1 ;; esac; [ ${#1} -le 7 ] && [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }
good() {
    case "$1" in
        volume)     good_vol "$2" ;;
        max_active) in_range "$2" 1 20 ;;
        down_limit|up_limit) in_range "$2" 0 1000000 ;;
        seed_ratio) echo "$2" | grep -Eq '^([0-9](\.[0-9])?|10(\.0)?)$' ;;
        bt_port)    in_range "$2" 1024 65535 && [ "$2" != "$RPC_PORT" ] ;;
        *) return 1 ;;
    esac
}
KEYS="volume max_active down_limit up_limit seed_ratio bt_port"
default() {
    case "$1" in
        max_active) echo 3 ;; down_limit|up_limit) echo 0 ;; seed_ratio) echo 1.0 ;; bt_port) echo 6881 ;;
    esac
}
get() { v=$(setting "$1"); if good "$1" "$v"; then echo "$v"; else default "$1"; fi; }

# Write $2 (text) to $1 atomically, with mode $3 and owner $4 (user[:group]).
put_file() {
    t=$(mktemp "$1.XXXXXX") || return 1
    printf '%s' "$2" > "$t" && chmod "$3" "$t" && { [ -z "$4" ] || chown "$4" "$t"; } && mv -f "$t" "$1" \
        || { rm -f "$t"; return 1; }
}

# The unit's drop-in: the volume it may write in, and its group.
write_dropin() {
    vol=$1
    group=$(stat -c %G "$MNT/$vol") || return 1
    echo "$group" | grep -Eq '^[A-Za-z0-9_][A-Za-z0-9._-]{0,31}$' || return 1
    mkdir -p "$DROPIN" || return 1
    put_file "$DROPIN/easynas.conf" "# Written by download-helper.sh: the one volume Download Station writes in.
[Service]
Group=$group
BindPaths=$MNT/$vol
" 644 ""
}

# aria2's list has the path of each .torrent file it was given (it keeps a copy
# where it downloads to, named by its hash), and the directory of a download only
# when it isn't the one in its settings. The unit sees only one volume, so with
# another one it would drop those without a word: point them to the volume $1.
# As the account, whose list it is, with the groups of both volumes. A .torrent
# that can't be copied leaves the list as it was.
redirect() {
    list="$HOME_DIR/aria2.session"
    [ -s "$list" ] && [ ! -L "$list" ] || return 0
    to="$MNT/$1"
    sed -n "s|^ dir=||p; s|^\\($MNT/.*\\)/[0-9a-f]\\{40\\}\\.torrent\$|\\1|p" "$list" | grep -qvxF "$to" || return 0
    group=$(stat -c %g "$to") || return 1
    was=$(get volume)
    groups=$group
    if [ -n "$was" ] && [ -d "$MNT/$was" ]; then groups="$groups,$(stat -c %g "$MNT/$was")"; fi
    setpriv --reuid="$ACCOUNT" --regid="$group" --groups="$groups" --no-new-privs -- sh -c '
        umask 002
        torrent="\\([0-9a-f]\\{40\\}\\.torrent\\)"
        sed -n "s|^\\($3/.*/[0-9a-f]\\{40\\}\\.torrent\\)\$|\\1|p" "$1" | while IFS= read -r f; do
            if [ -e "$2/${f##*/}" ]; then continue; fi
            if [ ! -e "$f" ]; then echo "no $f to take along" >&2; continue; fi
            cp -- "$f" "$2/" || { rm -f -- "$2/${f##*/}"; exit 1; }
        done || exit 1
        sed "s|^ dir=.*| dir=$2|; s|^$3/.*/$torrent\$|$2/\\1|" "$1" > "$1.new" && mv -f "$1.new" "$1"
    ' sh "$list" "$to" "$MNT" 2>> "$LOG" || return 1
    log "the unfinished downloads start again in $1"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in

status)
    [ $# -eq 0 ] || usage
    for k in $KEYS; do echo "$k=$(get "$k")"; done
    v=$(get volume)
    if [ -n "$v" ] && vol_ok "$v"; then echo "writable=yes"; else echo "writable=no"; fi
    ;;

set)
    [ $# -ge 1 ] || usage
    new=""
    for kv in "$@"; do
        k=${kv%%=*}; v=${kv#*=}
        case " $KEYS " in *" $k "*) ;; *) die "no setting \"$k\"" ;; esac
        [ "$kv" != "$k" ] && good "$k" "$v" || die "$k: not a value it can be"
        if [ "$k" = volume ]; then
            vol_ok "$v" || die "the volume $v must be writable by its group, which is not root's (Shared folders page: Everyone)"
        fi
        new="$new $k"
        eval "set_$k=\$v"
    done
    case " $new " in *" volume "*)
        if ! is_on; then
            redirect "$set_volume" || die "the unfinished downloads could not be moved to $set_volume"
        elif [ "$set_volume" != "$(get volume)" ]; then
            log "Download Station is on: its volume was not changed"
            echo "turn Download Station off first" >&2
            exit 6
        fi ;;
    esac
    text="# EasyNAS Download Station: written by download-helper.sh
"
    for k in $KEYS; do
        case " $new " in *" $k "*) eval "v=\$set_$k" ;; *) v=$(get "$k") ;; esac
        [ -z "$v" ] || text="$text$k=$v
"
    done
    put_file "$CONF" "$text" 644 "" || die "cannot write $CONF"
    vol=$(get volume)
    if [ -n "$vol" ] && vol_ok "$vol"; then
        write_dropin "$vol" || die "cannot write the unit's settings"
        systemctl daemon-reload || die "systemctl daemon-reload failed"
    fi
    log "settings:$new"
    systemctl try-restart "$SERVICE" || die "Download Station did not start again (see: journalctl -u $SERVICE)"
    ;;

prepare)
    # The unit's ExecStartPre: aria2's own config, from the settings.
    [ $# -eq 0 ] || usage
    vol=$(get volume)
    [ -n "$vol" ] || die "no volume to download to yet: pick one on the Download Station page"
    vol_ok "$vol" || die "the volume $vol must be writable by its group, which is not root's"
    { grep -qx "BindPaths=$MNT/$vol" "$DROPIN/easynas.conf" && grep -qx "Group=$(stat -c %G "$MNT/$vol")" "$DROPIN/easynas.conf"; } 2>/dev/null \
        || die "the volume or its group changed: turn Download Station on again on its page"
    # The page's key to aria2: made once, readable by the web interface only.
    s=$(cat "$SECRET" 2>/dev/null)
    if ! echo "$s" | grep -Eqx '[A-Za-z0-9]{32}'; then
        s=$(LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 32)
        [ ${#s} -eq 32 ] && put_file "$SECRET" "$s
" 640 "root:$WEB_GROUP" || die "cannot write $SECRET"
    fi
    ratio=$(get seed_ratio)
    case "$ratio" in 0|0.0) seed="seed-time=0" ;; *) seed="seed-ratio=$ratio" ;; esac
    port=$(get bt_port)
    put_file "$ARIA" "# EasyNAS Download Station: written by download-helper.sh at each start.
dir=$MNT/$vol
enable-rpc=true
rpc-listen-all=false
rpc-listen-port=$RPC_PORT
rpc-secret=$s
input-file=$HOME_DIR/aria2.session
save-session=$HOME_DIR/aria2.session
save-session-interval=30
dht-file-path=$HOME_DIR/dht.dat
dht-file-path6=$HOME_DIR/dht6.dat
max-concurrent-downloads=$(get max_active)
max-overall-download-limit=$(get down_limit)K
max-overall-upload-limit=$(get up_limit)K
listen-port=$port
dht-listen-port=$port
$seed
follow-torrent=mem
bt-save-metadata=false
file-allocation=none
auto-file-renaming=true
allow-overwrite=false
check-certificate=true
max-download-result=500
disk-cache=16M
summary-interval=0
show-console-readout=false
console-log-level=warn
" 400 "$ACCOUNT" || die "cannot write $ARIA"
    mkdir -p "$HOME_DIR" || die "cannot make $HOME_DIR"
    [ -e "$HOME_DIR/aria2.session" ] || : > "$HOME_DIR/aria2.session" || die "cannot make the list"
    [ -L "$HOME_DIR/aria2.session" ] && die "$HOME_DIR/aria2.session is a link"
    chown "$ACCOUNT" "$HOME_DIR/aria2.session" || die "cannot give the list to $ACCOUNT"
    ;;

renamed)
    # The file system $1 is called $2 now (easynas-root fs label): the settings,
    # the unit's folder and the unfinished downloads' .torrent files. It is not
    # mounted, so nothing runs.
    [ $# -eq 2 ] || usage
    good_vol "$1/x" && good_vol "$2/x" || die "not a file system's name"
    is_on && die "Download Station is on"
    for f in "$CONF" "$DROPIN/easynas.conf"; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        text=$(sed "s|^volume=$1/|volume=$2/|; s|^BindPaths=$MNT/$1/|BindPaths=$MNT/$2/|" "$f") || die "cannot read $f"
        put_file "$f" "$text
" 644 "" || die "cannot write $f"
    done
    list="$HOME_DIR/aria2.session"
    if [ -s "$list" ] && [ ! -L "$list" ]; then
        setpriv --reuid="$ACCOUNT" --regid="$ACCOUNT" --clear-groups --no-new-privs -- sh -c '
            umask 002
            sed "s|^$2/|$3/|; s|^ dir=$2/| dir=$3/|" "$1" > "$1.new" && mv -f "$1.new" "$1"
        ' sh "$list" "$MNT/$1" "$MNT/$2" 2>> "$LOG" || die "the unfinished downloads were not taken along"
    fi
    systemctl daemon-reload
    log "the file system $1 is called $2 now"
    ;;

reset)
    [ $# -eq 0 ] || usage
    systemctl disable --now "$SERVICE" 2>/dev/null
    rm -f "$CONF" "$ARIA" "$SECRET" "$DROPIN/easynas.conf" "$HOME_DIR/aria2.session"
    rmdir "$DROPIN" 2>/dev/null
    systemctl daemon-reload 2>/dev/null
    log "reset: settings and list gone"
    ;;

*)
    usage
    ;;
esac
exit 0
