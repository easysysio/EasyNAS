# EasyNAS 2.2.2

Alerts and messages: a bell on every page, and email.

## New

- **The bell:** alerts and messages at the top of every page, for administrators. A red number means an alert. Clear them one by one or all at once.
- **Alerts:** a check that found errors it could not repair, a missing disk, disk errors, a disk wearing or failing, a file system 90% full, a failed cloud backup.
- **Messages:** a check or a cloud backup that finished, a missing disk back, updates available.
- **Email:** Settings > Notifications sends alerts, and messages if you tick them, through your mail server (Gmail with an app password, for one), with a test button.
- **For add-ons:** `notify.pl add` and `notify()` post an alert or a message.
- **Factory reset:** also clears the alerts, messages and email settings.

## Fixed

- **Dashboard:** Cloud Backup's status could not be read: its helper made `/var/lib/easynas` readable by root only.
