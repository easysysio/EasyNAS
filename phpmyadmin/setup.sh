#!/bin/sh
# Writes phpMyAdmin's configuration for this appliance (the add-on's %post).
# Once: a config that already carries the mark below is left alone, with its
# secret and whatever was added to it. The distro's own file is kept beside it.
set -eu
CONF=${EASYNAS_PMA_CONFIG:-/etc/phpMyAdmin/config.inc.php}
GROUP=${EASYNAS_PMA_GROUP:-easynas-pma}
MARK='// EasyNAS: written by /easynas/phpmyadmin/setup.sh'

[ -f "$CONF" ] && grep -qF "$MARK" "$CONF" && exit 0

# 32 characters: what phpMyAdmin wants of the key that encrypts its cookie.
secret=$(LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 32)
[ "${#secret}" -eq 32 ] || { echo "could not make a secret" >&2; exit 1; }

mkdir -p "$(dirname "$CONF")"
[ -f "$CONF" ] && cp -p "$CONF" "$CONF.distro"
umask 077
cat > "$CONF.new" <<PHP
<?php
$MARK
\$cfg['blowfish_secret'] = '$secret';

\$i = 1;
\$cfg['Servers'][\$i]['auth_type'] = 'cookie';   // sign in with a MariaDB account
\$cfg['Servers'][\$i]['host'] = 'localhost';
foreach (['/run/mysql/mysql.sock', '/var/lib/mysql/mysql.sock'] as \$socket) {
    if (file_exists(\$socket)) { \$cfg['Servers'][\$i]['socket'] = \$socket; break; }
}
\$cfg['Servers'][\$i]['AllowNoPassword'] = false;

\$cfg['TempDir'] = '/var/lib/easynas-phpmyadmin/tmp';
\$cfg['UploadDir'] = '';
\$cfg['SaveDir'] = '';
\$cfg['VersionCheck'] = false;
\$cfg['SendErrorReports'] = 'never';
\$cfg['PmaNoRelation_DisableWarning'] = true;
PHP
chgrp "$GROUP" "$CONF.new"
chmod 0640 "$CONF.new"
mv -f "$CONF.new" "$CONF"
