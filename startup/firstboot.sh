#!/bin/bash
#
# firstboot.sh
#
# Seeds EasyNAS persistent config-layer state (/etc/easynas, cron) if it is
# absent, then fixes ownership. Idempotent: every operation is guarded by an
# "if missing" check, so it is safe to run on every boot and self-heals after
# a factory reset of the config layer.
#
# In the immutable-OS model the OS image is read-only; this script is what
# populates the writable config layer on first boot instead of doing it at
# RPM build time. See docs/immutable-design.md.
#
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2017
#

CONF_DIR=/etc/easynas
CRON=/etc/cron.d/easynas.cron

# --- Layer-2 persistence (docs/immutable-design.md sec 8.3) ------------------
# The config partition mounts at /config. Persistent state lives under
# /config/<name> and is bind-mounted onto its real location so it survives an
# OS reinstall: /etc/easynas (admin config, certs), /var/lib/samba (the Samba
# password database) and /etc/samba (smb.conf). No-op when /config isn't a
# mounted partition (e.g. a source/dev checkout), so nothing breaks off-appliance.
CONFIG_MNT=/config

persist_bind() {
    local name="$1" target="$2"
    local store="${CONFIG_MNT}/${name}"
    mountpoint -q "$CONFIG_MNT" || return 0
    mkdir -p "$store" "$target"
    # First use: seed the store from the image's initial contents so nothing is
    # shadowed once we bind-mount over the target.
    if [[ -z "$(ls -A "$store" 2>/dev/null)" ]] && [[ -n "$(ls -A "$target" 2>/dev/null)" ]]; then
        cp -a "$target/." "$store/" 2>/dev/null
    fi
    mountpoint -q "$target" || mount --bind "$store" "$target"
    grep -q " $target " /etc/fstab 2>/dev/null \
        || echo "$store $target none bind,x-systemd.requires-mounts-for=${CONFIG_MNT} 0 0" >> /etc/fstab
}

persist_bind easynas  /etc/easynas
persist_bind samba    /var/lib/samba
persist_bind samba-cf /etc/samba      # smb.conf

# A NAS starts without a data disk that is missing; mount lines written by
# older releases didn't let it.
/easynas/startup/fstab-nofail.pl

# Who owns what in /etc/easynas and /var/log/easynas: the web interface's
# files are easynas's, the daemons' configs and root's logs root's (see
# conf-perms.sh). Before anything below writes there.
/easynas/startup/conf-perms.sh

# Seeds of the web interface's own files. /etc/easynas is easynas's to make
# files in, so each is made in a directory of root's first and then renamed
# into place: a link easynas left at the name is replaced, not written
# through.
seed_app_file() {   # <tmpdir> <name> [mode]
    chown easynas:easynas "$1/$2" && chmod "${3:-0644}" "$1/$2" && mv -fT "$1/$2" "${CONF_DIR}/$2"
}

# The NAS ID (docs/registration-design.md): random, made once on each NAS and
# then kept, through updates and a factory reset. Never made while an image is
# built, or every NAS would have the same. It is root's: the web interface
# shows it, but cannot change it. (conf-perms.sh has just made sure of that.)
nas_id() {
    local f="${CONF_DIR}/nas.id" t
    if [[ -f "$f" ]] && [[ ! -L "$f" ]] \
       && [[ "$(cat "$f")" =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ ]]; then return 0; fi
    t=$(mktemp -d "${CONF_DIR}/.seed.XXXXXX") || return 1
    cat "${UUID_SOURCE:-/proc/sys/kernel/random/uuid}" > "$t/nas.id" && [[ -s "$t/nas.id" ]] \
        && chmod 0644 "$t/nas.id" && mv -fT "$t/nas.id" "$f"
    rm -rf "$t"
}
nas_id

# SSL certificate (conflict #3): generate only if missing, so an OS upgrade
# never regenerates the appliance's identity.
if [[ ! -f ${CONF_DIR}/easynas.cert ]] || [[ -L ${CONF_DIR}/easynas.cert ]]; then
    t=$(mktemp -d "${CONF_DIR}/.seed.XXXXXX") && {
        openssl req -x509 -newkey rsa:2048 \
            -keyout "$t/easynas.key" \
            -out "$t/easynas.cert" \
            -sha256 -days 365 -nodes \
            -subj "/C=US/ST=Oregon/O=EasyNAS/OU=Org/CN=easynas" \
        && seed_app_file "$t" easynas.key 0600 && seed_app_file "$t" easynas.cert
        rm -rf "$t"
    }
fi

# Listen port (conflict #1): seed the default if missing.
if [[ ! -f ${CONF_DIR}/easynas.conf ]] || [[ -L ${CONF_DIR}/easynas.conf ]]; then
    t=$(mktemp -d "${CONF_DIR}/.seed.XXXXXX") && {
        echo "EASYNAS_PORT=1443" > "$t/easynas.conf" && seed_app_file "$t" easynas.conf
        rm -rf "$t"
    }
fi
# systemd holds the listening socket (easynas.socket); give it that port.
/easynas/startup/web-port.sh --boot

# Cron schedule (conflict #2): seed the default update-check entry if missing.
# Snapshot entries are appended/removed at runtime by the application, which is
# why the file must live on the writable config layer. (The filesystem checks
# are not here: easynas-check.timer runs fs-check.pl.)
if [[ ! -f ${CRON} ]]; then
    echo '0 */6 * * *  root sleep ${RANDOM:0:2}m ;/easynas/startup/check_update.pl' > ${CRON}
fi

# --- btrfs root snapshots (set up here, not at image-build) -------------------
# The image ships a plain '@' subvolume root (KIWI btrfs_root_is_subvolume),
# NOT a snapper snapshot layout: KIWI's btrfs_root_is_snapshot runs snapper's
# installation-helper, which cannot create /.snapshots inside our LXC build
# chroot. So we configure snapper on the running system, where the real kernel
# makes subvolume creation work. This gives snapshot-before-upgrade plus the
# GRUB "boot from snapshot" recovery menu. See docs/btrfs-snapshots-design.md.
# Idempotent: once /etc/snapper/configs/root exists we do nothing.
setup_snapshots() {
    command -v snapper >/dev/null 2>&1 || return 0
    [[ "$(stat -f -c %T / 2>/dev/null)" = "btrfs" ]] || return 0
    [[ -e /etc/snapper/configs/root ]] && return 0

    snapper -c root create-config / || return 0
    # Explicit, version-labeled upgrade snapshots are the model (see the design
    # doc); silence timeline noise and keep number-based cleanup on.
    snapper -c root set-config "TIMELINE_CREATE=no" "NUMBER_CLEANUP=yes" 2>/dev/null
    # A known-good baseline to roll back to.
    snapper -c root create --description "EasyNAS baseline" --cleanup number 2>/dev/null
    # Regenerate GRUB so the "boot from snapshot" submenu appears.
    [[ -e /boot/grub2/grub.cfg ]] && grub2-mkconfig -o /boot/grub2/grub.cfg 2>/dev/null
    return 0
}
setup_snapshots

exit 0
