# EasyNAS 2.2.0

Snapshots, size limits, and backup to the cloud. Also includes everything in
2.1.2, 2.1.3 and 2.1.4.

## Read this before you update

- **2.3.0 will be English only:** the other language packs will be removed; use your browser's translation.
- **Snapshots take space:** deleted files free their space only when the last snapshot holding them is gone.
- **Size limits on older file systems** must be turned on (file system settings, **Quotas**) and count only new data.
- **The Create Snapshot form is gone:** the camera takes a snapshot at once; use **Copy to a new volume** for a writable copy.

## New

- **Scheduled snapshots:** hourly, daily and weekly per volume, or one now with the camera.
- **Previous Versions:** Windows shows a volume's snapshots on its Samba shares.
- **Roll back:** put a volume back to a snapshot, and undo it if needed.
- **Size limits:** a volume can have a limit, which Windows sees as the drive's size.
- **Cloud Backup** (add-on): back up volumes to Google Drive, Box or Dropbox, with older versions and optional encryption.
- **Time Machine:** a Samba share can be a Mac backup destination.
- **No copy-on-write** for MariaDB's new volume and, when asked, for iSCSI disks.

## Fixed

- **iSCSI:** a target in use is now deleted at once.
- **iSCSI:** adding a target with the service off now says so.
