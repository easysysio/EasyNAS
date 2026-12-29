# EasyNAS 2.4.2

An antivirus add-on, and a second step at sign-in for whoever wants it.

## New

- **Two-factor sign-in (2FA):** any account can ask for a code from an authenticator app after the password. It's off until you turn it on in your User Profile, and it protects the web interface only ([guide](https://easynas.org/administration/#two-factor-sign-in-2fa)).
- **Lost phone:** sign in with a recovery code, or let an administrator turn 2FA off on the Users page. For `admin`, use option 12 of the console menu.
- **Antivirus:** a new add-on that looks for malware in your shared folders with ClamAV, when you ask or on a schedule. You decide whether to quarantine, restore or delete what it finds. It needs about 1.5 GB of free memory while it scans ([guide](https://easynas.org/addons/#utilities)).

## Changed

- **Utilities** is a new group in the menu, for add-ons such as Antivirus.
- **Cloud Backup** is under Storage again.
- **File Manager** no longer shows EasyNAS's own folders, such as `.easynas-snapshots`.
