# Keep your NAS safe

Your files are only as safe as the NAS they're on. Start with the first five:
they matter most, and take about half an hour.

## Start here

1. **Keep a copy somewhere else.** RAID protects you from a broken disk, not
   from a deleted file, a virus, a fire or a thief. Use
   [Cloud Backup](addons.md#storage), or copy your files to a disk that you
   keep in another place. Try to get a few files back once, so you know it works.
2. **Don't open the NAS to the internet.** Don't forward ports from your router
   to it: not the web interface, not the file shares, not SSH. To reach it from
   outside, use a VPN, which many routers have built in.
3. **Use strong, different passwords.** Above all for `admin` and for everyone
   ticked as **Administrator**. A password manager makes this easy.
4. **Turn on [two-factor sign-in](administration.md#two-factor-sign-in-2fa)**
   for `admin` and the other administrators. It protects the web interface. The
   file shares and SSH still take just the password.
5. **Get alerts by email.** In **Settings → Notifications**, give your address
   and send a test email. A failing disk is only good news if you hear about it
   in time ([more](administration.md#alerts-and-messages)).

## Keep it up to date

Install [updates](administration.md#updates) soon after they come out. The bell
tells you when there are any. Stay on the **Stable** channel: **Testing** is for
trying new things, not for files you need.

!!! note "What updates cover"
    Updates bring new versions of EasyNAS and its add-ons. They don't yet update
    openSUSE, the system underneath, and its programs, such as Samba and SSH.
    We are working on that. Until then, it's one more reason to keep the NAS off
    the internet.

## Share only what's needed

- **Give access by name.** Choose who can open each
  [shared folder](sharing.md#shared-folders), and who may only read it, instead
  of *Everyone*.
- **Everyone gets their own account,** and only those who run the NAS are
  **Administrators**. Delete the accounts of people who left.
- **Turn off what you don't use,** and remove the add-ons you don't need.

Some ways of sharing ask nobody for a password. Use them only in a network where
you trust every device:

| | What to know |
|---|---|
| **NFS** | No password: it trusts what the other computer says, and every computer in the network can connect |
| **rsync** | A share can ask for a password (from EasyNAS 2.4.4). The files travel unencrypted |
| **TFTP, DLNA** | No password |
| **FTP** | Passwords and files travel unencrypted. Use Samba or SFTP instead |

## Be ready for a bad day

- **Take [snapshots](storage.md#scheduled-snapshots)** on a schedule. They bring
  back a file that was deleted or changed by mistake. They are on the same disks,
  so they don't replace a copy elsewhere.
- **Let the [health checks](storage.md#health-checks) run.** They find damaged
  files, and repair them when there is a good copy.
- **Look for malware** with the [Antivirus add-on](addons.md#utilities), if many
  people or computers put files on the NAS.
- **Use a UPS** if you can, above all with
  [RAID 5 or 6](storage.md#raid-5-and-6): a power cut in the middle of a write
  can damage files.

## If you think someone got in

1. Unplug the NAS's network cable. Don't delete anything yet.
2. From a computer you trust, connected to the NAS only, change the `admin`
   password and those of all administrators. That also signs them out everywhere
   else. (Before EasyNAS 2.4.4: restart the NAS afterwards.)
3. Look in **Users** for accounts you don't know, and in
   [Logs](administration.md#logs) for sign-ins that weren't yours.
4. If you aren't sure that it's clean, install EasyNAS again and get your files
   back from your copy.

## Found a security problem in EasyNAS?

Please tell us privately, so we can fix it before others learn about it: write
to [support@easynas.org](mailto:support@easynas.org).
[What to send](https://github.com/easysysio/EasyNAS/blob/main/SECURITY.md).
