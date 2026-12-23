# Active Directory

*From EasyNAS 2.3.* The NAS can join a Windows domain (Active Directory), so
people use the account they already have. The domain checks their passwords,
and the NAS decides what they can open.

- Joining lets **nobody in by itself**. Only the domain users you add on the
  Users page can use the NAS.
- What a domain user can open is set by the **NAS's own groups**. The domain's
  groups are not used.
- The `admin` account and the NAS's own users keep working, even when the
  domain controller is off. How its own users connect to shares does change:
  see [below](#connect-as-one-of-the-nass-own-users).

The examples here use the domain `example.lan` (short name `EXAMPLE`), a NAS
called `EASYNAS` and a domain user called `bob`.

## Before you join

- Install the **Samba** add-on, if it isn't installed.
- Have ready the **IPv4 address of a domain controller**, the **domain name**,
  and the name and password of a **domain administrator**.
- The NAS's name must have **15 characters or fewer** (**Settings**).
- Its clock must be within **5 minutes** of the domain controller's. Turn on
  [the automatic clock](administration.md#date-and-time) and that takes care
  of itself.
- Look for people who have an account on both sides. A domain user with
  **the same name as a NAS user** can't be added. Delete the NAS's own account
  first, and check who owns its files.

## Join the domain

1. Open **Realm → Active Directory**.
2. Fill in the domain controller's address, the domain name (`example.lan`),
   and the domain administrator's name and password. The password is used for
   the join only and is not kept.
3. If the NAS has users of its own, the page lists them with the name they
   connect with from now on. Tick **I understand**.
4. Click **Join the domain**.

EasyNAS checks the controller, the domain name, the NAS's name and the clock
first. If something is wrong it says what, and changes nothing.

Once joined, the page shows the domain, the controller, and whether the
connection is **Working**. From then on the NAS looks up names (DNS) through
the domain controller and, if its clock is set automatically, takes the time
from it too.

## Add domain users

1. Open **Realm → Users Manager** and click **Create User**. The page now
   starts with **Add a Domain User**.
2. Type the name, `bob` or `EXAMPLE\bob`. There is no password to set.
3. Tick the NAS groups the user belongs in:
    - **users** (ticked for you) opens the shares that have no group of their
      own;
    - any other group opens the shares on that group's volumes.
4. Tick **Administrator** only for someone who should manage the NAS.

The Users page marks them **Domain**. To change their groups later, open the
user's settings. Someone who is connected at the time has to disconnect and
connect again to get the new groups.

### A share for some people only

From EasyNAS 2.4, choose the people on the folder's own page, under **Sharing →
Shared folders → Only some people**; no group is needed. In EasyNAS 2.3:

1. On the **Groups** page, create a group, for example `projects`.
2. In the volume's settings, make `projects` its owner group, with read and
   write.
3. Create the Samba share on that volume, or open it and save it again if it
   was there already.
4. Tick `projects` for each user who should have it, domain users and the
   NAS's own alike.

## Connect

### As a domain user

| From | How |
|---|---|
| Windows, signed in to the domain as `bob` | Open `\\EASYNAS\share`. It doesn't ask for anything. |
| Windows in the domain, signed in as someone else | `EXAMPLE\bob` and the domain password |
| Windows outside the domain | `EXAMPLE\bob` and the domain password |
| Mac | Finder, **Go → Connect to Server**, `smb://easynas/share`, then `EXAMPLE\bob` and the domain password |

Domain users can also sign in, with just `bob` and the domain password, to:

- **SSH and SFTP**;
- the **web interface**: the [file manager](sharing.md#file-manager-web), if
  that add-on is installed, and their profile, or all of EasyNAS if they are an
  Administrator.

FTP, rsync, MariaDB and iSCSI don't use domain accounts.

### Connect as one of the NAS's own users

Once the NAS is in a domain, a plain name means a domain user. The NAS's own
users put **the NAS's name** in front when they connect to a Samba share:
`EASYNAS\anna`, with the same password as before. This goes for all of them,
on Windows and on Macs.

Windows and macOS may have saved the old name. If a share stops opening after
the join, remove the saved password (Windows: **Credential Manager**; Mac:
**Keychain Access**) and connect again. SSH and the web interface still take
the plain name, `anna`.

Use domain accounts for people, and the NAS's own for special cases such as a
printer or a backup job.

## Remove a user, or leave the domain

**Remove a domain user** on the Users page. That takes them off the NAS only;
the domain keeps the account. An account that was deleted in the domain shows
as **Not found in the domain** until you remove it here.

**Leave the domain** on the Active Directory page, with a domain
administrator's name and password. The NAS's computer account is removed from
the domain, and the NAS's own users connect with their plain names again.

If the domain controller is gone for good, tick **Only remove the settings
from this NAS**. No password is needed, and the computer account stays in the
domain for an administrator to delete. A [factory
reset](administration.md#factory-reset) does the same.

Leaving takes the domain users off the NAS, and their files stay. If the NAS
joins the same domain again, add the users again and their files are theirs
as before.

## When something doesn't work

| What you see | What to do |
|---|---|
| *No domain controller answers* | Check the address, and that the NAS can reach it. |
| *The clock is … seconds off* | Turn on [the automatic clock](administration.md#date-and-time), or set the date and time by hand. |
| *The host name is longer than 15 characters* | Give the NAS a shorter name in **Settings**. |
| *The join failed* | Check the administrator's name and password, and that the account may add computers to the domain. |
| *This NAS has its own user named …* | Delete the NAS's own user, or keep using it as `EASYNAS\name`. |
| Connection: *Not working* | The domain controller is off or can't be reached, or it no longer trusts the NAS. If it's on and this stays, leave the domain and join again. |
| A domain user is refused by a share | Check that they are on the Users page and in the volume's group, then connect again. |
| One of the NAS's own users is refused | Connect as `EASYNAS\name`. |
