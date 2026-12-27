---
title: Privacy policy
description: What EasyNAS and its website and portal collect, why, and for how long, and what EasyNAS Cloud Backup does with the cloud account you connect.
---

<!-- EasyNAS's own policy. The other EasySYS projects have theirs in EasySys-web
(docs/privacy.md, easysys.io/privacy/), which links here. EasyNAS's Google app
names this page: keep the Cloud Backup section, and the address.
startup/check_update.pl sends what "EasyNAS statistics" says, and EasyNAS-Portal
keeps what "EasyNAS account" says: change them together. -->

# Privacy policy

*Last updated: 27 December 2026*

This policy explains what EasyNAS learns about you, what we do with it, and the
choices you have. In short:

- **Your files stay on your NAS.** They never come to us.
- **Your NAS sends us a few statistics,** which you can turn off from EasyNAS 2.4.
- **An account is optional.** It has your email address and the list of the
  NASes you add to it, and you can delete it yourself at any time.
- **Our website counts visits** with Google Analytics, but only if you accept.
- **Cloud Backup** sends your backups straight from your NAS to the cloud account
  you connect, never to us.

## Who we are

EasyNAS is part of the EasySYS project, which runs everything this policy
covers. For anything about this policy or your data, write to
[support@easysys.io](mailto:support@easysys.io).

## What this covers

| What | |
|---|---|
| EasyNAS | The software on your NAS |
| [easynas.org](https://easynas.org) | The website and documentation |
| [my.easynas.org](https://my.easynas.org) | The portal, where you can register your NAS |
| [repo.easysys.io](https://repo.easysys.io) | Where EasyNAS's images and updates are downloaded from |

The other EasySYS projects have
[their own policy](https://easysys.io/privacy/). Sites we only link to, such as
GitHub, Discord and X, have theirs too.

## The software on your NAS

EasyNAS runs on your own hardware. Your files, users, passwords and settings
stay there. It sends us only the [statistics](#easynas-statistics) and, if you
register it, what is needed for its [registration](#easynas-account).

To do its work, a NAS also contacts servers that aren't ours: openSUSE's for
system updates, time servers for its clock, and those of the add-ons you use,
such as the source of container images or the sites you download from. Like any
server on the internet, they see your IP address. Their own policies apply.

## EasyNAS statistics

A NAS running EasyNAS checks for updates every 6 hours. Each time, it also
sends us:

- **An ID.** From EasyNAS 2.4, a random one that the NAS makes for itself,
  shown under **About**. Before that, the hardware ID (system UUID) of the
  computer it runs on.
- **The EasyNAS version.**
- **The processor type,** such as `x86_64` or `aarch64`.
- **Its internet address (IP address).** From EasyNAS 2.4, the NAS doesn't send
  it: we see it when the NAS contacts us, as every web server does, and keep the
  last one with the statistics. Before EasyNAS 2.4, the NAS sends it. To find it
  out, it asks [ifconfig.io](https://ifconfig.io), a service we don't run, which
  therefore sees that address too.

From EasyNAS 2.4, we work out from that address which country the NAS is in. We
do this on our own server, without sending the address to anyone, and don't keep
the country. It is only a guess.

It never sends your files, the names of files, folders or users, passwords or
settings.

We use the statistics to see how many NASes run EasyNAS, which versions, on what
hardware and in which countries, so we know what to support. From EasyNAS 2.4, the administrators
of [my.easynas.org](https://my.easynas.org) can also see a list of the NASes that
aren't registered: the ID, version, processor type, last internet address and
country of each, and when it first and last sent statistics. We don't use them to find out who you are, and we don't
share them. If you register your NAS, its ID is also in your
[account](#easynas-account). Statistics are deleted after 90 days: from EasyNAS
2.4, 90 days after your NAS last sent any. We keep how many NASes there were on
each day, which is only a number.

**To turn them off,** from EasyNAS 2.4: clear **Send statistics to the EasyNAS
project** in **Settings**. The NAS still checks for updates, which leaves the
usual [server logs](#server-logs). A NAS that you registered at
[my.easynas.org](https://my.easynas.org) still sends its ID, version and
processor type there, and we keep its last internet address, until you remove it
from your account.

Legal basis: our legitimate interest in knowing which versions and hardware are
in use, and where (GDPR Article 6(1)(f)).

## EasyNAS account

You can open a free account at [my.easynas.org](https://my.easynas.org) and
register your NASes in it. EasyNAS works the same without one.

**What we keep about you:**

- **Your email address,** to sign you in and to send you mails about the account
  itself, such as to choose a new password. We send no advertising.
- **Your password,** only in a scrambled form (a hash) that can't be turned back
  into the password.
- **When you opened the account.**

**What we keep about each NAS you add:** its ID, the name you give it, when you
added it, its EasyNAS version and processor type, when it last contacted us and
from which internet address (IP address), and a scrambled form of the key it
identifies itself with. The administrators of the portal also see the country
that address is in, worked out in the same way as for the
[statistics](#easynas-statistics).

A registered NAS contacts us every 6 hours, to ask whether it is still
registered. This doesn't depend on the statistics setting: remove the NAS from
your account to end it.

**Who can see it:** you, and the administrators of the portal. We don't sell it
or share it.

**For how long:**

- Until you delete the account, under **My account**. Your address, your
  password, and the names and details of your NASes are then deleted at once.
- **Of a NAS that you remove, or that was in a deleted account,** we keep only its
  ID, its scrambled key and when it was added and removed, for 400 days and tied
  to no account. This is how the NAS learns that it isn't registered any more.
- **Backups** of the portal keep deleted data for about two weeks more.
- **If you ask for an account but don't finish,** the link we mail you, and your
  address with it, expire after a day.

To stop people from guessing passwords, the portal counts attempts for each IP
address. For that, it keeps the address only in a scrambled form, for no more
than two hours.

**Cookie:** the portal uses one cookie, `easynas-portal`. It keeps you signed in
and protects the forms, and it expires 7 days after your last visit. The portal
can't work without it, so it doesn't ask. It has no analytics and no other
cookies.

Legal basis: providing the account you asked for (GDPR Article 6(1)(b)), and our
legitimate interest in keeping it secure (Article 6(1)(f)).

## EasyNAS Cloud Backup

Cloud Backup is an optional EasyNAS add-on. It copies volumes from your NAS to
a cloud storage account that you connect: Google Drive, Box or Dropbox. It
runs on your NAS, and your files go straight from the NAS to that account.
EasySYS runs no server in between and never receives your files, your account
details or the sign-in token.

### Google Drive

When you connect Google Drive, Google asks you to let EasyNAS use only the
Drive files it creates (Google's `drive.file` permission). With it:

- **What EasyNAS can access:** the `EasyNAS` folder it creates in your Drive
  and the files in it. It can't see, change or delete anything else in your
  Drive. It also reads your Drive's total, used and free storage, to show it
  on the Cloud Backup page.
- **What it's used for:** only to upload your backups, keep and list their
  older versions, restore them, and delete old versions as you set. Nothing
  else.
- **Where it's kept:** the sign-in token is stored only on your NAS, in a file
  that only the system's administrator account (root) can read. Your files
  are stored in your own Drive, under Google's terms and
  [privacy policy](https://policies.google.com/privacy).
- **Who it's shared with:** no one. It isn't sent to EasySYS, sold, used for
  advertising, or used to develop, improve or train AI or machine learning
  models.
- **Encryption:** if you turn on encryption for a backup, file names and
  contents are encrypted on your NAS before they're uploaded, so Google sees
  only scrambled names.

To disconnect, remove the account on the Cloud Backup page (remove the
backups that use it first). This deletes the token from your NAS. You can also
withdraw EasyNAS's access at any time in your
[Google Account's permissions](https://myaccount.google.com/permissions).
Backups already in your Drive stay there until you delete them.

EasyNAS's use and transfer to any other app of information received from
Google APIs will adhere to the
[Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy),
including the Limited Use requirements.

If you connect Google Drive with your own app key, under **Advanced**, you
sign in to your own Google app instead of EasyNAS's. EasyNAS still uses the
access only as described here.

### Box and Dropbox

Box and Dropbox sign in through the app of rclone, the open-source tool
EasyNAS uses for the transfers. As with Google Drive, the token stays on your
NAS, your files go straight to your account, and nothing is sent to EasySYS.
Box's and Dropbox's own privacy policies cover what's stored with them.

## Our websites

### Server logs

Like almost every web server, ours record each request: your IP address, the
date and time, the page or file asked for, the response, the page you came
from, and your browser's user agent. This happens on easynas.org, on the portal
and on the package repository, also when your NAS checks for updates, sends its
statistics or asks about its registration.

We use these logs only to keep the servers running and secure: to find errors,
and to notice and stop abuse. We don't use them to build profiles or to find
out who you are, and we don't share them. They are deleted automatically after
a limited time, normally a few weeks.

Legal basis: our legitimate interest in running secure, working websites
(GDPR Article 6(1)(f)).

### Google Analytics, only if you accept

On easynas.org, a banner asks whether you accept cookies. If you decline, or
ignore the banner, Google Analytics isn't loaded and nothing is sent to Google.
The portal, the software and the package repository don't use it at all.

If you accept, Google Analytics 4 records which pages you read, how you got to
the site, what you searched for on it, your browser, device and screen size,
and your approximate location (country and city). It sets the cookies `_ga`
and `_ga_<ID>`, which last up to two years and let it tell a returning visitor
from a new one. Google Analytics 4 does not store your IP address: Google uses
it to estimate your location and then discards it.

We use this only to see which pages are read and whether searches find what
people need, so the documentation can be improved. We see totals and trends,
not individual people. Data is kept in Google Analytics for no longer than
14 months, the most it allows.

Google LLC processes this data for us, and it may be processed in the United
States. Google is certified under the EU–US Data Privacy Framework. See
[how Google uses information from sites that use its services](https://policies.google.com/technologies/partner-sites).

Legal basis: your consent (GDPR Article 6(1)(a)). To withdraw or change it,
click **Cookie settings** at the bottom of any page.

### Stored in your browser

easynas.org keeps a few things in your browser's storage: your choice on the
cookie banner, light or dark mode, and some state for search and page
navigation. They stay in your browser and aren't sent to us.

### Fonts and scripts

Fonts, scripts and images are served from our own servers. Apart from Google
Analytics, if you accept it, our websites don't make your browser contact anyone
else.

## Email

If you write to us, we use your email address and what you send us to answer
you, and we keep the conversation for as long as it's needed to help you.

Legal basis: our legitimate interest in answering you, or taking the steps you
asked for (GDPR Article 6(1)(b) and (f)).

## What we don't do

We don't sell or rent data, show ads, use ad or tracking networks, or build
profiles of the people who use EasyNAS.

## Your rights

Depending on where you live, and in particular under the GDPR, you can ask us
for a copy of the personal data we have about you. You can also ask us to
correct it, delete it, limit how we use it or send it to you in a portable
form, and you can object to how we use it. Where we rely on your consent, you
can withdraw it at any time, which doesn't affect what was done before.

In the portal, you can change your email address and delete your account
yourself. For anything else, write to
[support@easysys.io](mailto:support@easysys.io). We usually can't link server
logs, analytics or the statistics of a NAS that isn't registered to a person, so
we may not be able to find data about you in them. If you send us the ID of your
NAS, we can find its statistics and delete them.

If you think we've handled your data wrongly, please tell us first. You also
have the right to complain to the data protection authority where you live or
work.

## Children

EasyNAS is for people who run a NAS, and isn't aimed at children. We don't
knowingly collect data about children.

## Changes to this policy

When this policy changes, we'll update it here and change the date at the
top.
