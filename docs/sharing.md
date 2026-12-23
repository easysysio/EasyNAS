# Sharing

Sharing protocols expose your volumes to the network. NFS, Samba, and SSH ship with the
base image; more protocols install as [add-ons](addons.md).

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
