# EasyNAS 2.1.0

2.1 is about disks: a NAS that loses one keeps going, tells you, and helps you
put it right. Each file system is checked once a month, each disk reports its
own health, and a file system's page opens on its status. Jellyfin comes as a
new add-on.

Updating from 1.x, or new to EasyNAS 2? Read the
[2.0.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.0.0)
too: everything in them applies to 2.1.0.

## Read this before you update

- **The first check of your file systems.** Every file system is now checked
  once a month (a Btrfs scrub: everything on it is read and compared with its
  checksums). The first night after the update, at 2:00, each one that hasn't
  been checked in a month is, one after another. On big disks this takes hours,
  and the shares are slower meanwhile. To check at another rhythm, or never,
  click the file system and open **Health check**.
- **The health of a file system can change after the update** without anything
  having happened: it now also takes in what its disks say of themselves
  (SMART), and errors a check repaired. A yellow or red label tells you what to
  look at; see [Health checks](https://easynas.org/storage/#health-checks).
- **The mount lines of your file systems change.** So that the NAS can start
  without one of their disks, the update adds `nofail` and two systemd options
  to their lines in `/etc/fstab`. Nothing else in the file changes.

## New

- **A dead or unplugged data disk no longer stops the NAS.** It waits about a
  minute and a half for the disk, then starts without that file system; the web
  interface and everything else work. MariaDB, LXC and Jellyfin, whose data is
  on a file system, don't start without it, and start once it is mounted.
- **When a disk fails** (RAID 1, 10, 5 or 6), the File System page says which
  file system lacks a disk and offers **Mount without the missing disk**. It
  never does this by itself: the disk may only have a loose cable. Its files
  can be used meanwhile. **Replace** puts in a new disk, at least as big, from
  the file system's **Disks** tab; where enough disks are left, **Go on without
  it** copies its data among the others instead.
- **When the disk comes back**, what was written without it has one copy only.
  The health says *Copies missing*, and the copies are restored when the NAS
  next starts, or at once with **Restore the second copies**. Data written
  with one copy during a replacement gets its second copy too.
- **Health checks.** Every file system is checked once a month, at 2:00 at
  night (or when the NAS is next on), or every week, every three months, never,
  or now. Damaged data it could not repair turns its health red, and the
  **Health check** tab lists the files.
- **Disk health (SMART).** Each disk's own report is read a minute after the
  NAS starts and every hour, without waking a disk that sleeps. Besides its
  verdict, the counts that tell a disk is starting to go (sectors it had to
  move or can't read; NVMe media errors) make it *Wearing*, and its file system
  *Disk wearing*. Every disk also runs a short self-test of about two minutes
  once a week, inside the disk. A disk's health page shows it all.
- **A file system's page opens on its status:** its health and what it means,
  whether it is mounted, its RAID level, space used and free, compression, the
  last check, and its disks with their health.
- **Jellyfin** (add-on `mm-jellyfin`): films, series, music and photos in the
  browser and in Jellyfin's apps for TVs and phones. It runs in a container,
  keeps its library on a volume it makes, and can only read your media.
- **Format** is a button on each disk that can be formatted, and only there.

## Fixed

- **Changing the NAS's address** on the Network page cut the browser off. The
  page now says what happens and opens the new address.
- **Updating add-ons:** the progress bar started over every few seconds, and
  could start at 99%. It now covers the whole queue and only goes forward, and
  pages no longer reload meanwhile.
- **The mount options of a file system that isn't mounted** showed as all off,
  and saving the page saved that over the real ones.
- **The console's status line** was cut at the first colon.

## Add-ons

The language add-ons carry the new texts. Jellyfin is new. The others are the
same as in 2.0.4; they show up as updates because they carry the new version
number.
