---
title: Privacy policy
description: What the EasySYS websites collect about visitors, why, and for how long, what a NAS running EasyNAS sends, and what EasyNAS Cloud Backup does with the cloud account you connect.
---

<!-- This policy is published twice: at easysys.io/privacy/ (EasySys-web,
docs/privacy.md) and at easynas.org/privacy/ (EasyNAS, docs/privacy.md),
because EasyNAS's Google app needs a privacy policy on its own domain.
Change both copies together. -->

# Privacy policy

*Last updated: 26 December 2026*

This policy explains what the EasySYS websites learn about you when you visit
them, what we do with it, and the choices you have. In short: the sites have
no accounts, no forms and no advertising. They count visits with Google
Analytics, but only after you accept, and you can change your mind at any
time. A NAS running EasyNAS sends us a few statistics, which you can turn off
from EasyNAS 2.4. EasyNAS Cloud Backup sends your backups straight from your NAS to the
cloud account you connect, never to us.

## Who we are

The EasySYS websites are run by the EasySYS project. For anything about this
policy or your data, write to
[support@easysys.io](mailto:support@easysys.io).

## Which sites this covers

| Site | What it is |
|---|---|
| [easysys.io](https://easysys.io) | The EasySYS suite |
| [easywaf.easysys.io](https://easywaf.easysys.io) | EasyWAF documentation |
| [easyvault.easysys.io](https://easyvault.easysys.io) | EasyVault documentation |
| [easylog.easysys.io](https://easylog.easysys.io) | EasyLog documentation |
| [easydc.easysys.io](https://easydc.easysys.io) | EasyDC documentation |
| [easydecoy.easysys.io](https://easydecoy.easysys.io) | EasyDecoy documentation |
| [easynas.org](https://easynas.org) | EasyNAS documentation |

It also covers the package repository at
[repo.easysys.io](https://repo.easysys.io), where packages and images are
downloaded from. The repository has no analytics and sets no cookies.

It does not cover sites we only link to, such as GitHub, Discord and X. They
have their own privacy policies.

The EasySYS software runs on your own systems, and what it stores stays there.
There are two exceptions, both in EasyNAS: it sends us a few
[statistics](#easynas-statistics), and its Cloud Backup add-on copies your
files to a cloud account you choose: see
[EasyNAS Cloud Backup](#easynas-cloud-backup) below.

## What we collect, and why

### Server logs

Like almost every web server, ours record each request: your IP address, the
date and time, the page or file asked for, the response, the page you came
from, and your browser's user agent. This happens on every site and on the
package repository, including when your servers download a package or check
for updates there.

We use these logs only to keep the sites running and secure: to find errors,
and to notice and stop abuse. We don't use them to build profiles or to find
out who you are, and we don't share them. They are deleted automatically after
a limited time, normally a few weeks.

Legal basis: our legitimate interest in running secure, working websites
(GDPR Article 6(1)(f)).

### Google Analytics, only if you accept

On every site, a banner asks whether you accept cookies. If you decline, or ignore the banner, Google Analytics isn't loaded
and nothing is sent to Google.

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

### Email

If you write to us, we use your email address and what you send us to answer
you, and we keep the conversation for as long as it's needed to help you.

Legal basis: our legitimate interest in answering you, or taking the steps you
asked for (GDPR Article 6(1)(b) and (f)).

### Stored in your browser

The sites keep a few things in your browser's storage: your choice on the
cookie banner, light or dark mode, and some state for search and page
navigation. They stay in your browser and aren't sent to us.

### Fonts and scripts

Fonts, scripts and images are served from our own servers. Apart from Google
Analytics, if you accept it, the sites don't make your browser contact anyone
else.

## EasyNAS statistics

A NAS running EasyNAS checks for updates every 6 hours. Each time, it also
sends us:

- **An ID.** From EasyNAS 2.4, a random one that the NAS makes for itself,
  shown under **About**. Before that, the hardware ID (system UUID) of the
  computer it runs on.
- **The EasyNAS version.**
- **The processor type,** such as `x86_64` or `aarch64`.
- **Before EasyNAS 2.4, its internet address (IP address).** To find it out, the
  NAS asks [ifconfig.io](https://ifconfig.io), a service we don't run, which
  therefore sees that address too. From EasyNAS 2.4, the NAS doesn't ask for its
  address or send it, and we don't keep it with the statistics.

It never sends your files, the names of files, folders or users, passwords or
settings.

We use the statistics to see how many NASes run EasyNAS, which versions and on
what hardware, so we know what to support. From EasyNAS 2.4, the administrators
of [my.easynas.org](https://my.easynas.org) can also see a list of the NASes that
aren't registered: the ID, version and processor type of each, and when it first
and last sent statistics. We don't use them to find out who you are, and we don't
share them. They are deleted after 90
days: from EasyNAS 2.4, 90 days after your NAS last sent any. We keep how many
NASes there were on each day, which is only a number.

**To turn them off,** from EasyNAS 2.4: clear **Send statistics to the EasyNAS
project** in **Settings**. The NAS still checks for updates, which leaves the
usual [server logs](#server-logs). A NAS that you registered at
[my.easynas.org](https://my.easynas.org) still sends its ID, version and
processor type there, until you remove it from your account.

Legal basis: our legitimate interest in knowing which versions and hardware are
in use (GDPR Article 6(1)(f)).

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

## What we don't do

We don't sell or rent data, show ads, use ad or tracking networks, or build
profiles of visitors. The sites have no accounts and no forms.

## Your rights

Depending on where you live, and in particular under the GDPR, you can ask us
for a copy of the personal data we have about you. You can also ask us to
correct it, delete it, limit how we use it or send it to you in a portable
form, and you can object to how we use it. Where we rely on your consent, you
can withdraw it at any time, which doesn't affect what was done before.

To use these rights, write to
[support@easysys.io](mailto:support@easysys.io). Note that we usually can't
link server logs, analytics or statistics to a person, so we may not be able to
find data about you in them. If you send us the ID of your NAS, we can find its
statistics and delete them.

If you think we've handled your data wrongly, please tell us first. You also
have the right to complain to the data protection authority where you live or
work.

## Children

The sites are for system administrators and aren't aimed at children. We
don't knowingly collect data about children.

## Changes to this policy

When this policy changes, we'll update it here and change the date at the
top.
