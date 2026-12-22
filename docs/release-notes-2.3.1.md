# EasyNAS 2.3.1

Two security fixes. We recommend this update to everyone, above all if your
NAS is in a Windows domain or you have removed the SSH or Samba add-on.

## Fixed

- **Samba shares made before 2.3.0** could come back open to everyone in the domain when their file system was mounted on a new or reinstalled NAS; they are now for the NAS's users only, and the update also corrects shares that already came back this way.
- **Removing the SSH, Samba, NFS, MariaDB or LXC add-on** now turns its service off; before, it went on running with no page to stop it.

If you removed one of these add-ons before this update, install it again and
then remove it: that turns its service off. Your data and settings stay.
