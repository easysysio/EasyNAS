# Alerts and messages (notifications)

Internal notes (not published). The user's side is in administration.md,
"Alerts and messages".

## What there is

- **The bell**, at the top of every page, for administrators only
  (`templates/layouts/default.html.ep`). It lists the notices newest first,
  with a red number when one of them is an alert and a blue one for messages
  only. Each can be cleared, or all at once (`POST /notifications`,
  `notifications.pm`).
- **Email**, set on Settings > Notifications (`settings.pm`, `notify.conf`).
  Alerts are always emailed once an address is set; messages only when
  *Email messages too* is ticked.
- **`startup/notify.pl`**, which does both: it writes the notice and sends the
  email.

Two kinds:

| level     | for                                    | emailed            |
|-----------|----------------------------------------|--------------------|
| `alert`   | something is wrong and needs the admin | yes                |
| `message` | something finished, or worth knowing   | when asked for     |

## Posting one from an add-on

From the root side (a helper, a timer, a job), or from any shell:

```bash
/easynas/startup/notify.pl add alert|message <key> "<title>" ["<text>"]
```

From an add-on's page (Perl, as the web interface's `easynas` user):

```perl
notify('message', 'jellyfin.scan', 'The library scan finished', '1,204 films');
notify('alert', 'mariadb.backup', 'The database backup failed', $why);
```

`notify()` (`easynas.pm`) starts `notify.pl add` and does not wait for it
(an email can take up to 20 seconds), so the page is not held up. It returns
1 when it was started, 0 when what it was given is not right.

Both work as root and as `easynas`: the notices directory is
`root:easynas 0770`, and `notify.conf` is the web interface's.

**The key** names what the notice is about: `<add-on>.<what>`, such as
`jellyfin.scan`, or `cloudbackup.<job>` for one per job. Letters, digits and
`._:-`, at most 80. A notice not yet cleared is replaced by a newer one with
the same key, so a job that fails every night does not fill the bell; once
cleared, the next one is shown (and emailed) again.

**The title** is one short sentence that stands on its own, in the email's
subject too: "The cloud backup of data/docs failed", not "Error". **The
text** says more: why, and where to go ("See the Cloud Backup page"). Both
are one line (line breaks become spaces) of at most 1000 characters, plain
text (the bell shows it as text, never as HTML).

**Which one:** an alert only when the administrator has to do something.
A job that went as planned is a message, or nothing: a message every five
minutes teaches people to ignore the bell.

## Or let notify.pl watch

For state a job already leaves in a file, `notify.pl watch`
(`easynas-notify.timer`, every 5 minutes, as root) can look at it and post
what changed since its last look, with nothing added to the job. It keeps
what it saw in `/var/lib/easynas/notify.state`; the first time, it only takes
note (nothing old is posted as new). What it watches now:

| what                                    | where it reads it                       | posts   |
|-----------------------------------------|-----------------------------------------|---------|
| a check (scrub) finished                | `/etc/easynas/checks/<uuid>.last`       | message, or alert if it could not repair |
| a file system without a disk, and back  | `/etc/easynas/checks/<uuid>.degraded`   | alert, then message |
| disk errors btrfs counted               | `btrfs device stats` per file system    | alert when the count goes up |
| nearly full                             | `findmnt` size and free space           | alert at 90%, again only after it was below 85% |
| a disk wearing or failing               | `/run/easynas-smart/<disk>`             | alert when it gets worse |
| a cloud backup ended                    | `/var/lib/easynas/cloudbackup/<job>.status` | message, or alert if it failed |
| updates to install                      | `/etc/easynas/addons/easynas.updates`   | message when a package, or a new version of one, was not there the last time |
| a download finished or failed           | Download Station's aria2, on 127.0.0.1:6800 (with `/etc/easynas/download.secret`) | message, or alert if it failed |

A new check goes in `watch` in `notify.pl`, with its test in `t/notify.t`.

## Where things are

- `/var/lib/easynas/notices/<time>-<hex>.notice` (`root:easynas 0770`, files
  0640): `time=`, `level=`, `key=`, `title=`, `text=`. Clearing deletes the
  file. `/var/lib/easynas` is 0755 (the core package owns it): Cloud Backup
  made it 0700 before 2.2.2, which hid the notices from the web interface.
- `/etc/easynas/notify.conf` (the web interface's, 0600): `to`, `from`,
  `server`, `port`, `security` (`starttls`, `ssl`, `none`), `user`,
  `password`, `messages`. The password is never sent back to the page.
- Email goes out through `Net::SMTP` (core Perl, with `IO::Socket::SSL`),
  signing in with `AUTH PLAIN`, else `AUTH LOGIN`: nothing more to install.
  `notify.pl mail-test` is the Settings page's test button.
- A factory reset removes the notices, `notify.state` and `notify.conf`.

## Later

- Push services (ntfy, Telegram) beside email.
- In 2.4.0's Dashboard: a widget with the latest notices.
