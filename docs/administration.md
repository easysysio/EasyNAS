# Administration

## Settings

**Admin → Settings**:

- **Hostname** — the NAS's network name
- **Web UI port** — default `1443` (HTTPS); stored in the persistent configuration, so it
  survives updates. The page goes to the new port by itself; your browser may ask
  about the certificate again. A port that another program or an installed add-on
  uses (such as 8443, phpMyAdmin's) is refused, and nothing changes

### Statistics

With each check for updates, every 6 hours, the NAS sends a few statistics to
the EasyNAS project: an ID, the EasyNAS version and the processor type. The
project also keeps the internet address the NAS last sent them from. The [privacy policy](privacy.md#easynas-statistics) says what
they are for. From EasyNAS 2.4, **Send statistics to the EasyNAS project** in
**Settings** turns them off. The NAS still checks for updates then. A factory
reset doesn't turn them on again.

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

From EasyNAS 2.4.4, a new password signs that account out of the web interface
everywhere else: on other computers, and for anyone who got in with the old one.
The same happens when an administrator sets it, and when the account is deleted.

### Two-factor sign-in (2FA)

From EasyNAS 2.4.2, any account can ask for a second step at sign-in: a
six-digit code from an authenticator app on a phone, such as Google
Authenticator, Microsoft Authenticator or 1Password. It is off until you turn it
on for yourself, and nobody has to use it.

1. Open **User Profile** (under the user icon), type your current password under
   **Two-factor sign-in (2FA)** and click **Set up**.
2. Scan the picture with the app, type the code it shows and click **Turn on**.
3. Keep the ten recovery codes, on paper or in a password manager. Each signs
   you in once without your phone. They are shown only this one time.

At sign-in, tick **Trust this browser for 30 days** to be asked for just the
password there. On the same page you can turn 2FA off, make new recovery codes,
or forget all trusted browsers.

- **Lost your phone:** sign in with a recovery code. Without one, an
  administrator can turn it off for you in **Users**, in your **Settings**. For
  `admin`, use option 12 of the console menu.
- **No code works:** the codes depend on the time. Check the
  [date and time](#date-and-time) of the NAS and of the phone.

!!! note
    2FA protects the web interface only. The file shares (Samba, FTP) and SSH
    still take just the password.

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

They don't cover openSUSE itself yet: see
[Keep your NAS safe](security.md#keep-it-up-to-date).

## Network

**Admin → Network** configures interfaces: DHCP or static IPv4, gateway, and DNS.
Console menu option 3 restarts networking if you lock yourself out.

### Wi-Fi

From EasyNAS 2.3.2, a NAS with a wireless card can use Wi-Fi. A cable is still
better for a NAS: it is faster and steadier. With both connected, EasyNAS uses
the cable, and Wi-Fi when the cable is out.

On the **Network** page, open the wireless card, choose a network, type its
password and click **Connect**. For a network that hides its name, use **A
hidden network**. EasyNAS gets its address by DHCP; once it is connected, you
can set a fixed one on the same page. If connecting fails, the network it had
before is kept.

With no cable at all, use the attached display: option 11 of the console menu
connects to Wi-Fi, and the menu then shows the address of the web interface.

Good to know:

- WPA2, WPA3 and open networks work. Company networks that ask for a user name,
  and old WEP ones, don't.
- Containers that use **Your network** usually can't work over Wi-Fi. Use
  **Private** for them.
- The PC and Raspberry Pi images have the firmware for common wireless cards.
  The generic ARM64 image has none.
- A Raspberry Pi needs its official power supply, or one as strong. On a
  computer's USB port or a phone charger, Wi-Fi can connect and then stop
  answering.
- The password is kept where only the system's root account can read it. **Forget
  this network** and a factory reset delete it.

## Registering your NAS

From EasyNAS 2.4, you can register your NAS at
[my.easynas.org](https://my.easynas.org). It is free, and one account can have
several NASes. Everything works the same on a NAS that isn't registered.

1. Open **About** and click **Register this NAS**. A short code appears.
2. Click **Open my.easynas.org**, then sign in or create an account.
3. Check that the portal shows the **same code** as your NAS, give the NAS a
   name and click **Add this NAS**. Never confirm a code that your own NAS
   doesn't show.
4. Go back to **About**. After a few seconds it says **Registered**, with a green
   checkmark.

The code is good for 15 minutes. After that, click the button again for a new
one.

Every 6 hours, a registered NAS sends its ID, its EasyNAS version and its
processor type (such as `x86_64`) to the portal and asks whether it is still
registered. **My NASes** in the portal shows them, with the time of the last
contact. This doesn't depend on the [statistics](#statistics) setting.

The NAS keeps its checkmark while the portal can't be reached. To end the
registration, remove the NAS in the portal: the checkmark goes within 6 hours.
Updates and a factory reset keep the registration.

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
- the network: every interface goes back to DHCP, and Wi-Fi networks are
  forgotten (from EasyNAS 2.3.2);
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
