#!/bin/sh
# Copies the appliance's certificate and key to where the phpMyAdmin web
# server can read them. Run as root by easynas-phpmyadmin.service before it
# starts.
#
# /etc/easynas is the web interface's (easynas's) to make files in, so the
# files are read AS easynas: a link left there gets root to hand over nothing
# easynas couldn't read itself. They are written into a directory of root's.
set -eu
SRC=${EASYNAS_CONF_DIR:-/etc/easynas}
DST=${EASYNAS_PMA_TLS:-/run/easynas-phpmyadmin-tls}
GROUP=${EASYNAS_PMA_GROUP:-easynas-pma}
AS_EASYNAS=${EASYNAS_PMA_READAS-setpriv --reuid=easynas --regid=easynas --clear-groups}

install -d -m 0755 "$DST"
umask 077
for f in cert key; do
    $AS_EASYNAS cat "$SRC/easynas.$f" > "$DST/tls.$f.new"
    [ -s "$DST/tls.$f.new" ] || { echo "easynas.$f is empty" >&2; exit 1; }
    chgrp "$GROUP" "$DST/tls.$f.new"
    chmod 0640 "$DST/tls.$f.new"
    mv -f "$DST/tls.$f.new" "$DST/tls.$f"
done
