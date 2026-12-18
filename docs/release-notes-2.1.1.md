# EasyNAS 2.1.1

## Changed

- **RAID 5 and 6 keep their metadata in copies** (RAID 1 or 1C3), safer after a power cut.
- **Existing RAID 5 and 6 pools** offer **Move the metadata** on their Status tab.
- **RAID 5 and 6** say they are still considered unstable by Btrfs's developers.
- **MariaDB and iSCSI can make a volume of their own,** and MariaDB's storage can be moved.
- **A NAS is not a backup:** administrators are asked once to agree to this.

## Fixed

- **A disk without SMART** shows *Unknown* on the Status tab.
- **MariaDB and LXC storage** can be set on a NAS where they never ran.
