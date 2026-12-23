# Administration

## Settings

**Admin → Settings**:

- **Hostname** — the NAS's network name
- **Web UI port** — default `1443` (HTTPS); stored in the persistent configuration, so it
  survives updates

### Date and time

From EasyNAS 2.3, **Settings → Date / Time** can **set the clock automatically
(NTP)**, and shows whether it is in sync and with which server. Leave *Time
servers* empty for openSUSE's public ones, or give up to three of your own. The
date and time can be set by hand while this is off. In a Windows domain the
clock follows the domain controller.

## Users & groups

**Admin → Users / Groups** manage the accounts that sharing protocols authenticate
against. Creating a user sets up shell and Samba credentials together; volumes can be
owned by a user/group from the Storage pages.

To use the accounts of a Windows domain, see
[Active Directory](active-directory.md).

### Your own password

**User Profile** (under the user icon at the top right) changes your full name,
and the password of the account you're signed in with, after you enter the
current one. For `admin`
that is the web interface's password; for any other account it is also their
password for the file shares (Samba, SSH, FTP). Every NAS user can sign in to
the web interface and reach the same page, with or without the
[File Manager](sharing.md#file-manager-web). Wrong current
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

## Alerts and messages

The bell at the top of every page lists the alerts and messages for the
administrator. A red number means there is at least one alert. Clear them one
by one, or all at once.

- **Alerts** need you: a check found errors it could not repair, a file
  system is missing a disk, a disk gives errors or says it is failing or
  wearing, a file system is more than 90% full, or a cloud backup failed.
- **Messages** are for your information: a check or a cloud backup finished,
  a missing disk is back, or updates are available.

EasyNAS looks every 5 minutes. To get alerts by email, open Settings >
Notifications and give an address and the mail server that sends it (for
Gmail: `smtp.gmail.com`, STARTTLS, your Gmail address and an
[app password](https://support.google.com/accounts/answer/185833)). Tick
*Email messages too* to get the messages as well. *Save and send a test
email* checks the settings straight away.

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
- the alerts and messages on the bell, and the email settings for alerts;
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
