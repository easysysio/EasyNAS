# EasyNAS 2.1.0

A NAS that loses a disk keeps going, tells you, and helps you put it right.

## Read this before you update

- **The first health check runs the first night:** each file system is read in full, and shares are slower meanwhile.
- **A file system's health can change after the update:** it now also counts what its disks report.
- **The mount lines in `/etc/fstab` change:** `nofail` is added so the NAS starts without a missing disk.

## New

- **A dead or missing data disk no longer stops the NAS:** it starts without that file system.
- **Mount without the missing disk, Replace, or Go on without it:** from the file system's page.
- **Restore the second copies** of what was written while a disk was missing.
- **Health checks:** each file system is checked monthly by default, or on the schedule you choose.
- **Disk health (SMART):** read every hour, with a weekly short self-test, without waking sleeping disks.
- **A file system's page opens on its status:** health, RAID level, space, last check and disks.
- **Jellyfin** (add-on): films, series, music and photos in the browser and on TVs and phones.
- **Format** is a button on each disk that can be formatted.

## Fixed

- **Changing the NAS's address** opens the new address instead of cutting you off.
- **Updating add-ons:** the progress bar only moves forward.
- **Mount options of an unmounted file system** are shown and saved correctly.
- **The console's status line** is no longer cut short.
