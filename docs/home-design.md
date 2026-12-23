# Home

The first page (`dashboard.pm`, `templates/easynas/dashboard.html.ep`,
`public/js/easynas-home.js`), since 2.4.0: how the NAS is, widgets, and the
favourite apps. Internal notes; not on the website.

## How it is put together

The page comes at once, without any figures. Its script then asks for each
part by itself, so a slow one holds up nothing else:

| Request | Gives | Again after |
|---|---|---|
| `/?action=status&part=health` | the line on top, Storage, Disks | 60 s |
| `/?action=stats` | processor, memory, network counters | 3 s |
| `/?action=status&part=people` | Connected now | 15 s |
| `/?action=status&part=messages` | Messages | 30 s |
| `/?action=status&part=<program>` | an add-on's widget (Shared folders is one too) | 15 s (folders: 60 s) |

Each is asked for once when the page opens. After that, nothing is while the
page is in the background (what came due is, as soon as it is looked at again),
nor for a hidden widget (but `health`, always).

**The line on top cannot be hidden.** It says the worst thing first: a file
system's state, one that should be mounted and is not, one that is 90% full, a
failing disk, a cloud backup that failed. "One disk can fail without losing a
file" comes from what the files and btrfs's own records are really kept as,
not from the level that was asked for.

**Widgets only show.** They change nothing and need no new right of root.
"Connected now" reads the kernel's list of connections (`/proc/net/tcp`),
which has addresses; the names of the users would take root. Virtualization
reads each container's control group (`/sys/fs/cgroup/lxc.payload.<name>`:
`cpu.stat`, `cgroup.events`), so it lists the running ones only, with their
share of all the cores. Shared folders shows the sizes the file system counts
(quotas), never `du`.

## An add-on's widget

1. In its `.easynas` file: `<widget>yes</widget>`.
2. In its controller, a function `home_widget` (no arguments) that gives:

```perl
sub home_widget {
  return { big => '2 running', sub => 'film.iso, 3m left',   # the two lines
           percent => 64,            # a bar; leave out for none
           level => '',              # '', 'warn' or 'bad': the colour
           rows => [ { name => 'film.iso', text => '8 MB/s', percent => 64, level => '' } ] };
}                                    # rows: when the widget is wide
```

All of it is text, shown as it is. It is asked every 15 seconds in the web
interface's only process, so it must be quick: read a state file, or ask a
local service; no `zypper`, no other computer. If it dies, the widget says
"Could not be read" and `easynas.log` says why. The title is the add-on's
name, and the widget leads to its page.

A new widget is shown last to an administrator who arranged their own Home,
and goes when the add-on is removed. System (CPU and Memory in one) is spare:
not shown until someone adds it.

## What each administrator chose

`/etc/easynas/home.json` (the web interface's, 0600), by user name:

- `widgets`: `[[name, "small" or "wide"], ...]` in order, and `hidden`.
- `favourites`: the apps in the row, in order (at most 7).

A widget in neither list came since, and is shown. The row starts empty, and is
not there at all until an administrator adds an app: the menu has them all. `POST /home` saves it (`layout=<JSON>`) or forgets it
(`reset=1`), and keeps only names that exist. A broken file gives the standard
Home. A factory reset deletes it.

## The background

Settings, Appearance: one of four (`@BACKGROUNDS` in `easynas.pm`: rings,
mountains, sea, dunes), the same for everyone and on the sign-in page. Its name
is in `/etc/easynas/background`; the layouts put it on `<html>` as
`data-background`, and `css/easynas.css` draws it. The rings are a gradient; the
others are our own drawings, `images/backgrounds/<name>-day.svg` and
`-night.svg`. Text stands on them, so by day they stay light and by night dark.
A new one needs its two drawings, its rules in the stylesheet, its name in the
list and `settings_background_<name>`. A factory reset goes back to the rings.
