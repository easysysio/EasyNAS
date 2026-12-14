# EasyNAS 2.0.4

2.0.4 fixes the settings of a file system, which did not open, and what a check
of every page of EasyNAS found after that.
Updating from 1.x, or new to EasyNAS 2? Read the
[2.0.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.0.0)
too: everything in them applies to 2.0.4.

## Fixed

- **File System page: opening a file system's settings.** Clicking a file
  system gave an error page instead, in every 2.0 release so far. These are
  reached from there, and work again: changing its name, RAID level and mount
  options (compression, read-only, SSD), adding, replacing and removing disks,
  balance and scrub.
- **NVMe disks** were listed under a name that cannot be used (`nvme0`), so
  making a file system on one, adding one or formatting one always failed. The
  disks are now listed by their own name (`nvme0n1`).
- **Virtual (virtio) and eMMC disks** were not listed at all.
- **Disk health:** a disk that gives no health report (many virtual disks and
  USB adapters) was shown as *Bad*. It now says *Unknown*.
- **Formatting a disk** asked its question with an empty box. It now says what
  will happen. It also clears the disk's partitions: a disk that had been used
  elsewhere with its data on a partition stayed *Used* after a format.
- **Turning off compression, SSD optimization or automatic defragmentation**
  did nothing until the next restart. It now counts at once.
- **The settings button of a disk** opened the same list again. It now shows
  the disk's error counters.
- **Shares that come with the disks:** mounting a file system from another
  EasyNAS brings its Samba and NFS shares back, but left out those on volumes
  that only their owner and group may open.
- **Mount options of the system's own file system** are refused with a message.
  Saving them failed before, and left a wrong line in `/etc/fstab`.

Your file systems and what is on them were not affected, and nothing needs
changing.

## From 2.0.3

2.0.3 came out as an update only, without images. Its fix is in 2.0.4 too: a
new volume can have root as its owner or group.

The add-ons are the same as in 2.0.3. They show up as updates because they carry
the new version number.
