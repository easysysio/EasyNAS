# Storage

EasyNAS storage is built on **Btrfs**: pools span disks with a chosen RAID profile, and
**volumes** (Btrfs subvolumes) are the units you share, snapshot, and quota.

```
Disks  ──►  File System (Btrfs pool, RAID/compression)  ──►  Volumes  ──►  Shares
```

## Disks

**Storage → Disk** lists every drive with model, capacity, and status:

- **System** — the disk EasyNAS runs from (protected)
- **Used** — part of a filesystem
- **Free** — available for a new filesystem

Its health comes from the disk itself (SMART), read a minute after the NAS starts and
then every hour, without waking a disk that sleeps:

| Health | Meaning |
|---|---|
| Good | Nothing wrong was found |
| Wearing | It has had to move or give up sectors, or (NVMe) it had media errors. Some disks live long with a few; replace it if the number grows |
| Bad | It says it is failing, or its last self-test failed. Replace it soon |
| Unknown | It gives no report, as virtual disks and some USB adapters do |

*From EasyNAS 2.1*, every disk also tests itself once a week: a short self-test of about
two minutes, inside the disk, that doesn't slow the shares. Click a disk's health for the
counts, its last self-test, and the Btrfs error counters. A disk's health is part of the
health of the filesystem it belongs to.

**Format** erases the disk and every partition on it. The button is there only for a disk
nothing uses: not the system's, nor one of a mounted filesystem.

## File systems (pools)

**Storage → File System → Create**:

| Option | Choices | Notes |
|---|---|---|
| Disks | 1..n free disks | |
| RAID profile | JBOD (single), RAID 0, 1, 10, 5, 6 | RAID 5/6 require 3/4+ disks |
| Compression | none, fast (lzo), better (zlib) | transparent, per-pool |
| Mount options | read-write / read-only | |

Existing pools can be mounted/unmounted, renamed, grown by adding devices, and monitored
(usage, health, degraded-array warnings).

**Renaming** (Unmount it, then **Settings → Name**): from EasyNAS 2.4.4, its shares, snapshot
schedules, cloud backups and add-ons go on with the new name once it is mounted again. In
earlier versions they stay on the old name. Only Jellyfin's libraries have to be pointed to the new
folders, in Jellyfin.

**Two filesystems with one name**, for example after you connect a disk of another NAS: from
EasyNAS 2.4.4, the page asks for a new name for the one that isn't mounted, or for either when
neither is. Until then it can only be renamed or deleted.

From EasyNAS 2.4.3, the **Size** column shows about how much fits in files, with the size of
all the disks together below it: four 10 GB disks in RAID 5 are 30 GB for files and 40 GB of
disks. The disks can have different sizes. On the **Disks** tab, **Reserved** is the space
set aside on each disk, in large blocks that fill up later, so a disk can be fully reserved
while there is still room for files.

### RAID 5 and 6

Btrfs's developers still consider its RAID 5 and 6 unstable. Their parity has a *write
hole*: when the power is cut while writing, the files being written can be damaged, more
so while a disk is missing. A check (scrub) of such a pool is also slow. For data you
can't lose, choose RAID 1 or 10, use a UPS, and keep a backup.

To keep the risk to the files being written, EasyNAS keeps a RAID 5 or 6 pool's
**metadata**, where Btrfs keeps track of its files, in copies (from EasyNAS 2.1.1):
RAID 1 for RAID 5, and RAID 1C3 (three copies, so it survives two lost disks) for RAID 6.
The page shows the level of the data. A RAID 5 or 6 pool made before 2.1.1 has its
metadata at its own level: its **Status** tab says so, and **Move the metadata** moves
it, in the background. Only the metadata is moved, so it is quick.

### Health checks

*From EasyNAS 2.1.*

Disks can lose data without telling anyone. EasyNAS looks for it: a check (a Btrfs
scrub) reads everything on a filesystem and compares it with its checksums. Damaged
data that has a good copy (RAID 1, 10, 5 or 6) is repaired.

Every filesystem is checked **once a month**, starting at 2:00 at night, or when the NAS
is next on if it was off. It can take hours on big disks, and the filesystem can be used
meanwhile. While it runs, the filesystem's settings are locked; **Stop** ends it, and it
goes on from there the next night.

To choose another rhythm (every week, every month, every three months or never), or to
check straight away, click the filesystem on **Storage → File System** and open
**Health check**.

The result is part of the filesystem's health, on the File System page and the dashboard:

| Health | Meaning |
|---|---|
| Good | Nothing wrong was found |
| Disk errors | A disk gave errors, also when a check repaired them. See the disk's health on the Disk page |
| Damaged data | The last check found data it could not repair. **Health check** lists the files, if the system log named them. Delete them or restore them from a backup, then check again |
| Disk failing | A disk says it is failing (SMART), or its last self-test failed. Replace it soon |
| Disk wearing | A disk has had to move or give up sectors (SMART). Watch it; replace it if the number grows |
| Insufficient disks | Fewer disks than the RAID level should have |
| Degraded | A disk is missing. See [When a disk fails](#when-a-disk-fails) |
| Copies missing | All disks are back, but what was written while one was missing has one copy. Click **Restore the second copies** |

### When a disk fails

*From EasyNAS 2.1.*

With RAID 1, 10, 5 or 6, a filesystem survives a dead disk, and its files can be used
while you replace it.

**The NAS is on when the disk dies.** The filesystem stays mounted and its health turns to
*Disk errors* or *Degraded*. Go on at step 3.

**The NAS starts without the disk.** It waits a minute and a half for the disk, then
starts without that filesystem. Shares, databases and containers on it are off meanwhile;
everything else works. **Storage → File System** says which filesystem lacks a disk:

1. Shut down, check the disk's cables and power, and start again. Often that is all.
2. If the disk is dead, click **Mount without the missing disk**. What is on the
   filesystem is there again, and the services that keep their data on it start. EasyNAS
   never does this by itself: without its second disk, another failure can lose
   everything.
3. Put in a new disk, at least as big as the old one. Click the filesystem, open
   **Disks**, and click **Replace** next to the missing one. The data is copied to the new
   disk in the background.

**Go on without it** appears instead where enough disks are left for the RAID level, for
example with three disks in RAID 1. The data is then copied again among the others.

If the missing disk comes back after the filesystem was used without it, what was written
meanwhile has one copy. When the NAS starts with the disk back, it restores the second
copies by itself, in the background. If the disk comes back while the NAS runs, the health
is *Copies missing*: click **Restore the second copies**. The check that does it reports
the old copies it corrected; they don't mean the disk is failing.

If you connect a disk again after you replaced it, it has an old copy of what the new disk
has. *From EasyNAS 2.4.4,* **Mount** uses the new one and tells you which disk is the old one:
disconnect it, or click **Format** on it on the **Disks** page. When the NAS starts with it, the
filesystem is mounted too, and a notice on the bell names the disk. In earlier versions **Mount**
can fail then ("Failed Mounting Filesystem"): shut down, disconnect the old disk, and start
again.

With JBOD (single) or RAID 0 there are no second copies. The NAS still starts, but the
filesystem can't be used without the disk: restore it from a backup.

### Add a disk

Click the filesystem, open **Disks**, and click **Add Hard Disk**. Tick the disk, or several
to add them at once, and click **Erase and add**. Everything on those disks is erased.

A disk that dropped out of a filesystem while the NAS ran, and came back, is not free: it
still holds part of that filesystem's files. EasyNAS refuses to erase it, and says so:
restart the NAS, and it is used there again.

A balance then starts by itself. It spreads the data over all the disks, so that all of the
new space can be used, above all with RAID 5 or 6. It can take hours; the File System page
shows how far it is, and you can pause or stop it. A notice on the bell says when it has
finished or why it did not.

*Before EasyNAS 2.4.3:* add one disk at a time, and click **Balance** after the last one. A
disk that was in a RAID before may be refused: click **Format** on it first, on the Disk page.

### Remove a disk

Click the filesystem, open **Disks**, and click the **×** next to the disk. Its data is
moved to the other disks first, which can take hours. You can use your files meanwhile.
Don't unplug the disk before it has finished.

The other disks need room for that data, and there must be enough of them left for the RAID
level: at least 3 for RAID 5, and 4 for RAID 6 or RAID 10. With fewer, replace the disk
instead, or change the RAID level first. *From EasyNAS 2.4.3,* the page checks both before it
starts, and also whether your files fit when you change the RAID level. No balance is needed
afterwards: moving the data spreads it over them.

*From EasyNAS 2.3.4:* the File System page shows how far it is, and the filesystem's settings
are locked until it is done. A notice on the bell says when the disk is out, or why it could
not be removed. **Stop** ends it early: the disk then stays in the filesystem. If the NAS
restarts meanwhile, remove the disk again.

<!-- TODO: per-action walkthroughs -->

## Volumes

**Storage → Volume** manages subvolumes on a pool: create, delete, set the owner
(user/group), and take **snapshots**.

!!! note "From EasyNAS 2.4: Shared folders"
    There is no Volumes page any more. Every volume is a folder on **Sharing →
    Shared folders**, and what is described below (snapshots, size limits,
    owner and permissions) is on the folder's own page. See
    [Sharing](sharing.md#shared-folders). Nothing changes on the disks.

### Scheduled snapshots

From EasyNAS 2.2, a volume can take snapshots on a schedule. On its settings
page (the folder icon in the list), under **Snapshots**, tick **Take snapshots
on a schedule** and say how many to keep: hourly, daily and weekly (24, 14 and
8 are offered). Every hour, a snapshot is taken when one is due, and those no
longer kept are deleted: the newest of each of the last hours, days and weeks
you gave. 0 keeps none of that kind. A new volume can get its schedule when it
is made: the **Create volume** form has the same choices.

**Take a snapshot now**, under the schedule, takes one at once: before a big
change, say. A snapshot taken by hand is marked *by hand* in the list and stays
until you delete it: the schedule doesn't count it, or delete it. It works with
the schedule off too.

A snapshot keeps the volume as it was at that moment, read-only. It takes no
space at first; as files change or are deleted, it keeps their old contents,
so the space it holds grows. A snapshot is not a backup: it is on the same
disks. For that, see Cloud Backup (add-ons).

**Getting files back**

- **Windows**, on the volume's Samba share: right-click a file or folder,
  **Properties → Previous Versions**, then open, copy or restore an older
  version. Every share of the volume shows them; shares saved before 2.2 get
  this when snapshots are turned on.
- **Any other way:** the snapshot's **Copy to a new volume** makes a new volume,
  `<volume>-<date>-<time>`, with the files as they were. It takes no space until
  its files change. Share it, or copy what you need back, then delete it.
- **The whole volume:** the snapshot's **Roll back** puts the volume back as it
  was when the snapshot was taken. What it holds just before is kept first, as
  a snapshot taken by hand, so a rollback can be undone by rolling back to
  that one. Computers connected to the volume's Samba or NFS shares are
  disconnected for a moment. A volume something else is using, such as
  MariaDB's storage, Jellyfin's media or an iSCSI disk, isn't rolled back: the
  page names what uses it, to stop first. The volume keeps its size limit.

From EasyNAS 2.4, rolling back or copying a snapshot keeps who can open the
folder as it is *now*: someone you took off the list since doesn't get back in.

The files in a snapshot keep their owners and permissions: a user sees in it
what they could see in the volume when it was taken.

The snapshots are in `/mnt/<pool>/.easynas-snapshots/<volume>`, outside the
volume, so no one who can write in the volume can change them. Turning the
schedule off keeps the snapshots there; delete them on the same page. Deleting
a volume deletes its snapshots, and a factory reset turns every schedule off.

The camera in the volume list does the same as **Take a snapshot now**, without
leaving the list. (It used to make a writable copy as a new volume; for that,
take a snapshot and use its **Copy to a new volume**.)

### Size limits (quotas)

From EasyNAS 2.2, a volume can have a size limit. When it reaches it, nothing
more can be written to it. Limits need **quotas** on the file system: they
count the space each volume takes.

- **A file system made with EasyNAS 2.2 or later** has quotas on from the start.
- **An older one:** turn them on in **File System → settings → Quotas**. Files
  that are there already when quotas are turned on are **not counted**: a
  volume's count, and its limit, cover only what is written or changed from
  then on. A volume that holds 500 GB, with a limit of 100 GB set afterwards,
  can still take 100 GB more.

Then set the limit on the volume's settings page, under **Size limit**, in GB
or TB; empty means none. The page shows what is counted now, and the volume
list shows each limit as *counted of limit*. The **Size** column is what the
volume holds, counted or not.

The volume's Samba shares show the limit to Windows as the drive's size, and
what is left of it as its free space, so a copy too big for it is refused with
the right numbers. The free space shown is updated every minute.

What a volume's snapshots keep counts toward its limit: a file deleted from the
volume still takes space while a snapshot has it. A volume that is full because
of its snapshots gets space back when they are deleted, or when its schedule
keeps fewer.

Turning quotas off removes every limit. When they are turned on again, the
counting starts from zero, as for an older file system. EasyNAS uses Btrfs
*simple quotas*, which stay fast with many snapshots; the system disk's
quotas are left to the system. A file system with them can only be mounted
by Linux 6.7 or later: keep that in mind before moving its disks to another
machine.

!!! info "Where your data lives"
    Pools are mounted under `/mnt/<pool>` and volumes at `/mnt/<pool>/<volume>` — these
    are the paths sharing protocols export.
