# EasyNAS 2.4.4

A safer EasyNAS: passwords, access to shared folders, backups and disks.

## Changed

- **Passwords:** a new password signs the account out everywhere else.
- **Rsync:** a share can ask for a password, and new ones do unless you turn it off. Shares without one are marked.
- **Renaming a file system:** its shares, snapshot schedules, cloud backups and add-ons go on with the new name ([guide](https://easynas.org/storage/)).
- **Two file systems with one name:** both are shown, and EasyNAS asks for a new name for one of them.
- **Jellyfin:** a tag on its icon says when there is an update, and the update button works only then.

## Fixed

- **Shared folders:** domain users stay on a folder's list when it is saved while the domain can't be reached.
- **Rsync** can use folders made on the Shared folders page, with the access of a NAS user you choose.
- **File Manager:** files moved or copied to another shared folder can be opened by everyone on that folder's list.
- **File Manager:** two uploads with the same name no longer mix.
- **Cloud Backup:** restoring the latest copy is complete even when the last backup was cut short.
- **Mounting:** the old copy of a disk you replaced no longer keeps a file system off. A notice names the disk.
- **Users:** a NAS user can't be named *admin*, the web administrator's name. An existing one can be deleted.
- **Passwords** with letters like é or ש work everywhere. Older ones still work.
- **SFTP** no longer depends on a program that may be missing.
