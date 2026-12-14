# EasyNAS 2.0.4

2.0.4 fixes one thing: the settings of a file system did not open.
Updating from 1.x, or new to EasyNAS 2? Read the
[2.0.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.0.0)
too: everything in them applies to 2.0.4.

## Fixed

- **File System page: opening a file system's settings.** Clicking a file
  system gave an error page instead, in every 2.0 release so far. These are
  reached from there, and work again: changing its name, RAID level and mount
  options (compression, read-only, SSD), adding, replacing and removing disks,
  balance and scrub.

Your file systems and what is on them were not affected, and nothing needs
changing.

## From 2.0.3

2.0.3 came out as an update only, without images. Its fix is in 2.0.4 too: a
new volume can have root as its owner or group.

The add-ons are the same as in 2.0.3. They show up as updates because they carry
the new version number.
