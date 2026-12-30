#!/bin/sh
#========================================================================
# mariadb-storage.sh <filesystem> | <volume-path>
#
# Given a filesystem, the databases get a volume of their own there:
# <filesystem>/mariadb, made if it isn't there (or mariadb-2..5, when a volume
# of that name is someone else's). Given a volume, /mnt/<filesystem>/<volume>,
# they go on that one.
#
# Exit codes: 2 a bad request, 3 the filesystem does not belong to root or
# others can write in it, 4 it is not mounted, 5 the volume does not belong to
# root or others can write in it, 6 the databases are on a filesystem that was
# unmounted under them, so they could not be copied, 1 anything else.
#
# Relocate MariaDB's data onto an EasyNAS volume (so it survives a firmware
# update, which wipes the root filesystem). There is no way back to the system
# disk: the databases of a NAS are kept on its volumes.
#
# The data is placed under <volume>/mariadb and BIND-MOUNTED onto
# /var/lib/mysql. datadir therefore stays /var/lib/mysql, so the stock config
# and the AppArmor profile (which confines mariadbd to /var/lib/mysql) need no
# changes -- only the bytes move. The bind is persisted in fstab (ordered after
# the volume mount) plus a RequiresMountsFor drop-in, so on every boot the
# volume mounts, then the bind, then MariaDB starts, in that order. When the
# volume's disks are missing the NAS starts without it ("nofail", see
# fstab-nofail.pl), and MariaDB, which requires the bind, doesn't: it never
# runs on the empty directory below.
#
# Existing data is moved: MariaDB must be off (else exit code 8), and the data
# must fit (else 7). It is off afterwards too; only the first choice of a place
# leaves it running. The data is copied into <volume>/mariadb.new, which gets its name when it
# is complete, before the bind line or the mount change, and the old data is
# deleted only when MariaDB was seen to start on the new: a move that fails at any step
# leaves the databases where they were. Databases
# that are on the volume from an earlier time are older than those in use now:
# they are kept beside them, as mariadb.<date>. Without any in use (a NAS that
# was installed again) they are the ones to go on with.
#
# The web interface asks for this through sudo, so everything about the
# target is checked here: it is /mnt/<filesystem>/<volume>
# (letters, digits, "_", "-", "."; no spaces or ".."), and that volume and the
# filesystem above it must be real directories that belong to root and that no
# one else can write in. Otherwise someone with write access to the volume
# could put a link where <volume>/mariadb goes and have root change the owner
# of whatever it points at, or swap the data directory the next boot mounts.
# Everything that can refuse comes before anything changes.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
set -u
# The paths can be pointed elsewhere for t/mariadb-storage.t (sudo drops them).
DATADIR=${EASYNAS_MARIADB_DATADIR:-/var/lib/mysql}
DROPIN=${EASYNAS_MARIADB_DROPIN:-/etc/systemd/system/mariadb.service.d/easynas-storage.conf}
FSTAB=${EASYNAS_FSTAB:-/etc/fstab}
MNT=${EASYNAS_MNT:-/mnt}
MARKER="# easynas-mariadb-storage"
SERVICE=mariadb.service

log() { echo "[mariadb-storage] $*"; }
die() { log "$*"; exit 1; }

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

# MariaDB is off: not running, nor starting or stopping.
is_off() {
    case "$(systemctl is-active "$SERVICE" 2>/dev/null)" in active|reloading|activating|deactivating) return 1 ;; esac
}

# A real directory (never a link) that belongs to whoever runs this (root) and
# that no one else can write in.
safe_dir() {
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    st=$(stat -c '%u %a' "$1" 2>/dev/null) || return 1
    [ "${st%% *}" = "$(id -u)" ] && [ $(( 0${st#* } & 0022 )) -eq 0 ]
}

target="${1:-}"
[ $# -eq 1 ] && [ -n "$target" ] || { echo "usage: mariadb-storage.sh <filesystem> | <volume-path>" >&2; exit 2; }

is_off || { log "MariaDB is on: nothing was moved"; exit 8; }

# Where the live data is on now (its volume), from our fstab line. While it is
# still shown at $DATADIR but its filesystem isn't mounted any more, there would
# be nothing to copy from, and new, empty databases would take its place.
cur_src=$(sed -n "s%^\([^ ]*\) $DATADIR .*$MARKER%\1%p" "$FSTAB" | head -1)
if [ -n "$cur_src" ] && mountpoint -q "$DATADIR"; then
    cur_fs=${cur_src#"$MNT"/}
    mountpoint -q "$MNT/${cur_fs%%/*}" \
      || { log "the databases are on $cur_src, and that filesystem is not mounted"; exit 6; }
fi

# A filesystem: its volume for the databases, in $target.
case "$target" in
  */*) ;;
  *)
    fs=$target
    case "$fs" in -*) log "bad filesystem: $fs"; exit 2 ;; esac
    echo "$fs" | grep -Eq '^[A-Za-z0-9_-]+$' && [ "$fs" != ROOT ] && [ "$fs" != BOOT ] \
      || { log "bad filesystem: $fs"; exit 2; }
    [ -d "$MNT/$fs" ] && mountpoint -q "$MNT/$fs" || { log "the filesystem $fs is not mounted"; exit 4; }
    safe_dir "$MNT/$fs" \
      || { log "the filesystem $fs must belong to root and not be writable by others"; exit 3; }
    target=""
    for n in mariadb mariadb-2 mariadb-3 mariadb-4 mariadb-5; do
        v="$MNT/$fs/$n"
        if safe_dir "$v"; then target=$v; break; fi
        if [ -e "$v" ] || [ -L "$v" ]; then continue; fi
        btrfs subvolume create "$v" >/dev/null 2>&1 && chmod 755 "$v" \
          || { log "cannot make the volume $fs/$n"; exit 1; }
        log "made the volume $fs/$n"
        # No copy-on-write, set while it is empty so all its files get it, as
        # openSUSE does for its own databases: copy-on-write fragments the
        # database files, which are rewritten in place all the time, and
        # InnoDB checks its pages itself. (Not fatal: they work either way.)
        chattr +C "$v" >/dev/null 2>&1 || log "no copy-on-write could not be set on $fs/$n"
        target=$v
        break
    done
    [ -n "$target" ] || { log "no name is free for the databases' volume on $fs"; exit 1; }
    ;;
esac

case "$target" in
  "$MNT"/*)
    rest=${target#"$MNT"/}
    echo "$rest" | grep -Eq '^[A-Za-z0-9_-]+/[A-Za-z0-9_][A-Za-z0-9_.-]*$' || { log "bad target: $target"; exit 2; }
    case "${rest%%/*}" in ROOT|BOOT) log "bad target: $target"; exit 2 ;; esac
    [ -d "$MNT/${rest%%/*}" ] && mountpoint -q "$MNT/${rest%%/*}" \
      || { log "the filesystem ${rest%%/*} is not mounted"; exit 4; }
    safe_dir "$MNT/${rest%%/*}" \
      || { log "the filesystem ${rest%%/*} must belong to root and not be writable by others"; exit 3; }
    [ -e "$target" ] || [ -L "$target" ] || { log "there is no volume $rest"; exit 1; }
    safe_dir "$target" \
      || { log "the volume $rest must belong to root and not be writable by others"; exit 5; }
    ;;
  *) log "bad target: $target"; exit 2 ;;
esac

# What there is to move: the data on the volume it is on now, else in the root
# datadir, unless it is there already.
db="$target/mariadb"
livedir="$DATADIR"
[ -n "$cur_src" ] && [ -e "$cur_src/mysql" ] && livedir="$cur_src"
move=0
if [ -e "$livedir/mysql" ] && [ "$livedir" != "$db" ] && { [ "$livedir" = "$cur_src" ] || [ ! -e "$db/mysql" ]; }; then
    move=1
    # (Also on one filesystem: a folder without copy-on-write shares nothing.)
    needed=$(need "$livedir"); free=$(room "$target")
    [ "${needed:-0}" -le "$free" ] \
      || { log "the databases need $needed bytes, and $rest has room for $free: not moved"; exit 7; }
fi

# The directory in the volume, made and checked before anything is detached:
# a refusal must leave the old bind line and mount as they were.
if [ -e "$db" ] || [ -L "$db" ]; then
    [ -d "$db" ] && [ ! -L "$db" ] || die "$db is not a plain directory"
else
    mkdir "$db" || die "cannot make $db"
fi
chown mysql:mysql "$db" && chmod 700 "$db" || die "cannot set up $db"
# The place it is shown at: on a NAS where MariaDB has never run, the package
# may not have made it yet.
if [ -L "$DATADIR" ] || { [ -e "$DATADIR" ] && [ ! -d "$DATADIR" ]; }; then
    die "$DATADIR is not a plain directory"
fi
mkdir -p "$DATADIR" || die "cannot make $DATADIR"

new="$target/mariadb.new"
aside=""
# The volume as it was before this move.
undo() {
    [ "$move" = 1 ] || return 0
    rm -rf "$new" "$db"
    if [ -n "$aside" ]; then mv "$aside" "$db"; else mkdir -m 700 "$db" && chown mysql:mysql "$db"; fi
}
if [ "$move" = 1 ]; then
    log "copying the databases from $livedir to $db"
    rm -rf "$new"
    if ! { mkdir -m 700 "$new" && cp -a "$livedir/." "$new/" && sync -f "$new"; }; then
        rm -rf "$new"
        die "the copy failed; the databases stay on $livedir"
    fi
    # (Turned on meanwhile, it has written to the old place.)
    is_off || { rm -rf "$new"; log "MariaDB was turned on meanwhile: nothing was moved"; exit 8; }
    if ! rmdir "$db" 2>/dev/null; then
        aside="$db.$(date +%Y%m%d-%H%M%S)"
        if ! mv "$db" "$aside"; then
            rm -rf "$new"
            die "cannot set the older databases in $db aside"
        fi
        log "older databases on $rest are now $aside"
    fi
    mv "$new" "$db" || { undo; die "cannot name $db"; }
fi

# Our fstab line, kept whole so a failed switch can put it back.
old_line=$(grep -F "$MARKER" "$FSTAB" | head -1)

# Detach any existing volume binding and our persisted config; added again
# below for the new one.
if mountpoint -q "$DATADIR"; then
    umount "$DATADIR" || { undo; die "cannot unmount $DATADIR (in use?)"; }
fi
sed -i "\%$MARKER%d" "$FSTAB"
rm -f "$DROPIN"

# None anywhere: new databases.
if [ ! -e "$db/mysql" ]; then
    log "initializing a new datadir at $db"
    mariadb-install-db --user=mysql --datadir="$db" >/dev/null 2>&1 \
      || mysql_install_db --user=mysql --datadir="$db" >/dev/null 2>&1
fi
chown -R mysql:mysql "$db"

# Persist: bind <volume>/mariadb onto /var/lib/mysql, after the volume mount.
volmnt="$MNT/${rest%%/*}"
printf '%s %s none bind,x-systemd.requires-mounts-for=%s,nofail,x-systemd.before=local-fs.target 0 0 %s\n' \
    "$db" "$DATADIR" "$volmnt" "$MARKER" >> "$FSTAB"
mkdir -p "$(dirname "$DROPIN")"
printf '[Unit]\nRequiresMountsFor=%s\n' "$DATADIR" > "$DROPIN"

# Back to how it was: the old line, and the old volume shown again.
back() {
    sed -i "\%$MARKER%d" "$FSTAB"
    rm -f "$DROPIN"
    if [ -n "$old_line" ]; then
        printf '%s\n' "$old_line" >> "$FSTAB"
        printf '[Unit]\nRequiresMountsFor=%s\n' "$DATADIR" > "$DROPIN"
    fi
    systemctl daemon-reload
    undo
    [ -z "$old_line" ] || mount "$DATADIR"
}

systemctl daemon-reload
if ! err=$(mount "$DATADIR" 2>&1); then
    log "bind mount of $db on $DATADIR failed: $err"
    back
    exit 1
fi
chown mysql:mysql "$DATADIR"
if ! systemctl start "$SERVICE"; then
    log "MariaDB does not start on $db"
    # The databases it ran on before are there still.
    if [ "$move" = 1 ] && [ -n "$old_line" ]; then
        # (It would be tried again.)
        systemctl stop "$SERVICE" 2>/dev/null
        umount "$DATADIR" && back
    fi
    exit 1
fi
# It was off before the move, and is again.
[ -z "$old_line" ] || systemctl stop "$SERVICE"
# It ran on the new ones: the old are not needed any more.
if [ "$move" = 1 ] && [ "$livedir" = "$cur_src" ]; then
    if grep -qsF " $cur_src/" /proc/self/mountinfo; then
        log "something is mounted in $cur_src: the old databases there stay"
    elif rm -rf "$cur_src"; then
        log "the databases were moved from $cur_src"
    else
        log "the old databases in $cur_src could not be deleted"
    fi
fi
log "storage: $db"
exit 0
