# EasyNAS 2.4.0

A new look, a Home page you arrange yourself, and shared folders in one simple
form. Also includes everything in 2.3.1 to 2.3.4.

## Read this before you update

- **The menu has moved** to the bottom of the page: click a group to see what is installed in it.
- **The Volumes page is now Shared folders,** under Sharing. Your volumes are all there, with the owner and permissions they had.
- **Every NAS user can now sign in** to the web interface, also without the File Manager add-on. They only see their own profile, where they change their name and password.
- **TFTP asks for no password,** and it can now read a folder that is open to all the NAS's users. If you use TFTP, check which folder it serves.

## New

- **New look** for every page, by day and by night, on a computer and on a phone.
- **Search:** find a page or an app by its name or by everyday words, with the box at the top or Ctrl+K.
- **Home** takes the place of the Dashboard: it says whether everything is working, or what is wrong and where to fix it.
- **Widgets:** storage, processor, memory, network, shared folders, containers, downloads, cloud backups and more. **Edit Home** chooses and moves them, for each administrator.
- **Favourite apps:** put the ones you use most on Home.
- **Shared folders:** one form makes a folder, chooses who can open it, and shares it with Windows, Mac and Linux ([guide](https://easynas.org/sharing/#shared-folders)).
- **Who can open a folder:** everyone, everyone to read only, or the people and groups you pick. Samba, SSH, FTP and the file manager all follow it; NFS doesn't.
- **Background picture:** choose one of four in Settings.
- **Balance now:** a button after you add a disk, and a message on the bell when a balance ends or fails.
- **Network:** a connection's page shows its speed, addresses, errors and live traffic.
- **Register your NAS** for free at [my.easynas.org](https://my.easynas.org), from About. Everything works the same without it ([guide](https://easynas.org/administration/#registering-your-nas)).

## Changed

- **Statistics** use a random ID in place of the hardware's, and your NAS no longer asks ifconfig.io for its internet address. You can turn them off in Settings ([what is sent](https://easynas.org/privacy/#easynas-statistics)).
- **LXC** is now called Virtualization.
- **Cloud Backup** has its own group in the menu, Backup.
- **Snapshots:** rolling back or copying one keeps who can open the folder as it is now.
- **DLNA and TFTP** can read folders that are open to all the NAS's users, and say so when they can't read one.
- **Service pages,** such as Samba and NFS, have their on/off switch at the top right.

## Fixed

- **A new folder** whose permissions can't be set is deleted again; before, it stayed readable by every account, with a message that all went well.
- **Updates:** the list of available updates is no longer emptied when the check fails.
- **Updates:** the bell also tells you about a new version when the number of updates stays the same.
- **Updating from the console** restarts the web interface, which went on running the old add-ons.
- **SSH:** new settings from an update are used at once.
- **Notifications:** saving their settings stays on that tab.
