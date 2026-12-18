# EasyNAS 2.0.4

Also includes 2.0.3.

## Fixed

- **File systems:** their settings open again (name, RAID level, mount options, disks, balance, scrub).
- **NVMe disks** can be used; **virtio and eMMC disks** are listed.
- **Disk health:** a disk with no health report shows *Unknown*, not *Bad*.
- **Formatting a disk** says what will happen, and clears its partitions.
- **Mount options** that are turned off take effect at once.
- **A disk's settings button** shows its error counters.
- **Shares from another EasyNAS** come back with its disks, including private ones.
- **The system file system's mount options** are refused with a message.
