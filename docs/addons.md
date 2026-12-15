# Add-ons

EasyNAS is modular: the base image stays small, and optional functionality installs as
**add-ons** from the EasyNAS package repository — directly from the web UI.

## Installing

**Admin → Add-ons** lists everything available for your version with install/remove
buttons. Add-ons are ordinary signed packages; updates arrive together with EasyNAS
updates.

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
| `stg-iscsi` | iSCSI target |

### Media

| Add-on | Provides |
|---|---|
| `mm-dlna` | DLNA media server (minidlna) |
| `mm-jellyfin` | Jellyfin media server (from EasyNAS 2.1) |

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

It runs in a container, as a user of its own. It has its own accounts, and its
address is plain HTTP, so use it on your own network. A graphics chip that can
convert video is passed on to it; turn it on in Jellyfin under *Dashboard →
Playback*. Updating EasyNAS does not update Jellyfin: its page has a button for
that. Problems are logged in `/var/log/easynas/jellyfin.log` and in
`journalctl -u easynas-jellyfin`.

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
another place later moves them there. The file system, and a volume you pick,
must belong to root and not be writable by others, as a new one is; if it isn't,
the page says how to fix it.

**iSCSI** keeps each target's disk file on a volume. When you add a target you
choose either a file system, where it makes a volume of its own, `iscsi` (from
EasyNAS 2.1.1), or one of your volumes. The same rule applies: the file system,
and a volume you pick, must belong to root and not be writable by others.

**phpMyAdmin** runs apart from the web interface, over HTTPS on port 8443, and
is off until you turn it on. Sign in with a MariaDB account (`root`, with the
password set on the MariaDB page). Its page has its own update button:
phpMyAdmin, its web server and PHP are openSUSE's packages, which updating
EasyNAS alone does not update.

### Languages

The web UI is English by default; language packs add translations:

| Add-on | Language |
|---|---|
| `lang-german` | Deutsch |
| `lang-polish` | Polski |
| `lang-portuguese` | Português (BR) |
| `lang-chinese` | 简体中文 |

After installing a language pack, select the language in **Admin → Settings**.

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
   containers page moves them all to another volume (stop them first). The
   volume must belong to root, with no one else allowed to write: on the
   Volumes page, owner `root`, user *read & write*, group and others *read
   only* or *deny*. Use a volume just for containers; shares on it would be
   read only.
3. Downloading takes a few minutes; the list shows it as *Creating...* and
   updates by itself.

Then start it, open a **terminal** into it (a root shell in a new tab, over
the web interface's own connection; the browser loads the terminal from
cdn.jsdelivr.net), turn **Start at boot** on, or delete it. Problems are
logged in `/var/log/easynas/lxc.log`.

<!-- TODO: keep this list generated/synced with the repository -->
