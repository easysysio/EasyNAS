# Administration

## Settings

**Admin → Settings**:

- **Hostname** — the NAS's network name
- **Web UI port** — default `1443` (HTTPS); stored in the persistent configuration, so it
  survives updates

## Users & groups

**Admin → Users / Groups** manage the accounts that sharing protocols authenticate
against. Creating a user sets up shell and Samba credentials together; volumes can be
owned by a user/group from the Storage pages.

### Your own password

**User Profile** (your name at the top right) changes the password of the
account you're signed in with, after you enter the current one. For `admin`
that is the web interface's password; for any other account it is also their
password for the file shares (Samba, SSH, FTP). NAS users signed in to the
[File Manager](sharing.md#file-manager-web) reach the same page. Wrong current
passwords count towards the same lockout as wrong sign-ins.

### Administrators

Tick **Administrator** when you create a user (or later, in the user's
**Settings**) to let that person run the appliance with their own account. They
sign in at the same address as `admin`, with their own user name and password,
and can change every setting, just like `admin`.

- Untick it, or delete the user, and their open sessions end on their next
  click: they are sent back to the sign-in page.
- Each sign-in as an administrator, and each change to the flag, is logged.
- The flag is membership of the `easynas-admins` system group, which the
  **Groups** page doesn't list.

!!! warning
    An administrator's password is also their password for the file shares
    (Samba, SSH, FTP). Make it as strong as the `admin` password.

## Updates

**Admin → Add-ons** checks the EasyNAS repository and installs updates to EasyNAS and
its add-ons: the EasyNAS tile updates the core, **Update all** updates everything
that has an update. The console menu (option 5) does the same from the terminal.

<!-- TODO: OS security updates policy; document once the update channel strategy ships -->

## Network

**Admin → Network** configures interfaces: DHCP or static IPv4, gateway, and DNS.
Console menu option 3 restarts networking if you lock yourself out.

## Logs

EasyNAS writes an application log to `/var/log/easynas/easynas.log` (readable from the
console menu's shell, option 9, or over SSH).

## Factory reset

The console menu's option 4 (Factory reset) makes EasyNAS as it was when new,
and keeps your files. It asks you to type `RESET` first, and it only works from
the console, never from the web interface.

It deletes:

- every NAS user and group (every account on the Users page);
- every Samba, NFS and rsync share, including the copies kept in the volumes;
- the add-ons' settings (DLNA, TFTP, iSCSI targets, RADIUS clients). Their
  services are stopped and no longer start at boot;
- the scheduled jobs, such as snapshots;
- the web administrator's password: the console asks for a new one straight
  away (this is also the way back in if you forget it).

It sets back to their defaults:

- the web interface's port and certificate (a new certificate is
  made, so browsers will ask you to trust it again);
- the network: every interface goes back to DHCP;
- the update channel: stable;
- how often the file systems are checked (from EasyNAS 2.1): every month.

It leaves a Windows domain the NAS joined (from EasyNAS 2.3), on the NAS's
side only: the console has no domain administrator to ask, so the NAS's
computer account stays in the domain. A domain administrator can delete it,
or joining the domain again takes it over.

It keeps the file systems, the volumes and everything in them (including
MariaDB databases, LXC containers and Jellyfin's library, and the volume chosen
for them), the
installed add-ons, the host name and the root password.

Files keep the numeric owner of the deleted user or group, and a user you
create afterwards can get the same number: check the owner of each volume on
the Volumes page before you share it again. A file system that is not mounted
during the reset keeps the share copies in its volumes, so its shares return
when you add it again.
