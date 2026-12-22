# EasyNAS 2.3.0

Windows domain sign-in, a Download Station, and live network traffic. Also
includes everything in 2.2.1 and 2.2.2.

## Read this before you update

- **English only:** the update removes the other language packs; use your browser's translation.
- **openSUSE's own Samba shares are removed** (`homes`, `users`, `groups`, `profiles`, printers); the shares you made in EasyNAS stay.
- **After joining a domain, the NAS's own users connect as `NAS-NAME\user`,** for example `EASYNAS\anna`; nothing changes if you don't join one.

## New

- **Active Directory:** the NAS can join a Windows domain, and leave it, on the new Active Directory page ([guide](https://easynas.org/active-directory/); needs the Samba add-on).
- **Domain users:** add them on the Users page and put them in the NAS's groups; they sign in with their domain password to Samba, SSH, the web interface and the file manager.
- **Only the domain users you add get in:** the rest of the domain stays out.
- **Download Station** (add-on): downloads links, torrents and magnet links to a volume with the browser closed, and tells you on the bell when one finishes or fails.
- **Network traffic:** the Dashboard shows each connection's speed in and out, with a graph of the last 2 minutes.
- **Automatic clock (NTP):** Settings > Date/Time can keep the clock right from time servers, and shows whether it is in sync.
- **New volumes** start out readable and writable by all the NAS's users; change it when you create one.
- **Factory reset:** also leaves the domain (its computer account stays there for a domain administrator to delete) and clears Download Station's settings.
- **New logo.**

## Fixed

- **Alerts:** two posted in the same second could overwrite each other on the bell; the emails were not affected.
- **Samba:** openSUSE's `homes` share let a user open `/mnt`, the folder that holds every volume.
