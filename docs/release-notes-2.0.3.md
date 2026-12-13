# EasyNAS 2.0.3

2.0.3 fixes one thing: a new volume could not belong to root.
Updating from 1.x, or new to EasyNAS 2? Read the
[2.0.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.0.0)
too: everything in them applies to 2.0.3.

## Fixed

- **Volumes page: creating a volume with root as its owner or group.** It was
  refused with "The owner must be an existing user and group", although root is
  on the list. LXC containers, MariaDB and iSCSI targets need a volume that
  belongs to root.

Nothing needs changing on volumes you already have.

The add-ons are the same as in 2.0.2. They show up as updates because they carry
the new version number.
