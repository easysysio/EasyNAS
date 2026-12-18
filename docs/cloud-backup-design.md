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
- **Restore** a volume, or a dated version of it, into a new volume next to it
  (`<volume>-restored-<date>`), never over files that are there.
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
   in time rather than files caught half-written. It is in
   `<fs>/.easynas-cloudbackup/<job>`, which only root can write in; the
   Volumes page leaves out names starting with a dot.
2. `rclone sync <snapshot> <remote>:.../current --backup-dir <remote>:.../versions/<now>`
   with `--bwlimit` when set.
3. Purge the `versions/<date>` folders older than the days kept, by the date
   in their name. (Not `rclone delete --min-age`: a file's own date is when it
   was last changed, so a file unchanged for years and replaced today would go
   at once.)
4. Remove the snapshot; write the status.

With encryption, `<remote>` is a crypt remote over the provider's remote, so
the same commands work. It has a `password` (from `rclone obscure`) and no
`password2`: a random salt kept only on the NAS would be lost with the NAS,
and the backup with it. With the password alone, the backup opens on any
computer with rclone. The crypt remote is given to rclone in its environment
(`RCLONE_CONFIG_EASYNAS_CRYPT_*`), which no one else can read.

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

- `/etc/easynas/cloudbackup` (root, 0700; on the config partition, so it
  survives a firmware update):
  - `accounts/<id>.conf`: one account for rclone (`drive1`, `box1`...), with
    its token. One file each, so that rclone renewing one account's token
    never writes over another's.
  - `jobs/<id>.conf`: one backup (`job1`...), key=value, read line by line
    and checked again, never sourced; `jobs/<id>.key`, its obscured password.
- `/var/lib/easynas/cloudbackup/<job>.status` (readable: the Dashboard reads
  it) and `<job>.log` (root's).
- Backups and restores run one at a time (a lock in `/run/easynas-cloudbackup`).
- `easynas-cloudbackup.timer`, hourly, runs the jobs that are due;
  `easynas-cloudbackup@<job>.service` runs one (so "Back up now" and the timer
  never run the same job twice at once).

## 5. Root work

`startup/cloudbackup-helper.sh`, run with sudo by the page, checks every
argument, like the MariaDB and Jellyfin helpers:

- `status`, `log <job>`
- `auth-start <drive|box|dropbox> [own]` (an own client ID and secret on
  standard input), `auth-finish` (the pasted address on standard input),
  `auth-cancel`
- `account-del <id>` (refused while a backup uses it), `account-test <id>`;
  the encryption password is given to `job-add` on standard input, never as
  an argument
- `job-add`, `job-set`, `job-del` (the cloud copy stays), `run`, `stop`,
  `versions`, `log`; the full list is at the top of the script.
- `restore <job> current|<version>`: into a new volume, `<vol>-restored-<date>`,
  which only root can write in until it is done, then given the original
  volume's owner, group and mode (the cloud keeps no owners). Never into a
  volume someone else could change while root writes there.

Factory reset removes `/etc/easynas/cloudbackup` and the status files; the
cloud copies stay, and the page says so.

## 6. Open points

- **EasyNAS's own Google app**: registered 2026-12-18 (Google Cloud project
  "EasyNas Backup Addon", a Desktop app client, the non-sensitive
  `drive.file` scope only, so no Google review). Its client ID and secret
  are in the helper as the default for Google Drive; Advanced still lets an
  admin use their own key, and only those accounts are marked "own app key".
- Box and Dropbox: rclone's keys, untried (the user has no account there).
  Register EasyNAS's own if they refuse sign-ins the same way.
- A volume shared over Samba/NFS while it's backed up: the snapshot covers it.
- Later: more providers (OneDrive, S3, B2), a two-way sync clearly labeled as
  a sync, backing up the NAS's own settings.
