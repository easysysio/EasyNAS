# EasyNAS 2.3.4

Removing a disk from a file system shows how far it is.

## Fixed

- **Removing a disk** shows its progress on the File System page, locks the file system's settings until it is done, and can be stopped.
- **Notifications:** a message when the disk is out, and an alert when it could not be removed.
- **A disk that can't be removed,** because too few would be left, is refused at once instead of failing without a word.
