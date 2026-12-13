# EasyNAS 2.0.0

2.0 is a large step: a first-run wizard, a file manager in the browser,
containers, a built-out MariaDB add-on, update channels, and a much smaller
trusted base. The web interface no longer has root through `sudo ALL`; it can
run three helper programs that check what they are asked to do, and nothing
else.

## Read this before you update

- **Add-ons update with the core.** One update brings every installed add-on
  to its 2.0 release, because an older add-on that ran `sudo` itself would
  stop working. The web interface restarts when it finishes; connections wait
  for it instead of being refused.
- **MariaDB's databases belong on a volume.** The system-disk choice is gone.
  If your databases are on the system disk now, MariaDB keeps running and its
  page asks you to choose a volume, which moves them there.
- **MariaDB, LXC and iSCSI need a volume that only root can change.** Their
  data is kept on a volume you choose, and that volume (and the filesystem it
  is on) must belong to root and not be writable by anyone else: owner `root`,
  mode `755`, set on the Volumes page. Otherwise a user with write access
  could swap what root starts or opens: the directory containers and the
  database run from, or an iSCSI target's file (replaced by a link, it would
  serve any file or disk on the appliance). A volume you already use that is
  owned by a user or writable by a group is refused. LXC containers on it
  will not start until you fix it (the reason is in
  `/var/log/easynas/lxc.log`), and the iSCSI target service will not start
  while a saved target's file is on such a volume (the reason is in the
  journal).
- **The console shell now asks for the root password.** The console menu's
  account is the one the web interface runs as, and it can no longer become
  root with `sudo`, so option 9 (Shell) runs `su -` instead. Root has no
  password until you set one: first boot offers to (you can skip it), and
  menu option 10 sets or changes it. The web interface cannot read or change
  it, and root cannot log in over SSH. On an appliance you are updating, set
  it from the console after the update: until then there is no root shell at
  all. Scripts of your own that ran `sudo` as the `easynas` account will no
  longer work.
- **Console menu option 4 is now Factory reset.** It deletes users, groups,
  shares and add-on settings and keeps your volumes and files (see
  [Factory reset](https://easynas.org/administration/#factory-reset)).
- **LXC is root on the appliance.** The containers are privileged, and the web
  terminal is a root shell inside one. Give the LXC add-on only to people you
  would give root.

## New

- **Setup wizard.** A new appliance's first sign-in walks through a share in
  four steps: a user, a filesystem on the free disks (one disk as it is, two
  or more mirrored, after you confirm they may be erased), a volume, and a
  Samba share, then shows how to connect from Windows, macOS and Linux. It
  never opens on an appliance that already has a data filesystem.
- **File Manager** (add-on). Browse the volumes in the browser; download,
  upload (any size, folders too), copy, move, rename, delete, zip, and preview
  pictures and text. NAS users sign in with their own account and see only
  what that account may; every operation runs as the signed-in Linux account.
- **LXC containers** (add-on). Create containers from the images on
  images.linuxcontainers.org on a private NAT network or with their own LAN
  address, start them at boot, and keep them on a volume so they survive
  updates. The terminal is built into the page (no ttyd, no port 8080).
- **MariaDB** (add-on). Create and drop databases, set the root password, and
  keep the data on one of your volumes. You choose the volume before MariaDB
  can be turned on.
- **phpMyAdmin** (add-on). The MariaDB databases in the browser, on port 8443,
  off until you turn it on.
- **Update channels.** Settings switches between Stable and Testing, adding
  the new channel's repository and refreshing it before removing the old one.
  "Check for updates" and failed updates say what the package manager said.
  The Add-ons page installs and updates through one queue, and the old
  Firmware page is part of it.
- **Administrators.** Users can be made administrators and sign in with their
  own account. Every signed-in account changes its own password on its profile
  page.
- **Languages.** German, Polish, Portuguese and Chinese; letters outside ASCII
  no longer show as garbage, and going back to a language you used before
  (English after German) works.
- **Raspberry Pi** has its own image and its own update manifest.
- **ARM64 installer.** Generic ARM64 boards and virtual machines with UEFI
  firmware have an install ISO, as PCs do.
- **Secure Boot.** The x86_64 and ARM64 install ISOs start with Secure Boot on
  or off. The x86_64 one still starts on a legacy BIOS.

## Security

- **sudo.** `sudo ALL` is gone. The web interface and the console run
  `easynas-root`, `lxc-helper.sh` and `mariadb-storage.sh`, each of which
  checks its arguments itself. Services, files, storage, accounts, network,
  NFS, MariaDB, iSCSI, updates, the clock and the file manager all go through
  them.
- **Fixed while moving to the helpers:** shell injection through a Samba share
  name, the NFS access mode, the host name, and volume, snapshot, disk and
  add-on names; MariaDB's and LXC's storage targets, which could add lines to
  `/etc/fstab` or have root follow a link in a volume; iSCSI backing files,
  which are now created with `O_EXCL` and `O_NOFOLLOW`; and a refused or
  failed storage move that used to leave no bind line behind.
- **Every change is a POST.** A link or redirect from another site can no
  longer delete, format, reboot or install anything for a signed-in
  administrator.
- **Session cookies** are signed with a secret generated on each appliance,
  not one that shipped with the product.
- **Sign-in throttling.** Five wrong passwords lock the client address out for
  a minute, doubling up to 15 minutes.
- **Configuration is root's where it should be.** The daemons' configs
  (Samba, rsync, RADIUS, DLNA, TFTP, FTP, iSCSI) belong to root and are written
  only through the helper, which checks every line it adds. An uploaded
  certificate must match its key.

## Removed

- **AFP** (netatalk is gone from openSUSE Tumbleweed): use Samba for Mac clients.
- **Plex.** It could not install from the EasyNAS repository.
- **Directory integration** (the realm add-on, AD DC and join). Users and groups
  are local accounts for now; the design is kept in `docs/identity-design.md`.
- **The Firmware page** (the Add-ons page does the same) and the ttyd terminal.

## Good to know

- **FTP is not encrypted.** The shipped FTP server has no TLS: NAS accounts sign
  in with their password in the clear. Use SMB or SFTP across a network you do
  not trust.
- **DLNA serves what everyone can read.** It runs as an account of its own, so
  media in a folder only some users can read will not show up. It has no media
  folder until you pick one on the DLNA page.
- **TFTP serves one directory** (the one you set on its page) as its root. Clients
  can replace files that are there, not create new ones.
