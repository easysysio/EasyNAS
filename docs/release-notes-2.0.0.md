# EasyNAS 2.0.0

A setup wizard, a file manager, containers, MariaDB, update channels, and a much smaller trusted base.

## Read this before you update

- **Add-ons update with the core:** one update brings every installed add-on to 2.0.
- **MariaDB's databases belong on a volume:** if they are on the system disk, its page asks you to move them.
- **MariaDB, LXC and iSCSI need a volume only root can change:** owner `root`, mode `755`, set on the Volumes page.
- **The console shell asks for the root password:** set one from the console (menu option 10) after the update.
- **Console menu option 4 is now Factory reset:** it removes users, shares and settings, and keeps your files.
- **LXC is root on the appliance:** give it only to people you would give root.

## New

- **Setup wizard:** a new NAS's first sign-in walks through a user, a file system, a volume and a share.
- **File Manager** (add-on): browse, upload, download and manage files in the browser, as the signed-in user.
- **LXC containers** (add-on): containers on a private or LAN network, with a terminal in the page.
- **MariaDB** (add-on): databases, the root password, and data on a volume you choose.
- **phpMyAdmin** (add-on): MariaDB in the browser, on port 8443.
- **Update channels:** switch between Stable and Testing in Settings; add-ons install and update through one queue.
- **Administrators:** users can be made administrators and sign in with their own account.
- **Languages:** German, Polish, Portuguese and Chinese.
- **Raspberry Pi image** and an **ARM64 installer**; the x86_64 and ARM64 ISOs work with Secure Boot.

## Security

- **No more `sudo ALL`:** the web interface can only run three helpers that check what they're asked.
- **Several shell injections fixed** (share, host, volume, snapshot, disk and add-on names, NFS options).
- **Every change is a POST:** another site can no longer trigger actions for a signed-in administrator.
- **Session cookies** use a secret made on each NAS.
- **Sign-in throttling:** wrong passwords lock the address out for a growing time.
- **Service configs belong to root** and are checked line by line.

## Removed

- **AFP** (use Samba for Macs), **Plex**, **directory integration**, the **Firmware page** and the ttyd terminal.

## Good to know

- **FTP is not encrypted:** use SMB or SFTP on networks you don't trust.
- **DLNA** serves only what everyone can read, and has no media folder until you pick one.
- **TFTP** serves one directory; clients can replace files there but not create new ones.
