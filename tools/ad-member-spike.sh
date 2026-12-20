#!/bin/bash
#========================================================================
# ad-member-spike.sh
#
# Spike for the 2.1 directory work (docs/identity-design.md): join a THROWAWAY
# EasyNAS VM to an Active Directory domain with winbind, and find out how
# domain accounts behave with the services EasyNAS runs. The answers decide
# how the real Directory page writes its configuration.
#
# This is a test harness, NOT appliance code. It changes Samba, DNS and the
# account lookup on the machine it runs on (--undo puts them back).
#
# Any domain controller will do (Samba on Ubuntu or Debian, Windows, or
# tools/realm-dc-spike.sh on a VM of its own). It needs a test group and two
# test users, one in the group and one not. On a Samba controller:
#   samba-tool group add staff
#   samba-tool user create alice 'Alice-P4ss!'
#   samba-tool user create bob 'Bob-P4ss!'
#   samba-tool group addmembers staff alice
#
# Usage (as root):
#   DC_IP=192.168.1.50 REALM=EASYNAS.LAN ./ad-member-spike.sh --yes
#                                                     join + checks; asks for the
#                                                     domain administrator's password
#   ./ad-member-spike.sh --validate-only              just the checks (after a reboot)
#   ./ad-member-spike.sh --undo                       leave the domain, restore the files
#
# Tunables (env): REALM ADMIN ADMINPASS TESTUSER TESTPASS TESTGROUP DENYUSER
#                 DENYPASS. The defaults are the test accounts above.
#
# [PASS]/[FAIL] lines must all pass. [INFO] lines are questions: either answer
# is fine, but the design needs to know it.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
set -uo pipefail   # NOT -e: the checks carry on and report each result

### ===== CONFIG =====
STATE=/root/ad-member-spike
[[ "${1:-}" != --yes ]] && [[ -r "$STATE/env" ]] && . "$STATE/env"   # DC_IP, REALM, DOMAIN from the join
DC_IP="${DC_IP:-}"
REALM="${REALM:-EASYNAS.LAN}"
DOMAIN="${DOMAIN:-}"                         # found from the DC
ADMIN="${ADMIN:-Administrator}"
ADMINPASS="${ADMINPASS:-}"                   # asked for when it isn't set
TESTUSER="${TESTUSER:-alice}"
TESTPASS="${TESTPASS:-Alice-P4ss!}"
TESTGROUP="${TESTGROUP:-staff}"              # TESTUSER is in it, DENYUSER isn't
DENYUSER="${DENYUSER:-bob}"
DENYPASS="${DENYPASS:-Bob-P4ss!}"
LOCALUSER=adspike-local                      # a NAS account, as the Users page makes
LOCALPASS='Local-P4ss!'

ID_LOW=1000000                               # a domain account's id: ID_LOW + its RID
ID_HIGH=999999999
SMB_CONF=/etc/samba/smb.conf
DIR_CONF=/etc/samba/easynas-directory.conf
NM_CONF=/etc/NetworkManager/conf.d/90-easynas-directory.conf
NSS=/etc/nsswitch.conf
PAM=/etc/pam.d/easynas-adspike
SHARES=/srv/adspike
SSH_PORT=2222

PASS=0 ; FAIL=0
ok()   { echo "  [PASS] $*" ; PASS=$((PASS+1)) ; }
bad()  { echo "  [FAIL] $*" ; FAIL=$((FAIL+1)) ; }
info() { echo "  [INFO] $*" ; }
die()  { echo "[FATAL] $*" ; exit 1 ; }
step() { echo ; echo "=== $* ===" ; }
check()  { local d="$1" ; shift ; if "$@" >/dev/null 2>&1 ; then ok "$d" ; else bad "$d" ; fi ; }
refuse() { local d="$1" ; shift ; if "$@" >/dev/null 2>&1 ; then bad "$d" ; else ok "$d" ; fi ; }
tell()   { local d="$1" ; shift ; if "$@" >/dev/null 2>&1 ; then info "$d: yes" ; else info "$d: NO" ; fi ; }

ask_password() {
    [[ -n "$ADMINPASS" ]] && return
    [[ -t 0 ]] || die "set ADMINPASS, or run this in a terminal"
    read -rsp "Password of $ADMIN in $REALM: " ADMINPASS ; echo
    [[ -n "$ADMINPASS" ]] || die "no password"
}

### ===== JOIN =====
keep() {   # keep <file>: what it was before, once
    local b="$STATE/orig$1"
    [[ -e "$b" ]] || [[ -e "$b.absent" ]] && return
    mkdir -p "$(dirname "$b")"
    if [[ -e "$1" ]] ; then cp -a "$1" "$b" ; else : > "$b.absent" ; fi
}

# The include goes at the end of [global], so it wins over the lines above it,
# and before the first share. The shares' own text is not touched.
include_in_global() {
    grep -qF "include = $DIR_CONF" "$SMB_CONF" && return
    awk -v line="	include = $DIR_CONF" '
        { l[NR] = $0 }
        tolower($0) ~ /^[ \t]*\[global\]/ { g = 1; last = NR; next }
        /^[ \t]*\[/ { g = 0 }
        g && $0 !~ /^[ \t]*([#;].*)?$/ { last = NR }
        END { for (i = 1; i <= NR; i++) { print l[i]; if (i == last) print line } }
    ' "$SMB_CONF" > "$SMB_CONF.new" && cat "$SMB_CONF.new" > "$SMB_CONF" ; rm -f "$SMB_CONF.new"
    grep -qF "include = $DIR_CONF" "$SMB_CONF" || die "no [global] section in $SMB_CONF"
}

join() {
    [[ -n "$DC_IP" ]] || die "set DC_IP to the domain controller's address"
    for c in net wbinfo smbclient testparm smbpasswd nmcli ; do
        command -v "$c" >/dev/null || die "'$c' is missing: run this on an EasyNAS VM"
    done
    [[ ! -f /var/lib/samba/private/sam.ldb ]] || die "this machine is a domain controller; use another VM"
    REALM="${REALM^^}"
    ask_password
    mkdir -p "$STATE" ; chmod 700 "$STATE"
    for f in "$SMB_CONF" "$DIR_CONF" "$NM_CONF" "$NSS" ; do keep "$f" ; done

    step "DNS: ask the domain controller, through NetworkManager"
    mkdir -p "$(dirname "$NM_CONF")"
    printf '[global-dns]\nsearches=%s\n\n[global-dns-domain-*]\nservers=%s\n' "${REALM,,}" "$DC_IP" > "$NM_CONF"
    systemctl reload NetworkManager ; sleep 3
    grep -vE '^#|^$' /etc/resolv.conf

    step "The domain, as the controller describes it"
    net ads lookup -S "$DC_IP" 2>&1 | tee "$STATE/lookup"
    [[ -n "$DOMAIN" ]] || DOMAIN="$(sed -nE 's/^[[:space:]]*Pre-Win2k Domain:[[:space:]]*//p' "$STATE/lookup" | head -1)"
    [[ -n "$DOMAIN" ]] || die "no answer from a domain controller at $DC_IP"
    local dns
    dns="$(sed -nE 's/^[[:space:]]*Domain:[[:space:]]*//p' "$STATE/lookup" | head -1)"
    [[ -z "$dns" ]] || [[ "${dns^^}" = "$REALM" ]] || die "the controller's domain is $dns, not $REALM: run again with REALM=${dns^^}"
    echo "realm $REALM, domain $DOMAIN, this machine $(hostname -s)"
    [[ "$(hostname -s | wc -c)" -le 16 ]] || die "the host name is longer than 15 characters"
    { echo "DC_IP=$DC_IP" ; echo "REALM=$REALM" ; echo "DOMAIN=$DOMAIN" ; } > "$STATE/env"

    step "Samba: a domain member, in an include file"
    cat > "$DIR_CONF" <<EOF
security = ads
realm = $REALM
workgroup = $DOMAIN
idmap config * : backend = tdb
idmap config * : range = 900000-999999
idmap config $DOMAIN : backend = rid
idmap config $DOMAIN : range = $ID_LOW-$ID_HIGH
winbind use default domain = yes
winbind normalize names = yes
winbind enum users = yes
winbind enum groups = yes
winbind offline logon = yes
template homedir = /mnt
template shell = /bin/bash
EOF
    include_in_global

    step "Join"
    # The password goes through a file descriptor, never on a command line.
    if PASSWD_FD=3 net ads join -U "$ADMIN" 3< <(printf '%s' "$ADMINPASS") </dev/null ; then
        ok "net ads join takes the password from a file descriptor"
    else
        die "the join failed"
    fi

    step "Account lookup: winbind after the local files"
    [[ -f "$NSS" ]] || cp /usr/etc/nsswitch.conf "$NSS"
    for db in passwd group ; do
        grep -qE "^$db:.*winbind" "$NSS" || sed -i -E "s/^($db:.*[^[:space:]])[[:space:]]*$/\1 winbind/" "$NSS"
    done
    grep -E '^(passwd|group):' "$NSS"
    systemctl enable winbind smb 2>/dev/null
    systemctl restart winbind smb
    sleep 3
    test_shares
    test_pam
}

### ===== TEST DATA =====
test_shares() {
    step "Test shares and a local account"
    getent passwd "$LOCALUSER" >/dev/null || useradd -g users -d /mnt "$LOCALUSER"
    printf '%s\n%s\n' "$LOCALPASS" "$LOCALPASS" | smbpasswd -s -a "$LOCALUSER" >/dev/null
    local sid n
    sid="$(wbinfo -n "$DOMAIN\\Domain Users" | awk '{print $1}')"
    for n in group space sid quoted local ; do mkdir -p "$SHARES/$n" ; chmod 2770 "$SHARES/$n" ; done
    chgrp "$TESTGROUP"   "$SHARES/group"
    chgrp domain_users   "$SHARES/space" "$SHARES/sid" "$SHARES/quoted"
    chgrp users          "$SHARES/local"
    sed -i '/^# adspike start/,/^# adspike end/d' "$SMB_CONF"
    {
        echo "# adspike start"
        # as samba.pm writes a share on a volume that belongs to a group
        printf '[adspike-group]\npath = %s\nread only = no\nforce group = %s\nvalid users = @%s\nwrite list = @%s\n' "$SHARES/group" "$TESTGROUP" "$TESTGROUP" "$TESTGROUP"
        # three ways to name a group with a space in it
        printf '[adspike-space]\npath = %s\nread only = no\nvalid users = @domain_users\n' "$SHARES/space"
        printf '[adspike-sid]\npath = %s\nread only = no\nvalid users = %s\n' "$SHARES/sid" "$sid"
        printf '[adspike-quoted]\npath = %s\nread only = no\nvalid users = @"%s\\Domain Users"\n' "$SHARES/quoted" "$DOMAIN"
        printf '[adspike-local]\npath = %s\nread only = no\nforce group = users\nvalid users = @users\n' "$SHARES/local"
        echo "# adspike end"
    } >> "$SMB_CONF"
    systemctl restart smb ; sleep 2
}

# Only ids from the domain's range may sign in through winbind, so a domain
# account called "root" or "easynas" is never taken for the local one.
test_pam() {
    cat > "$PAM" <<EOF
auth     requisite pam_succeed_if.so quiet uid >= $ID_LOW
auth     required  pam_winbind.so
account  requisite pam_succeed_if.so quiet uid >= $ID_LOW
account  required  pam_winbind.so
password required  pam_deny.so
session  required  pam_permit.so
EOF
}

### ===== VALIDATE =====
# smb <user> <password> <share> <command>: the password in the environment
smb() { PASSWD="$2" smbclient "//localhost/adspike-$3" -U "$1" -c "$4" </dev/null ; }

# sftp <user> <password>: through a test sshd that uses the PAM file above
sftp_login() {
    local ask="$STATE/askpass"
    printf '#!/bin/sh\nprintf "%%s\\n" "$ADSPIKE_PW"\n' > "$ask" ; chmod 700 "$ask"
    echo pwd | ADSPIKE_PW="$2" SSH_ASKPASS="$ask" SSH_ASKPASS_REQUIRE=force DISPLAY=none \
        timeout 30 sftp -P "$SSH_PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 "$1@localhost"
}

validate() {
    [[ -n "$DOMAIN" ]] || die "not joined yet: run with --yes first"
    local sid rid uid

    step "Domain"
    check "winbind is running"                    systemctl is-active --quiet winbind
    check "Samba is running"                      systemctl is-active --quiet smb
    check "the machine account is trusted"        wbinfo -t
    check "the domain controller answers"         wbinfo --ping-dc
    check "Samba's role is a domain member"       sh -c "testparm -s --parameter-name=security 2>/dev/null | grep -qi ads"
    check "DNS is the domain controller's"        grep -q "$DC_IP" /etc/resolv.conf
    check "outside names still resolve"           getent hosts download.opensuse.org

    step "Accounts"
    check "getent passwd $TESTUSER"               getent passwd "$TESTUSER"
    getent passwd "$TESTUSER" | sed 's/^/         /'
    sid="$(wbinfo -n "$TESTUSER" 2>/dev/null | awk '{print $1}')" ; rid="${sid##*-}"
    uid="$(getent passwd "$TESTUSER" | cut -d: -f3)"
    if [[ -n "$rid" ]] && [[ "$uid" = "$((ID_LOW + rid))" ]] ; then ok "its id is $ID_LOW + its RID ($uid): the same after a reinstall"
    else bad "its id is '$uid', its RID '$rid'" ; fi
    check "getent group $TESTGROUP"               getent group "$TESTGROUP"
    check "$TESTUSER is in $TESTGROUP"            sh -c "id -Gn '$TESTUSER' | tr ' ' '\n' | grep -qx '$TESTGROUP'"
    check "\"Domain Users\" is domain_users"      getent group domain_users
    info "id: $(id "$TESTUSER" 2>&1)"
    check "domain users are listed (getent passwd)" sh -c "getent passwd | grep -q '^$TESTUSER:'"
    check "root is still the local root"          sh -c "[ \"\$(getent passwd root | cut -d: -f3)\" = 0 ]"

    step "Samba: domain accounts"
    check  "$TESTUSER writes to the $TESTGROUP share"     smb "$TESTUSER" "$TESTPASS" group "put /etc/hostname from-$TESTUSER"
    check  "...and the file belongs to $TESTGROUP"        sh -c "[ \"\$(stat -c %G '$SHARES/group/from-$TESTUSER')\" = '$TESTGROUP' ]"
    info "$(ls -ln "$SHARES/group/from-$TESTUSER" 2>&1)"
    check  "$DENYUSER has the right password"             smb "$DENYUSER" "$DENYPASS" sid ls
    refuse "$DENYUSER is kept out of the $TESTGROUP share" smb "$DENYUSER" "$DENYPASS" group ls
    refuse "a wrong password is refused"                  smb "$TESTUSER" "not-it" group ls
    tell "share by @domain_users works"                   smb "$TESTUSER" "$TESTPASS" space ls
    tell "share by the group's SID works"                 smb "$TESTUSER" "$TESTPASS" sid ls
    tell "share by @\"$DOMAIN\\Domain Users\" works"      smb "$TESTUSER" "$TESTPASS" quoted ls

    step "Samba: local accounts, on a joined machine"
    tell   "a local account signs in by its plain name"   smb "$LOCALUSER" "$LOCALPASS" local ls
    check  "a local account signs in as HOST\\name"       smb "$(hostname -s)\\$LOCALUSER" "$LOCALPASS" local ls
    refuse "$TESTUSER is kept out of the local share"     smb "$TESTUSER" "$TESTPASS" local ls

    step "SFTP, through PAM"
    [[ -e /etc/ssh/ssh_host_ed25519_key ]] || ssh-keygen -A >/dev/null
    if [[ ! -f "$PAM" ]] ; then bad "$PAM is missing"
    elif ! /usr/sbin/sshd -T -o PAMServiceName=easynas-adspike >/dev/null 2>&1 ; then
        info "this sshd has no PAMServiceName: NO"
    else
        /usr/sbin/sshd -f /dev/null -D -p "$SSH_PORT" -o ListenAddress=127.0.0.1 -o UsePAM=yes \
            -o PAMServiceName=easynas-adspike -o PermitRootLogin=no -o "Subsystem=sftp internal-sftp" \
            -o PidFile=none -E "$STATE/sshd.log" & local pid=$!
        sleep 2
        check  "$TESTUSER signs in"                       sftp_login "$TESTUSER" "$TESTPASS"
        refuse "a wrong password is refused"              sftp_login "$TESTUSER" "not-it"
        refuse "a local account is refused by this PAM file" sftp_login "$LOCALUSER" "$LOCALPASS"
        kill "$pid" 2>/dev/null ; wait "$pid" 2>/dev/null
    fi

    step "RESULT"
    echo "  passed: $PASS   failed: $FAIL"
    echo "  Send back everything above, the [INFO] lines too."
    [[ "$FAIL" -eq 0 ]] && echo "  Next: reboot this VM, then $0 --validate-only"
    [[ "$FAIL" -eq 0 ]]
}

### ===== UNDO =====
undo() {
    [[ -d "$STATE/orig" ]] || die "nothing to undo"
    ask_password
    PASSWD_FD=3 net ads leave -U "$ADMIN" 3< <(printf '%s' "$ADMINPASS") </dev/null
    systemctl disable --now winbind 2>/dev/null
    local f
    for f in "$SMB_CONF" "$DIR_CONF" "$NM_CONF" "$NSS" ; do
        if [[ -e "$STATE/orig$f" ]] ; then cp -a "$STATE/orig$f" "$f" ; else rm -f "$f" ; fi
    done
    rm -f "$PAM" ; rm -rf "$SHARES"
    smbpasswd -x "$LOCALUSER" >/dev/null 2>&1 ; userdel "$LOCALUSER" 2>/dev/null
    systemctl reload NetworkManager ; systemctl try-restart smb
    rm -rf "$STATE"
    echo "Undone."
}

### ===== MAIN =====
case "${1:-}" in
    --yes|--validate-only|--undo) [[ "$(id -u)" -eq 0 ]] || die "run as root" ;;
esac
case "${1:-}" in
    --yes)           join ; validate ;;
    --validate-only) validate ;;
    --undo)          undo ;;
    *)
        echo "Usage: DC_IP=<address> $0 --yes | --validate-only | --undo"
        echo "  Changes Samba, DNS and account lookup. Only on a throwaway EasyNAS VM."
        exit 1 ;;
esac
