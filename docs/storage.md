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

Its health comes from the disk itself (SMART): **Good**, **Bad**, or **Unknown** when it
gives no report, as virtual disks and some USB adapters do. Click it for the Btrfs error
counters.

**Format** erases the disk and every partition on it. The button is there only for a disk
nothing uses: not the system's, nor one of a mounted filesystem.

Disk health (SMART self-test results and Btrfs error counters) is surfaced on the dashboard.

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
| Insufficient disks | Fewer disks than the RAID level should have |
| Degraded | A disk is missing |

<!-- TODO: per-action walkthroughs -->

## Volumes

**Storage → Volume** manages subvolumes on a pool: create, delete, set the owner
(user/group), and take **snapshots**.

<!-- TODO: snapshot scheduling and restore flow -->

!!! info "Where your data lives"
    Pools are mounted under `/mnt/<pool>` and volumes at `/mnt/<pool>/<volume>` — these
    are the paths sharing protocols export.
