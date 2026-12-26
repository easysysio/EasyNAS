#!/bin/sh
#
# tftp-start.sh -- the TFTP add-on's server (easynas-tftp.service, as root,
# with the request's socket on stdin and /etc/easynas/tftp's settings in the
# environment).
#
# in.tftpd sends only files that everyone can read. Nobody but who is listed
# can read what is in a folder with an access list (the Shared folders page),
# so in a folder that is open to the NAS's users, and not to everyone, it runs
# as easynas-tftp, who is one of them, and goes by what that account can read
# (--permissive). That account may be able to write there too, and TFTP asks
# nobody for a password: uploads are refused (tftp-readonly.map).
#
# Tests point it elsewhere: EASYNAS_TFTPD, EASYNAS_SETPRIV.
#
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2026
#
TFTPD=${EASYNAS_TFTPD:-/usr/sbin/in.tftpd}
SETPRIV=${EASYNAS_SETPRIV:-/usr/bin/setpriv}
ACCOUNT=easynas-tftp
dir=${TFTP_DIRECTORY:-}
[ -n "$dir" ] || { echo "no folder to serve yet: pick one on the TFTP page" >&2; exit 64; }

as_account() { "$SETPRIV" --reuid="$ACCOUNT" --regid=users --clear-groups "$@" 2>/dev/null; }

case "$(ls -ld -- "$dir" | cut -c8-10)" in
    r?[xt]) ;;     # open to everyone: as it always was
    *)  if as_account test -r "$dir" && as_account test -x "$dir"; then
            exec "$TFTPD" --secure --permissive --map-file "$(dirname "$0")/tftp-readonly.map" -u "$ACCOUNT" "$dir"
        fi ;;
esac
exec "$TFTPD" --secure -u "${TFTP_USER:-nobody}" "$dir"
