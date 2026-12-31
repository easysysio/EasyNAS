# Add-ons

EasyNAS is modular: the base image stays small, and optional functionality installs as
**add-ons** from the EasyNAS package repository — directly from the web UI.

## Installing

**Admin → Add-ons** lists everything available for your version with install/remove
buttons. Add-ons are ordinary signed packages; updates arrive together with EasyNAS
updates.

Removing an add-on also turns its service off: removing SSH ends SSH sign-in, and
removing Samba stops the shares. Your data stays.

<!-- TODO: screenshot; note about restarting the web service after install -->

## Available add-ons

### Sharing protocols

| Add-on | Provides |
|---|---|
| `fs-samba` | SMB shares for Windows, macOS and Linux (Samba) |
| `fs-nfs` | NFS exports |
| `fs-files` | Web file manager — NAS users sign in with their own account |
| `fs-ssh` | SSH server (OpenSSH) |
| `fs-ftp` | FTP server (pure-ftpd) |
| `fs-tftp` | TFTP server |
| `fs-rsyncd` | rsync daemon |

### Storage

| Add-on | Provides |
|---|---|
| `stg-iscsi` | iSCSI target |
| `stg-cloudbackup` | Volumes backed up to Google Drive, Box or Dropbox (from EasyNAS 2.2) |

**Cloud Backup** (from EasyNAS 2.2) copies volumes to a cloud account, one way:
the cloud copy follows the NAS, and nothing in the cloud ever changes the NAS
except a restore you start. On its page:

1. **Connect** an account: Google Drive, Box or Dropbox. *Open the sign-in
   page*, sign in and allow EasyNAS access. Your browser then shows an error
   page, because it is sent to `127.0.0.1` (your own computer, not the NAS):
   that is expected. Copy the whole address from the browser's address bar,
   paste it into the EasyNAS page and *Finish connecting*. Google Drive gives
   EasyNAS access only to the files it makes itself.
2. **Add a backup**: a volume, the account, when (every day or every week at an
   hour you pick, or only when you ask), how many days to keep older versions,
   and an upload limit if you want one.
3. **Back up now** makes the first copy right away. A first backup can take
   hours or days; Google Drive takes at most about 750 GB a day, and the next
   backup continues where the last one stopped.

In the account, each volume is in `EasyNAS/<the NAS's name>/<file system>/<volume>`:
`current` holds the volume as it was at the last backup, and `versions/<date>`
the files that backup changed or deleted, as they were before. Versions older
than the days you chose are removed (0 keeps them for ever). Each backup is
taken from a snapshot of the volume, so it is one moment in time.

**Encryption** is optional, per backup. Files and their names are encrypted on
the NAS before they are uploaded, so the provider cannot read them. Without the
password nobody can read the backup, EasyNAS included: write it down and keep
it away from the NAS. It is rclone's encryption, with the password and no
second password (salt), so the backup can also be read on any computer with
rclone.

**Restore** puts a backup, or the files of one of its older versions, into a
new volume next to the original, `<volume>-restored-<date>`, with the original
volume's owner and permissions. Nothing on the NAS is overwritten: copy what
you need, then delete the new volume.

**After a new installation**, connect the same account and add the backup
again, with the same password if it was encrypted. From EasyNAS 2.4.3, when
the account has an earlier backup of that folder, the new one runs only when
you ask, so you can **Restore** first; then choose its schedule with *Edit*.
An empty folder is never backed up over a copy that has files in it.

If a backup fails, the page and the Dashboard say so, with the reason; each
backup has a log of its last run. A backup that was cut short because the NAS
restarted shows as *Interrupted*; the next one continues where it stopped, as
files already in the cloud are not sent again. From EasyNAS 2.4.4, a **Restore** of the
latest copy is complete after such a backup too: files it had set aside and not sent
again yet come back as they were before it. Removing a backup or an account leaves the
copies in the cloud; to withdraw EasyNAS's access completely, also remove it in
the account's settings with the provider. A factory reset removes the accounts
and backups from EasyNAS, not from the cloud.

If the provider refuses the sign-in (for example Google says the app has
reached its sign-in limit), use *Advanced: connect with your own app key*:
create a *Desktop app* client with the provider (for Google: in the Google
Cloud console, with the Google Drive API enabled) and enter its ID and secret.

### Media

| Add-on | Provides |
|---|---|
| `mm-dlna` | DLNA media server (minidlna) |
| `mm-jellyfin` | Jellyfin media server (from EasyNAS 2.1) |
| `mm-download` | Download Station: links, torrents and magnet links (from EasyNAS 2.3) |

**Jellyfin** (from EasyNAS 2.1) shows your films, series, music and photos in
the browser and in Jellyfin's apps for TVs and phones. On its page:

1. Pick the **file system to keep it on**, if you have more than one. EasyNAS
   makes a volume there, `jellyfin`, for its library and the program itself
   (about 2 GB). Your own volumes stay as they are.
2. Tick the **volumes with media**. Jellyfin can only read them, and only what
   everyone, or the volume's group, may read.
3. **Download and turn on**, which takes a few minutes.
4. **Open Jellyfin** (`http://<the NAS>:8096`) right away and create its
   administrator account: until you do, anyone on your network can. When it
   asks for your media, your volumes are in `/media`.

You can **Move** it to another file system, or to one of your folders, later, with
its library. It must be off for that, and fit there: the program is downloaded again,
which takes a few GB more for a while. If the move fails, it stays where it was.

It runs in a container, as a user of its own. It has its own accounts, and its
address is plain HTTP, so use it on your own network. A graphics chip that can
convert video is passed on to it; turn it on in Jellyfin under *Dashboard →
Playback*. Updating EasyNAS does not update Jellyfin: its page has a button for
that. From EasyNAS 2.4.4, the NAS looks for a newer Jellyfin every 6 hours, and
its icon gets a tag when there is one. Problems are logged in `/var/log/easynas/jellyfin.log` and in
`journalctl -u easynas-jellyfin`.

**Download Station** (from EasyNAS 2.3) downloads to a volume on the NAS, with
the browser closed: links (http, https, FTP), torrents and magnet links. It
uses aria2.

1. In **Settings**, pick the **volume to download to**. It must be writable by
   its group, as the Volumes page makes new volumes (group `users`, read and
   write). What is downloaded belongs to that group, so the NAS's users can
   move and delete it over Samba and the other shares. To change the volume
   later, turn Download Station off first: unfinished downloads then start
   again in the new one, and what is already downloaded stays where it is.
2. Turn it on with the switch at the top of its page.
3. Paste links, one a line, or pick a `.torrent` file, and **Add**. The list
   shows each download's progress, speed and time left; pause, resume or
   remove it there. Removing one takes it off the list; what was downloaded
   stays.

Settings also has how many download at once, speed limits, how long torrents
are shared once done (the share ratio; 0 stops when done) and the port for
torrents. Forwarding that port (TCP and UDP) on your router to the NAS makes
torrents faster; they work without it.

When a download finishes, a message comes on the bell (and by email, if
messages are emailed: Settings > Notifications); when one fails, an alert
comes, which is always emailed. It runs as a user of its
own and can write only in its volume. Problems are logged in
`/var/log/easynas/download.log` and in `journalctl -u easynas-download`.

### Services

| Add-on | Provides |
|---|---|
| `srv-lxc` | Linux containers with web terminal |
| `srv-mariadb` | MariaDB database server |
| `srv-phpmyadmin` | phpMyAdmin, to manage the MariaDB databases in the browser |
| `srv-radius` | FreeRADIUS server |

**MariaDB** keeps its databases on a volume. On its **Storage** tab you choose
either a file system, where it makes a volume of its own, `mariadb` (from
EasyNAS 2.1.1), or one of your volumes. It starts once they have one. Choosing
another place later moves them there. MariaDB must be off for that, and they
must fit; if the move fails, they stay where they were. The file system, and a volume you pick,
must belong to root and not be writable by others, as a new one is; if it isn't,
the page says how to fix it. From EasyNAS 2.2, a new `mariadb` volume is made
without copy-on-write, as openSUSE does for its own databases: Btrfs then writes
changes in place, which keeps database files fast (InnoDB checks its pages
itself). A volume made before stays as it is.

**iSCSI** keeps each target's disk file on a volume. When you add a target you
choose either a file system, where it makes a volume of its own, `iscsi` (from
EasyNAS 2.1.1), or one of your volumes. The same rule applies: the file system,
and a volume you pick, must belong to root and not be writable by others.
From EasyNAS 2.2 you can tick **No copy-on-write** for a new target: faster
for virtual machine disks, which are rewritten in place all the time, but Btrfs
then no longer checks that file for damage nor repairs it from a second copy,
and does not compress it.

**phpMyAdmin** runs apart from the web interface, over HTTPS on port 8443, and
is off until you turn it on. Sign in with a MariaDB account (`root`, with the
password set on the MariaDB page). Its page has its own update button:
phpMyAdmin, its web server and PHP are openSUSE's packages, which updating
EasyNAS alone does not update.

### Utilities

| Add-on | Provides |
|---|---|
| `srv-antivirus` | Antivirus: looks for malware in the shared folders with ClamAV (from EasyNAS 2.4.2) |

**Antivirus** (from EasyNAS 2.4.2) looks for known malware in the shared folders
with [ClamAV](https://www.clamav.net). It scans when you press **Scan now**, or
every day or week at an hour you choose in its **Settings**, where you can also
pick the folders. ClamAV's servers provide the virus signatures: the NAS
downloads them itself, once a day and before a scan.

It only reports what it finds: on its page, in the bell, and by email if you
set that up. Then you decide about each file:

- **Move to quarantine** takes it out of its folder, to where nobody can open
  it (`.easynas-quarantine` on the same file system). On the **Quarantine** tab
  you can **Restore** it to its folder, or **Delete** it for good.
- **Not malware** stops reporting that file, until it changes. Scanners are
  sometimes wrong about a file.

Good to know:

- **Memory:** ClamAV needs about 1.5 GB of free memory, only while it scans. A
  scan does not start with less, so a NAS with 1 or 2 GB is too small for it.
- **Processor:** a scan uses at most half of it, and less when something else
  needs it. A scan of a large NAS takes many hours.
- **What is not scanned:** files larger than 100 MB, snapshots, and what ClamAV
  cannot open, such as archives with a password. The page says how many files
  were too large or could not be read.
- **It is one layer, not all of it:** files are checked during a scan, not when
  they are saved, and no scanner knows all malware. Keep backups, snapshots
  and the protection on your computers.
- Removing the add-on, or a factory reset, leaves the files in quarantine
  where they are.

Its log is `/var/log/easynas/antivirus.log`.

### Languages

The web interface is in English. From EasyNAS 2.3.0 there are no language
packs: use your browser's translation instead (in Chrome and Edge, right-click
the page and choose **Translate**; Firefox and Safari have it in the address
bar). Firefox and Safari translate on your computer; Chrome sends the page's
text to Google, and Edge to Microsoft. Updating to 2.3.0 removes the language
packs installed before.

## Containers (LXC)

**Services → Virtualization** runs Linux containers: a whole Linux system
(Debian, Ubuntu, Alpine, openSUSE and more) sharing the NAS's kernel.

1. **Create new System**: name it, pick an image (downloaded from
   images.linuxcontainers.org for your machine), and pick the network:
    - **Private**: an address on a network inside the NAS (10.0.3.x). It
      reaches the internet; other devices can't reach it.
    - **Your network**: its own address from your router. Other devices can
      reach it, but the NAS itself can't.
2. The first time, also pick the **volume** containers are kept on (create
   one on the Volumes page if there is none). Every container goes there, so
   they survive firmware updates, which wipe the system disk; *Change* on the
   containers page moves them all to another volume. All of them
   must be stopped, and fit there; if the move fails, they stay where they
   were. The
   volume must belong to root, with no one else allowed to write: on the
   Volumes page, owner `root`, user *read & write*, group and others *read
   only* or *deny*. Use a volume just for containers; shares on it would be
   read only.
   From EasyNAS 2.3.3, *Change* also has **Detach**, shown while there are no
   containers: the volume is then free to be deleted, with its file system.
   From 2.3.4, deleting the file system does this by itself.
3. Downloading takes a few minutes; the list shows it as *Creating...* and
   updates by itself.

Then start it, open a **terminal** into it (a root shell in a new tab, over
the web interface's own connection; the browser loads the terminal from
cdn.jsdelivr.net), turn **Start at boot** on, or delete it. Problems are
logged in `/var/log/easynas/lxc.log`.

<!-- TODO: keep this list generated/synced with the repository -->
