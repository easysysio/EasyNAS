# Registration

A user opens a free account on our portal and adds their NASes to it. *About* on
each then shows a green checkmark. Later the portal can sell subscriptions to
specific software. The portal is a web application of its own, in its own
repository; this page is what EasyNAS needs to know about it.
Internal notes; not on the website.

| Part | State |
|---|---|
| The NAS ID | in 2.4.0 |
| The switch for the statistics, and what the website says about them | in 2.4.0 |
| The portal (EasyNAS-portal) | online |
| Registering a NAS, in *About* | in 2.4.0 |
| Subscriptions | later |

## What it is, and is not

- **EasyNAS itself stays free and whole.** Nothing in it is ever blocked without
  a registration: not a feature, not updates, not when our server is down or
  gone. A subscription only concerns the software that it is for.
- EasyNAS is GPL: anyone may change the code to show the checkmark, so there is
  no point in guarding it hard. What is sold has to be protected where it is
  delivered (our server), not by a check on the NAS.
- What the signature below does protect: nobody else can hand out
  registrations, or answer in our server's place.

## The NAS ID

`/etc/easynas/nas.id`: one random UUID (version 4) and a line break.

- `firstboot.sh` makes it at the first start, or after the update to 2.4.0, and
  keeps it from then on. Never while an image is built: every NAS would have
  the same.
- It is root's, 0644 (`conf-perms.sh`): the web interface shows it in *About*
  but cannot change it.
- It stays through updates and a factory reset. A new installation gets a new
  one, unless the config partition was kept.
- `check_update.pl` sends it with the statistics. Until 2.3 that was the
  hardware's UUID, so **each NAS counts as a new one after its update**.

Why not the hardware's UUID: a Raspberry Pi may have none, some boards all have
the same, it changes with the motherboard, and only root can read it.

Known limit: **a copied VM or SD card has the same ID.** Deleting `nas.id` and
restarting makes a new one.

The ID is not a secret. Knowing one must never be enough to register, move or
look up anything.

## Registering

No key to type: the NAS shows a code, and the user confirms it in the portal.

1. *About* → **Register**. The NAS sends its ID and gets a short **code**, such
   as `KXTP-4M7Q`, and a **secret** of its own. The code is good for 15 minutes
   and for one use.
2. *About* shows the code and a button that opens the portal with it.
3. The user signs in there, or opens an account, sees the same code and clicks
   **Add this NAS**, with a name for it ("Home", "Office").
4. The NAS, which asks every few seconds meanwhile with its secret, gets a
   **signed statement**, checks it, keeps it and shows the checkmark.

The page in the portal says to go on only if the NAS shows that same code:
otherwise someone could send a link that adds *their* NAS to another's account,
and use what that account pays for.

A NAS without internet access cannot register at first. The statement is a small
text file, so it could later be fetched on another computer and uploaded.

### The secret

256 random bits, root's only on the NAS; the portal keeps its SHA-256. With it
the NAS shows who it is when it asks again, because its ID is not a secret.

### The statement

Plain text, signed as it is with Ed25519:

```
easynas-registration 1
nas 0f8fad5b-d9cb-469f-a165-70867728950e
state registered
issued 2027-03-01T10:15:00Z
```

- `nas` must be this NAS's ID, so a statement copied to another NAS is worth
  nothing there.
- `state` is `registered` or `ended` (removed from the account).
- A subscription will be one more line, such as `product <name> until <date>`.
  Lines the NAS does not know are left alone, so older versions keep working.
- The NAS takes a statement only if it is newer (`issued`) than the one it has.

EasyNAS has the public key built in, and is to have a second one whose private
half is kept offline, for the day the first has to be replaced. Checking takes `openssl
pkeyutl -verify -rawin`; the package already needs openssl.

## On the NAS

| What | Where |
|---|---|
| All of it | `/etc/easynas/registration/`, a directory of root's: the web interface can show the checkmark, not make one |
| Statement | `statement`, 0644 |
| The secret | `secret`, 0600; `pending` while its code is not confirmed |
| The portal's public keys | `/easynas/startup/registration-keys/*.pem`, in the package. **While there is none, *About* has no Register button** |
| Asking for a code, fetching and checking a statement | `easynas-root register`; the secret is never on a command line or in a log |
| Asking again | with `check_update.pl`, every 6 hours |
| Checkmark | *About* reads the statement; root checked the signature when saving it |

- **No answer changes nothing.** The checkmark goes only after a signed `ended`.
- A factory reset keeps the registration, as it keeps the ID.
- New hardware: add the new NAS, remove the old one in the portal.

## The portal

**For users:** open an account, confirm the email address, sign in, forgot
password, my NASes (add, rename, remove), my account (email, password, delete it).
**For us:** find an account, see its NASes, close it, how many there are.

| Call from a NAS (https, POST) | Sends | Gets |
|---|---|---|
| `/api/1/pair` | NAS ID | code, secret |
| `/api/1/registration` | NAS ID, secret, architecture, version | "not yet", or the statement |
| `/api/1/statistics` (every NAS that has them on) | NAS ID, architecture, version | nothing it looks at |

Tables: **accounts** (email, password hash, confirmed, created), **nases**
(account, NAS ID, name, secret's hash, added, removed,
architecture, version, last contact and address), **codes** (hash, NAS,
until) and **mail tokens**. Subscriptions add **products** and **subscriptions**
(account, product, until, the payment provider's number for it) without changing
these.

- **Passwords** are kept as Argon2id hashes. Signing in, codes and mails are
  limited per address and per account, and the pages never say whether an email
  address has an account.
- **Our own sign-in** needs a second factor before anything is sold.
- **The private key** is readable only by the program that signs, and is not in
  any repository or in the server's ordinary backups.
- **Card details never reach us:** a payment provider's own page takes them.

## Privacy

- From 2.4.0 each NAS sends the portal its ID, architecture and version every 6
  hours. The privacy policy says so, and *Settings* can turn it off. It sends no
  IP address; the portal keeps the last one it was contacted from, of every
  NAS (since portal 1.0.2), and clears it when the NAS is removed or its
  account deleted.
- The portal keeps one row per NAS (first and last contact), deleted after 90
  silent days, and for each day only how many NASes there were. The
  administrators' *Statistics* page shows numbers only; *Unregistered NASes*
  lists the ones in no account: ID, version, processor, first and last contact,
  last address.
- Versions before 2.4.0 go on sending theirs, with the IP address, to
  `repo.easysys.io/api/stats.pl`; the portal does not see those.
- **An account is personal data** (an email address). EasyNAS's privacy policy
  says what is kept and for how long, and that the user can delete the account:
  change them together.

## Decided (2026-12-24)

1. **Registration is free** to begin with. (First it was to be a small fee, paid
   once, with a key; this replaces that.)
2. **Each user has an account.** The email address is the user name.
3. **An account has as many NASes** as the user has.
4. **A registered NAS shows the checkmark,** and nothing else.
5. **Later, subscriptions** to specific software are sold through the portal.
6. **The portal is `my.easynas.org`,** on a server of its own, in the repository
   EasyNAS-Portal. Its mail goes through our SMTP service.

## To decide

- Before anything is sold: what, the price, and the payment provider (one that is
  itself the seller handles VAT in each country; to check with an accountant).

## Order of work

1. The NAS ID (done).
2. The website says what is sent; a switch to turn it off (done).
3. The portal: accounts, my NASes, the two calls, signing (first version done).
4. The NAS: `easynas-root register`, *About*, asking again (done).
5. The portal goes online: its server, the signing key with its public half in
   `startup/registration-keys`, and a section in the guide (done). Still to do:
   a second key, kept offline.
6. Subscriptions, first in the payment provider's test mode.
