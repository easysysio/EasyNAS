# EasyNAS 2.1.1

2.1.1 makes RAID 5 and 6 pools safer, and says plainly what they and a NAS can't do.
MariaDB and iSCSI can make a volume of their own, and their storage can be moved.
Everything in the [2.1.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.0)
applies too.

## Changed

- **RAID 5 and 6 keep their metadata in copies.** The metadata, where Btrfs keeps track
  of a pool's files, was at the pool's own level. Btrfs's developers advise against
  that: their parity's *write hole* could then damage the whole file system after a
  power cut. New RAID 5 pools keep it in RAID 1, RAID 6 pools in RAID 1C3 (three
  copies). Changing a pool's RAID level does the same.
- **Your RAID 5 and 6 pools:** their **Status** tab offers **Move the metadata**.
  Only the metadata moves, in the background, so it is quick, and your files stay
  where they are. Nothing happens until you click it.
- **RAID 5 and 6 say what they are:** under both, where a pool is made or its level
  changed, a line says that Btrfs's developers still consider them unstable, and what to
  choose for data you can't lose.
- **MariaDB makes its own volume.** On its Storage tab you can now choose a file
  system, and the databases get a volume of their own there, `mariadb`, or one of your
  volumes, as before. They can be moved again later, between either. When a place
  can't be used, the page now says why, and for one that others can write in, how to
  fix it.
  MariaDB can also be given its storage on a NAS where it has never run: this failed
  before, as the folder MariaDB uses was not there yet. Containers (LXC) get the same
  fix, and both now say why when their storage can't be set, and keep the one they had.
- **iSCSI makes its own volume too.** When adding a target, you can choose a file
  system, and its disk file goes on a volume of iSCSI's own there, `iscsi`, or one of
  your volumes, as before. A place that can't be used is named, with how to fix it.
- **A NAS is not a backup.** After signing in, an administrator is asked once to agree
  that EasyNAS is no backup and comes without warranty, before going on. This is asked
  once for the NAS, also on one updated from an earlier version, and again after a
  factory reset.

## Fixed

- **A disk without SMART** (as in most virtual machines) showed as "Used" on a file
  system's Status tab. It now shows as "Unknown", as on the Disks page.

## Add-ons

MariaDB and iSCSI carry the changes above, and the language add-ons the new texts. The
others are the same as in 2.1.0; they show up as updates because they carry the new
version number.
