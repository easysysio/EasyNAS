# EasyNAS 2.3.4

Removing a disk shows its progress, and deleting a file system takes one step less.

## Fixed

- **Removing a disk** shows its progress on the File System page, locks the file system's settings until it is done, and can be stopped.
- **Notifications:** a message when the disk is out, and an alert when it could not be removed.
- **A disk that can't be removed,** because too few would be left, is refused at once instead of failing without a word.
- **While something runs on a file system,** links on its progress page work again: the page's own refresh could cancel your click.
- **Deleting a file system** detaches the containers' folder by itself when there are no containers left.
