#!/bin/bash
#
# power.sh {reboot|shutdown}
#
# Stop every installed EasyNAS service, then reboot or power off the appliance.
# Shared by the web UI (Power controller) and the console menu (easynas.sh) so
# power behaves identically from either surface. It asks the root helper
# (easynas-root power) through sudo, so the caller does not need to.
#
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2017
#

action="$1"

# Run as the web interface's user (the web UI and the console menu both do):
# the root helper stops every installed add-on's service cleanly, then
# reboots or powers off.
case "$action" in
    reboot|shutdown) exec sudo -n /easynas/startup/easynas-root power "$action" ;;
    *) echo "usage: power.sh {reboot|shutdown}" >&2; exit 1 ;;
esac
