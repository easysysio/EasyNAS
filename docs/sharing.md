# Sharing

Sharing protocols expose your volumes to the network. NFS, Samba, and SSH ship with the
base image; more protocols install as [add-ons](addons.md).

## Shared folders

From EasyNAS 2.4, **Sharing → Shared folders** does it all in one form: it
makes the volume, sets who can open it and shares it.

1. **New shared folder**: give it a name and choose the file system.
2. **Who can open it**: everyone, everyone to read and some to change, or only
   the people and groups you choose. Domain users you added on the Users page
   can be chosen too.
3. **How people reach it**: Windows and Mac (Samba), with Time Machine if you
   like, and Linux (NFS). A service that is off is turned on.
4. **Create shared folder.** Its page then shows the address to use on each
   kind of computer.

A person's own setting comes before their groups': **No access** keeps someone
out even when one of their groups is let in. The list is kept on the volume
itself, so Samba, the file manager, SSH and FTP all follow it, and new files
get it too. **NFS is different**: it asks for no password and trusts the user
numbers the client computer sends.

While the domain can't be reached, its users show as a number on that page. From
EasyNAS 2.4.4 they stay on the list when you save. To take them off, tick **Take
them off the list**.

**Read only** covers the files that are there already, whoever made them: they
are given to the NAS's administrator (root) when you save the list. Someone you
take out of a group that may change files keeps write access to the ones they
made themselves until you save a change to the folder's list.

A folder where an app keeps its files (containers, MariaDB, Jellyfin, iSCSI
disks) says so, and who can open it can't be changed there: the app needs its own
permissions on them.

This page takes the place of **Storage → Volume**: a shared folder *is* a
volume, and every volume you made before is on the page. It keeps its owner and
permissions until you choose who can open it. A folder's own page also has:

- **Snapshots**: how many to keep, take one now, get files back, roll back (see
  [Storage](storage.md#scheduled-snapshots)).
- **Size limit**, when the file system has quotas on.
- **Advanced: owner and permissions**, for the few folders that need them.

**DLNA and TFTP** ask nobody for a password. They can show what is in a folder
set to **Everyone** or **Everyone can read**, and anyone on the network can then
read it through them. TFTP doesn't take uploads into such a folder.

**Only administrators** makes a private folder, which isn't shared. It is what
MariaDB, containers and iSCSI ask for: whoever can write in their folder could
swap their files.

## NFS

For Linux/UNIX clients.

1. **Sharing → NFS** — enable the service with the toggle.
2. **Add share**: choose a volume and permissions (read-only / read-write).
3. Mount on a client:
   ```bash
   sudo mount -t nfs <nas-ip>:/mnt/<pool>/<volume> /mnt/nas
   ```

Shares are exported to all hosts (`*`) with `sync,no_subtree_check`.
<!-- TODO: per-host export rules -->

## Samba (SMB)

For Windows, macOS, and mixed networks.

<!-- TODO: full Samba page after the module port: enable, add share, guest vs user access,
     Windows/macOS connect walkthrough -->

User accounts created in EasyNAS automatically get Samba credentials. From
EasyNAS 2.3 the NAS can also join a Windows domain, so people use their domain
account: see [Active Directory](active-directory.md).

**Time Machine (Mac backups).** From EasyNAS 2.2, a share can be a Time
Machine destination: tick **Time Machine (Mac backups)** on the share's form.
On the Mac, connect to the share once in Finder (**Go → Connect to Server**,
`smb://<NAS name>/<share>`), then choose it under **Time Machine** in System
Settings. A size limit on the volume (see [Storage](storage.md)) keeps the
backups from filling the disk: Time Machine sees the limit as the disk's size
and deletes its oldest backups when it is full. A Time Machine share has no
recycle bin, since Time Machine deletes its own old backups.

## SSH / SFTP

**Sharing → SSH** — toggle the dedicated EasyNAS SSH service on/off. Users can then reach
their volumes over SFTP.

## File manager (web)

The **File Manager** add-on (`fs-files`) puts the volumes in the browser: browse,
download, upload, copy, move, rename and delete, with no client to set up.

- **Admin → Add-ons**, install *File Manager*. It appears under **Sharing**.
- NAS users sign in at the same address as the administrator, with the account
  created under **Admin → Users**. They see the file manager and their own
  profile, and nothing else.
- A user changes their own password in their **User Profile**, under the user
  icon at the top right, giving the current one first. It is their
  password for the file shares too (Samba, SSH, FTP).
- Everything runs as the signed-in Linux account, so a user can do exactly what
  they could over Samba or SSH: ownership and permission bits decide, and
  membership of a share's group is what gives access to it.
- Pools and volumes themselves are read-only here — create and remove those
  under **Storage**. Files and folders inside a volume are fair game.
- EasyNAS's own folders, such as `.easynas` and `.easynas-snapshots`, aren't
  shown (from EasyNAS 2.4.2).
- Uploads are sent in pieces, so there is no size limit, and a file only
  appears under its name once it has arrived completely.
- **Upload folder** (or drag a folder onto the list) sends a whole folder tree.
  If files already exist you choose to replace or skip them, once for all of
  them if you like.
- **Download** on a folder, or on several selected items, gets one zip, built
  while it downloads, so there is no waiting and no size limit. Anything the
  account can't read is left out and listed in a note inside the zip.
- Click a picture or a text file to preview it; the arrow keys step through
  the others in the folder. Long text files show their first 256 KB.

!!! note "NAS accounts and the web interface"
    NAS accounts can sign in to the web interface without this add-on too, but
    then they only find their **User Profile**, to change their name and
    password.

## Other protocols (add-ons)

| Protocol | Add-on | Typical use |
|---|---|---|
| FTP | `fs-ftp` | legacy clients |
| TFTP | `fs-tftp` | network boot |
| rsync daemon | `fs-rsyncd` | backups/replication |
| iSCSI | `stg-iscsi` | block storage for hypervisors |
| DLNA | `mm-dlna` | media players/TVs |

See [Add-ons](addons.md) for installation.

### rsync

From EasyNAS 2.4.4, a share of the *RSyncd* add-on can ask for a password, and
use the access of a NAS user:

- **Ask for a password**: the user name to connect with is the name of the share.
  The password is only for this share, so don't use the password of a NAS user.
- **Uses the access of**: choose a NAS user who can open the folder. The files
  copied to it belong to that user. Without one, rsync can't open the folders made
  on the Shared folders page. This needs a password.

A share made before stays as it was. The list shows which ones have no password:
click the cog to set one.

To copy a folder to the share `backup`, from another computer:

```bash
rsync -av /home/me/photos/ rsync://backup@<nas-address>/backup/
```

rsync doesn't encrypt what it sends. Outside your own network, use it over SSH or
a VPN.
