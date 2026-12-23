# Registration

A NAS can be registered for a small fee. *About* then shows a green checkmark.
Internal notes; not on the website.

| Part | State |
|---|---|
| The NAS ID | in 2.4.0 |
| Everything else here | planned, after 2.4.0 |

## What it is, and is not

- **Registration supports the project.** EasyNAS is GPL: anyone may change the
  code to show the checkmark, so there is no point in guarding it hard.
- **Nothing is ever blocked** without it: not a feature, not updates, not when
  our server is down or gone.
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
- `check_update.pl` sends it as `serial` with the statistics. Until 2.3 that was
  the hardware's UUID, so **each NAS counts as a new one after its update**.

Why not the hardware's UUID: a Raspberry Pi may have none, some boards all have
the same, it changes with the motherboard, and only root can read it.

Known limit: **a copied VM or SD card has the same ID.** Deleting `nas.id` and
restarting makes a new one.

The ID is not a secret. Knowing one must never be enough to register, move or
look up anything.

## Registering

1. *About* → **Register** opens our page, where the user pays at the payment
   provider. We never see card details.
2. The provider tells our server that it was paid. The server makes a
   **registration key** and it is emailed to the user.
3. The user types the key in *About*. The NAS sends the key and its ID.
4. The server ties the key to that ID and answers with a **signed statement**.
5. The NAS checks the signature, keeps the statement and shows the checkmark.

A NAS without internet access cannot register at first. The statement is a small
text file, so it could later be fetched on another computer and uploaded.

### The key

`ENAS-XXXXX-XXXXX-XXXXX-XXXXX`: 20 random characters (100 bits) from an alphabet
of 32 without I, L, O and U. Capitals and dashes don't matter when typing it.
The server keeps only its SHA-256 and last 5 characters, so a stolen list has
no usable keys in it.

### The statement

Plain text, signed as it is with Ed25519:

```
easynas-registration 1
nas 0f8fad5b-d9cb-469f-a165-70867728950e
state registered
key 7Q2MX
issued 2027-03-01T10:15:00Z
```

- `nas` must be this NAS's ID, so a statement copied to another NAS is worth
  nothing there.
- `state` is `registered` or `ended` (refunded, or the key was moved).
- With a yearly fee there is also `until <date>`.
- The NAS takes a statement only if it is newer (`issued`) than the one it has.

EasyNAS has the public key built in, and a second one whose private half is kept
offline, for the day the first has to be replaced. Checking takes `openssl
pkeyutl -verify -rawin`; the package already needs openssl.

## On the NAS

| What | Where |
|---|---|
| Statement and signature | `/etc/easynas/registration`, `registration.sig`: root's, 0644 |
| Sending the key, fetching and checking a statement | `easynas-root register`: the key comes on standard input, never on the command line, and is not logged |
| Asking again | with `check_update.pl`, once every 7 days |
| Checkmark | *About* reads the statement; root checked the signature when saving it |

- **No answer changes nothing.** The checkmark goes only after a signed `ended`,
  or a passed `until`.
- A factory reset keeps the registration, as it keeps the ID.

## On the server

Three calls, over https, POST only, each limited per address:

| Call | Sends | Gets |
|---|---|---|
| `/api/register` | key, NAS ID | statement, or why not |
| `/api/registration` | the statement's 5 characters, NAS ID | the current statement |
| (from the payment provider) | its signed message | - |

Tables: **keys** (hash, last 5 characters, paid on, order number, state) and
**registrations** (key, NAS ID, from, to). The name, address and invoice stay
with the payment provider where possible; the email address is needed to send a
key again.

- **Moving to new hardware:** registering a key again on another NAS moves it.
  The old one gets `ended` the next time it asks. A few times a year freely;
  after that, by email.
- **The private key** is readable only by the program that signs, and is not in
  any repository or in the server's ordinary backups.
- **Backups:** losing the tables means losing what people paid for.

## Privacy

- Today each NAS sends its architecture, version, IP address and ID every 6
  hours, and the website doesn't say so. **Say it there before registration
  opens**, and add a switch to turn the statistics off.
- The statistics and the registrations have the same ID, so together they show
  the IP addresses and versions of someone who paid. Keep them on separate
  accounts, delete statistics after 90 days, and never join them.
- A user can ask what we have about them, and to delete it.

## To decide

1. **What a registered user gets:** only the checkmark, or something extra such
   as support by email? Suggested: start with the checkmark, and promise nothing
   that takes time to keep up.
2. **Once or yearly?** Suggested: once. Yearly brings reminders, failed payments
   and checkmarks that disappear.
3. **The payment provider.** One that is itself the seller handles VAT in each
   country. To check with an accountant before choosing.
4. **How many NASes for one key?** Suggested: one.

## Order of work

1. The NAS ID (done).
2. The website says what is sent; a switch to turn it off.
3. The server: tables, signing, the calls, with test keys.
4. The NAS: `easynas-root register`, *About*, the weekly check.
5. The payment provider, first in its test mode.
