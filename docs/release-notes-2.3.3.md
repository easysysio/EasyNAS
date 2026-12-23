# EasyNAS 2.3.3

Fixes for deleting a file system that an add-on still uses.

## New

- **Virtualization:** detach the containers' volume when there are no containers left, so that it and its file system can be deleted.

## Fixed

- **Deleting a file system** says which add-on still uses it, and stops before anything is unmounted.
- **Virtualization:** containers are no longer moved while the file system they are on isn't mounted. Nothing was copied, and the list came up empty.
- **MariaDB:** the same for databases.
