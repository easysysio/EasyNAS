#!/bin/sh
# EasyNAS addon install/update queue.
#
# Two modes, both run as root (by the root helper, easynas-root addons):
#   addon-worker.sh enqueue <install|update> <package>
#       Append one op to the FIFO queue (click order) and flag activity.
#   addon-worker.sh            (no args)
#       Drain the queue one op at a time. Started -- possibly redundantly --
#       after every enqueue; a drain-lock keeps exactly one drainer running,
#       and it loops until the queue is empty, so an op appended while it runs
#       is still processed. zypper can't run concurrently anyway, so this
#       serialization is required, not just cosmetic.
#
# State, in /run/easynas (root's; read by the addons page). Not under
# /etc/easynas: easynas makes files there, and could leave a link where root
# is about to write.
#   addonq      pending ops, one "<op>\t<package>" line per op, in order
#   addonq.cur  the op currently running (absent when idle):
#               "<op>\t<package>\t<size of update.log when it started>\t<ops
#               done before it>", for update_progress() in easynas.pm
#   addonq.done the ops this run has finished, "<package>\t<done|failed>"
#   update.status  "updating" while the queue is active (drives the banner),
#               until the web interface has been restarted: a page reloads once
#               when it goes, and by then there is something to answer it
# The catalog (<package>.addon, easynas.updates) is in /etc/easynas/addons,
# root's too.
set -u
DIR=${EASYNAS_ADDONQ_DIR:-/run/easynas}
QUEUE="$DIR/addonq"
CUR="$DIR/addonq.cur"
DONE="$DIR/addonq.done"
LOG=${EASYNAS_UPDATE_LOG:-/var/log/easynas/update.log}
SYSTEMCTL=${EASYNAS_SYSTEMCTL:-/usr/bin/systemctl}
ROOT=${EASYNAS_ROOT_HELPER:-/easynas/startup/easynas-root}
# The progress bar reads zypper's output, so it has to be in English.
export LC_ALL=C.UTF-8
mkdir -p -m 0755 "$DIR"

valid_pkg() { case "$1" in easynas|easynas-[a-z0-9-]*) return 0 ;; *) return 1 ;; esac; }

# zypper ends with 7 while another one holds its lock: the check for updates
# (check_update.pl, which a change of the update channel starts too), or one at
# the console. Run the command again until it is free, 10 minutes at most.
when_free() {
    tries=0
    while :; do
        "$@"; status=$?
        [ "$status" -eq 7 ] && [ "$tries" -lt 120 ] || return "$status"
        tries=$((tries + 1))
        sleep 5
    done
}

##### enqueue mode #####
if [ "${1:-}" = "enqueue" ]; then
    op="${2:-}"; pkg="${3:-}"
    case "$op" in install|update) ;; *) exit 2 ;; esac
    valid_pkg "$pkg" || exit 2
    ( flock 8; printf '%s\t%s\n' "$op" "$pkg" >> "$QUEUE" ) 8>>"$QUEUE.lock"
    echo updating > "$DIR/update.status"
    exit 0
fi

##### drain mode #####
# One drainer only; another holder will see our queued line, so just leave.
exec 9>>"$DIR/addonq.drainlock"
flock -n 9 || exit 0

# Take the next op. It is in addonq.cur before it leaves the queue, so whoever
# counts the two never finds an op missing.
finished=0
pop() {
    ( flock 8
      [ -s "$QUEUE" ] || exit 1
      next=$(head -n1 "$QUEUE")
      size=$(wc -c < "$LOG" 2>/dev/null | tr -d ' ')
      printf '%s\t%s\t%s\n' "$next" "${size:-0}" "$finished" > "$CUR.new"
      mv -f "$CUR.new" "$CUR"
      printf '%s\n' "$next"
      tail -n +2 "$QUEUE" > "$QUEUE.new" 2>/dev/null
      mv -f "$QUEUE.new" "$QUEUE" 2>/dev/null
    ) 8>>"$QUEUE.lock"
}

# Track whether anything changed this drain. Both installs and updates need a
# web-app restart at the end: an install adds a route (registered only at
# startup), and an update replaces a controller's .pm, which Mojolicious also
# loads only at startup -- so without the restart an updated addon keeps running
# its OLD code and typically breaks.
did_change=0
rm -f "$DONE"

while :; do
  while :; do
    line=$(pop) || break
    [ -n "$line" ] || break
    op=${line%%	*}
    pkg=${line#*	}
    valid_pkg "$pkg" || continue

    echo updating > "$DIR/update.status"

    if [ "$op" = "install" ]; then
        when_free zypper -n --gpg-auto-import-keys install "$pkg" >>"$LOG" 2>&1
    else
        # phpMyAdmin is the distro's package: updating the add-on alone
        # would leave it, and what serves it, as they are.
        extra=
        [ "$pkg" = easynas-srv-phpmyadmin ] && extra="phpMyAdmin nginx php8-fpm"
        when_free zypper -n --gpg-auto-import-keys update "$pkg" $extra >>"$LOG" 2>&1
    fi
    rc=$?
    # Installed all the same: a reboot or zypper restart is advised (102, 103),
    # another repository was skipped (106), a package's script failed (107).
    case "$rc" in 0|102|103|106|107) result=done ;; *) result=failed ;; esac
    [ "$rc" -eq 0 ] || echo "[addon-worker] $op $pkg: zypper ended with $rc ($result)" >>"$LOG"
    if [ "$result" = done ]; then
        did_change=1
        [ "$pkg" = easynas-srv-phpmyadmin ] &&
            "$SYSTEMCTL" try-restart easynas-phpmyadmin-fpm.service easynas-phpmyadmin.service
    fi

    # Reflect the new state: refresh this addon's info and the pending-update
    # list so the grid and the sidebar badge are correct on the next reload.
    # (By the root helper: when zypper fails they stay as they were.)
    when_free "$ROOT" zypper info "$pkg" 2>/dev/null
    when_free "$ROOT" zypper update-list 2>/dev/null
    printf '%s\t%s\n' "$pkg" "$result" >> "$DONE"
    finished=$((finished + 1))
  done

  # Restart the web app once, after the whole queue drains, if anything
  # installed or updated -- so new routes register AND updated controller/
  # template code is actually loaded (Mojolicious reads controllers only at
  # startup). This worker runs in its own transient systemd unit (systemd-run
  # --collect), so it survives the restart and still exits cleanly.
  [ "$did_change" = 1 ] && "$SYSTEMCTL" restart easynas.service
  did_change=0

  # An op queued meanwhile: its own worker left at the drain-lock above.
  [ -s "$QUEUE" ] || break
done

# All done: clear the current op and the banner flag.
rm -f "$CUR" "$DONE" "$DIR/update.status"
