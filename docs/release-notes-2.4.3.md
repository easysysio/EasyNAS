# EasyNAS 2.4.3

Safer changes to your disks, and add-ons that really move when you pick another folder.

## Changed

- **Adding a disk:** a disk that was used before can be added, after a warning that it will be erased. You can add several at once, and the balance starts by itself ([guide](https://easynas.org/storage/)).
- **Removing a disk or changing the RAID level:** refused, with the reason, when too few disks would be left or your files wouldn't fit.
- **Size of a file system:** shows about how much fits in files, with the size of all the disks below it.
- **Virtualization, MariaDB and Jellyfin:** choosing another folder moves them instead of leaving a copy behind. Turn them off first (for Virtualization, stop the containers). They move only if they fit.
- **Jellyfin** can also be moved to another folder on the same file system.
- **Download Station:** turn it off to change its folder. Unfinished downloads start again in the new one.
- **Web port:** the page follows to the new port, and a port that is already in use is refused.
- **Night mode** stays on when the web port changes.

## Fixed

- **Updates:** add-ons no longer fail to update when EasyNAS happens to be checking for updates at the same time. They wait for it.
- **Disks:** a disk that dropped out of a file system and came back is no longer offered as a free one.
- **Disk health:** a failed self-test is now noticed.
- **Cloud Backup:** an empty folder never replaces a backup that has files in it.
- **Cloud Backup:** a backup you remove and add again runs only when you ask for it.
- **Shared folders:** a folder that an add-on uses can't be deleted.
- **Sharing:** deleting one share no longer affects the ones after it.
- **File Manager:** closed ways for a user on the NAS to misuse what an administrator copies, moves or uploads.
- **Users:** a new account no longer gets groups left over from an old one with the same name.
