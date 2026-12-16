# EasyNAS 2.1.4

2.1.4 fixes two things on the Users page. Everything in the
[2.1.3 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.3),
the [2.1.2 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.2),
the [2.1.1 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.1)
and the [2.1.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.1.0)
applies too.

## Fixed

- **You can no longer lock yourself out.** An administrator signed in with a
  NAS account could delete that account, or untick its Administrator flag.
  Now your own account has no delete button, and its Administrator flag is
  shown ticked and can't be changed; the rest of its settings can. Other
  accounts are not affected.
- **An account that isn't a person** no longer shows on the Users page. While
  the DLNA add-on was running, the list showed `easynas-minidlna`, described
  as "Dynamic User": the account the system makes for the DLNA server each
  time it starts. Its group could also be picked as a volume's or a share's
  group. EasyNAS now counts as a person only an account numbered 1000 to
  60000, the numbers it gives the users it creates, everywhere it matters: the
  Users and Groups pages, the owner lists, signing in, and the file manager.
  Accounts you made in EasyNAS are not affected.

The language packs and the File Manager add-on show up as updates, with the
fixes. The other add-ons do too, because they carry the new version number.
