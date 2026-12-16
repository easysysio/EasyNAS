# EasyNAS 2.1.2

2.1.2 translates what was still in English on the pages when another language
was chosen. Everything in the [2.1.1 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.1)
and the [2.1.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.0)
applies too.

## Fixed

- **The top menu** (Log out, Restart, Shutdown, Update, Help, About, Dashboard)
  and its restart and shutdown questions are in your language.
- **The Dashboard's** Disk and File System panels and their legends.
- **The File System pages:** the list's Mounted column, its tooltips and its
  create link; a file system's disk table, with its remove, replace and repair
  tooltips and questions, Add Hard Disk and Balance; the name of an operation
  that is running (balance, scrub, replace, restore).
- **A disk's state** on the Status and Disks tabs now uses the Disks page's
  words (Good, Bad, Wearing, Unknown), in your language, with the same colors.
- **Messages** when signing in, for a RAID level or disk that can't be used,
  for a file system that isn't mounted, and for the system's own file system.
- **German, Polish and Portuguese:** a few words on the Samba, NFS, TFTP, DLNA
  and RADIUS pages that were left in English.

Nothing changes in how EasyNAS works.

The language packs and the Samba, NFS, TFTP, DLNA and RADIUS add-ons show up as
updates, with the new texts. The other add-ons do too, because they carry the
new version number.
