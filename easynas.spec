Name:           easynas
Version:        2.4.99
Release:        1
# The Version above is the testing channel's: above every release so far and
# below the next one, 2.5.0. Testing builds, packages and images, are
# 2.4.99-<build>. Stable builds take theirs from the tag (v2.5.0).
# NOTE on addon versioning: each addon subpackage below carries its OWN
# Release. The CI workflow only auto-bumps the base easynas Release (the first
# Release: line above), so addons keep a stable NEVRA across builds and don't
# show up as spurious updates. To publish an update for a SINGLE addon, bump
# just that subpackage's "Release:" line (e.g. fs-samba 1 -> 2); leave the
# others untouched.
Summary:        Network Attached Storage
License:        GPL-3.0
Group:          System Environment/Daemons
URL:            https://easynas.org
BuildArch:      noarch
Source0:        %{name}-%{version}.tar.gz

Requires:       perl
Requires:       perl-Mojolicious
Requires:       perl-XML-LibXML
Requires:       perl-Number-Bytes-Human
Requires:       perl-IO-Socket-SSL
Requires:       btrfsprogs
# setfacl and getfacl: who may open a shared folder
Requires:       acl
Requires:       cron
Requires:       hdparm
Requires:       smartmontools
Requires:       net-snmp
Requires:       curl
Requires:       openssl
Requires:       sudo
Requires:       tar
Requires:       rsync
Requires:       NetworkManager
# The picture an authenticator app scans (User Profile, two-factor sign-in)
Requires:       qrencode
# Which Wi-Fi channels a country allows (NetworkManager brings the rest)
Requires:       wireless-regdb
# The Plex add-on was dropped (its plexmediaserver dependency is in no
# repository the appliance uses). Updating EasyNAS uninstalls it.
Obsoletes:      easynas-mm-plex < 1.99-5
# 2.3.0 is English only (use the browser's translation): updating EasyNAS
# uninstalls the language packs.
Obsoletes:      easynas-lang-german < 2.3.0
Obsoletes:      easynas-lang-polish < 2.3.0
Obsoletes:      easynas-lang-portuguese < 2.3.0
Obsoletes:      easynas-lang-chinese < 2.3.0
# The NAS-user frame, templates/layouts/user.html.ep (needed by fs-files).
Provides:       easynas(user-layout)
# lxc-helper.sh: 7 adds list, stop and create-bg (the page no longer runs lxc-ls,
# lxc-stop or systemd-run itself) and a volume that only root can change
Provides:       easynas(lxc-helper) = 7
# jellyfin-helper.sh, which the sudoers rule below names. 3: folders shared with
# every user of the NAS by an access list
Provides:       easynas(jellyfin-helper) = 7
# cloudbackup-helper.sh (the Cloud Backup add-on's root side), which the sudoers rule names
Provides:       easynas(cloudbackup-helper) = 1
# download-helper.sh (the Download Station add-on's root side), which the sudoers rule names
Provides:       easynas(download-helper) = 1
# antivirus-helper.pl (the Antivirus add-on's root side), which the sudoers rule names
Provides:       easynas(antivirus-helper) = 1
# startup/easynas-root: service <action> <unit>; 2: file, share-marker,
# hostname; 3: startup/conf-perms.sh, root's /etc/easynas/{rsyncd,raddb,...};
# 4: fs, vol, disk, query (the storage pages); 5: user, group, auth, net,
# nfs, mysql, iscsi; 6: zypper, addons (the update channels and add-ons);
# 7: system (the Settings page's clock, snapshots and port); 8: files (the
# file manager, as the signed-in account); 9: power, zypper update-easynas and
# reinstall (the console menu), and sudoers names the helpers instead of ALL;
# 10: iscsi check, and iscsi create only on a volume that is root's alone;
# 11: root-password (the console shell's password); 12: reset settings
# (the console menu's reset to default settings); 13: query databases (the
# MariaDB page), and the mariadb client by its own name; 14: reset factory,
# in place of reset settings; 15: fs check-every, and fs scrub through
# fs-check.pl; 16: iscsi create <fs> - (iSCSI's own volume there); 17: iscsi
# create-nocow (the disk file without copy-on-write); 18: snap (scheduled
# snapshots, and those taken by hand), and vol delete deletes a volume's snapshots; fs quota, vol
# limit and query qgroups (volume size limits); sizes, and smb.conf's dfree
# command (a share's size is its volume's limit); snap rollback; Time
# Machine shares (vfs fruit) in smb.conf; 19: directory (membership of an
# Active Directory domain, and the domain accounts added to EasyNAS, with
# the list of added users SSH lets in), system ntp (the clock set
# automatically), and samba upgrade (openSUSE's stock shares out of
# smb.conf, plain shares for the NAS's users); 20: vol access (who may open
# a volume, as POSIX ACLs) and the lines in smb.conf that go with it, and
# user describe (a user's own full name); 21: register (with the portal,
# my.easynas.org); 22: startup/tftp-start.sh, and whether a service can read a
# folder (users_can_read in easynas.pm); 23: fs mount-start, and rsyncd (the
# passwords of rsync shares, and the lines in rsyncd.conf that go with them)
Provides:       easynas(root-helper) = 23
# The core only lets GETs show things (POST for changes, see lib/EasyNAS.pm),
# and its sudoers rule names the root helpers instead of ALL, so an add-on
# that ran sudo itself would stop working. Add-ons older than this version
# are updated along with the core. It is a version of its own, not the core's
# (%%{version}): with that, a NAS that went back from testing to stable could
# install none of these until stable caught up. Raise it when a change in the
# core breaks older add-ons.
Conflicts:      easynas-fs-files < 2.3.0
Conflicts:      easynas-fs-ftp < 2.3.0
Conflicts:      easynas-fs-nfs < 2.3.0
Conflicts:      easynas-fs-rsyncd < 2.3.0
Conflicts:      easynas-fs-samba < 2.3.0
Conflicts:      easynas-fs-ssh < 2.3.0
Conflicts:      easynas-fs-tftp < 2.3.0
Conflicts:      easynas-mm-dlna < 2.3.0
Conflicts:      easynas-srv-lxc < 2.3.0
Conflicts:      easynas-srv-mariadb < 2.3.0
Conflicts:      easynas-srv-radius < 2.3.0
Conflicts:      easynas-stg-iscsi < 2.3.0

%description
EasyNAS is a Network Attached Storage Server.

%prep
%setup -q

%install
mkdir -p %{buildroot}/easynas
mkdir -p %{buildroot}/etc/easynas/addons
mkdir -p %{buildroot}/etc/cron.d
mkdir -p %{buildroot}/etc/sudoers.d
mkdir -p %{buildroot}/var/log/easynas
mkdir -p %{buildroot}/var/lib/easynas
mkdir -p %{buildroot}/usr/lib/systemd/system

cp -a addons lib templates public script startup lang phpmyadmin t %{buildroot}/easynas/
cp easy_n_a_s.yml %{buildroot}/easynas/

# The web interface and the console menu run as "easynas". They may run the
# root helpers, each of which checks what it is asked to do, and nothing else:
# no ALL, no SETENV (the helpers take nothing from the caller's environment),
# no wildcards. A command with no arguments listed takes any (the helpers
# check them); t/sudoers.t holds this rule to that.
cat > %{buildroot}/etc/sudoers.d/easynas << 'EOF'
easynas ALL = (root) NOPASSWD: /easynas/startup/easynas-root, /easynas/startup/lxc-helper.sh, /easynas/startup/mariadb-storage.sh, /easynas/startup/jellyfin-helper.sh, /easynas/startup/cloudbackup-helper.sh, /easynas/startup/download-helper.sh, /easynas/startup/antivirus-helper.pl
EOF
chmod 440 %{buildroot}/etc/sudoers.d/easynas

# /etc/cron.d/easynas.cron is no longer shipped in the image; it is seeded on
# the writable config layer by the firstboot service (see startup/firstboot.sh)
# because the app rewrites it at runtime.

echo "en-en" > %{buildroot}/etc/easynas/easynas.lang

cat > %{buildroot}/etc/easynas/addons/easynas.addons << 'EOF'
<?xml version='1.0'?>
<stream>
<search-result version="0.0">
<solvable-list>
<solvable status="installed" name="easynas" summary="Network Attached Storage" kind="package"/>
<solvable status="not-installed" name="easynas-fs-files" summary="File Manager addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-fs-ftp" summary="FTP addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-fs-nfs" summary="NFS addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-fs-rsyncd" summary="RSyncd addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-fs-samba" summary="SAMBA addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-fs-ssh" summary="SSH addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-fs-tftp" summary="TFTP addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-mm-dlna" summary="DLNA addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-mm-download" summary="Download Station addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-mm-jellyfin" summary="Jellyfin addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-srv-antivirus" summary="Antivirus addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-srv-lxc" summary="Virtualization addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-srv-mariadb" summary="MariaDB addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-srv-phpmyadmin" summary="phpMyAdmin addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-srv-radius" summary="Radius addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-stg-cloudbackup" summary="Cloud Backup addon for EasyNAS" kind="package"/>
<solvable status="not-installed" name="easynas-stg-iscsi" summary="iSCSI Initiator addon for EasyNAS" kind="package"/>
</solvable-list>
</search-result>
</stream>
EOF

# srv-phpmyadmin: phpMyAdmin on its own nginx and php-fpm, as easynas-pma,
# apart from the web interface. The page starts and stops the first unit; the
# second follows it.
cat > %{buildroot}/usr/lib/systemd/system/easynas-phpmyadmin.service << 'EOF'
[Unit]
Description=EasyNAS phpMyAdmin (web server)
Requires=easynas-phpmyadmin-fpm.service
After=easynas-phpmyadmin-fpm.service network.target

[Service]
User=easynas-pma
Group=easynas-pma
# "+": as root, the one step that needs it (the certificate's copy)
ExecStartPre=+/easynas/phpmyadmin/tls.sh
ExecStart=/usr/sbin/nginx -e stderr -c /easynas/phpmyadmin/nginx.conf -g "daemon off;"
Restart=on-failure
StateDirectory=easynas-phpmyadmin
StateDirectoryMode=0700
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes

[Install]
WantedBy=multi-user.target
EOF
cat > %{buildroot}/usr/lib/systemd/system/easynas-phpmyadmin-fpm.service << 'EOF'
[Unit]
Description=EasyNAS phpMyAdmin (PHP)
PartOf=easynas-phpmyadmin.service

[Service]
User=easynas-pma
Group=easynas-pma
# the distro's /etc/phpMyAdmin may be for the www group only
SupplementaryGroups=www
RuntimeDirectory=easynas-phpmyadmin
StateDirectory=easynas-phpmyadmin
StateDirectoryMode=0700
ExecStartPre=/usr/bin/mkdir -p /var/lib/easynas-phpmyadmin/tmp /var/lib/easynas-phpmyadmin/sessions
ExecStart=/usr/sbin/php-fpm --nodaemonize --fpm-config /easynas/phpmyadmin/php-fpm.conf
Restart=on-failure
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
EOF

# srv-lxc: load LXC's AppArmor profiles before lxc.service autostarts containers.
mkdir -p %{buildroot}/usr/lib/systemd/system/lxc.service.d
cat > %{buildroot}/usr/lib/systemd/system/lxc.service.d/easynas-apparmor.conf << 'EOF'
[Service]
ExecStartPre=-/easynas/startup/lxc-helper.sh apparmor
EOF

# The channel repo (EasyNAS or EasyNAS_Beta) is NOT shipped by this RPM. It is
# baked into the image by KIWI (imageinclude), one channel per image, so an RPM
# update never resets which channel the appliance updates from.

# systemd holds the web interface's listening socket and hands it to the app
# (fd 3), so while the app restarts -- every update restarts it -- new
# connections wait in the socket's queue instead of being refused. The port
# comes from /etc/easynas/easynas.conf through a drop-in that
# /easynas/startup/web-port.sh writes; 1443 here is only the default.
cat > %{buildroot}/usr/lib/systemd/system/easynas.socket << 'EOF'
[Unit]
Description=EasyNAS web interface socket

[Socket]
ListenStream=1443

[Install]
WantedBy=sockets.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas.service << 'EOF'
[Unit]
Description=EasyNAS application
After=network.target easynas.socket
Requires=easynas.socket

[Service]
Type=simple
User=easynas
ExecStart=/easynas/script/easy_nas daemon -m production -l https://*?fd=3&cert=/etc/easynas/easynas.cert&key=/etc/easynas/easynas.key
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
EOF

# The regular check (btrfs scrub) of the file systems: which ones' turn it is,
# is for fs-check.pl to say. A night the NAS was off is made up for when it is
# on again (Persistent).
cat > %{buildroot}/usr/lib/systemd/system/easynas-check.service << 'EOF'
[Unit]
Description=EasyNAS regular check of the file systems
After=local-fs.target easynas-firstboot.service

[Service]
Type=oneshot
ExecStart=/easynas/startup/fs-check.pl due
StandardOutput=append:/var/log/easynas/balance.log
StandardError=append:/var/log/easynas/balance.log
EOF

# What each disk says of its health (SMART), for the pages, a minute after each
# start and every hour; and its weekly short self-test (smart-check.pl).
cat > %{buildroot}/usr/lib/systemd/system/easynas-smart.service << 'EOF'
[Unit]
Description=EasyNAS disk health (SMART) and weekly self-test
After=local-fs.target easynas-firstboot.service

[Service]
Type=oneshot
ExecStart=/easynas/startup/smart-check.pl
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-smart.timer << 'EOF'
[Unit]
Description=EasyNAS disk health (SMART), every hour

[Timer]
OnBootSec=1min
OnUnitActiveSec=1h

[Install]
WantedBy=timers.target
EOF

# At each start: a file system whose missing disk is back gets its second
# copies restored (fs-redundancy.pl). Not waited for: the NAS is up meanwhile.
cat > %{buildroot}/usr/lib/systemd/system/easynas-restore.service << 'EOF'
[Unit]
Description=EasyNAS second copies of file systems whose missing disk is back
After=local-fs.target easynas-firstboot.service

[Service]
Type=simple
ExecStart=/easynas/startup/fs-redundancy.pl due
StandardOutput=append:/var/log/easynas/balance.log
StandardError=append:/var/log/easynas/balance.log

[Install]
WantedBy=multi-user.target
EOF

# The volumes' scheduled snapshots: every hour, those due are taken and those
# no longer kept deleted (easynas-root snap due). An hour the NAS was off is
# made up at the next start.
cat > %{buildroot}/usr/lib/systemd/system/easynas-snapshot.timer << 'EOF'
[Unit]
Description=EasyNAS scheduled snapshots of the volumes, every hour

[Timer]
OnCalendar=hourly
Persistent=true

[Install]
WantedBy=timers.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-snapshot.service << 'EOF'
[Unit]
Description=EasyNAS scheduled snapshots of the volumes
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/easynas/startup/easynas-root snap due
EOF

# The volumes' size limits, for Samba to give as their shares' size
# (easynas-root sizes, read by startup/samba-dfree): every minute, quietly.
cat > %{buildroot}/usr/lib/systemd/system/easynas-sizes.timer << 'EOF'
[Unit]
Description=EasyNAS volume size limits for Samba, every minute

[Timer]
OnBootSec=1min
OnUnitActiveSec=1min
AccuracySec=10s

[Install]
WantedBy=timers.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-sizes.service << 'EOF'
[Unit]
Description=EasyNAS volume size limits for Samba
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/easynas/startup/easynas-root sizes
SyslogLevel=warning
LogLevelMax=warning
EOF

# The administrator's alerts and messages (startup/notify.pl): every 5 minutes
# it looks at what the other jobs left (checks, missing disks, disk errors and
# health, free space, cloud backups, updates), posts what changed to the bell
# and emails the alerts.
cat > %{buildroot}/usr/lib/systemd/system/easynas-notify.timer << 'EOF'
[Unit]
Description=EasyNAS alerts and messages, every 5 minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-notify.service << 'EOF'
[Unit]
Description=EasyNAS alerts and messages
After=local-fs.target network-online.target

[Service]
Type=oneshot
ExecStart=/easynas/startup/notify.pl watch
EOF

# A domain member's settings (easynas-root directory apply): at boot, put back
# what an update may have dropped. Does nothing when the NAS is in no domain.
cat > %{buildroot}/usr/lib/systemd/system/easynas-directory.service << 'EOF'
[Unit]
Description=EasyNAS Active Directory membership settings
# firstboot mounts the kept /etc/samba.
After=local-fs.target easynas-firstboot.service

[Service]
Type=oneshot
ExecStart=/easynas/startup/easynas-root directory apply

[Install]
WantedBy=multi-user.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-check.timer << 'EOF'
[Unit]
Description=EasyNAS regular check of the file systems, at night

[Timer]
OnCalendar=*-*-* 02:00:00
Persistent=true

[Install]
WantedBy=timers.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-firstboot.service << 'EOF'
[Unit]
Description=EasyNAS first-boot config seeding
After=local-fs.target
Before=easynas.service

[Service]
Type=oneshot
ExecStart=/easynas/startup/firstboot.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

# The console (getty@tty1 autologin -> easynas.sh) runs the EasyNAS menu and the
# first-boot admin-password prompt. It must start AFTER easynas-firstboot has
# mounted the config partition over /etc/easynas, or the prompt writes
# admin.conf to the OS layer and the mount then shadows it.
mkdir -p %{buildroot}/usr/lib/systemd/system/getty@tty1.service.d
cat > %{buildroot}/usr/lib/systemd/system/getty@tty1.service.d/easynas-firstboot.conf << 'EOF'
[Unit]
After=easynas-firstboot.service
Wants=easynas-firstboot.service
EOF

# Persistent settings file (config layer). Seeded only if absent so an
# upgrade never overwrites a user-chosen port; see %post.
echo "EASYNAS_PORT=1443" > %{buildroot}/etc/easynas/easynas.conf

touch %{buildroot}/var/log/easynas/easynas.log

# ImageVersion identifies the OS build and is read from /etc/ImageVersion by
# easynas.pm; it lives on the image (updates with the OS), not the config layer.
mkdir -p %{buildroot}/etc
echo "EasyNAS-%{version}-%{release}" > %{buildroot}/etc/ImageVersion

# SSH subpackage files.
# sshd_config is a static addon file and lives on the OS image under
# /easynas/conf, NOT /etc/easynas -- the config partition mounts over
# /etc/easynas and would otherwise shadow it (see docs/immutable-design.md 8.2).
mkdir -p %{buildroot}/easynas/conf
cat > %{buildroot}/easynas/conf/sshd_config << 'EOF'
AuthorizedKeysFile	.ssh/authorized_keys
# root has a password once the console's root password is set (menu option 10):
# that is for the console, never for logging in over the network.
PermitRootLogin no
UsePAM yes
# Its own PAM service (below): local accounts, and the domain users added
# on the Users page while the NAS is in a domain.
PAMServiceName easynas-sshd
X11Forwarding yes
# (sshd's own: the program for it has moved between openSUSE's versions.)
Subsystem	sftp	internal-sftp
AcceptEnv LANG LC_CTYPE LC_NUMERIC LC_TIME LC_COLLATE LC_MONETARY LC_MESSAGES
AcceptEnv LC_PAPER LC_NAME LC_ADDRESS LC_TELEPHONE LC_MEASUREMENT
AcceptEnv LC_IDENTIFICATION LC_ALL
EOF

# SSH's PAM service. A local account signs in with its own password; an
# added domain user (uid 1000000 and up, named in the list the root helper
# keeps) with the domain's, through winbind. A local account's password is
# never checked by the domain, so a domain user of the same name can't sign
# in as it; with no winbind (not in a domain) only local accounts sign in.
mkdir -p %{buildroot}/usr/lib/pam.d
cat > %{buildroot}/usr/lib/pam.d/easynas-sshd << 'EOF'
#%PAM-1.0
# EasyNAS SSH (sshd_config: PAMServiceName easynas-sshd)
auth     requisite                      pam_nologin.so
auth     [success=done default=ignore]  pam_unix.so
auth     [success=ok default=die]       pam_succeed_if.so quiet uid >= 1000000
-auth    [success=done default=die]     pam_winbind.so try_first_pass
auth     requisite                      pam_deny.so

account  requisite                      pam_nologin.so
account  [success=ok default=1]         pam_succeed_if.so quiet uid >= 1000000
account  requisite                      pam_listfile.so item=user sense=allow file=/etc/samba/easynas-directory-users onerr=fail
account  required                       pam_unix.so

password include                        common-password

session  required                       pam_loginuid.so
session  include                        common-session
session  optional                       pam_keyinit.so force revoke
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-sshd.service << 'EOF'
[Unit]
Description=OpenSSH Daemon
After=network.target

[Service]
Type=notify
EnvironmentFile=-/etc/sysconfig/ssh
ExecStartPre=/usr/sbin/sshd-gen-keys-start
ExecStartPre=/usr/sbin/sshd -t $SSHD_OPTS
ExecStart=/usr/sbin/sshd -f /easynas/conf/sshd_config  -D $SSHD_OPTS
ExecReload=/bin/kill -HUP $MAINPID
KillMode=process
Restart=always
TasksMax=infinity

[Install]
WantedBy=multi-user.target
EOF

# EasyNAS FreeRADIUS unit: the distro's radiusd pointed at the writable config
# tree seeded under /etc/easynas/raddb by the srv-radius %post (the read-only
# system /etc/raddb can't hold runtime client edits). Derived verbatim from the
# stock radiusd.service -- only the -d config dir differs.
cat > %{buildroot}/usr/lib/systemd/system/easynas-radiusd.service << 'EOF'
[Unit]
Description=EasyNAS FreeRADIUS server
After=syslog.target network.target

[Service]
Type=forking
PIDFile=/run/radiusd/radiusd.pid
ExecStartPre=-/bin/chown -R radiusd:radiusd /run/radiusd /var/log/radius
ExecStartPre=/usr/sbin/radiusd -C -d /etc/easynas/raddb
ExecStart=/usr/sbin/radiusd -d /etc/easynas/raddb
ExecReload=/usr/sbin/radiusd -C -d /etc/easynas/raddb
ExecReload=/bin/kill -HUP $MAINPID

[Install]
WantedBy=multi-user.target
EOF

# EasyNAS rsync daemon: the distro rsync in daemon mode, reading the addon's
# config on the writable config partition. rsyncd needs only a single conf file
# (no config tree), seeded by the fs-rsyncd %post.
cat > %{buildroot}/usr/lib/systemd/system/easynas-rsyncd.service << 'EOF'
[Unit]
Description=EasyNAS rsync daemon
After=network.target

[Service]
ExecStart=/usr/bin/rsync --daemon --no-detach --config=/etc/easynas/rsyncd/rsyncd.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF


# The DLNA, FTP, iSCSI and TFTP add-ons each name a unit (their .easynas
# <service>); nothing shipped them, so their on/off switches had nothing to
# start. Each runs the distro's daemon on the add-on's own config in
# /etc/easynas (root's: conf-perms.sh), seeded by the add-on's %post.
# t/units.t checks that every <service> an add-on names is shipped or the distro's.

# minidlna: foreground (-S), as its own throwaway account -- it needs to read
# the media, not to be root -- with its database and log in directories the
# unit owns. Media readable by everyone is what it can serve.
cat > %{buildroot}/usr/lib/systemd/system/easynas-minidlna.service << 'EOF'
[Unit]
Description=EasyNAS DLNA media server (minidlna)
Documentation=man:minidlnad(8) man:minidlna.conf(5)
After=local-fs.target remote-fs.target network.target

[Service]
DynamicUser=yes
# (one of the NAS's users: it can read the folders open to all of them)
SupplementaryGroups=users
StateDirectory=minidlna
LogsDirectory=minidlna
RuntimeDirectory=minidlna
ExecStart=/usr/sbin/minidlnad -f /etc/easynas/minidlna -P /run/minidlna/minidlna.pid -S
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# Download Station: aria2 as its own account. download-helper.sh prepare (as
# root, +) writes aria2's config from the page's settings at each start. aria2
# sees an empty /mnt: the drop-in download-helper.sh writes puts back the one
# volume it downloads to, and makes that volume's group its own.
cat > %{buildroot}/usr/lib/systemd/system/easynas-download.service << 'EOF'
[Unit]
Description=EasyNAS Download Station (aria2)
Documentation=man:aria2c(1)
After=local-fs.target network-online.target
Wants=network-online.target

[Service]
Type=simple
User=easynas-download
UMask=0002
StateDirectory=easynas-download
ExecStartPre=+/easynas/startup/download-helper.sh prepare
ExecStart=/usr/bin/aria2c --conf-path=/etc/easynas/aria2.conf
Restart=on-failure
RestartSec=10
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
TemporaryFileSystem=/mnt

[Install]
WantedBy=multi-user.target
EOF

# Jellyfin: its project's container image, in Podman, all set up by
# jellyfin-helper.sh run (which checks the volumes again each time). The rest
# is as Podman's own units have it: it tells systemd when the container is up,
# and its processes are in this unit's own control group.
cat > %{buildroot}/usr/lib/systemd/system/easynas-jellyfin.service << 'EOF'
[Unit]
Description=EasyNAS Jellyfin media server
Documentation=https://jellyfin.org/docs/
After=local-fs.target network-online.target
Wants=network-online.target

[Service]
Type=notify
NotifyAccess=all
Environment=PODMAN_SYSTEMD_UNIT=%n
ExecStart=/easynas/startup/jellyfin-helper.sh run
ExecStop=/easynas/startup/jellyfin-helper.sh stop
ExecStopPost=-/easynas/startup/jellyfin-helper.sh stop
KillMode=mixed
Delegate=yes
# 143: stopped, as asked
SuccessExitStatus=143
TimeoutStartSec=300
TimeoutStopSec=90
Restart=on-failure
RestartSec=30

[Install]
WantedBy=multi-user.target
EOF

# Cloud Backup: every hour, start the backups that are due (cloudbackup-helper.sh
# due), each in its own unit, one at a time. A backup that was due while the
# NAS was off runs at the next check.
cat > %{buildroot}/usr/lib/systemd/system/easynas-cloudbackup.timer << 'EOF'
[Unit]
Description=EasyNAS cloud backups: hourly check for backups that are due

[Timer]
OnCalendar=hourly
Persistent=true

[Install]
WantedBy=timers.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-cloudbackup.service << 'EOF'
[Unit]
Description=EasyNAS cloud backups that are due

[Service]
Type=oneshot
ExecStart=/easynas/startup/cloudbackup-helper.sh due
EOF

# One backup. Stopping it sends the helper SIGTERM, which stops rclone, removes
# the snapshot and notes that it was stopped.
cat > %{buildroot}/usr/lib/systemd/system/easynas-cloudbackup@.service << 'EOF'
[Unit]
Description=EasyNAS cloud backup %i
After=local-fs.target network-online.target
Wants=network-online.target

[Service]
Type=exec
ExecStart=/easynas/startup/cloudbackup-helper.sh job-run %i
KillMode=mixed
TimeoutStopSec=60
Nice=10
IOSchedulingClass=idle
EOF

# Antivirus: ClamAV's programs (openSUSE's package), as an account of their own.
# Every hour antivirus-helper.pl due sees to the signatures (once a day) and
# starts a scan that is due.
cat > %{buildroot}/usr/lib/systemd/system/easynas-antivirus.timer << 'EOF'
[Unit]
Description=EasyNAS Antivirus: hourly check for what is due

[Timer]
OnCalendar=hourly
RandomizedDelaySec=600
Persistent=true

[Install]
WantedBy=timers.target
EOF

cat > %{buildroot}/usr/lib/systemd/system/easynas-antivirus.service << 'EOF'
[Unit]
Description=EasyNAS Antivirus: what is due

[Service]
Type=oneshot
ExecStart=/easynas/startup/antivirus-helper.pl due
EOF

# What the units below use of the processor, together: they give way to
# everything else, and antivirus-helper.pl caps them at half of it.
cat > %{buildroot}/usr/lib/systemd/system/system-antivirus.slice << 'EOF'
[Unit]
Description=EasyNAS Antivirus

[Slice]
CPUWeight=20
EOF

# The signatures. Skipped when they were updated less than an hour ago.
cat > %{buildroot}/usr/lib/systemd/system/easynas-antivirus-update.service << 'EOF'
[Unit]
Description=EasyNAS Antivirus: the virus signatures (freshclam)
Documentation=man:freshclam(1)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
User=easynas-antivirus
StateDirectory=easynas-antivirus
Slice=system-antivirus.slice
ExecCondition=+/easynas/startup/antivirus-helper.pl update-needed
ExecStartPre=+/easynas/startup/antivirus-helper.pl prepare
ExecStart=/usr/bin/freshclam --config-file=/run/easynas-antivirus/freshclam.conf
ExecStopPost=+/easynas/startup/antivirus-helper.pl update-done
TimeoutStartSec=1800
Nice=10
IOSchedulingClass=idle
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
TemporaryFileSystem=/mnt
EOF

# The scanner. It reads whatever people put in the shared folders, so it can
# read every file there, but write none, and has no network. It holds over 1 GB
# of memory: it is there while something is scanned, and goes with the scan.
cat > %{buildroot}/usr/lib/systemd/system/easynas-antivirus-clamd.service << 'EOF'
[Unit]
Description=EasyNAS Antivirus: the scanner (clamd)
Documentation=man:clamd(8)
After=local-fs.target easynas-antivirus-update.service
StopWhenUnneeded=yes

[Service]
Type=simple
User=easynas-antivirus
StateDirectory=easynas-antivirus
Slice=system-antivirus.slice
CacheDirectory=easynas-antivirus
RuntimeDirectory=easynas-antivirus-clamd
RuntimeDirectoryMode=0700
ExecStartPre=+/easynas/startup/antivirus-helper.pl prepare
ExecStart=/usr/sbin/clamd --config-file=/run/easynas-antivirus/clamd.conf
Restart=on-failure
RestartSec=5
AmbientCapabilities=CAP_DAC_READ_SEARCH
CapabilityBoundingSet=CAP_DAC_READ_SEARCH
Nice=10
IOSchedulingClass=idle
OOMScoreAdjust=500
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
PrivateNetwork=yes
RestrictAddressFamilies=AF_UNIX
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
InaccessiblePaths=-/etc/shadow -/etc/easynas -/var/lib/easynas
EOF

# A scan: newer signatures first, then the scanner (Wants, not Requires: the
# scanner may be started again on the way without ending the scan).
cat > %{buildroot}/usr/lib/systemd/system/easynas-antivirus-scan.service << 'EOF'
[Unit]
Description=EasyNAS Antivirus: a scan of the shared folders
Wants=easynas-antivirus-update.service easynas-antivirus-clamd.service
After=local-fs.target easynas-antivirus-update.service easynas-antivirus-clamd.service

[Service]
Type=exec
Slice=system-antivirus.slice
ExecStart=/easynas/startup/antivirus-helper.pl job-scan
KillMode=mixed
TimeoutStopSec=60
Nice=10
IOSchedulingClass=idle
EOF

# pure-ftpd, from its config file by pure-config.pl, in the foreground
# (Daemonize no in the seeded config).
cat > %{buildroot}/usr/lib/systemd/system/easynas-pure-ftpd.service << 'EOF'
[Unit]
Description=EasyNAS FTP server (pure-ftpd)
After=network.target

[Service]
ExecStart=/usr/sbin/pure-config.pl /etc/easynas/pure-ftpd.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# tgtd (iSCSI target): the stock unit's start and stop steps, with the targets
# in /etc/easynas/tgt/targets.conf (the iSCSI page saves them there with
# tgt-admin --dump). Unlike the stock unit it starts without that file, since
# there is none until the first target is made.
cat > %{buildroot}/usr/lib/systemd/system/easynas-tgtd.service << 'EOF'
[Unit]
Description=EasyNAS iSCSI target daemon (tgtd)
Documentation=man:tgtd(8)
After=network.target

[Service]
Type=forking
Environment=TGTD_CONFIG=/etc/easynas/tgt/targets.conf
# Not while a saved target's file is a link or is where others can write: tgtd
# (root) would serve whatever the link points at.
ExecStartPre=/easynas/startup/easynas-root iscsi check
ExecStart=/usr/sbin/tgtd
ExecStartPost=/usr/sbin/tgtadm --op update --mode sys --name State -v offline
ExecStartPost=/usr/sbin/tgtadm --op update --mode sys --name State -v ready
ExecStartPost=-/usr/sbin/tgt-admin -e -c ${TGTD_CONFIG}
ExecReload=-/usr/sbin/tgt-admin --update ALL -f -c ${TGTD_CONFIG}
ExecStop=-/usr/sbin/tgtadm --op update --mode sys --name State -v offline
ExecStop=-/usr/sbin/tgt-admin --offline ALL
ExecStop=-/usr/sbin/tgt-admin --update ALL -c /dev/null -f
ExecStop=-/usr/sbin/tgtadm --op delete --mode system
ProtectHostname=true
ProtectClock=true
PrivateTmp=true
SystemCallArchitectures=native
RestrictNamespaces=true
ProtectHome=true

[Install]
WantedBy=multi-user.target
EOF

# tftp: socket-activated, as the distro's is. The TFTP page writes the user and
# the one directory it serves to /etc/easynas/tftp (sysconfig style); --secure
# makes that directory the root clients see (their names are relative to it).
# No --create: uploads only replace files that are there.
cat > %{buildroot}/usr/lib/systemd/system/easynas-tftp.socket << 'EOF'
[Unit]
Description=EasyNAS TFTP socket

[Socket]
ListenDatagram=69
BindIPv6Only=both

[Install]
WantedBy=sockets.target
EOF
cat > %{buildroot}/usr/lib/systemd/system/easynas-tftp.service << 'EOF'
[Unit]
Description=EasyNAS TFTP server
Documentation=man:in.tftpd(8)
Requires=easynas-tftp.socket
After=network.target

[Service]
EnvironmentFile=-/etc/easynas/tftp
# (it starts in.tftpd, as an account that can read the folder)
ExecStart=/easynas/startup/tftp-start.sh
StandardInput=socket

[Install]
Also=easynas-tftp.socket
EOF


%files
%config(noreplace) /etc/easynas/easynas.lang
%config(noreplace) /etc/easynas/easynas.conf
%config(noreplace) /etc/easynas/addons/easynas.addons
%config(noreplace) /var/log/easynas/easynas.log
# What root's jobs leave for the web interface to read (the bell's notices,
# Cloud Backup's status): open to pass through, whatever made it first.
%dir %attr(0755,root,root) /var/lib/easynas
/etc/sudoers.d/easynas
/etc/ImageVersion
/usr/lib/systemd/system/easynas.service
/usr/lib/systemd/system/easynas.socket
/usr/lib/systemd/system/easynas-firstboot.service
/usr/lib/systemd/system/easynas-check.service
/usr/lib/systemd/system/easynas-check.timer
/usr/lib/systemd/system/easynas-restore.service
/usr/lib/systemd/system/easynas-smart.service
/usr/lib/systemd/system/easynas-smart.timer
/usr/lib/systemd/system/easynas-snapshot.service
/usr/lib/systemd/system/easynas-snapshot.timer
/usr/lib/systemd/system/easynas-sizes.service
/usr/lib/systemd/system/easynas-sizes.timer
/usr/lib/systemd/system/easynas-notify.service
/usr/lib/systemd/system/easynas-notify.timer
/usr/lib/systemd/system/easynas-directory.service
/usr/lib/systemd/system/getty@tty1.service.d/easynas-firstboot.conf
/easynas/easy_n_a_s.yml
/easynas/script
/easynas/public
/easynas/t
/easynas/addons/dashboard.easynas
/easynas/addons/addons.easynas
/easynas/addons/backup.easynas
/easynas/addons/disk.easynas
/easynas/addons/filesystem.easynas
/easynas/addons/groups.easynas
/easynas/addons/network.easynas
/easynas/addons/profile.easynas
/easynas/addons/scheduler.easynas
/easynas/addons/users.easynas
/easynas/addons/sync.easynas
/easynas/addons/power.easynas
/easynas/addons/logs.easynas
/easynas/addons/settings.easynas
/easynas/addons/wizard.easynas
/easynas/addons/directory.easynas
/easynas/addons/folders.easynas
/easynas/lib/EasyNAS.pm
/easynas/lib/EasyNAS/Controller/disk.pm
/easynas/lib/EasyNAS/Controller/easynas.pm
/easynas/lib/EasyNAS/Controller/filesystem.pm
/easynas/lib/EasyNAS/Controller/volume.pm
/easynas/lib/EasyNAS/Controller/dashboard.pm
/easynas/lib/EasyNAS/Controller/logs.pm
/easynas/lib/EasyNAS/Controller/login.pm
/easynas/lib/EasyNAS/Controller/twofactor.pm
/easynas/lib/EasyNAS/Controller/addons.pm
/easynas/lib/EasyNAS/Controller/users.pm
/easynas/lib/EasyNAS/Controller/profile.pm
/easynas/lib/EasyNAS/Controller/groups.pm
/easynas/lib/EasyNAS/Controller/network.pm
/easynas/lib/EasyNAS/Controller/settings.pm
/easynas/lib/EasyNAS/Controller/power.pm
/easynas/lib/EasyNAS/Controller/notice.pm
/easynas/lib/EasyNAS/Controller/notifications.pm
/easynas/lib/EasyNAS/Controller/registration.pm
/easynas/lib/EasyNAS/Controller/wizard.pm
/easynas/lib/EasyNAS/Controller/directory.pm
/easynas/lib/EasyNAS/Controller/folders.pm
/easynas/templates/layouts
/easynas/templates/easynas/disk*
/easynas/templates/easynas/filesystem*
/easynas/templates/easynas/dashboard*
/easynas/templates/easynas/logs.html.ep
/easynas/templates/easynas/settings*
/easynas/templates/easynas/service_head.html.ep
/easynas/templates/easynas/addons*
/easynas/templates/easynas/users*
/easynas/templates/easynas/profile.html.ep
/easynas/templates/easynas/groups*
/easynas/templates/easynas/network*
/easynas/templates/easynas/login*
/easynas/templates/easynas/power*
/easynas/templates/easynas/wizard.html.ep
/easynas/templates/easynas/directory.html.ep
/easynas/templates/easynas/folders*
/easynas/startup
/easynas/lang/en-en/iso.txt
/easynas/lang/en-en/lang_english_easynas.pl


%pre
/usr/bin/getent group easynas || /usr/sbin/groupadd -r easynas
# easynas is the single system user: it runs the service AND the console (the
# getty autologs in as easynas and runs the menu as its login shell). Give it
# the menu as its shell; keep it set on upgrades of an existing easynas user.
/usr/bin/getent passwd easynas || /usr/sbin/useradd -r -g easynas -d /easynas -s /easynas/startup/easynas.sh easynas
/usr/sbin/usermod -s /easynas/startup/easynas.sh easynas 2>/dev/null || true


%post
# Made 0700 by Cloud Backup before 2.2.2: the web interface could not read
# what root's jobs leave there.
chmod 0755 /var/lib/easynas 2>/dev/null || :
systemctl enable easynas.socket easynas.service easynas-firstboot.service easynas-check.timer easynas-restore.service easynas-smart.timer easynas-snapshot.timer easynas-sizes.timer easynas-notify.timer easynas-directory.service

# MariaDB's storage bind line used to say x-systemd.requires-mount-for, which
# systemd doesn't know, so at boot the bind could run before its volume was
# mounted. Correct lines written by older releases.
sed -i '/# easynas-mariadb-storage/s/x-systemd\.requires-mount-for=/x-systemd.requires-mounts-for=/' /etc/fstab 2>/dev/null || :

# On a live system, seed the config layer (cert, port, cron) and restart now.
# During an image build there is no running systemd, so this is skipped and the
# enabled firstboot service seeds at the first real boot instead -- which keeps
# the SSL cert out of the image so every appliance gets its own (conflict #3).
# firstboot.sh also writes the socket's port drop-in (web-port.sh).
if [ -d /run/systemd/system ]; then
    /easynas/startup/firstboot.sh
    systemctl daemon-reload
    systemctl start easynas-check.timer easynas-smart.timer easynas-snapshot.timer easynas-sizes.timer easynas-notify.timer
    if systemctl -q is-active easynas.socket; then
        # The socket stays open: connections wait for the new app instead of
        # being refused.
        systemctl restart easynas.service
    else
        # First update to socket activation: the old app holds the port
        # itself, so it stops before systemd can open the socket (one last
        # short gap).
        systemctl stop easynas.service
        systemctl start easynas.socket easynas.service
    fi
fi


%postun


%clean


#### lxc ####
%package        srv-lxc
Version:        %{version}
Release:        23
Summary:        Virtualization addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(lxc-helper) >= 7
Requires:       lxc
# the web terminal's pseudo-terminal
Requires:       perl(IO::Pty)
# lxc-create's download template
Requires:       wget
Requires:       tar
Requires:       xz
# lxc-net: the lxcbr0 bridge's DHCP and its NAT rules
Requires:       dnsmasq
Requires:       nftables
# The kernel has AppArmor on, so lxc-start needs its container profile loaded
Requires:       apparmor-parser
Requires:       apparmor-abstractions

%description srv-lxc
Virtualization addon for EasyNAS

%post srv-lxc
# Switch on the lxcbr0 bridge new containers connect to (openSUSE ships it
# off), load LXC's AppArmor profiles and start lxc.service, which also starts
# the containers marked for boot. Only on a live system.
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload
    /easynas/startup/lxc-helper.sh net >/dev/null 2>&1 || :
fi

%preun srv-lxc
# On final removal (not upgrade): no container started at boot any more, and
# no bridge for them. The containers stay.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now lxc.service lxc-net.service 2>/dev/null || true
fi

%files srv-lxc
/easynas/addons/lxc.easynas
/easynas/lib/EasyNAS/Controller/lxc.pm
/easynas/lang/en-en/lang_english_lxc.pl
/easynas/templates/easynas/lxc.html.ep
/easynas/templates/easynas/lxc_create.html.ep
/easynas/templates/easynas/lxc_storage.html.ep
/easynas/templates/easynas/lxc_terminal.html.ep
%dir /usr/lib/systemd/system/lxc.service.d
/usr/lib/systemd/system/lxc.service.d/easynas-apparmor.conf


#### mariadb ####
%package        srv-mariadb
Version:        %{version}
Release:        20
Summary:        MariaDB addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 13
Requires:       mariadb
Requires:       mariadb-client

%description srv-mariadb
MariaDB addon for EasyNAS

%preun srv-mariadb
# On final removal (not upgrade): the database server, which is the distro's
# package and stays installed, is off. The databases stay.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now mariadb.service 2>/dev/null || true
fi

%files srv-mariadb
/easynas/addons/mariadb.easynas
/easynas/lib/EasyNAS/Controller/mariadb.pm
/easynas/templates/easynas/mariadb.html.ep
/easynas/lang/en-en/lang_english_mariadb.pl


##### phpMyAdmin #####
%package        srv-phpmyadmin
Version:        %{version}
Release:        3
Summary:        phpMyAdmin addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 13
Requires:       easynas-srv-mariadb >= %{version}
Requires:       phpMyAdmin
Requires:       php8-fpm
Requires:       nginx

%description srv-phpmyadmin
phpMyAdmin for EasyNAS: the MariaDB databases in the browser, over HTTPS on
port 8443, served apart from the web interface by its own user.

%files srv-phpmyadmin
/easynas/addons/phpmyadmin.easynas
/easynas/lib/EasyNAS/Controller/phpmyadmin.pm
/easynas/templates/easynas/phpmyadmin.html.ep
/easynas/lang/en-en/lang_english_phpmyadmin.pl
/easynas/phpmyadmin
/usr/lib/systemd/system/easynas-phpmyadmin.service
/usr/lib/systemd/system/easynas-phpmyadmin-fpm.service

%pre srv-phpmyadmin
/usr/bin/getent group easynas-pma >/dev/null || /usr/sbin/groupadd -r easynas-pma
/usr/bin/getent passwd easynas-pma >/dev/null || /usr/sbin/useradd -r -g easynas-pma -d /var/lib/easynas-phpmyadmin -s /usr/sbin/nologin easynas-pma

%post srv-phpmyadmin
/easynas/phpmyadmin/setup.sh || :
/usr/bin/systemctl daemon-reload 2>/dev/null || true
/usr/bin/systemctl try-restart easynas-phpmyadmin-fpm.service easynas-phpmyadmin.service 2>/dev/null || true

%preun srv-phpmyadmin
# On final removal (not upgrade): no unit left running, and the distro's own
# config file back.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-phpmyadmin.service 2>/dev/null || true
  /usr/bin/systemctl stop easynas-phpmyadmin-fpm.service 2>/dev/null || true
  if [ -e /etc/phpMyAdmin/config.inc.php.distro ] ; then
    mv -f /etc/phpMyAdmin/config.inc.php.distro /etc/phpMyAdmin/config.inc.php
  fi
  rm -rf /run/easynas-phpmyadmin-tls
fi

##### TFTP #####
%package        fs-tftp
Version:        %{version}
Release:        13
Summary:        TFTP addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 22
Requires:       tftp

%description fs-tftp
TFTP addon for EasyNAS

%files fs-tftp
/easynas/addons/tftp.easynas
/easynas/lib/EasyNAS/Controller/tftp.pm
/easynas/templates/easynas/tftp.html.ep
/easynas/lang/en-en/lang_english_tftp.pl
/usr/lib/systemd/system/easynas-tftp.service
/usr/lib/systemd/system/easynas-tftp.socket

# One of the NAS's users, to read the folders open to all of them.
%pre fs-tftp
/usr/bin/getent passwd easynas-tftp >/dev/null || /usr/sbin/useradd -r -g users -d /nonexistent -s /usr/sbin/nologin easynas-tftp || :

%post fs-tftp
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun fs-tftp
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-tftp.socket easynas-tftp.service 2>/dev/null || true
fi


##### File Manager ####
# setpriv (util-linux) drops to the signed-in NAS account; cp/mv/rm (coreutils)
# do the recursive work with GNU options; Compress::Raw::Zlib gives the zip
# download its CRCs.
%package        fs-files
Version:        %{version}
Release:        11
Summary:        File Manager addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
# The frame NAS users see (templates/layouts/user.html.ep) is the core's.
Requires:       easynas(user-layout)
# 19: files as an added domain user (and easynas.pm's person_uid)
Requires:       easynas(root-helper) >= 19
Requires:       util-linux
Requires:       coreutils
Requires:       perl(Compress::Raw::Zlib)

%description fs-files
Web file manager addon for EasyNAS: browse the volumes, upload and download
files and whole folders (as a zip), preview pictures and text, copy, move,
rename and delete from the browser. NAS users sign in with their own account
and act with its permissions.

%files fs-files
/easynas/addons/files.easynas
/easynas/lib/EasyNAS/Controller/files.pm
/easynas/lib/EasyNAS/files-helper.pl
/easynas/templates/easynas/files.html.ep
/easynas/lang/en-en/lang_english_files.pl


##### FTP ####
%package        fs-ftp
Version:        %{version}
Release:        10
Summary:        FTP addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 1
Requires:       pureftpd

%description fs-ftp
FTP addon for EasyNAS

%files fs-ftp
/easynas/addons/ftp.easynas
/easynas/lib/EasyNAS/Controller/ftp.pm
/easynas/templates/easynas/ftp.html.ep
/easynas/lang/en-en/lang_english_ftp.pl
/usr/lib/systemd/system/easynas-pure-ftpd.service

%post fs-ftp
/easynas/startup/conf-perms.sh || :
# Seed pure-ftpd's config on first install; never clobber an existing one. NAS
# accounts (uid 1000 up) sign in through PAM and are locked into /mnt, their
# home; no anonymous access; the file permissions decide the rest. Plain FTP
# (no TLS) until a certificate is set up: use SFTP or SMB across networks you
# do not trust.
if [ ! -e /etc/easynas/pure-ftpd.conf ] ; then
  cat > /etc/easynas/pure-ftpd.conf << 'FTCONF'
# EasyNAS FTP (pure-ftpd) config, read by pure-config.pl.
ChrootEveryone               yes
BrokenClientsCompatibility   no
MaxClientsNumber             50
Daemonize                    no
MaxClientsPerIP              8
VerboseLog                   no
DisplayDotFiles              yes
AnonymousOnly                no
NoAnonymous                  yes
SyslogFacility               ftp
DontResolve                  yes
MaxIdleTime                  15
PAMAuthentication            yes
UnixAuthentication           no
LimitRecursion               10000 8
AnonymousCanCreateDirs       no
AntiWarez                    yes
Umask                        133:022
MinUID                       1000
AllowUserFXP                 no
ProhibitDotFilesWrite        no
ProhibitDotFilesRead         no
CustomerProof                yes
PassivePortRange             30000 30100
FTCONF
  chmod 644 /etc/easynas/pure-ftpd.conf
fi
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun fs-ftp
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-pure-ftpd.service 2>/dev/null || true
fi


##### NFS ####
%package        fs-nfs
Version:        %{version}
Release:        14
Summary:        NFS addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 5
Requires:       nfs-kernel-server

%description fs-nfs
NFS addon for EasyNAS

%preun fs-nfs
# On final removal (not upgrade): the NFS server, which is the distro's package
# and stays installed, is off (the units the page turns off). The shares stay
# in /etc/exports.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now nfs-server.service rpcbind.service 2>/dev/null || true
fi

%files fs-nfs
/easynas/addons/nfs.easynas
/easynas/lib/EasyNAS/Controller/nfs.pm
/easynas/templates/easynas/nfs.html.ep
/easynas/templates/easynas/nfs_create.html.ep
/easynas/lang/en-en/lang_english_nfs.pl


##### SAMBA ####
%package        fs-samba
Version:        %{version}
Release:        18
Summary:        SAMBA addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
# 18: smb.conf may carry Previous Versions (shadow_copy2), a share's size
# (dfree command) and Time Machine (catia fruit streams_xattr), and the core
# has samba_shadow_lines; 19: samba upgrade
Requires:       easynas(root-helper) >= 20
Requires:       samba
Requires:       samba-winbind
Requires:       rpcbind

%description fs-samba
SAMBA addon for EasyNAS

# openSUSE's stock shares ([homes] -- a local account's home is /mnt, every
# volume -- [users], [profiles], the printers ...) are not EasyNAS's: take
# them out of smb.conf. A plain share is for the NAS's users (valid users =
# @users), not anyone the domain vouches for. Then have a running Samba read
# it again.
%post fs-samba
/easynas/startup/easynas-root samba upgrade || :
systemctl try-reload-or-restart smb.service >/dev/null 2>&1 || :

%preun fs-samba
# On final removal (not upgrade): Samba, which is the distro's package and
# stays installed, no longer serves the shares. They stay in smb.conf. Not
# winbind: domain users sign in to the rest of the NAS through it.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now smb.service nmb.service 2>/dev/null || true
fi

%files fs-samba
/easynas/addons/samba.easynas
/easynas/lib/EasyNAS/Controller/samba.pm
/easynas/templates/easynas/samba*
/easynas/lang/en-en/lang_english_samba.pl


##### SSH ####
%package        fs-ssh
Version:        %{version}
Release:        11
Summary:        SSH addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 19
Requires:       pam
Requires:       openssh

%description fs-ssh
SSH addon for EasyNAS

%post fs-ssh
# An update may bring other settings: a running one reads them only when it
# starts. (Sessions already open stay: the unit's KillMode=process.)
if [ -d /run/systemd/system ] ; then
  /usr/bin/systemctl daemon-reload || true
  /usr/bin/systemctl try-restart easynas-sshd.service || true
fi

%preun fs-ssh
# On final removal (not upgrade): no more sign-ins. (Sessions already open stay:
# the unit's KillMode=process.)
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-sshd.service 2>/dev/null || true
fi

%files fs-ssh
/easynas/addons/ssh.easynas
/easynas/lib/EasyNAS/Controller/ssh.pm
/easynas/templates/easynas/ssh*
/easynas/lang/en-en/lang_english_ssh.pl
/easynas/conf/sshd_config
/usr/lib/pam.d/easynas-sshd
/usr/lib/systemd/system/easynas-sshd.service


#### DLNA ####
%package        mm-dlna
Version:        %{version}
Release:        13
Summary:        DLNA addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 22
Requires:       minidlna
Requires:       ffmpeg

%description mm-dlna
DLNA addon for EasyNAS

%files mm-dlna
/easynas/addons/dlna.easynas
/easynas/lib/EasyNAS/Controller/dlna.pm
/easynas/templates/easynas/dlna.html.ep
/easynas/lang/en-en/lang_english_dlna.pl
/usr/lib/systemd/system/easynas-minidlna.service

%post mm-dlna
/easynas/startup/conf-perms.sh || :
# Seed the DLNA config on first install; the DLNA page changes media_dir, port,
# friendly_name, notify_interval and max_connections in it, and the rest is
# here. Never clobber an existing one. No media_dir until one is picked on the
# page. The database and log live in the directories the unit owns.
if [ ! -e /etc/easynas/minidlna ] ; then
  cat > /etc/easynas/minidlna << 'DLCONF'
# EasyNAS DLNA (minidlna) config. The DLNA page sets media_dir, port,
# friendly_name, notify_interval and max_connections; the rest is set here.
port=8200
friendly_name=EasyNAS
db_dir=/var/lib/minidlna
log_dir=/var/log/minidlna
inotify=yes
notify_interval=900
DLCONF
  chmod 644 /etc/easynas/minidlna
fi
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun mm-dlna
# On final removal (not upgrade) stop and disable the service so no unit lingers.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-minidlna.service 2>/dev/null || true
fi


#### Download Station ####
# aria2 (openSUSE's package); the root side is startup/download-helper.sh (in
# the core, which sudoers names).
%package        mm-download
Version:        %{version}
Release:        7
Summary:        Download Station addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 1
Requires:       easynas(download-helper) >= 1
Requires:       aria2

%description mm-download
Download Station for EasyNAS: links (http, https, FTP), torrents and magnet
links downloaded straight to a volume, with aria2. It runs as its own user
and can only write in that volume.

%files mm-download
/easynas/addons/download.easynas
/easynas/lib/EasyNAS/Controller/download.pm
/easynas/templates/easynas/download.html.ep
/easynas/lang/en-en/lang_english_download.pl
/usr/lib/systemd/system/easynas-download.service

%pre mm-download
/usr/bin/getent group easynas-download >/dev/null || /usr/sbin/groupadd -r easynas-download
/usr/bin/getent passwd easynas-download >/dev/null || /usr/sbin/useradd -r -g easynas-download -d /var/lib/easynas-download -s /usr/sbin/nologin easynas-download

%post mm-download
/easynas/startup/conf-perms.sh || :
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun mm-download
# On final removal (not upgrade): stopped, and its settings and list gone.
# What it downloaded stays.
if [ "$1" = 0 ] ; then
  /easynas/startup/download-helper.sh reset 2>/dev/null || true
fi


#### Jellyfin ####
# Not an openSUSE package: the page downloads the project's container image
# (startup/jellyfin-helper.sh), which Podman runs.
%package        mm-jellyfin
Version:        %{version}
Release:        11
Summary:        Jellyfin addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 1
Requires:       easynas(jellyfin-helper) >= 7
Requires:       podman
# asks whether there is a newer image, without downloading it
Requires:       skopeo
# The kernel has AppArmor on: Podman loads its container profile with it
Requires:       apparmor-parser

%description mm-jellyfin
Jellyfin for EasyNAS: films, series, music and pictures on the NAS, in the
browser and on TVs and phones. It runs in a container, as its own user, and
only reads the media.

%files mm-jellyfin
/easynas/addons/jellyfin.easynas
/easynas/lib/EasyNAS/Controller/jellyfin.pm
/easynas/templates/easynas/jellyfin.html.ep
/easynas/lang/en-en/lang_english_jellyfin.pl
/usr/lib/systemd/system/easynas-jellyfin.service

%pre mm-jellyfin
/usr/bin/getent group easynas-jellyfin >/dev/null || /usr/sbin/groupadd -r easynas-jellyfin
/usr/bin/getent passwd easynas-jellyfin >/dev/null || /usr/sbin/useradd -r -g easynas-jellyfin -d /nonexistent -s /usr/sbin/nologin easynas-jellyfin

%post mm-jellyfin
/easynas/startup/conf-perms.sh || :
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun mm-jellyfin
# On final removal (not upgrade): no unit left running, and the image gone from
# the volume. The library (config) stays there.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl stop easynas-jellyfin-job.service 2>/dev/null || true
  /usr/bin/systemctl disable --now easynas-jellyfin.service 2>/dev/null || true
  /easynas/startup/jellyfin-helper.sh remove 2>/dev/null || true
fi


#### Antivirus ####
# ClamAV (openSUSE's package), run as separate programs; the root side is
# startup/antivirus-helper.pl (in the core, which sudoers names). Each NAS
# gets the virus signatures from ClamAV itself: none are in here.
%package        srv-antivirus
Version:        %{version}
Release:        4
Summary:        Antivirus addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(antivirus-helper) >= 1
Requires:       clamav

%description srv-antivirus
Antivirus for EasyNAS: looks for known malware in the shared folders with
ClamAV, now or on a schedule. What it finds is reported, and moved to
quarantine only when the administrator says so.

%files srv-antivirus
/easynas/addons/antivirus.easynas
/easynas/lib/EasyNAS/Controller/antivirus.pm
/easynas/templates/easynas/antivirus.html.ep
/easynas/lang/en-en/lang_english_antivirus.pl
/usr/lib/systemd/system/easynas-antivirus.timer
/usr/lib/systemd/system/easynas-antivirus.service
/usr/lib/systemd/system/easynas-antivirus-update.service
/usr/lib/systemd/system/easynas-antivirus-clamd.service
/usr/lib/systemd/system/easynas-antivirus-scan.service
/usr/lib/systemd/system/system-antivirus.slice

%pre srv-antivirus
/usr/bin/getent group easynas-antivirus >/dev/null || /usr/sbin/groupadd -r easynas-antivirus
/usr/bin/getent passwd easynas-antivirus >/dev/null || /usr/sbin/useradd -r -g easynas-antivirus -d /var/lib/easynas-antivirus -s /usr/sbin/nologin easynas-antivirus

%post srv-antivirus
/easynas/startup/conf-perms.sh || :
/usr/bin/systemctl daemon-reload 2>/dev/null || true
/usr/bin/systemctl enable easynas-antivirus.timer 2>/dev/null || true
[ ! -d /run/systemd/system ] || /usr/bin/systemctl start easynas-antivirus.timer 2>/dev/null || true

%preun srv-antivirus
# On final removal (not upgrade): stopped, and its settings, results and
# signatures gone. What is in quarantine stays, in each file system's
# .easynas-quarantine, which only root can open.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-antivirus.timer 2>/dev/null || true
  /easynas/startup/antivirus-helper.pl reset 2>/dev/null || true
  rm -rf /var/lib/easynas-antivirus /var/cache/easynas-antivirus
fi


#### Cloud Backup ####
# Volumes to Google Drive, Box or Dropbox with rclone; the root side is
# startup/cloudbackup-helper.sh (in the core, which sudoers names).
%package        stg-cloudbackup
Version:        %{version}
Release:        10
Summary:        Cloud Backup addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(cloudbackup-helper) >= 1
Requires:       rclone
Requires:       curl

%description stg-cloudbackup
Cloud Backup for EasyNAS: volumes backed up to Google Drive, Box or Dropbox,
one way, with older versions kept and optional encryption.

%files stg-cloudbackup
/easynas/addons/cloudbackup.easynas
/easynas/lib/EasyNAS/Controller/cloudbackup.pm
/easynas/templates/easynas/cloudbackup.html.ep
/easynas/lang/en-en/lang_english_cloudbackup.pl
/usr/lib/systemd/system/easynas-cloudbackup.timer
/usr/lib/systemd/system/easynas-cloudbackup.service
/usr/lib/systemd/system/easynas-cloudbackup@.service

%post stg-cloudbackup
/easynas/startup/conf-perms.sh || :
/usr/bin/systemctl daemon-reload 2>/dev/null || true
/usr/bin/systemctl enable easynas-cloudbackup.timer 2>/dev/null || true
[ ! -d /run/systemd/system ] || /usr/bin/systemctl start easynas-cloudbackup.timer 2>/dev/null || true

%preun stg-cloudbackup
# On final removal (not upgrade): nothing left running. The accounts and the
# backups' settings stay in /etc/easynas/cloudbackup, the copies in the cloud.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-cloudbackup.timer 2>/dev/null || true
  /usr/bin/systemctl stop 'easynas-cloudbackup@*.service' 'easynas-cloudbackup-restore-*.service' easynas-cloudbackup-auth.service 2>/dev/null || true
fi


#### RSync ####
%package        fs-rsyncd
Version:        %{version}
Release:        14
Summary:        RSyncd addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 23
Requires:       rsync

%description fs-rsyncd
RSyncd addon for EasyNAS

%files fs-rsyncd
/easynas/addons/rsyncd.easynas
/easynas/lib/EasyNAS/Controller/rsyncd.pm
/easynas/templates/easynas/rsyncd.html.ep
/easynas/templates/easynas/rsyncd_create.html.ep
/usr/lib/systemd/system/easynas-rsyncd.service
/easynas/lang/en-en/lang_english_rsync.pl

%post fs-rsyncd
# Seed the addon's rsync config on first install. The rsyncd controller only
# appends module sections to this file, so it must already exist with sane
# globals. Never clobber an existing config so shares survive upgrades.
# conf-perms.sh makes /etc/easynas/rsyncd root's (rsync runs as root, and the
# web interface's user can make files in /etc/easynas).
/easynas/startup/conf-perms.sh || :
if [ ! -e /etc/easynas/rsyncd/rsyncd.conf ] ; then
  cat > /etc/easynas/rsyncd/rsyncd.conf << 'RSCONF'
# EasyNAS rsync daemon config. Module sections are appended below by the
# RSyncd add-on page; edit globals here.
pid file = /run/easynas-rsyncd.pid
use chroot = yes
max connections = 10
secrets file = /etc/easynas/rsyncd/rsyncd.secrets
RSCONF
fi
[ -e /etc/easynas/rsyncd/rsyncd.secrets ] || : > /etc/easynas/rsyncd/rsyncd.secrets
chmod 600 /etc/easynas/rsyncd/rsyncd.secrets
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun fs-rsyncd
# On final removal (not upgrade) stop and disable the service so no unit lingers
# after its file is gone. The seeded config is left on the config partition.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-rsyncd.service 2>/dev/null || true
fi


#### Radius ####
%package        srv-radius
Version:        %{version}
Release:        13
Summary:        Radius addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 3
Requires:       freeradius-server

%description srv-radius
Radius addon for EasyNAS

%files srv-radius
/easynas/addons/radius.easynas
/easynas/lib/EasyNAS/Controller/radius.pm
/easynas/templates/easynas/radius.html.ep
/easynas/templates/easynas/radius_create.html.ep
/usr/lib/systemd/system/easynas-radiusd.service
/easynas/lang/en-en/lang_english_radius.pl

%post srv-radius
# Seed the writable RADIUS config from the distro's stock tree on first install
# (freeradius-server is a hard dep, so /etc/raddb exists here). radiusd needs
# its whole config tree -- not just radiusd.conf/clients.conf -- so copy it
# wholesale, preserving the mods-enabled/sites-enabled symlinks and the
# root:radiusd ownership the daemon expects. Never clobber an existing tree, so
# client edits survive upgrades. conf-perms.sh makes /etc/easynas/raddb, root's
# (the web interface's user can make files in /etc/easynas); the tree is
# copied into it.
/easynas/startup/conf-perms.sh || :
if [ ! -e /etc/easynas/raddb/radiusd.conf ] && [ -d /etc/raddb ] ; then
  cp -a /etc/raddb/. /etc/easynas/raddb/
fi
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun srv-radius
# On final removal (not upgrade) stop and disable the service so no unit lingers
# after its file is gone. The seeded /etc/easynas/raddb is left in place (config
# partition) so a reinstall keeps existing clients.
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-radiusd.service 2>/dev/null || true
fi


#### iSCSI ####
%package        stg-iscsi
Version:        %{version}
Release:        16
Summary:        iSCSI Initiator addon for EasyNAS
Group:          easynas/addon
Requires:       easynas >= %{version}
Requires:       easynas(root-helper) >= 17
Requires:       tgt

%description stg-iscsi
iSCSI addon for EasyNAS

%files stg-iscsi
/easynas/addons/iscsi.easynas
/easynas/lib/EasyNAS/Controller/iscsi.pm
/easynas/templates/easynas/iscsi.html.ep
/easynas/templates/easynas/iscsi_create.html.ep
/easynas/lang/en-en/lang_english_iscsi.pl
/usr/lib/systemd/system/easynas-tgtd.service

%post stg-iscsi
/easynas/startup/conf-perms.sh || :
# The targets file the unit loads at start and the iSCSI page saves to
# (tgt-admin --dump); empty until the first target is made. conf-perms.sh makes
# /etc/easynas/tgt root's.
if [ ! -e /etc/easynas/tgt/targets.conf ] ; then
  echo "# EasyNAS iSCSI targets: written by the iSCSI page (tgt-admin --dump)." > /etc/easynas/tgt/targets.conf
  chmod 644 /etc/easynas/tgt/targets.conf
fi
/usr/bin/systemctl daemon-reload 2>/dev/null || true

%preun stg-iscsi
if [ "$1" = 0 ] ; then
  /usr/bin/systemctl disable --now easynas-tgtd.service 2>/dev/null || true
fi


%changelog
* Tue Jul 21 2026 Yariv Hakim
  - Add-ons: serialize install/update through a FIFO click-order queue;
    per-tile waiting/installing badges advance as the worker drains
  - Add-ons: "Check for updates" button refreshes the channel metadata and
    recomputes the pending-update list on demand
  - UI speed: cache the addon-catalog parse (mtime-keyed) so it isn't re-parsed
    several times per render; count updates and read the lang code natively
    instead of forking grep/wc/cat each request; drop dead IE8 CDN shims and a
    stray debug print
  - Add-ons: mark x86_64-only add-ons (Plex) "Not available on ARM" on aarch64
    instead of offering an Install button that always fails (Plex ships no ARM
    RPM upstream)
  - Radius add-on: ship the easynas-radiusd.service unit and seed /etc/easynas/
    raddb from the stock freeradius config on install -- the unit and config the
    addon drives were never packaged, so it installed but could not start
  - LXC add-on: enable it in the descriptor so it appears in the sidebar Services
    menu after install (it shipped with enable=false, which get_menu hides)
  - Add-ons: restart the web service after the install queue drains, so a newly
    installed addon's route is registered and its menu link works without a
    manual restart (routes are built once at startup)
  - RSyncd add-on: ship the easynas-rsyncd.service unit and seed
    /etc/easynas/rsyncd/rsyncd.conf on install (same missing-unit gap as radius)
  - Retire the AFP add-on: netatalk was dropped from openSUSE Tumbleweed (AFP is
    deprecated; use Samba/SMB for Mac clients), so easynas-fs-afp could never
    resolve its dependency. Remove the subpackage and all AFP files.
  - Filesystem list: show zstd ("Optimized") compression correctly -- the legacy
    status reader only knew zlib/lzo, so zstd displayed as "None"; it now reads
    /proc/mounts natively and the list shows the same translated labels as the
    settings page
  - Add-ons grid: list easynas-srv-lxc and easynas-srv-mariadb in the seeded
    catalog so they appear without waiting for an update-check refresh
  - MariaDB add-on: build it out (was a stub) -- controller with on/off + version
    display, on/off template, enable it in the menu, and Requires: mariadb +
    mariadb-client so the DB server is actually pulled in
  - MariaDB add-on: manage databases (list/create/delete) and set the root
    password from the UI -- all via the local unix socket as root, with SQL fed
    on stdin (never the command line), name whitelisting, and delete confirmation
  - AD-DC realm: pick a reachable DNS forwarder -- prefer the DHCP-provided
    resolver (then the gateway) over the hardcoded 1.1.1.1, which is blocked on
    many networks and left a freshly provisioned DC unable to resolve anything
  - Add-ons grid: lay tiles out with flexbox and a larger bottom margin so a
    category spanning more than one line spaces its rows evenly
  - MariaDB add-on: choose which volume stores the database. Data is bind-mounted
    onto /var/lib/mysql (datadir unchanged, so AppArmor/config are untouched),
    existing data is migrated, and the bind is persisted + ordered so the DB
    survives firmware updates. A "Storage" tab picks the volume or reverts to
    internal.
  - LXC add-on: make it work. The container list now reads live (sudo, per
    request) instead of an empty stale capture; start/stop actions added; the
    web terminal opens INTO the selected container at the appliance's own
    address (was a hardcoded developer IP and a host root shell).
  - Add-ons: restart the web app after an addon UPDATE too, not just an install
    -- an update replaces controller .pm code that Mojolicious only loads at
    startup, so without it an updated addon kept running its old code.
  - LXC terminal: guard the ttyd session with a fresh random credential (handed
    to the admin via the redirect URL) so it is no longer an open shell on the
    LAN.
  - Park directory integration: remove the realm add-on and its AD DC, AD join
    and LDAP backends (realm-setup/join/ldap/import/apply scripts, the
    computers page, the samba-tool paths in Users/Groups). Users and groups are
    local accounts only while the core is stabilized; the design stays in
    docs/identity-design.md and the removal is one commit to revert.
  - Security: session cookies are signed with a secret generated on each
    appliance (/etc/easynas/session.secret) instead of one fixed value shipped
    in easy_n_a_s.yml, with which anyone could forge an administrator session
  - File Manager add-on (easynas-fs-files): browse the volumes in the browser;
    download, upload (chunked, any size), copy, move, rename, delete, create
    and remove folders. NAS users can sign in to it with their own account and
    are confined to it; every operation runs as the signed-in Linux account,
    so ownership and permission bits decide what each person may do
  - Settings: the Repository tab (an empty placeholder until now) switches the
    update channel between Stable and Testing and lists the configured
    repositories; the new channel's repo is added and refreshed before the old
    one is removed, so an unreachable repo leaves the channel unchanged
  - Sign-in throttling: five wrong passwords in a row lock the client address
    out for a minute, doubling per further failure up to 15 minutes; logged
  - File Manager: upload whole folders (folder picker or drag and drop, the
    tree is recreated) with one overall progress bar, a Cancel button and a
    replace/skip choice that can apply to every conflict; download folders
    and multiple selections as a zip streamed while it is made (stored,
    ZIP64 past 4 GB; what the account can't read is listed in a note inside);
    preview pictures and text files (first 256 KB) with previous/next; every
    file is served with a sandboxing Content-Security-Policy so an SVG or
    HTML file can never run in the appliance's pages; German, Polish,
    Portuguese and Chinese translations
  - Translations: language strings are decoded from UTF-8 once loaded; they
    were sent to the browser encoded twice, so every non-ASCII letter on a
    translated page showed as garbage
  - Add-ons: the Plex add-on is removed. It could not install (Plex Media
    Server comes only from Plex's own repository), its on/off switch drove a
    service nothing shipped, and its one setting moved Plex's own data folder.
    Updating EasyNAS uninstalls it; Plex itself, if installed, is left alone.
    The "Not available on ARM" label, used only by Plex, is gone too
  - Add-ons: Chinese and Portuguese show their flags; languages not yet
    installed show theirs dimmed
  - Users: an "Administrator" option when creating a user or in its settings.
    Administrators sign in with their own account and have the same access as
    admin; taking the flag away or deleting the account ends their sessions
    on their next request. The flag is membership of the easynas-admins
    system group, created when first needed
  - Users: changes (create, delete, password, settings) are POST only, so a
    link on another site can't make them; commands run without a shell;
    unknown groups and accounts the page doesn't list are refused; the
    settings form shows the user's current groups instead of clearing them
    on save
  - Every admin page makes its changes by POST only. The router turns away a
    GET asking for anything but a display action (one ending in "menu", or
    stats/status/progress/display) and logs it, so a link or redirect from
    another site can no longer delete, format, reboot or install anything for
    a signed-in administrator. Links keep working: those marked data-post
    are sent as POST forms by the layout. The pages that reload themselves
    (add-on queue, filesystem jobs, the update banner) reload with a GET, so
    a reload never repeats a change. "create" form pages are now
    "createmenu", Network "edit" "editmenu", Volume "settings"
    "settingsmenu". The add-ons whose pages changed are bumped, and the core
    conflicts with their older releases so they update together.
    t/templates-post.t fails on any template that asks for a change by GET
  - No more "connection refused" while the web interface restarts (every
    update restarts it): systemd now holds the listening socket
    (easynas.socket) and hands it to the app, so connections wait for the
    new app instead of being refused. The port still comes from
    /etc/easynas/easynas.conf; startup/web-port.sh copies it into the
    socket's drop-in at boot and when Settings changes it. The service also
    restarts itself if it crashes. The console menu's stop/start covers the
    socket. The Settings page refuses a port that isn't a plain number
  - User Profile: every signed-in account changes its own password there,
    after entering the current one: the admin its web password, a NAS
    account (an administrator, or a user of the File Manager) its system and
    Samba passwords. Wrong current passwords count towards the sign-in
    lockout. The page is open to every signed-in account (<access>all</access>)
    without being a reason for NAS accounts to sign in at all. The admin
    menu's User Profile entry leads there instead of the Users page
  - The bare frame NAS users see is now the core's layouts/user.html.ep
    (their name links to their profile); fs-files uses it and requires it
  - LXC add-on, finished (srv-lxc 8): create containers from the images on
    images.linuxcontainers.org (in the background; the list shows them as
    "creating"), on a private NAT network or with their own address on the
    LAN; delete them; start them at boot; keep them on a volume (bind-mounted
    onto /var/lib/lxc, like MariaDB's data) so firmware updates don't wipe
    them. The lxcbr0 bridge openSUSE's lxc points containers at but ships
    switched off is now turned on, which is why containers failed to start.
    The terminal waits until ttyd listens and replaces a stale one. The root
    work is in startup/lxc-helper.sh (core, easynas(lxc-helper)). Requires
    wget/tar/xz (download template) and dnsmasq/nftables (bridge); no longer
    libwebsockets-devel
  - LXC (srv-lxc 9): containers failed to start with "Failed to change AppArmor
    profile to lxc-container-default-cgns": the kernel has AppArmor on, but
    nothing installed the parser or loaded LXC's profiles. srv-lxc now requires
    apparmor-parser and -abstractions and loads only LXC's profiles, before
    every start and at boot (lxc.service drop-in). lxc.service is started on
    install, and a failed start's reason now goes to /var/log/easynas/lxc.log
  - Buttons that make a change (data-post links) did nothing when the click
    landed on their icon after an onclick had replaced the button's contents
    (the Add-ons Update/Install buttons): the link is now found on the click's
    original path, so the POST is sent
  - Require perl-Number-Bytes-Human: easynas.pm uses it, but nothing pulled it
    in, so on a fresh install the web interface died at startup ("Can't locate
    Number/Bytes/Human.pm") while upgraded appliances still had it.
    t/perl-requires.t now fails when the code uses a non-core module that no
    Requires: names
  - MariaDB storage: the fstab bind line now says x-systemd.requires-mounts-for
    (was requires-mount-for, which systemd ignores, so the bind could beat its
    volume at boot); %post corrects existing lines
  - Remove the Firmware page: the Add-ons page already updates EasyNAS and
    every add-on, one at a time through its queue. /firmware now leads to
    Add-ons, as does the menu's Update entry, and the update banner on every
    page reads its progress from Add-ons
  - Setup wizard: a new appliance's first sign-in opens a wizard that sets up
    a share in four steps -- a user, a filesystem on the free disks (one disk
    as is, two or more mirrored, after confirming they may be erased), a
    volume on it (for all users or only that user), and a Samba share of it
    -- then shows how to connect from Windows, macOS and Linux. Each step can
    take something that exists or be skipped. It runs the same checks and
    commands as the Users, Filesystem, Volume and Samba pages. It opens only
    until it's finished or closed, and never on an appliance that already has
    a data filesystem; the top-right menu's Setup wizard entry reopens it
  - Volume: creating one checks the name and the owner, runs its commands
    without a shell, and says so when it fails (it reported "created" either
    way)
  - Samba (fs-samba 6): a new share's name is checked, and adding one says so.
    Adding a share is a function the setup wizard runs too
  - LXC (srv-lxc 10): containers are only kept on a volume. The first
    container's Create form asks for the volume (or links to the Volumes page
    when there is none), and every container after goes there too; the
    storage page moves them to another volume, with no way back to the system
    disk. lxc-helper.sh refuses to create a container before a volume is set
    or while it isn't mounted (easynas(lxc-helper) 3)
  - LXC (srv-lxc 11): the terminal works. It was ttyd on port 8080, which on
    Tumbleweed (ttyd 1.7.7, libwebsockets 5.1) closes right after it starts
    listening. It is now part of the page: a new tab runs xterm.js and talks
    to the web interface over a WebSocket on its own address, port and
    sign-in (only from the appliance's own pages), which runs lxc-attach on a
    pseudo-terminal (lxc-helper.sh attach; easynas(lxc-helper) 4). No more
    port 8080 or ttyd; requires perl(IO::Pty)
  - Update channel and "Check for updates": a failure now says what zypper
    said ("Valid metadata not found at specified URL", a lock...) on the page
    and in the log, instead of a bare "Could not change the update channel",
    or "Checked for updates" over a list that was never refreshed
  - LXC (srv-lxc 13): the Create form no longer asks for a root password
    (srv-lxc 12 did). The terminal is already a root shell, so set one there
    with passwd if the container needs it (for SSH). easynas(lxc-helper) 6:
    create takes no password file again
  - Towards a sudoers rule without ALL: services are now started, stopped,
    restarted, reloaded, enabled and disabled through startup/easynas-root,
    a root helper that only touches the units EasyNAS manages (the add-ons'
    <service> and a few core ones), and their state is read without sudo
    (systemctl is-active). The Samba, NFS, FTP, SSH, rsync, TFTP, DLNA,
    iSCSI, RADIUS and MariaDB add-ons use it (easynas(root-helper) 1).
    t/sudo-calls.t counts the sudo calls still made outside the helpers
    (200) and only lets the number go down
  - Core update check: a Raspberry Pi asks for its own image's manifest,
    latest.rpi.aarch64. The RPi and generic arm64 images now have their own
    files (EasyNAS-RPi.aarch64-* and EasyNAS.aarch64-*), so a channel can
    publish both
  - Root helper 2: `file read|write|append` for smb.conf, /etc/exports and
    the rsyncd, RADIUS, DLNA and TFTP configs, checking each line a change
    adds; `share-marker` for a volume's .easynas markers; `hostname`. The
    Samba, NFS, rsyncd, RADIUS, DLNA and TFTP add-ons edit their configs
    through it (no more sudo sed/tee/cat). Fixes shell injection through a
    Samba share name, the NFS access mode and the host name, and stops
    rediscovered shares from copying a volume's smb.share into smb.conf
    unchecked
  - Logs, update progress, the admin password, the web port and the
    certificate are read and written directly, without sudo; an uploaded
    certificate must match its key. 134 sudo calls left outside the helpers
  - /etc/easynas and /var/log/easynas are root:easynas 1775, no longer
    easynas's: the web interface makes and replaces its own files there
    (admin.conf, the certificate, easynas.conf, ...), but the daemons'
    configs (rsyncd, raddb, tgt, minidlna, tftp, pure-ftpd.conf), the add-on
    catalog and root's logs are root's. firstboot.sh no longer gives all of
    /etc/easynas to easynas at every boot; startup/conf-perms.sh sets this
    up, taking over the files older releases gave easynas on its first run
  - The add-on queue and update status moved to /run/easynas, the update
    list and core manifest to /etc/easynas/addons: root no longer writes
    where easynas could leave a link. The root helper refuses a config in a
    directory others can change, and checks every line of one that isn't
    root's alone
  - Storage through the root helper (root-helper 4): the filesystem, volume
    and disk pages, and the reads behind them (btrfs, smartctl, du), call
    `easynas-root fs|vol|disk|query` instead of sudo btrfs/mkfs/wipefs/
    mount/sed/tee/rm. Before a disk is erased (a new pool, a disk added to
    one, Format), the helper checks that nothing uses it: not mounted, not
    swap, not under RAID or LVM, not in a mounted pool. /etc/fstab takes
    only a pool's own line. Fixes shell injection through a volume's,
    snapshot's or disk's name (save, snapshot, delete, Format, clear
    errors). Format now wipes the btrfs signature; it was a no-op (-t brtfs)
  - Balance, scrub, disk replace/removal and RAID conversion run in their
    own unit (systemd-run), so they outlive a restart of the web interface;
    resuming a paused balance no longer holds the page until it finishes.
    Renaming a pool updates its fstab label too, and only its own line.
    63 sudo calls left outside the helpers
  - Accounts, network, NFS, MariaDB and iSCSI through the root helper
    (root-helper 5): users and groups are made, changed and removed with
    `easynas-root user|group`, which touch only NAS accounts (uid
    1000-60000) and NAS groups -- never root, a system account or a group
    such as wheel or shadow. Passwords go to chpasswd and Samba on stdin.
    Signing in as a NAS user checks /etc/shadow inside the helper; the hash
    never reaches the web interface. The network page sets an interface with
    one validated nmcli call. NFS re-exports with exportfs -ra, so a deleted
    share is withdrawn. MariaDB's SQL is written by the helper, never passed
    from the page. An iSCSI backing file is made by the helper (O_EXCL,
    O_NOFOLLOW, 0600) rather than with dd, so a link left in the volume is
    never written through. 30 sudo calls left outside the helpers
  - The update channels and add-ons through the root helper (root-helper 6):
    the Add-ons and Settings pages call `easynas-root zypper|addons` instead
    of sudo zypper/tee/systemd-run. The two channel repositories and their
    addresses are the helper's own, so a page can pick a channel but cannot
    add a repository (which would be a way to install anything as root); a
    package must be easynas or easynas-<name>. The lists the pages read
    (easynas.updates, easynas.addons, <package>.addon) are written by the
    helper, and a failed zypper run (a lock, no network) leaves them as they
    were. Removing an add-on checked nothing about the package name before
    it reached a root shell command: fixed. 21 sudo calls left outside the
    helpers
  - The Settings page through the root helper (root-helper 7): the clock
    (a real date and time, the hardware clock set after it), the number of
    upgrade snapshots snapper keeps, reading snapper's setting, and applying
    the web port, no longer use sudo date/hwclock/snapper/systemd-run. The
    helper also refuses any argument with a line break in it (a check like
    /^\d+$/ let "5\n" through). 16 sudo calls left outside the helpers
  - LXC through its helper only (srv-lxc 15, easynas(lxc-helper) 7): listing
    the containers, stopping one and creating one in its own unit are
    lxc-helper.sh commands, so the page runs no lxc-ls, lxc-stop or
    systemd-run of its own. The helper checks the volume the containers are
    kept on: it, its filesystem and <volume>/lxc must belong to root and be
    writable by no one else, when it is chosen and before every start and
    create. Whoever could replace <volume>/lxc would decide which containers
    root starts (a container's config can run commands as root). A volume
    owned by a user or writable by a group must be set back to root, mode
    755, on the Volumes page; the reason is in lxc.log. Choosing a volume no
    longer drops the old bind line when it is refused or the copy fails.
    13 sudo calls left outside the helpers
  - The file manager through the root helper (root-helper 8): it ran
    `sudo setpriv --reuid <uid> ... perl files-helper.pl`, which a sudoers
    rule can't name safely (setpriv itself is root, and a wildcard matches
    spaces). `easynas-root files <uid> <op> ...` takes the account -- 0, or a
    NAS account (uid 1000-60000) -- drops to its uid, gid and groups, and runs
    files-helper.pl on /mnt, which only the helper names. The operations are
    the file manager's twelve. 12 sudo calls left outside the helpers, all in
    the console script
  - sudoers no longer says ALL (root-helper 9). The web interface and the
    console menu -- the "easynas" user -- may run the root helper, the LXC
    helper and the MariaDB storage helper, each of which checks what it is
    asked to do, and nothing else (no ALL, no SETENV, no wildcards:
    t/sudoers.t). The console menu and power.sh go through the root helper
    too (power, zypper update-easynas and reinstall, easynas.socket and
    network.service). Console menu option 9 (Shell) can no longer use sudo
    for a root shell; it asks for the root password instead (below). Option 4 is
    now Factory reset, the root helper's `reset factory` (root-helper 14), from
    the console only: NAS users and groups, shares, add-on settings and
    scheduled jobs are deleted and the add-on services turned off; the web
    administrator's password (set again at once), the port, language and
    certificate, DHCP on every interface and the stable update channel go back
    to their defaults. File systems, volumes and what is on them, the installed
    add-ons, the host name and the root password are kept. The console starts
    the new menu by itself after an update.
  - Network page and factory reset: the helper took an interface's
    NetworkManager connection to have the interface's name. On an installed
    appliance it is "Wired connection 1", so a static address could not be
    set, and the page did not show that saving had failed. Connections are
    now looked up by interface. The reset no longer touches the containers'
    bridge (lxcbr0), and the Network page no longer lists it.
  - Volumes page: root can be picked as a volume's owner and group. The list
    had only the NAS's own users, so the volume containers, MariaDB and iSCSI
    ask for (owner root) could not be made there once a user existed, and
    saving the settings of a root volume gave it to one of them. The LXC page
    (srv-lxc 17) says what to change when it refuses a volume, and lxc.log
    names the directory and its owner.
  - The German, Polish, Portuguese and Chinese translations cover what 2.0
    added. The update check (cron, as root) no longer goes through sudo.
  - MariaDB page (srv-mariadb 8, root-helper 13): the database list showed a
    "database" reading "/usr/bin/mysql: Deprecated program name...". The
    helper ran the client by its old name and the page read the warning with
    the names. The helper runs /usr/bin/mariadb, and the list is now a query,
    of which the page reads the output only.
  - New add-on, phpMyAdmin (srv-phpmyadmin): over HTTPS on port 8443, on its
    own nginx and php-fpm as the user easynas-pma, off until turned on. Sign
    in with a MariaDB account. Its page has an update button: phpMyAdmin,
    nginx and PHP are the distro's packages, which updating EasyNAS alone
    leaves as they are.
  - MariaDB keeps its databases on a volume only (srv-mariadb 8). The
    "Internal (system disk)" storage choice is gone from the page and from
    mariadb-storage.sh, and MariaDB can't be turned on before a volume is
    chosen. An appliance whose databases are on the system disk keeps
    running, with a warning; choosing a volume moves them there.
  - mariadb-storage.sh, which sudo runs, accepted any path under /mnt: a
    path with spaces became extra lines in /etc/fstab (a bind mount applied
    at the next boot, as root), "/mnt/../etc" was taken, and a link in the
    volume was followed by root's chown. The target is now /mnt/<filesystem>/
    <volume> with a plain name, the volume and the filesystem above it must
    belong to root and be writable by no one else, <volume>/mariadb must be
    a plain directory, and a refused or failed move leaves the old bind line
    and mount as they were (t/mariadb-storage.t). A volume owned by a user
    must be set back to root, mode 755, on the Volumes page first.
    0 sudo calls left outside the helpers
  - DLNA, FTP, iSCSI and TFTP can start: each add-on names a unit
    (easynas-minidlna, easynas-pure-ftpd, easynas-tgtd, easynas-tftp and its
    socket) that nothing shipped, so their on/off switch started nothing. The
    units run the distro's daemon on the add-on's own config in /etc/easynas
    (seeded on install, never overwritten): minidlna in the foreground as a
    throwaway account with its own state and log directories; pure-ftpd from
    its config with PAM sign-in for NAS accounts (uid 1000 up), locked into
    /mnt, no anonymous access, no TLS; tgtd with the stock unit's start and
    stop steps, loading /etc/easynas/tgt/targets.conf (which the iSCSI page
    saves) if there is one; tftp socket-activated, serving the one directory
    the page sets as its root (--secure), replacing files but not making them.
    t/units.t fails when an add-on names a unit that is neither shipped nor
    the distro's.
  - iSCSI backing files can't be swapped for a link (stg-iscsi 9,
    root-helper 10). tgtd (root) opens a target's file by its path each time
    it starts, so anyone who could write in the volume could put a link there
    and have the target serve any file or disk on the appliance. The helper
    now makes backing files only in a volume, and a filesystem, that belong
    to root and that no one else can write in, and the tgtd unit runs
    `iscsi check` before the daemon: it won't start while a saved target's
    file is a link, has a ".." in its path, or is in a directory others can
    write in (so targets made by earlier releases are covered too; the reason
    is in the journal). A volume used for iSCSI must be owned by root, mode
    755, like the ones for MariaDB and LXC.
  - The console shell asks for the root account's password (root-helper 11).
    Root's password is locked on the image, so with sudoers no longer saying
    ALL the console menu's Shell (option 9) had nothing to offer. It now runs
    `su -`, which asks for the root password: a secret in /etc/shadow that the
    web interface can neither read nor change. First boot asks whether to set
    one (it can be skipped), and menu option 10 sets or changes it.
    `easynas-root root-password set` refuses to run for anything inside
    easynas.service (the web interface and what it starts), sets it from the
    console only while root has none, and takes the current password to change
    it, so no one at the keyboard can replace it. sshd now says
    PermitRootLogin no, so the password is for the console and not the network.
  - Language: going back to a language used before (English after German)
    showed the one in between, and a page kept the language it was first
    opened in. Each language's strings are now read once and kept, and every
    page takes the current language as it renders
* Fri Jun 26 2026 Yariv Hakim
  - Restructure repo, add CI build via GitHub Actions
* Wed Apr 10 2024 Yariv
  - First Release (R1)
