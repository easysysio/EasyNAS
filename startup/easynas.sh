#!/bin/bash
#========================================================================
# easynas.sh
#
# EasyNAS is free software: You can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2021
#
# Homepage    : https://easynas.org
#
#########################################################################

CHOOSE=""
# Everything that needs root goes through the root helper, which allows only
# what the web interface and this menu need (see startup/easynas-root).
ROOT="sudo -n /easynas/startup/easynas-root"

# The web administrator's credential lives in a file on the config layer, not a
# local account (see docs/identity-design.md). Runs as the easynas user, which
# makes its files in /etc/easynas (conf-perms.sh), so no sudo is needed to write it.
ADMIN_CONF=/etc/easynas/admin.conf

set_admin_password() {
    local p1 p2
    while true ; do
        read -r -s -p "New admin password: " p1 ; echo
        read -r -s -p "Confirm password:   " p2 ; echo
        if [[ -z "$p1" ]] ; then echo "Password cannot be empty." ; continue ; fi
        if [[ "$p1" != "$p2" ]] ; then echo "Passwords do not match, try again." ; continue ; fi
        break
    done
    # The console autologin user is 'easynas', whose files in /etc/easynas are its own
    # ('admin' exists solely as the web-UI login hashed below). Written to a
    # 0600 temp file, then moved over, so it is never readable by others.
    local hash
    hash="$(openssl passwd -6 "$p1")" || { echo "Could not hash the password." ; return 1 ; }
    ( umask 077 && printf 'admin:%s\n' "$hash" > "$ADMIN_CONF.new" ) \
        && chmod 600 "$ADMIN_CONF.new" && mv -f "$ADMIN_CONF.new" "$ADMIN_CONF" \
        || { rm -f "$ADMIN_CONF.new" ; echo "Could not save the admin password." ; return 1 ; }
    unset p1 p2
    echo "Admin password updated."
}

# Two-factor sign-in (lib/EasyNAS/Controller/twofactor.pm), off for admin: for
# whoever lost the phone and the recovery codes. The web interface reads the
# file at each sign-in. One that can't be read any more keeps everybody out, so
# that is moved away.
TWO_FACTOR=/etc/easynas/twofactor.json

two_factor_off() {
    local answer
    if [[ ! -e "$TWO_FACTOR" ]] ; then echo "Two-factor sign-in is off already." ; return 0 ; fi
    read -r -p "Turn off two-factor sign-in for admin (y/n)? " answer
    if [[ "$answer" != [yY]* ]] ; then echo "Nothing was changed." ; return 0 ; fi
    ( umask 077 && /usr/bin/perl -MJSON::PP -0777 -ne '
        my $all = JSON::PP->new->utf8->decode($_); ref $all eq "HASH" or die;
        delete $all->{admin};
        print JSON::PP->new->utf8->canonical->pretty->encode($all);' "$TWO_FACTOR" > "$TWO_FACTOR.new" 2>/dev/null )
    if [[ $? -eq 0 && -s "$TWO_FACTOR.new" ]] ; then
        mv -f "$TWO_FACTOR.new" "$TWO_FACTOR" || { rm -f "$TWO_FACTOR.new" ; echo "Could not turn it off." ; return 1 ; }
        echo "Two-factor sign-in is off for admin."
    else
        rm -f "$TWO_FACTOR.new"
        mv -f "$TWO_FACTOR" "$TWO_FACTOR.unreadable" || { echo "Could not turn it off." ; return 1 ; }
        echo "The settings could not be read, so two-factor sign-in is off for every account."
    fi
}

# The root account's password, for the shell (menu option 9). It is the system's
# own (/etc/shadow), which the web interface cannot read or change, and the
# root helper only sets it from here, not from the web interface. Root has none
# until it is set here; once set, changing it takes the current one.
set_root_password() {
    local state old="" p1 p2
    state=$($ROOT root-password status 2>/dev/null)
    case "$state" in locked|set) ;; *) echo "Could not read the root account's state." ; return 1 ;; esac
    if [[ "$state" = set ]] ; then read -r -s -p "Current root password: " old ; echo ; fi
    while true ; do
        read -r -s -p "New root password (8 or more characters): " p1 ; echo
        read -r -s -p "Confirm password:                         " p2 ; echo
        if [[ "${#p1}" -lt 8 ]] ; then echo "At least 8 characters." ; continue ; fi
        if [[ "$p1" != "$p2" ]] ; then echo "Passwords do not match, try again." ; continue ; fi
        break
    done
    local rc
    if [[ "$state" = set ]] ; then printf '%s\n%s\n' "$old" "$p1" | $ROOT root-password set
    else printf '%s\n' "$p1" | $ROOT root-password set ; fi
    rc=$?
    unset old p1 p2
    case "$rc" in
        0) echo "Root password set." ;;
        3) echo "That is not the current root password." ;;
        *) echo "Could not set the root password." ;;
    esac
    return $rc
}

# The wireless cards. (phy80211: the kernel's mark of one.)
wifi_cards() {
    local d
    for d in /sys/class/net/* ; do
        if [[ -e "$d/phy80211" || -e "$d/wireless" ]] ; then echo "${d##*/}" ; fi
    done
}

# Connect to a Wi-Fi network, for a NAS with no cable to reach the web interface
# by. The root helper finds the networks and joins one; the password goes to
# it on stdin.
connect_wifi() {
    local cards card list=() line used signal security hex ghz name choose pass="" hidden="" i rc
    cards=($(wifi_cards))
    if [[ ${#cards[@]} -eq 0 ]] ; then echo "No wireless card was found." ; return 1 ; fi
    card=${cards[0]}
    if [[ ${#cards[@]} -gt 1 ]] ; then
        echo "Wireless cards: ${cards[*]}"
        read -r -p "Which one? [$card] " choose
        for i in "${cards[@]}" ; do if [[ "$i" = "$choose" ]] ; then card=$i ; fi ; done
    fi
    echo "Looking for networks ..."
    echo
    while IFS=$'\t' read -r used signal security hex ghz ; do
        case "$security" in open|owe|wpa|sae) ;; *) continue ;; esac
        list+=("$security $hex")
        # A name is anyone's text: nothing in it may move the cursor.
        name=$(printf '%b' "$(sed 's/../\\x&/g' <<< "$hex")" | tr -d '\000-\037\177' | LC_ALL=C sed 's/\xc2[\x80-\x9f]//g')
        [[ "$used" = "*" ]] && name="$name  (connected)"
        [[ "$security" = open ]] && name="$name  (no password)"
        printf '%2d. %3s%%  %s\n' "${#list[@]}" "$signal" "$name"
        [[ ${#list[@]} -ge 15 ]] && break
    done < <($ROOT wifi list "$card" 2>/dev/null)
    [[ ${#list[@]} -eq 0 ]] && echo "No networks were found."
    echo " h. A hidden network"
    echo
    read -r -p "Network (Enter to go back): " choose
    if [[ "$choose" = [hH] ]] ; then
        read -r -p "Its name: " name
        [[ -z "$name" ]] && return 1
        hex=$(printf '%s' "$name" | od -An -v -tx1 | tr -d ' \n')
        security=wpa ; hidden=hidden
    elif [[ "$choose" =~ ^[0-9]{1,2}$ ]] && (( 10#$choose >= 1 && 10#$choose <= ${#list[@]} )) ; then
        read -r security hex <<< "${list[10#$choose - 1]}"
    else
        return 1
    fi
    if [[ "$security" = wpa || "$security" = sae ]] ; then
        read -r -s -p "Password: " pass ; echo
        if [[ -z "$pass" ]] ; then
            [[ -z "$hidden" ]] && { echo "Nothing was changed." ; return 1 ; }
            security=open
        fi
    fi
    echo "Connecting (this can take a minute) ..."
    printf '%s\n' "$pass" | $ROOT wifi connect "$card" "$hex" "$security" $hidden 2>/dev/null
    rc=$?
    unset pass
    case "$rc" in
        0) echo "Connected." ;;
        2) echo "That can't be the password: it has 8 to 63 characters, without accents." ;;
        3) echo "The password is not right." ;;
        4) echo "The network was not found. Is it in reach?" ;;
        *) echo "Could not connect. Check the password, and that the network is in reach." ;;
    esac
    return $rc
}

# First boot (and after a reset): no web-admin credential yet -- require the
# operator to set one before the console menu (and thus before the web UI can
# be used).
first_time_setup() {
    [[ -f "$ADMIN_CONF" ]] && return 0
    clear
    echo "#########################################"
    echo " EasyNAS first-time setup"
    echo "#########################################"
    echo
    echo "Set the password for the web administrator (user: admin)."
    echo
    until set_admin_password ; do echo ; done
    echo
    if [[ "$($ROOT root-password status 2>/dev/null)" = locked ]] ; then
        echo "The shell on this console (menu option 9) asks for the root account's"
        echo "password. Root has none yet."
        read -r -p "Set it now? [y/N] " ANSWER
        case "$ANSWER" in
            [yY]*) set_root_password ;;
            *) echo "Skipped. Menu option 10 sets it later." ;;
        esac
    fi
    read -p "Press Enter key to continue ..."
}
first_time_setup

# An update replaces this script while the console keeps running the copy it
# started with: start the new one, so the menu matches the installed EasyNAS.
SELF=${BASH_SOURCE[0]}
SELF_ID=$(/usr/bin/stat -c '%i %Y' "$SELF" 2>/dev/null)

while [[ true ]] ; do
    IP_ADDR=$(/usr/sbin/ip address | grep " inet " | cut -d'/' -f1 | awk '{print $2}' | grep -m 1 -v 127.0.0.1)
    PORT=$(/bin/grep '^EASYNAS_PORT=' /etc/easynas/easynas.conf 2>/dev/null | cut -d= -f2)
    PORT=":${PORT:-1443}"
    ACTIVE=$(/usr/bin/systemctl status --no-pager easynas.service 2>/dev/null | grep "Active" | cut -d ":" -f2-)
    clear
    echo "#########################################"
    cat /etc/ImageVersion
    echo "#########################################"
    echo ""
    echo "Status: $ACTIVE"
    echo "Browse to https://$IP_ADDR$PORT to configure EasyNAS"
    echo ""
    echo ""
    echo "Admin Tasks:"
    echo ""
    echo " 1. Change admin password"
    echo " 2. Start/Stop EasyNAS"
    echo " 3. Restart network"
    echo " 4. Factory reset"
    echo " 5. Check for EasyNAS updates"
    echo " 6. Reinstall EasyNAS"
    echo " 7. Restart"
    echo " 8. Shutdown"
    echo " 9. Shell (root)"
    echo "10. Set the root password"
    echo "11. Connect to Wi-Fi"
    echo "12. Turn off two-factor sign-in (2FA) for admin"
    echo ""
    echo "Selection (1-12) :"
    read CHOOSE
    if [[ -x "$SELF" ]] && [[ "$(/usr/bin/stat -c '%i %Y' "$SELF" 2>/dev/null)" != "$SELF_ID" ]] ; then
        exec "$SELF"
    fi

    case "$CHOOSE" in

	"1" )
	    set_admin_password
	    read -p "Press Enter key to continue ..."
	;;

	"2" )
            if [[ $ACTIVE =~ "running" ]]; then 
	        echo "Stopping EasyNAS"
		# The socket too: while it is open, the next browser request would
		# start the web interface again.
		$ROOT service stop easynas.socket
		$ROOT service stop easynas.service
	        echo "EasyNAS Stopped"
	        read -p "Press Enter key to continue ..."
	    else 
		echo "Starting EasyNAS"
		$ROOT service start easynas.socket
		$ROOT service start easynas.service
		echo "EasyNAS Started"
                read -p "Press Enter key to continue ..."
	    fi
	;;


	"3" )
	    read -p "Press Enter key to restart network"
	    $ROOT service restart network.service
	    read -p "Press Enter key to continue ..."
	;;

	"4" )
	    echo "Factory reset"
	    echo
	    echo "This DELETES:"
	    echo "  - every user and group"
	    echo "  - every share and the add-ons' settings (their services are turned off)"
	    echo "  - the scheduled jobs (snapshots)"
	    echo "  - the alerts and messages, and where alerts are emailed"
	    echo "  - the web administrator's password (you set a new one now)"
	    echo "and sets back to their defaults:"
	    echo "  - the web interface's port and certificate"
	    echo "  - the network (every interface uses DHCP, and Wi-Fi networks are forgotten)"
	    echo "  - the update channel (stable)"
	    echo "  - how often the file systems are checked (every month)"
	    echo "and leaves a Windows domain (its computer account stays in the domain)"
	    echo
	    echo "Kept: the file systems, shared folders and files (with databases and containers),"
	    echo "the installed add-ons, the host name and the root password."
	    echo
	    read -r -p "Type RESET to continue: " ANSWER
	    if [[ "$ANSWER" = "RESET" ]] ; then
		if $ROOT reset factory ; then
		    echo "EasyNAS was reset."
		else
		    echo "Not everything could be reset (see above)."
		fi
		read -p "Press Enter key to continue ..."
		first_time_setup
	    else
		echo "Nothing was changed."
		read -p "Press Enter key to continue ..."
	    fi
	;;
	
	"5" )
	    BEFORE=$(/usr/bin/rpm -qa 'easynas*' | sort)
	    $ROOT zypper update-easynas
	    if [[ "$(/usr/bin/rpm -qa 'easynas*' | sort)" != "$BEFORE" ]] ; then
		# The pages load their code at start, and list what is pending.
		$ROOT zypper update-list
		$ROOT service restart easynas.service
	    fi
            read -p "Press Enter key to continue ..."
	;;


	"6" )
	    echo "Reinstalling EasyNAS ..."
	    echo "(configuration and storage are preserved)"
	    PKGS=$(/usr/bin/rpm -qa --qf '%{NAME} ' 'easynas*')
	    $ROOT zypper refresh
	    $ROOT zypper reinstall $PKGS
	    $ROOT zypper update-list
	    $ROOT service restart easynas.service
	    read -p "Press Enter key to continue ..."
	;;

	"7" )
	    read -p "Press Enter key to restart EasyNAS ..."
	    /easynas/startup/power.sh reboot
	;;

	"8" )
	    read -p "Press Enter key to shutdown EasyNAS ..."
	    /easynas/startup/power.sh shutdown
	;;

	"9" )
	    # A root shell, behind the root account's password (su asks for it).
	    # Until one is set root cannot log in at all: it is locked.
	    if [[ "$($ROOT root-password status 2>/dev/null)" = set ]] ; then
	        su -
	    else
	        echo "Root has no password yet, so there is no shell."
	        echo "Menu option 10 sets one."
	        read -p "Press Enter key to continue ..."
	    fi
	;;

	"10" )
	    set_root_password
	    read -p "Press Enter key to continue ..."
	;;

	"11" )
	    connect_wifi
	    read -p "Press Enter key to continue ..."
	;;

	"12" )
	    two_factor_off
	    read -p "Press Enter key to continue ..."
	;;

    esac

done

exit 0
