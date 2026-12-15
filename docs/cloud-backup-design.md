# Cloud Backup add-on (2.2.0)

Back up volumes to Google Drive, Box or Dropbox, with older versions kept and
optional encryption. Decided with the user on 2026-12-15: in 2.2.0, all three
providers from the start, encryption optional.

## 1. What it does

- **A job** backs up one volume to one cloud account, daily or weekly at an
  hour the admin picks, or when asked ("Back up now").
- **One way only.** The cloud copy follows the NAS; nothing in the cloud ever
  changes the NAS except a restore the admin starts. A two-way sync would carry
  a deletion, or files encrypted by ransomware, into the backup too.
- **Versions.** A file changed or deleted on the NAS is moved in the cloud into
  a dated folder instead of being lost, and removed after a number of days the
  admin sets (30 by default; 0 keeps them forever).
- **Encryption (optional, per job).** Names and contents are encrypted on the
  NAS before upload (rclone crypt), so the provider sees only scrambled names.
  The page says plainly: without the password, the backup can't be read, by
  anyone, EasyNAS included.
- **Restore** a volume, or a dated version of it, into a new folder in a volume
  (`restored-<date>`), never over files that are there.
- **Status** per job: last run, result, how much, next run; a failed job shows
  on the Dashboard. A log per job.
- **Bandwidth limit** for uploads (optional).

## 2. Underneath: rclone

rclone is in openSUSE Tumbleweed (package `rclone`), so this is a native
add-on (`easynas-srv-cloudbackup`), like MariaDB, not a container. It speaks
all three providers, and about 70 more for later (OneDrive, S3, B2).

Cloud layout, per job:

    <remote>:EasyNAS/<hostname>/<filesystem>/<volume>/current/...
    <remote>:EasyNAS/<hostname>/<filesystem>/<volume>/versions/<YYYY-MM-DD_HHMM>/...

A run:

1. Take a read-only btrfs snapshot of the volume, so the backup is one moment
   in time rather than files caught half-written.
2. `rclone sync <snapshot> <remote>:.../current --backup-dir <remote>:.../versions/<now>`
   with `--bwlimit` when set.
3. Delete versions older than the days kept (`rclone delete --min-age`,
   then `rclone rmdirs`).
4. Remove the snapshot; write the status.

With encryption, `<remote>` is a crypt remote over the provider's remote
(`password` and `password2` from `rclone obscure`), so the same commands work.

## 3. Signing in (the risky part; see tools/cloud-auth-spike.sh)

Google, Box and Dropbox use OAuth: the account owner approves access in a
browser, which is sent back to `http://127.0.0.1:53682/`. With rclone's own
app keys the redirect address can't be changed, and the browser isn't on the
NAS. So:

1. The NAS runs `rclone authorize <provider> <options>`, which listens on
   127.0.0.1:53682 on the NAS (in its own unit, stopped after 10 minutes).
2. The NAS asks that listener for its `/auth` link and shows the admin where
   it leads: the provider's approval page.
3. The admin approves. The browser ends at `127.0.0.1:53682/?state=...&code=...`,
   which doesn't load (it's the admin's own computer). The admin copies that
   address into the EasyNAS page.
4. The NAS sends the same query to its own listener, which checks `state`,
   exchanges the code with the provider and prints the token. No app secret
   passes through EasyNAS, and the NAS needs no address on the internet.
   rclone 1.76 prints it as URL-safe base64 of `{"token":"<token JSON>"}`
   (older ones printed the JSON). It must never reach the page or a log.

Tried on the VM on 2026-12-15 (rclone 1.76.1) with Google Drive and an app of
one's own: ALL OK. The link led to Google, the pasted address gave a token
with a refresh token; a backup, a change and a deletion left the old copies in
versions/; deleting old versions ran; the encrypted copy showed only
scrambled names in Drive and a 3 MB file came back the same.

Google Drive gets the `drive.file` scope: EasyNAS sees only the files it
made, not the rest of the account's Drive.

**rclone's Google app key can't be used.** It is shared by every rclone user,
and on the first try (2026-12-15) Google refused the sign-in: "403
rate_limit_exceeded", the app's limit on new sign-ins. So Google Drive needs
an app of EasyNAS's own (a "Desktop app" client, which may redirect to
127.0.0.1 on any port). `drive.file` is not a sensitive scope, so Google asks
only for brand verification (the easynas.org domain, a home page and a privacy
policy), not a security review. Until then, or instead, an admin can enter
their own client ID and secret under "Advanced". Box and Dropbox use rclone's
keys unless they fail the same way.

## 4. Where things are

- `/etc/easynas/cloudbackup/rclone.conf` (root, 0600): the remotes, their
  tokens, the obscured encryption passwords. rclone writes it when it renews
  a token. On the config partition, so it survives a firmware update.
- `/etc/easynas/cloudbackup/jobs.conf` (root, 0600): one line per job: name,
  remote, filesystem/volume, schedule, days kept, bandwidth limit. Read line
  by line and checked, never sourced.
- `/var/lib/easynas/cloudbackup/<job>.status` and `<job>.log`.
- `easynas-cloudbackup.timer`, hourly, runs the jobs that are due;
  `easynas-cloudbackup@<job>.service` runs one (so "Back up now" and the timer
  never run the same job twice at once).

## 5. Root work

`startup/cloudbackup-helper.sh`, run with sudo by the page, checks every
argument, like the MariaDB and Jellyfin helpers:

- `status`, `log <job>`
- `auth-start <drive|box|dropbox> [<client id>]`, `auth-finish <query>`
  (the client secret, if any, on standard input)
- `remote-add <name> <provider>`; `remote-crypt <name>` with the password on
  standard input, never as an argument; `remote-del <name>` (refused while a
  job uses it)
- `job-set <job> <remote> <fs>/<vol> <daily|weekly:<day>> <hour> <days> <bwlimit>`,
  `job-del <job>` (the cloud copy stays), `run <job>`, `stop <job>`
- `restore <job> current|<version> <fs>/<vol>`: into `<fs>/<vol>/restored-<date>`,
  then given the volume's owner and group (the cloud keeps no owners).

Factory reset removes `/etc/easynas/cloudbackup` and the status files; the
cloud copies stay, and the page says so.

## 6. Open points

- Box and Dropbox app keys: rclone's own, like Drive's, until there's a reason
  to register EasyNAS's.
- A volume shared over Samba/NFS while it's backed up: the snapshot covers it.
- Later: more providers (OneDrive, S3, B2), a two-way sync clearly labeled as
  a sync, backing up the NAS's own settings.
