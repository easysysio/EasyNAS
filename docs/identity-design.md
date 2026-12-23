# EasyNAS Identity / Directory Design

Status: **In progress for 2.3, Active Directory member only** (§0). The first
version of the service plane (realm add-on, AD DC / AD join / LDAP backends,
§3 onwards) was removed before 2.0 and is history: `git show 0f3a5e4`. The
management plane (§2) is unchanged.
Author: Yariv Hakim

How EasyNAS manages the appliance administrator and the users that access
services, and how that fits the immutable-OS model (see
[immutable-design.md](immutable-design.md)).

---

## 0. 2.3: join an Active Directory domain

**Scope.** EasyNAS joins an existing AD domain as a member. Not in 2.1: hosting a
domain controller, plain LDAP servers (Samba can't check a password against
one), several domains. Planned for 2.1, moved to 2.3.

**Added accounts only (decided 2026-12-17).** Joining makes the domain's accounts
*available*; EasyNAS uses only the users added on the Users page.

- Users page: **Add user** offers a new local account or an existing domain
  account (typed name, looked up in the domain; no password, the DC checks it).
  Domain groups are not used (decided 2026-12-21, below).
- The list of added accounts is EasyNAS's own file. Only those accounts sign in
  to the web page and file manager, connect to Samba (`valid users` /
  `invalid users`, not just file modes) and use SSH/SFTP. Only NAS groups own
  volumes and shares or appear in the pickers, so no picker lists thousands of
  domain accounts and `winbind enum users/groups` stays off.
- The **Administrator** flag works for added domain users as for local ones.
- Removing one takes it off EasyNAS only. A domain account that is disabled or
  deleted can't sign in (the DC refuses it) and stays listed as "not found in
  the domain" until removed.
- One shared check decides who is a person: local 1000-60000, or an added
  domain account in 1000000-999999999.

**What it gives.** Domain users next to the local ones, read-only, for
Samba, SSH/SFTP, web sign-in and the file manager, volume owners, NFS ownership
and RADIUS; FTP once it has TLS. rsync only over SSH. MariaDB and iSCSI keep
accounts of their own; DLNA, TFTP and LXC have no user sign-in. The web `admin`
and local accounts work whether or not the domain answers.

**What changes from the removed version:**

- Everything goes through `easynas-root`, which checks its arguments. The join
  password comes on stdin, never as an argument.
- `smb.conf` is not rewritten. The member settings are in a file of their own,
  included at the end of `[global]`, so shares and other settings stay.
- Ids are 1000000 + the account's RID (winbind `rid`): the same after a
  reinstall, and clear of the local accounts' 1000-60000. Every place that checks
  that range has to know the second one.
- DNS goes through NetworkManager's global DNS, not a hand-written `resolv.conf`.
- Only ids in the domain's range may sign in through winbind, so a domain account
  named `root` or `easynas` never becomes the local one.

**To watch:** a share's `@group` means the domain's group where both have one of
that name (`winbind use default domain`), while the file system's lookup takes the
local one.

**Spike result (2026-12-19, Samba DC lab.test, EasyNAS 2.2.99-255): 25/25 pass, and 24/24 after a reboot.**

- Join, trust, DNS through NetworkManager, outside names: fine. Ids are
  1000000 + RID (alice 1011448, Domain Users 1000513), root stays local.
- Samba: a domain user writes to a `@group` share and the file gets that group;
  a user outside the group and a wrong password are refused. A group with a
  space works as `@domain_users`, as its SID, and as `@"LAB\Domain Users"`:
  the real code writes the SID (it never changes when a group is renamed).
- SFTP through a PAM file limited to the domain range: domain user in, wrong
  password and local account refused.
- **A local account no longer signs in by its plain name** once joined (smbclient
  sends the domain's name); `HOST\name` works. Same from a Mac outside the
  domain: plain name refused, `EASYNAS\adspike-local` connects. This is how a
  Samba member works (the setting that fell back to local accounts, `auth
  methods`, is gone). **Plan:** the join page lists the local users with
  Samba access and warns that they connect as `HOST\name` afterwards; the Users
  page shows local accounts as `HOST\name` while joined; the docs show how to
  type it on Windows and macOS; the advice is domain accounts for people, local
  ones for special cases.
- `net ads join` reads the password from the descriptor more than once and
  logs "empty password" after the first read; the join still works. The root
  helper should pass it another way (`PASSWD` in the environment, never on the
  command line).
- "dos charset 'CP850' unavailable": harmless; set `dos charset = ASCII` in the
  include to quiet it.

**Order:** 1. `tools/ad-member-spike.sh` against a Samba DC (done, above); 2. join, leave, status and re-apply at boot in the
root helper, and the Directory page; 3. Users, Groups, volume owners, web sign-in
and file manager; 4. Samba and SSH; 5. NFS, RADIUS, FTP with TLS.

**Step 3 (2026-12-21, f4d4320 and fe89e41):** the root helper keeps the added
accounts in `/etc/samba/easynas-directory-accounts` (root's, readable by all:
`user|group <id> <name>`, the id being what counts). `directory add|remove`
and `directory admin <id> on|off` (a domain user in the local
`easynas-admins` group, by name, with gpasswd). Web sign-in of a domain user:
`auth` asks the domain controller through `ntlm_auth
--helper-protocol=squid-2.5-basic`, name and password %-encoded on stdin.
`easynas.pm`'s `person_uid` is the one check of who is a person. **Decided
2026-12-21:** a domain user may also be put in local NAS groups (`directory
groups <id> <groups>`, by name, with gpasswd), so the NAS admin can make
share groups without the domain admin. Its
profile page has no password form (the password is the domain's). Leaving the
domain clears the list and the domain users' Administrator flags. The factory
reset (console, no domain administrator) leaves the domain on the NAS's side,
as `directory leave -` does; the computer account stays in the domain.

**Step 4, SSH (2026-12-21):** sshd uses its own PAM service,
`easynas-sshd` (`PAMServiceName`, OpenSSH 9.8+). A local account is checked
by pam_unix only; an account with a uid of 1000000 and up by pam_winbind, and
lets in only the names in `/etc/samba/easynas-directory-users`, which the root
helper writes next to the accounts list (pam_listfile). So the domain's other
users stay out, and a domain user named like a local account can't sign in as
it. Left: a local account's SSH session still gets a same-named domain user's
groups from initgroups (the file manager no longer does: it takes a local
account's groups from `/etc/group`).

**Decided 2026-12-21: short names stay.** Domain accounts keep plain names
(`winbind use default domain = yes`), as with SSSD's short names: `alice`
everywhere, SSH included. (`DOMAIN\name` everywhere was tried and dropped:
safer, but SSH would need `LAB\alice`.) The cost is a name both a local
account and a domain account have: a plain name is found locally first, and
the local account can get the domain one's groups. So EasyNAS keeps them
apart where it can: a domain user or group named like a local one can't be
added (`directory add` exit 5), a local one can't be made with a domain
account's name (the "exists" check asks winbind too), and the Directory page
lists the local users the domain has a namesake of (`directory status`:
`clash_users=`; groups too, until domain groups were dropped), to rename or
delete. A domain
account created later with a local name shows up there; it can't be
prevented.

**Step 4, Samba (2026-12-21, tested on the VM):** a domain user's local
groups count in Samba (alice, put in the local `projects`, opened a share
`valid users = @projects`; yariv, not in it, was refused), and `@users` is
the local `users` group, not winbind's `BUILTIN\users` (bob, a domain user
not added, was refused). So `users` is everyone on this NAS: every local
account (its primary group) and each added domain user (the root helper's
`directory add user` puts it there; the Users page ticks it by default). A
plain share -- no group of its own, not a guest share -- is `valid users =
@users`; the Samba add-on's `samba upgrade` adds that to the shares made
before.

A domain user named like a local one would be counted in the local one's
groups by Samba (they are listed by name): the VM let the domain's `yariv`
(never added) into a `users` share. Such a domain user can't be added, so
Samba turns it away: `invalid users = LAB\yariv` in the domain's settings,
which names the domain account alone; the local one connects as
`EASYNAS\yariv`. The list is brought up to date on joining the domain's
accounts (add), at boot (apply) and on the Directory page (status), and
kept as it is while winbind doesn't answer.

**No domain groups (decided 2026-12-21).** The domain is where a person's
password lives; who may open what is the NAS's groups' to say, on one Groups
page. A domain user is added once, then ticked into NAS groups like a local
one. Domain groups gave central membership, but brought most of step 4's
tricky cases: winbind's BUILTIN groups, read-only memberships, a local
account picking up a domain namesake's groups over SSH, shares for a domain
group and a local group together. Without them the domain groups winbind
still gives (SSH, `id`) own nothing on the NAS. The file manager runs with
the NAS groups alone (`setpriv --groups`, from /etc/group) for everyone. A
`group` line left in the list by 2.2.99 test builds is ignored and dropped
at the next change. Should adding people one by one prove too slow: "add
the members of a domain group" as a one-time bulk add into a NAS group,
which keeps one place for access.

**2.4.0: access lists per volume (decided 2026-12-21).** As QNAP does it:
each volume has a list of local users, local groups, domain users and domain
groups, each read/write, read-only or denied, with domain accounts found by a
search rather than added first. The list is kept on the volume as POSIX ACLs
(with Samba inheriting them), so Samba, the file manager, SSH/SFTP and FTP
all give the same answer; access only in smb.conf would leave the others on
the old file modes. Domain groups come back there. To rework with it: the
Users page (no adding of domain users), who is an administrator and who may
use SSH (a chosen group), the owner and mode on the Volumes page. NFS stays
per host (it trusts the client's uid either way); rsync and iSCSI keep their
own credentials. 2.3.0 ships with added domain users in NAS groups.

*First half built 2026-12-23:* the Shared folders page and `easynas-root vol
access`, for local users, local groups and added domain users. An account that
can't be found (every domain user while the domain is unreachable) stays on
the list until who may open the folder is changed. Still to come: finding
domain users and groups without adding them first.

---

## 1. Decision

EasyNAS separates identity into **two independent planes**:

| | Management plane | Service plane |
|--|------------------|---------------|
| **Who** | one `admin` | share / service users |
| **Stored in** | a hashed **credentials file** on the config partition | the active **directory backend** (see below) |
| **Auth path** | app-level only (`login.pm`) | NSS + PAM (backend-specific) |
| **Exists when** | always | only after a **realm** is configured |
| **Purpose** | manage the NAS | access SMB / NFS / SSH / FTP |

- The **admin** logs into the web UI against a single hashed credential in a
  file — never a local or directory account. The box is always manageable, even
  before a realm exists or if the realm is broken.
- **Service users** exist only after the administrator **configures a realm**.
  The realm is a **pluggable directory backend**, and it is **switchable**:

  1. **Local (via Samba)** — self-contained; accounts stored on the appliance,
     no external server.
  2. **Active Directory** — either *host a local Samba DC* (be your own domain)
     or *join an existing external AD*.
  3. **OpenLDAP (external)** — bind to a 3rd-party LDAP directory.

Every backend is consumed through the same two OS interfaces — **NSS**
(identity/numbers) and **PAM** (auth) — plus a **Samba passdb** setting for SMB.
The services, the ownership model (§4), and `users_info`/`getent` are therefore
**backend-agnostic**; only the `realm` addon knows the difference.

### Owned vs consumer

The three families split into two behaviours that shape the UI:

- **EasyNAS-owned** (Local, AD-local-DC) → EasyNAS is the authority →
  Users/Groups pages are **fully editable** (create/delete/password).
- **Consumer** (AD-join-external, OpenLDAP) → the directory lives elsewhere →
  EasyNAS **browses** users/groups and assigns them to shares, but does **not**
  create/delete them (that happens on the 3rd-party system).

### Why this shape

- One NSS/PAM abstraction covers all three, so services and ownership are written
  once. Adding a backend is configuration, not new service code.
- The **Local** backend maps today's `useradd` + `smbpasswd` model, so existing
  installs become `backend = local` and nothing breaks.
- The **AD-local-DC** backend collapses today's triple-write (`useradd` +
  `chpasswd` + `smbpasswd`) into a single `samba-tool user create`.

---

## 2. Management plane — the admin

*(Implemented — Phase 1.)*

- `/etc/easynas/admin.conf` (config partition), mode `0600`, owned by the
  `easynas` service user: one line, `admin:<$6$ SHA-512 crypt hash>`.
- `login.pm` reads it, recomputes `crypt($pass, $stored)`, constant-time
  compares. Replaced reading `/etc/shadow` + `grep $user` (shell-injection) +
  accepting any non-root local account.
- **First boot** prompts for the password on the console (`easynas.sh` when
  `admin.conf` is absent); no default password ever exists. Changed later from
  the console menu / a Settings page.
- Backend-independent — identical regardless of which realm is active.

**First boot does NOT choose a service-plane backend.** It sets only the admin
password. The realm (Local / AD / OpenLDAP) is configured **on-demand in the web
UI** via the realm addon, and is switchable — never a console first-login
decision. Rationale: the realm is optional (guest-only NAS needs none); consumer
backends need details (domain, bind DN, DNS, credentials) best entered on a
networked web form, not a console prompt; and management auth must work even
when no directory exists or the directory is broken. Optionally, the *first web
login* may show a dismissible "set up users now?" card that launches the realm
addon — a nudge, not a gate.

---

## 3. Service plane — the realm backends

### Consumption (backend-agnostic)

```
                 realm backend (one of, switchable)
   Local (Samba)      AD: local DC      AD: join external    OpenLDAP (ext)
   local accounts     this box IS DC    member of corp AD    3rd-party LDAP
        │                  │                  │                  │
        └──────────────────┴────────┬─────────┴──────────────────┘
                        NSS + PAM (per backend)
        ┌─────────────┬───────────────┬─────────────┐
      SSH / FTP /   NFS            EasyNAS app     Samba file server
      login         (uid/gid)      (CRUD if owned) (SMB auth)
```

### Backend matrix

| Backend | Samba role (`security` / `passdb`) | NSS / PAM | EasyNAS CRUD | uid/gid source | External server |
|---------|-----------------------------------|-----------|--------------|----------------|-----------------|
| **Local (Samba)** | `security=user`, `tdbsam` | files / `pam_unix` | **Yes** | local uids | none |
| **AD — local DC** | DC (`samba.service`) | winbind / `pam_winbind` | **Yes** (`samba-tool`) | RFC2307 `uidNumber` (ours) | none |
| **AD — join external** | member (`security=ads`) | winbind / `pam_winbind` | **No** (read-only) | RFC2307 / idmap (upstream) | AD domain |
| **OpenLDAP — external** | member via SSSD / `ldapsam` | SSSD(ldap) / `pam_sss` | read-only (RW only if bind allows) | posixAccount `uidNumber` (upstream) | LDAP server |

> On a box that *is* the DC, the glue is the DC's **winbind** (not SSSD). SSSD is
> the glue for the **external** backends (join-AD, OpenLDAP).

### Realm lifecycle (the `realm` addon), switchable

States: **not configured → configured (local | ad-dc | ad-member | ldap) →
running**, with **leave/destroy → reconfigure** so the backend can be switched.

- **Local:** enable Samba `tdbsam`; manage accounts locally.
- **AD local DC:** `samba-tool domain provision --use-rfc2307` (internal DNS, DB
  on the config partition), switch to `samba.service`, enable winbind.
- **AD join:** `net ads join` / `realm join`, configure winbind as a member.
- **OpenLDAP:** configure SSSD against the LDAP server; Samba via `ldapsam` or an
  SSSD-backed member.
- **Status / leave:** report the active backend; tear down to *not configured*.

`/etc/easynas/realm.conf` (config partition) records the backend and parameters.

> **Switching is a re-permission event.** uid/gid numbers differ between
> backends, so switching re-numbers on-disk ownership — existing share group
> assignments must be reapplied (a guided re-ACL step). The UI warns on switch.

### Persistence note per backend

- **Local:** the account store (Samba `tdbsam` + the POSIX passwd/group data)
  **must live on the config partition** so accounts survive an OS reinstall —
  this is the immutable-design §8.3 concern, now scoped to just this backend.
- **AD local DC:** `/var/lib/samba` → config partition.
- **AD join / OpenLDAP:** nothing to persist locally (directory is upstream);
  the winbind/SSSD cache is ephemeral.

### Per-protocol notes

| Protocol | Identity (NSS) | Auth | Notes |
|----------|----------------|------|-------|
| **SSH / FTP / login** | backend NSS | backend PAM | works once a realm is configured |
| **Samba (SMB)** | backend NSS | native / passdb | NT hash from the backend |
| **NFS** | backend NSS | export based | **NFSv4 + idmap** (or squash to the share group). NFSv3 per-user numeric matching across clients is unreliable |
| **future addons** | backend NSS | backend PAM | no work if PAM+NSS aware |

---

## 4. Ownership model

A POSIX filesystem **always** stores ownership as a **numeric uid/gid**, never a
name. Choosing a backend only changes who resolves that number to a name (local
`/etc/passwd`, or winbind/SSSD reading the directory).

### Stable numbers

Ownership must survive a reboot and an OS reinstall.

- **Directory backends** (AD, LDAP): use **RFC2307 / posixAccount** explicit
  `uidNumber`/`gidNumber`, **not** dynamic winbind idmap (which allocates
  per-box and can differ after a rebuild → orphaned files). On the **local DC**
  EasyNAS owns the pool — allocated from a fixed base (e.g. 10000+) and recorded
  — so recreate/migrate yields the same number.
- **Local backend**: uids come from local allocation and are stable **as long as
  the account store persists** (see §3 persistence note).

### Per-share (group) ownership

A share is a directory on a volume, **owned by a directory group** (its
`gidNumber`), with **setgid + `force group` + ACLs** so everything written there
belongs to that group regardless of which member wrote it. Access = group
membership. **The owner of a volume is the group assigned to the share on it.**
(Per-user ownership can be layered on later; per-group is the v1 default because
it sidesteps NFS uid-matching and is simple to reason about.)

- **Before a realm is configured:** a volume is just storage — top dir
  `root:root`. It gains a group owner when a share is assigned.
- **Guest / "everyone" shares:** map to `nobody`, no directory user needed.
- **In the UI:** resolve ownership via `getent`; if unresolved, show the raw
  uid/gid rather than a fake name.
- **On backend switch:** reapply share group assignments (a guided re-ACL step).

---

## 5. What this changes

### Base image (OS layer)
- `samba` + `samba-ad-dc` + winbind **and** SSSD (`sssd-ad`, `sssd-ldap`) present
  on **x86_64 and aarch64** — the backends need different glue.
- Only client/daemon config lives in the image; directory **data** does not.

### Application
- `login.pm` → file-based admin auth (done).
- `users.pm` / `groups.pm` → editable via the backend's tool when **owned**
  (`samba-tool` for AD-DC, `smbpasswd`/`pdbedit`+posix for Local); read-only
  pickers when **consumer**; gated on realm presence.
- `users_info` / `groups_info` (`easynas.pm`) → `getent passwd|group` through
  NSS (filtered by the uid/gid range) — backend-agnostic.
- `realm.pl` (realm addon) → configure / status / leave for all backends.
- `samba.pm` → correct service per backend; shares carry `force group` + setgid.

### Config partition (Layer 2)
- `/etc/easynas/admin.conf`, `/etc/easynas/realm.conf` → persistent.
- Local account store / `/var/lib/samba` (owned backends) → persistent.
- winbind / SSSD cache → ephemeral.

### Immutable-design impact
- Supersedes §8.3: Layer 2 is the admin credential file + realm config + the
  active owned backend's account store, all on the config partition.

---

## 6. Resolved decisions

- **Management auth:** single file-based admin, never a local/directory account.
- **Admin initial password:** first-boot console prompt; no default.
- **Realm = pluggable backend:** **Local (Samba)**, **AD** (local DC or join
  external), **OpenLDAP (external)**; **switchable**.
- **Glue:** winbind for local-DC / AD-member; SSSD for OpenLDAP; `pam_unix` +
  files for Local.
- **uid/gid stability:** RFC2307 / posixAccount explicit numbers for directory
  backends (EasyNAS owns the pool on a local DC); persisted local store for Local.
- **Ownership:** per-share **group** ownership (setgid + `force group` + ACLs);
  pre-realm volumes `root:root`; guest shares map to `nobody`.
- **Owned vs consumer:** Users/Groups editable for Local + AD-local-DC,
  read-only for AD-join + OpenLDAP.
- **Architecture:** realm supported on x86_64 **and** aarch64.

## 7. Open items

- [ ] Internal DNS coexistence with NetworkManager on a **local DC** — the top
      risk; validate in the Phase-2 spike.
- [x] Persist `/etc/easynas` + `/var/lib/samba` on the config partition — **done
      (Phase 7)**: bind-mounted by `firstboot.sh`, DC re-applied on boot by
      `realm-apply.sh`. Still open: the **Local** backend's system accounts
      (`/etc/passwd`) are not persisted; the AD backends avoid this.
- [ ] The config partition is **512M** — confirm it's enough for the AD DC
      database (a small directory is ~50-100 MB); consider enlarging for AD-DC.
- [ ] Confirm samba/winbind/SSSD packages install on the aarch64 repos.
- [ ] Backend **switch** flow: reapply share group ownership after a re-number.
- [ ] NFS version policy: standardize on **NFSv4 + idmap** (or squash to group).
- [ ] Migration for pre-existing local accounts into a chosen owned backend.
- [ ] OpenLDAP: schema assumptions (posixAccount/posixGroup), TLS, bind identity.

---

## 8. Phased plan

1. **Admin credential file + `login.pm`** — done (Phase 1).
2. **VM spike (AD local DC)** — **done**: validated 11/11 + reboot on openSUSE
   Tumbleweed (see §10). The realm *addon* that runs this sequence is not built
   yet.
3. **Owned-backend user/group CRUD** — **done (code)**: `get_realm`, `samba-tool`
   / local dispatch, consumer read-only guard, `users_info`/`groups_info` via
   `getent`. Awaits real-DC exercise on the appliance.
4. **Ownership** — **done (Samba + NFS)**: per-share group ownership — `samba.pm`
   (setgid + `force group`, guest→nobody, no-group→`root:root`) and `nfs.pm`
   (setgid chown; NFS has no force group). UI resolves the owner via `stat`/NSS.
   Other sharing addons (FTP/AFP/…) can follow the same one-liner when needed.
5. **Consumer backends** — **done (code)**: `realm-join.sh` (AD member, winbind
   `rid` idmap) and `realm-ldap.sh` (external OpenLDAP via SSSD, NSS+PAM only —
   SMB out of scope). Realm addon + `realm-apply.sh` dispatch per backend;
   `/etc/samba` + `/etc/sssd` persisted. Awaits a real external AD/LDAP to test.
6. **Backend switching** — **done**: leave/configure any backend (realm addon),
   plus the guided re-ACL — the Samba share list flags stale ownership, offers
   per-share group reassignment, and a "Resync ownership" bulk re-chown to
   current gids.
7. **Persistence + migration** — **done**: `/etc/easynas`, `/var/lib/samba`,
   `/etc/samba`, `/etc/sssd` bind-mounted from the config partition; realm
   re-applied on boot (survives reboot/reinstall); pre-existing local accounts
   importable into a DC with their uid preserved (`realm-import.sh`).
   **Still to do:** local-backend `/etc/passwd` persistence (deliberately not
   bind-mounted — the owned-DC path is the persistent route; documented
   limitation), and the real-build validation matrix (x86_64 + ARM, each
   backend).

The **realm addon** (configure/status/leave for local + ad-dc) is also built;
external backends (ad-member, ldap) remain for Phase 5.

---

## 9. Per-addon integration

Realm support is not automatic — it depends on how each addon authenticates.
The rule (§3) is: an addon that speaks **PAM + NSS** (or Samba's native passdb)
consumes any backend for free; an addon with its own credential store does not.
Three categories:

- **Realm-backed** — authenticate the human accessing a share, through PAM+NSS
  or native SMB. These support **all** backends (Local / AD / OpenLDAP)
  identically, with no per-addon code beyond pointing their PAM stack at the
  realm. This is the set that matters for "who can access my shares."
- **Ownership-only** — no per-user auth of their own, but they rely on stable
  NSS numbers for file ownership.
- **Self-authenticating** — their own credential store (or no auth); the realm
  is irrelevant. Some *could* be wired in later, marked "optional" below.

| Addon | Auth mechanism | Category | Notes |
|-------|----------------|----------|-------|
| **Samba (SMB)** | native (winbind / passdb) | Realm-backed | uses the active backend directly |
| **SSH** | PAM + NSS | Realm-backed | free from any backend |
| **FTP** (pure-ftpd) | PAM + NSS | Realm-backed | point its PAM service at the realm |
| **AFP** (netatalk) | PAM + NSS | Realm-backed | point its PAM service at the realm |
| **NFS** | numeric uid/gid via NSS | Ownership-only | export/host based; per-user needs NFSv4 + krb5 |
| **rsyncd** | own `rsyncd.secrets` / over SSH | Self-auth (optional) | realm-backed only if run over SSH |
| **RADIUS** (freeradius) | own user store | Self-auth (optional) | freeradius LDAP module = future per-addon work |
| **TFTP** | none (anonymous) | Self-auth | no user auth |
| **DLNA** (minidlna) | none (serves everyone) | Self-auth | no per-user auth |
| **MariaDB** | SQL user table | Self-auth | own users |
| **iSCSI** | CHAP secrets in target config | Self-auth | own credentials |
| **LXC** | container mgmt, not user auth | N/A | — |

**The realistic promise:** the realm is one user store for the human
file-access protocols — **SMB, SSH, FTP, AFP** (plus NFS ownership) — across all
backends. App-level services (MariaDB, RADIUS, iSCSI, …) keep their own
credentials, as they do on every NAS.

Optional future integrations: **RADIUS → LDAP** and **rsyncd → over-SSH** are the
only self-auth addons worth wiring to the realm, and only on request.

---

## 10. Spike findings — AD local DC on openSUSE

Validated by `tools/realm-dc-spike.sh` on openSUSE Tumbleweed (Samba 4.24):
the local-DC backend works, but only after these non-obvious requirements.
Standing up the DC on a clean image needs all of them.

### Base image package list (KIWI) — **added (x86_64 + aarch64)**
- [x] `samba-ad-dc` + `samba-winbind` + `samba-client`
- [x] `python3-cryptography` — samba-tool runtime dep, **not** pulled in by
      samba-ad-dc; without it `samba-tool` dies with `ModuleNotFoundError`.
- [x] `krb5-server` — openSUSE builds Samba AD DC against **MIT Kerberos**, so
      the DC spawns the MIT KDC (`krb5kdc`); without it the DC exits with
      `mitkdc child process exited`.
- [x] `diffutils` — the samba apparmor ExecStartPre needs `diff` (non-fatal).
- [x] `sssd` + `sssd-ldap` — for the external OpenLDAP backend.
- [ ] confirm all of the above actually install/build on the **aarch64** repos
      (needs a real ARM build).

### Realm addon — local-DC provisioning steps (in order)
- [ ] **hostname ≠ NetBIOS domain** — provision refuses when the short hostname
      equals the domain; set/keep a distinct DC hostname.
- [ ] **DNS ordering** — keep `resolv.conf` on an upstream forwarder during
      install/provision; only switch it to `127.0.0.1` **after** the DC is
      confirmed active (else the box has no DNS and nothing resolves).
- [ ] **NetworkManager `dns=none`** — drop a conf.d snippet so NM stops managing
      `resolv.conf`, or the DC-DNS choice is overwritten.
- [ ] **`mit kdc command`** — pass the real MIT KDC path
      (`/usr/lib/mit/sbin/krb5kdc` or `/usr/sbin/krb5kdc`) to provision /
      smb.conf; samba's default path is wrong on openSUSE.
- [ ] **nsswitch** — openSUSE keeps the vendor default in `/usr/etc`; seed
      `/etc/nsswitch.conf` from there before adding `winbind`.
- [ ] **Kerberos** — copy `/var/lib/samba/private/krb5.conf` to `/etc/krb5.conf`
      (do not symlink).
- [ ] provision with `--use-rfc2307`; persist `/var/lib/samba` on the config
      partition.

### App (user/group management)
- [x] **groups: `group add` + `group addunixattrs <gid>`**, not
      `group add --gid-number` — the latter does not set an NSS-visible
      gidNumber, so the group never resolves via `getent`. (Fixed in groups.pm.)
- [ ] users: `user create --uid-number/--gid-number` works and yields a stable
      RFC2307 uid (confirmed: `getent passwd` returns the assigned number).

### Validated behaviours
- DC service active; internal DNS serves SRV records and forwards upstream.
- winbind NSS resolves directory users/groups; **uid is the RFC2307 number**
  (stable ownership, not dynamic idmap).
- Authentication works via winbind (`wbinfo -a`) and SMB (`smbclient`).
- [x] **DNS + winbind survive a reboot** with NetworkManager — `--validate-only`
      after `reboot` passed 11/11 (Samba 4.24, openSUSE Tumbleweed). The
      local-DC topology's top risk is closed.
