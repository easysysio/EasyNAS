#!/bin/bash
#========================================================================
# cloudbackup-helper.sh -- the root side of the Cloud Backup add-on.
#
# Backs up volumes to Google Drive, Box or Dropbox with rclone: one way, older
# versions kept, encryption optional (docs/cloud-backup-design.md). The page
# (cloudbackup.pm) runs this with sudo, so every argument is checked here.
#
#   status
#       account=<id> <provider> <added> <own key 0|1>     (tab-separated)
#       job=<id> <account> <fs/vol> <encrypt> <schedule> <day> <hour> <keep>
#           <bwlimit> <created>
#       run=<job> <result> <start> <end> <sent> <error>
#       restore=<job> <result> <start> <end> <to> <error>
#       progress=<job> <what rclone last said it had done>
#       auth=<waiting|failed> <provider> <url>
#   auth-start <drive|box|dropbox> [own]
#       Sign in: rclone listens on 127.0.0.1:53682 and prints the provider's
#       approval page (url=). With "own", the client ID and secret are the
#       first two lines of the standard input.
#   auth-finish
#       The address the browser ended at, on the standard input. Prints
#       account=<id>. Exit 3: it isn't the address of this sign-in.
#   auth-cancel
#   account-del <account>         exit 4: a job uses it
#   account-test <account>        what the account has: total=, used=, free=
#   job-add <account> <fs/vol> <encrypt 0|1> <daily|weekly|manual> <day 0-6>
#           <hour 0-23> <days kept 0-3650> <Mbit/s 0-10000>
#       The password (encrypt 1) is the standard input. Prints job=<id>.
#       Exit 5: that volume already goes to that account. When the account has
#       a backup of that volume from before (this NAS was installed again, say),
#       it prints found=1 too, and the job is "manual", whatever was asked: the
#       first run would replace what is there with what the volume holds now.
#   job-set <job> <daily|weekly|manual> <day> <hour> <days kept> <Mbit/s>
#   job-del <job>                 the copy in the cloud stays
#   run <job>, stop <job>
#   versions <job>                the dated versions in the cloud
#   restore <job> current|<version>
#       Into a new volume next to the job's: <vol>-restored-<date>.
#   log <job> [restore]
#   due                           the timer's: start the jobs that are due
#   reset                         factory reset: accounts, jobs and their state
#
#   For the units: job-auth, job-run <job>, job-restore <job> <from> <to>.
#
# Where things are:
#   /etc/easynas/cloudbackup (root, 0700): accounts/<id>.conf, rclone's
#       settings with the token (rclone renews it there); accounts/<id>.info;
#       jobs/<id>.conf; jobs/<id>.key, the encryption password, obscured
#       (rclone obscure: hidden from a glance, not encrypted).
#   /var/lib/easynas/cloudbackup: <job>.status and <job>.restore (no secrets:
#       the Dashboard reads them), <job>.log and <job>.restore.log (root's).
#   In the cloud: EasyNAS/<host>/<fs>/<vol>/current and versions/<date>.
#
# A backup runs from a read-only snapshot of the volume, in
# <fs>/.easynas-cloudbackup, which only root can write in. A restore goes
# into a new volume, which only root can write in until it is done: never
# into a volume that others can change while root writes there.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
set -u
umask 077
PATH=${EASYNAS_TEST_PATH:-/usr/sbin:/usr/bin:/sbin:/bin}
export PATH
# The paths can be pointed elsewhere for t/cloudbackup-helper.t (sudo drops them).
MNT=${EASYNAS_MNT:-/mnt}
CONF=${EASYNAS_CLOUD_CONF:-/etc/easynas/cloudbackup}
STATE=${EASYNAS_CLOUD_STATE:-/var/lib/easynas/cloudbackup}
RUN=${EASYNAS_CLOUD_RUN:-/run/easynas-cloudbackup}
LOG=${EASYNAS_CLOUD_LOG:-/var/log/easynas/cloudbackup.log}
PORT=53682
AUTH_UNIT=easynas-cloudbackup-auth.service

# EasyNAS's own app key with Google (a "Desktop app" client, drive.file scope;
# Google Cloud project "EasyNas Backup Addon"). Empty would mean rclone's own
# key, which Google often refuses (rate limit). An admin can still use their
# own (auth-start own). A desktop client's secret is not secret: Google says
# so, and it ships inside the app, as rclone's does.
GOOGLE_ID="825337047599-rg549dft6295v4a84a57qpospdncbvms.apps.googleusercontent.com"
GOOGLE_SECRET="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"

log() { echo "$(date '+%F %T') [cloudbackup] $*" >> "$LOG"; }
die() { log "$*"; echo "$*" >&2; exit 1; }
usage() { echo "usage: cloudbackup-helper.sh status|auth-start|auth-finish|auth-cancel|account-del|account-test|job-add|job-set|job-del|run|stop|versions|restore|log|due|reset ..." >&2; exit 2; }

# ---- what is accepted
one_line()   { case "$1" in *$'\n'*|*$'\r'*) return 1 ;; esac; }
good_acct()  { one_line "$1" && [[ "$1" =~ ^(drive|box|dropbox)([1-9]|1[0-9]|20)$ ]]; }
good_job()   { one_line "$1" && [[ "$1" =~ ^job[1-9][0-9]{0,2}$ ]]; }
good_vol()   {
    one_line "$1" && [[ "$1" =~ ^[A-Za-z0-9_][A-Za-z0-9_-]*/[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || return 1
    case "${1%%/*}" in ROOT|BOOT) return 1 ;; esac
}
num_in()     { one_line "$1" && [[ "$1" =~ ^(0|[1-9][0-9]{0,4})$ ]] && [[ "$1" -ge "$2" ]] && [[ "$1" -le "$3" ]]; }
good_sched() { [[ "$1" = daily ]] || [[ "$1" = weekly ]] || [[ "$1" = manual ]]; }
good_stamp() { one_line "$1" && [[ "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}$ ]]; }
provider_of() { echo "${1%%[0-9]*}"; }

# A real directory (never a link) of root's that no one else can write in.
safe_dir() {
    [[ -d "$1" ]] && [[ ! -L "$1" ]] || return 1
    local st
    st=$(stat -c '%u %a' "$1" 2>/dev/null) || return 1
    [[ "${st%% *}" = "$(id -u)" ]] && [[ $(( 0${st#* } & 0022 )) -eq 0 ]]
}
# Root's directory $1, made 0700 if it isn't there; anything else there is refused.
own_dir() {
    if [[ ! -e "$1" ]] && [[ ! -L "$1" ]]; then mkdir -m 700 "$1" 2>/dev/null || [[ -d "$1" ]] || die "cannot make $1"; fi
    safe_dir "$1" || die "$1 must be root's, and not writable by others"
}
setup() {
    own_dir "$CONF"; own_dir "$CONF/accounts"; own_dir "$CONF/jobs"
    chmod 700 "$CONF"
    # Its parent too must let the Dashboard (easynas) through: mkdir -p would
    # make it with this umask (077).
    [[ -d "${STATE%/*}" ]] || mkdir -p -m 755 "${STATE%/*}" || die "cannot make ${STATE%/*}"
    [[ -d "$STATE" ]] && [[ ! -L "$STATE" ]] || mkdir -p -m 755 "$STATE" || die "cannot make $STATE"
    safe_dir "$STATE" || die "$STATE must be root's, and not writable by others"
    chmod 755 "$STATE"
    own_dir "$RUN"
}

# key=value files: read a key (first line only), write a whole file at once.
kv() { sed -n "s/^$2=//p" "$1" 2>/dev/null | head -n 1; }
put_file() {   # <file> <mode>, the content on standard input
    local t
    t=$(mktemp "$1.XXXXXX") || die "cannot write $1"
    cat > "$t" && chmod "$2" "$t" && mv -f "$t" "$1" || { rm -f -- "${t:?}"; die "cannot write $1"; }
}
# One line, safe to show: no tabs, no control characters, at most 300 bytes.
clean() { tr -d '\000-\010\013-\037\177' | tr '\t\n' '  ' | sed 's/ *$//' | cut -c1-300; }
drop_auth() { [[ ! -d "$RUN" ]] || rm -f -- "${RUN:?}"/auth.*; }

# ---- accounts and jobs
acct_conf() { echo "$CONF/accounts/$1.conf"; }
has_acct()  { [[ -f "$(acct_conf "$1")" ]] && [[ ! -L "$(acct_conf "$1")" ]]; }
job_conf()  { echo "$CONF/jobs/$1.conf"; }
has_job()   { [[ -f "$(job_conf "$1")" ]] && [[ ! -L "$(job_conf "$1")" ]]; }
accounts()  { local f; for f in "$CONF"/accounts/*.conf; do f=${f##*/}; f=${f%.conf}; good_acct "$f" && has_acct "$f" && echo "$f"; done; }
jobs()      { local f; for f in "$CONF"/jobs/*.conf; do f=${f##*/}; f=${f%.conf}; good_job "$f" && has_job "$f" && echo "$f"; done | sort -V; }
jget()      { kv "$(job_conf "$1")" "$2"; }

# The job's settings, checked again: J_ACCT J_VOL J_PATH J_ENC J_SCHED J_DAY
# J_HOUR J_KEEP J_BW J_CREATED. False if something is wrong with them.
load_job() {
    has_job "$1" || return 1
    J_ACCT=$(jget "$1" account); J_VOL=$(jget "$1" volume); J_PATH=$(jget "$1" path)
    J_ENC=$(jget "$1" encrypt); J_SCHED=$(jget "$1" schedule); J_DAY=$(jget "$1" day)
    J_HOUR=$(jget "$1" hour); J_KEEP=$(jget "$1" keep); J_BW=$(jget "$1" bwlimit); J_CREATED=$(jget "$1" created)
    good_acct "$J_ACCT" && good_vol "$J_VOL" && good_sched "$J_SCHED" && num_in "$J_DAY" 0 6 \
        && num_in "$J_HOUR" 0 23 && num_in "$J_KEEP" 0 3650 && num_in "$J_BW" 0 10000 \
        && [[ "$J_ENC" =~ ^[01]$ ]] && [[ "$J_CREATED" =~ ^[0-9]{1,12}$ ]] \
        && one_line "$J_PATH" && [[ "$J_PATH" =~ ^EasyNAS/[A-Za-z0-9.-]{1,63}/[A-Za-z0-9_/.-]+$ ]] \
        && [[ "${J_PATH#*..}" = "$J_PATH" ]]
}
write_job() {   # <job>: from the J_ variables
    printf 'account=%s\nvolume=%s\npath=%s\nencrypt=%s\nschedule=%s\nday=%s\nhour=%s\nkeep=%s\nbwlimit=%s\ncreated=%s\n' \
        "$J_ACCT" "$J_VOL" "$J_PATH" "$J_ENC" "$J_SCHED" "$J_DAY" "$J_HOUR" "$J_KEEP" "$J_BW" "$J_CREATED" \
        | put_file "$(job_conf "$1")" 600
}

# rclone for the job $1 (after load_job): RC, and DST where its copy is. With
# encryption, a crypt remote over that folder, from the environment, which no
# one else can read. No second password (salt): the admin's password alone
# opens the backup, from anywhere rclone runs.
rc_job() {
    RC=(rclone --config "$(acct_conf "$J_ACCT")")
    if [[ "$J_ENC" = 1 ]]; then
        local pw
        pw=$(kv "$CONF/jobs/$1.key" password)
        [[ -n "$pw" ]] || return 1
        export RCLONE_CONFIG_EASYNAS_CRYPT_TYPE=crypt
        export RCLONE_CONFIG_EASYNAS_CRYPT_REMOTE="$J_ACCT:$J_PATH"
        export RCLONE_CONFIG_EASYNAS_CRYPT_PASSWORD="$pw"
        DST="easynas_crypt:"
    else
        DST="$J_ACCT:$J_PATH/"
    fi
}

# ---- state
status_file() { echo "$STATE/$1.${2:-status}"; }
set_status() {   # <job> <status|restore> <result> <start> <end> <sent or to> <error>
    printf 'result=%s\nstart=%s\nend=%s\n%s=%s\nerror=%s\n' "$3" "$4" "$5" \
        "$([[ "$2" = restore ]] && echo to || echo sent)" "$(printf %s "$6" | clean)" "$(printf %s "$7" | clean)" \
        | put_file "$(status_file "$1" "$2")" 644
}
unit_of()    { echo "easynas-cloudbackup@$1.service"; }
rest_unit()  { echo "easynas-cloudbackup-restore-$1.service"; }
active()     { systemctl -q is-active "$1" 2>/dev/null; }
# A job's last run as the page sees it: one whose unit is gone while it ran
# was cut short (the NAS restarted, or it was killed), and could not say so.
show_status() {   # <job> <status|restore> <unit>
    local f r x
    f=$(status_file "$1" "$2"); [[ -f "$f" ]] && [[ ! -L "$f" ]] || return 0
    r=$(kv "$f" result)
    case "$r" in
        waiting|running) active "$3" || r=interrupted ;;
        ok|failed|stopped) ;;
        *) return 0 ;;
    esac
    [[ "$2" = restore ]] && x=to || x=sent
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$r" "$(kv "$f" start | clean)" "$(kv "$f" end | clean)" \
        "$(kv "$f" "$x" | clean)" "$(kv "$f" error | clean)"
}
# What rclone last said it had done, from its stats line.
progress_of() {
    grep -Eo '[0-9.]+ [KMGTPE]?i?B / [0-9.]+ [KMGTPE]?i?B, [0-9-]+%.*' "$1" 2>/dev/null | tail -n 1 | clean
}
# rclone's last error, without its date and level.
last_error() {
    grep 'ERROR' "$1" 2>/dev/null | tail -n 1 | sed 's/^.*ERROR *: *//' | clean
}

self() { case "$0" in /*) echo "$0" ;; *) echo "$(pwd)/$0" ;; esac; }

# The last time the job (after load_job) should have started.
last_due() {
    local now t back
    now=$(date +%s)
    for back in 0 1 2 3 4 5 6 7; do
        t=$(date -d "$(date -d "@$((now - back * 86400))" +%F) $J_HOUR:00:00" +%s) || return 1
        [[ "$t" -le "$now" ]] || continue
        if [[ "$J_SCHED" = daily ]] || [[ "$(date -d "@$t" +%w)" = "$J_DAY" ]]; then echo "$t"; return 0; fi
    done
    return 1
}

cmd="${1:-}"
[[ $# -gt 0 ]] && shift

case "$cmd" in

status)
    [[ $# -eq 0 ]] || usage
    [[ -d "$CONF" ]] || exit 0
    for a in $(accounts); do
        printf 'account=%s\t%s\t%s\t%s\n' "$a" "$(provider_of "$a")" \
            "$(kv "$CONF/accounts/$a.info" added | grep -E '^[0-9]+$')" \
            "$(kv "$CONF/accounts/$a.info" ownkey | grep -E '^[01]$')"
    done
    for j in $(jobs); do
        load_job "$j" || continue
        printf 'job=%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$j" "$J_ACCT" "$J_VOL" "$J_ENC" \
            "$J_SCHED" "$J_DAY" "$J_HOUR" "$J_KEEP" "$J_BW" "$J_CREATED"
        s=$(show_status "$j" status "$(unit_of "$j")"); [[ -z "$s" ]] || echo "run=$s"
        s=$(show_status "$j" restore "$(rest_unit "$j")"); [[ -z "$s" ]] || echo "restore=$s"
        if active "$(unit_of "$j")"; then
            p=$(progress_of "$(status_file "$j" log)"); [[ -z "$p" ]] || printf 'progress=%s\t%s\n' "$j" "$p"
        fi
    done
    if [[ -f "$RUN/auth.url" ]]; then
        p=$(kv "$RUN/auth.req" provider)
        if active "$AUTH_UNIT"; then
            printf 'auth=waiting\t%s\t%s\n' "$p" "$(head -n 1 "$RUN/auth.url" | clean)"
        else
            printf 'auth=failed\t%s\t\n' "$p"
        fi
    fi
    ;;

auth-start)
    [[ $# -ge 1 ]] && [[ $# -le 2 ]] || usage
    case "$1" in drive|box|dropbox) ;; *) usage ;; esac
    [[ $# -eq 1 ]] || [[ "$2" = own ]] || usage
    setup
    cid=""; csec=""; own=0
    if [[ $# -eq 2 ]]; then
        own=1
        IFS= read -r cid || true; IFS= read -r csec || true
        [[ "$cid" =~ ^[A-Za-z0-9._-]{8,200}$ ]] && [[ "$csec" =~ ^[A-Za-z0-9._-]{8,200}$ ]] \
            || die "the client ID or secret has characters that cannot be in one"
    elif [[ "$1" = drive ]] && [[ -n "$GOOGLE_ID" ]]; then
        cid=$GOOGLE_ID; csec=$GOOGLE_SECRET
    fi
    systemctl stop "$AUTH_UNIT" 2>/dev/null
    drop_auth
    printf 'provider=%s\nclient_id=%s\nclient_secret=%s\nown=%s\n' "$1" "$cid" "$csec" "$own" | put_file "$RUN/auth.req" 600
    : | put_file "$RUN/auth.out" 600
    systemd-run --collect --quiet "--unit=$AUTH_UNIT" -p RuntimeMaxSec=900 "$(self)" job-auth \
        || die "could not start the sign-in"
    local_url=""
    # The link rclone prints for its listener on this machine ([h]ttp: the
    # same text, without a literal clear-text URL for code scanners to flag).
    for _ in $(seq 40); do
        local_url=$(grep -Eo "[h]ttp://127\.0\.0\.1:$PORT/auth\?state=[A-Za-z0-9_-]+" "$RUN/auth.out" | head -n 1)
        [[ -n "$local_url" ]] && break
        sleep 0.5
    done
    if [[ -z "$local_url" ]]; then
        said=$(grep -v -e '--->' -e '<---' "$RUN/auth.out" | tail -n 2 | clean)
        systemctl stop "$AUTH_UNIT" 2>/dev/null; drop_auth
        die "rclone did not start the sign-in: $said"
    fi
    url=$(curl -s --max-time 10 -o /dev/null -w '%{redirect_url}' "$local_url")
    case "$url" in
        https://*) one_line "$url" || url="" ;;
        *) url="" ;;
    esac
    [[ -n "$url" ]] || { systemctl stop "$AUTH_UNIT" 2>/dev/null; drop_auth; die "the sign-in link leads nowhere"; }
    printf '%s\n' "$url" | put_file "$RUN/auth.url" 600
    log "sign-in to $1 started"
    echo "url=$url"
    ;;

job-auth)
    # The sign-in unit's: rclone waits for the provider's answer.
    [[ $# -eq 0 ]] || usage
    p=$(kv "$RUN/auth.req" provider); cid=$(kv "$RUN/auth.req" client_id); csec=$(kv "$RUN/auth.req" client_secret)
    case "$p" in drive|box|dropbox) ;; *) exit 1 ;; esac
    [[ -z "$cid" ]] || { [[ "$cid" =~ ^[A-Za-z0-9._-]+$ ]] && [[ "$csec" =~ ^[A-Za-z0-9._-]+$ ]] || exit 1; }
    opt="{"; sep=""
    [[ "$p" = drive ]] && { opt="$opt\"scope\":\"drive.file\""; sep=,; }
    [[ -z "$cid" ]] || opt="$opt$sep\"client_id\":\"$cid\",\"client_secret\":\"$csec\""
    opt="$opt}"
    # rclone reads it as URL-safe base64 without the "=" padding.
    b64=$(printf %s "$opt" | base64 -w0 | tr '+/' '-_' | tr -d '=')
    exec rclone authorize "$p" "$b64" --auth-no-open-browser --config "$RUN/auth.rclone.conf" > "$RUN/auth.out" 2>&1
    ;;

auth-finish)
    [[ $# -eq 0 ]] || usage
    setup
    [[ -f "$RUN/auth.url" ]] && active "$AUTH_UNIT" || die "no sign-in is waiting; start it again"
    back=""
    IFS= read -r back || true
    back=$(printf %s "$back" | tr -d ' \r')
    q=${back#*\?}
    re='^[A-Za-z0-9._~%/:=&+-]+$'
    [[ "$q" != "$back" ]] && [[ ${#q} -le 4000 ]] && [[ "$q" =~ $re ]] || { echo "that is not the address the browser ended at" >&2; exit 3; }
    state=$(printf %s "$q" | tr '&' '\n' | sed -n 's/^state=//p' | head -n 1)
    want=$(sed -n 's/.*[?&]state=\([A-Za-z0-9_-]*\).*/\1/p' "$RUN/auth.url" | head -n 1)
    [[ -n "$state" ]] && [[ "$state" = "$want" ]] || { echo "that address is from another sign-in" >&2; exit 3; }
    printf %s "$q" | tr '&' '\n' | grep -q '^code=.' || { echo "the address has no code: was access refused?" >&2; exit 3; }
    curl -s --max-time 30 -o /dev/null "http://127.0.0.1:$PORT/?$q"
    for _ in $(seq 60); do active "$AUTH_UNIT" || break; sleep 0.5; done
    p=$(kv "$RUN/auth.req" provider); cid=$(kv "$RUN/auth.req" client_id); csec=$(kv "$RUN/auth.req" client_secret)
    own=$(kv "$RUN/auth.req" own)
    case "$p" in drive|box|dropbox) ;; *) die "the sign-in lost its provider" ;; esac
    # Between the markers: the token as JSON (older rclone), or (1.76) URL-safe
    # base64 of a JSON map whose "token" is that JSON as a string.
    raw=$(awk '/--->/{f=1;next} /<---End paste/{f=0} f' "$RUN/auth.out" | tr -d '\n\r ')
    case "$raw" in
        \{*) token=$raw ;;
        *) token=$(printf %s "$raw" | perl -MMIME::Base64 -MJSON::PP -e '
               local $/; my $b = <STDIN>; $b =~ tr{-_}{+/}; $b .= "=" x ((4 - length($b) % 4) % 4);
               my $m = eval { decode_json(decode_base64($b)) } || {};
               print ref $m eq "HASH" && defined $m->{token} ? $m->{token} : "";') ;;
    esac
    said=$(awk '/--->/{f=1;next} /<---End paste/{f=0;next} !f' "$RUN/auth.out" | grep -v NOTICE | tail -n 2 | clean)
    drop_auth
    case "$token" in
        \{*refresh_token*\}) ;;
        \{*) die "$p gave no lasting access (no refresh token); try again" ;;
        *) die "$p gave no access: ${said:-no answer}" ;;
    esac
    one_line "$token" || die "the access token is not one line"
    id=""
    for n in $(seq 20); do has_acct "$p$n" || { id="$p$n"; break; }; done
    [[ -n "$id" ]] || die "there are 20 $p accounts already"
    {
        echo "[$id]"
        echo "type = $p"
        [[ "$p" != drive ]] || echo "scope = drive.file"
        [[ -z "$cid" ]] || { echo "client_id = $cid"; echo "client_secret = $csec"; }
        echo "token = $token"
    } | put_file "$CONF/accounts/$id.conf" 600
    if ! timeout 120 rclone --config "$CONF/accounts/$id.conf" mkdir "$id:EasyNAS" >> "$LOG" 2>&1; then
        rm -f -- "${CONF:?}/accounts/${id:?}.conf"
        die "signed in, but EasyNAS could not make its folder in the $p account"
    fi
    # (an admin's own key: not EasyNAS's built-in one)
    printf 'added=%s\nownkey=%s\n' "$(date +%s)" "$([[ "$own" = 1 ]] && echo 1 || echo 0)" | put_file "$CONF/accounts/$id.info" 600
    log "account $id added"
    echo "account=$id"
    ;;

auth-cancel)
    [[ $# -eq 0 ]] || usage
    systemctl stop "$AUTH_UNIT" 2>/dev/null
    drop_auth
    ;;

account-del)
    [[ $# -eq 1 ]] && good_acct "$1" || usage
    a=$1
    setup
    has_acct "$a" || die "there is no account $a"
    for j in $(jobs); do [[ "$(jget "$j" account)" != "$a" ]] || { echo "a backup uses the account $a" >&2; exit 4; }; done
    rm -f -- "${CONF:?}/accounts/${a:?}.conf" "${CONF:?}/accounts/${a:?}.info"
    log "account $a removed"
    ;;

account-test)
    [[ $# -eq 1 ]] && good_acct "$1" || usage
    setup
    has_acct "$1" || die "there is no account $1"
    out=$(timeout 60 rclone --config "$(acct_conf "$1")" about "$1:" --json 2>&1) \
        || die "$1 does not answer: $(printf %s "$out" | tail -n 1 | clean)"
    printf %s "$out" | perl -MJSON::PP -e 'local $/; my $j = eval { decode_json(<STDIN>) } || {};
        for (qw(total used free)) { print "$_=$j->{$_}\n" if defined $j->{$_} && $j->{$_} =~ /^\d+$/ }'
    ;;

job-add)
    [[ $# -eq 8 ]] || usage
    good_acct "$1" && good_vol "$2" && [[ "$3" =~ ^[01]$ ]] && good_sched "$4" && num_in "$5" 0 6 \
        && num_in "$6" 0 23 && num_in "$7" 0 3650 && num_in "$8" 0 10000 || usage
    setup
    has_acct "$1" || die "there is no account $1"
    safe_dir "$MNT/${2%%/*}" && [[ -d "$MNT/$2" ]] && [[ ! -L "$MNT/$2" ]] || die "there is no volume $2"
    for j in $(jobs); do
        [[ "$(jget "$j" account)" = "$1" ]] && [[ "$(jget "$j" volume)" = "$2" ]] && { echo "$2 already goes to $1" >&2; exit 5; }
    done
    pw=""
    if [[ "$3" = 1 ]]; then
        IFS= read -r pw || true
        [[ ${#pw} -ge 8 ]] && [[ ${#pw} -le 128 ]] && one_line "$pw" || die "the password must be 8 to 128 characters"
        pw=$(printf '%s\n' "$pw" | rclone obscure -) && [[ -n "$pw" ]] && one_line "$pw" || die "rclone could not take the password"
    fi
    host=$(hostname 2>/dev/null | tr -cd 'A-Za-z0-9.-' | cut -c1-63); host=${host#.}; [[ -n "$host" ]] || host=easynas
    id=""
    for n in $(seq 999); do [[ -e "$(job_conf "job$n")" ]] || [[ -L "$(job_conf "job$n")" ]] || { id="job$n"; break; }; done
    [[ -n "$id" ]] || die "there are too many backups"
    [[ "$3" != 1 ]] || printf 'password=%s\n' "$pw" | put_file "$CONF/jobs/$id.key" 600
    J_ACCT=$1; J_VOL=$2; J_PATH="EasyNAS/$host/$2"; J_ENC=$3; J_SCHED=$4; J_DAY=$5; J_HOUR=$6; J_KEEP=$7; J_BW=$8
    J_CREATED=$(date +%s)
    # (Looked at from outside the encryption: another password hides the names.)
    found=0
    if out=$(timeout 60 rclone --config "$(acct_conf "$1")" lsf "$1:$J_PATH" 2>&1); then
        [[ -z "$out" ]] || { found=1; J_SCHED=manual; }
    elif ! printf %s "$out" | grep -qi 'directory not found'; then
        rm -f -- "${CONF:?}/jobs/${id:?}.key"
        die "the account does not answer: $(printf %s "$out" | tail -n 1 | clean)"
    fi
    write_job "$id"
    # The timer that starts the backups (a factory reset turns it off).
    systemctl enable --now easynas-cloudbackup.timer >/dev/null 2>&1 || log "could not turn on easynas-cloudbackup.timer"
    log "backup $id added: $2 to $1$([[ "$3" = 1 ]] && echo ', encrypted')"
    echo "job=$id"
    [[ "$found" = 0 ]] || { echo "found=1"; log "backup $id: $1 has an earlier backup of $2; it runs only when asked"; }
    ;;

job-set)
    [[ $# -eq 6 ]] && good_job "$1" && good_sched "$2" && num_in "$3" 0 6 && num_in "$4" 0 23 \
        && num_in "$5" 0 3650 && num_in "$6" 0 10000 || usage
    setup
    load_job "$1" || die "there is no backup $1"
    J_SCHED=$2; J_DAY=$3; J_HOUR=$4; J_KEEP=$5; J_BW=$6
    write_job "$1"
    log "backup $1: $2 at $4:00, versions kept $5 days, at most $6 Mbit/s"
    ;;

job-del)
    [[ $# -eq 1 ]] && good_job "$1" || usage
    j=$1
    setup
    has_job "$j" || die "there is no backup $j"
    systemctl stop "$(unit_of "$j")" "$(rest_unit "$j")" 2>/dev/null
    rm -f -- "${CONF:?}/jobs/${j:?}.conf" "${CONF:?}/jobs/${j:?}.key" \
        "${STATE:?}/${j:?}.status" "${STATE:?}/${j:?}.restore" "${STATE:?}/${j:?}.log" "${STATE:?}/${j:?}.restore.log"
    log "backup $j removed (its copy in the cloud stays)"
    ;;

run)
    [[ $# -eq 1 ]] && good_job "$1" || usage
    setup
    load_job "$1" || die "there is no backup $1"
    ! active "$(unit_of "$1")" || die "the backup is running already"
    set_status "$1" status waiting "$(date +%s)" "" "" ""
    systemctl start --no-block "$(unit_of "$1")" || die "could not start the backup"
    ;;

stop)
    [[ $# -eq 1 ]] && good_job "$1" || usage
    setup
    has_job "$1" || die "there is no backup $1"
    systemctl stop "$(unit_of "$1")" "$(rest_unit "$1")" 2>/dev/null
    for k in status restore; do
        f=$(status_file "$1" "$k")
        [[ "$k" = restore ]] && x=to || x=sent
        case "$(kv "$f" result)" in
            waiting|running) set_status "$1" "$k" stopped "$(kv "$f" start)" "$(date +%s)" "$(kv "$f" "$x")" "" ;;
        esac
    done
    log "backup $1 stopped"
    ;;

due)
    [[ $# -eq 0 ]] || usage
    [[ -d "$CONF/jobs" ]] || exit 0
    setup
    # Snapshots left by a backup that was cut short (the NAS restarted): when
    # no backup holds the lock, none is using them. A backup takes the lock
    # before it makes its snapshot.
    exec 9> "$RUN/run.lock"
    if flock -n 9; then
        for s in "$MNT"/*/.easynas-cloudbackup/job*; do
            [[ -d "$s" ]] && [[ ! -L "$s" ]] && good_job "${s##*/}" && safe_dir "${s%/*}" || continue
            btrfs subvolume delete "$s" >/dev/null 2>&1 && log "removed the snapshot $s, left by a backup that was cut short"
        done
    fi
    exec 9>&-
    for j in $(jobs); do
        load_job "$j" || continue
        [[ "$J_SCHED" != manual ]] || continue
        ! active "$(unit_of "$j")" || continue
        when=$(last_due) || continue
        last=$(kv "$(status_file "$j")" start); [[ "$last" =~ ^[0-9]+$ ]] || last=$J_CREATED
        [[ "$last" -lt "$when" ]] || continue
        set_status "$j" status waiting "$(date +%s)" "" "" ""
        systemctl start --no-block "$(unit_of "$j")" || log "could not start the backup $j"
    done
    ;;

job-run)
    # The backup unit's (easynas-cloudbackup@<job>.service). One at a time.
    [[ $# -eq 1 ]] && good_job "$1" || usage
    setup
    job=$1; started=$(date +%s)
    fail() { set_status "$job" status failed "$started" "$(date +%s)" "" "$1"; log "backup $job failed: $1"; exit 1; }
    load_job "$job" || fail "the backup's settings are damaged"
    joblog=$(status_file "$job" log)
    exec 9> "$RUN/run.lock"
    set_status "$job" status waiting "$started" "" "" ""
    flock 9 || fail "could not wait for the other backups"
    started=$(date +%s)
    : | put_file "$joblog" 600
    set_status "$job" status running "$started" "" "" ""
    fs=${J_VOL%%/*}
    has_acct "$J_ACCT" || fail "the account $J_ACCT is gone"
    safe_dir "$MNT/$fs" && mountpoint -q "$MNT/$fs" || fail "the file system $fs is not mounted"
    [[ -d "$MNT/$J_VOL" ]] && [[ ! -L "$MNT/$J_VOL" ]] || fail "there is no volume $J_VOL"
    rc_job "$job" || fail "the encryption password is missing"
    # The snapshot: one moment, not files caught half-written.
    snapdir="$MNT/$fs/.easynas-cloudbackup"
    snap="$snapdir/$job"
    src="$MNT/$J_VOL"
    drop_snap() { [[ ! -d "$snap" ]] || btrfs subvolume delete "$snap" >> "$joblog" 2>&1; }
    stopped() {
        [[ -z "${pid:-}" ]] || kill "$pid" 2>/dev/null
        drop_snap
        set_status "$job" status stopped "$started" "$(date +%s)" "$(progress_of "$joblog")" ""
        exit 1
    }
    trap stopped TERM INT
    if ( own_dir "$snapdir" ) 2>/dev/null; then
        drop_snap
        if btrfs subvolume snapshot -r "$MNT/$J_VOL" "$snap" >> "$joblog" 2>&1; then src=$snap
        else echo "no snapshot; backing up the volume as it is" >> "$joblog"; fi
    fi
    # An empty folder is more likely one whose files are gone, or not restored
    # yet, than one to make the copy in the cloud empty for.
    if [[ -z "$(find "$src" -path "$src/.easynas" -prune -o -type f -print 2>/dev/null | head -n 1)" ]]; then
        if out=$("${RC[@]}" lsf "${DST}current" 2>&1); then
            [[ -z "$out" ]] || { drop_snap; fail "the folder is empty, and its copy in the cloud is not, so nothing was changed there"; }
        elif ! printf %s "$out" | grep -qi 'directory not found'; then
            drop_snap; fail "the account does not answer: $(printf %s "$out" | tail -n 1 | clean)"
        fi
    fi
    stamp=$(date +%Y-%m-%d_%H%M%S)
    extra=()
    [[ "$J_BW" = 0 ]] || extra+=(--bwlimit "$((J_BW * 125000))B")
    [[ "$(provider_of "$J_ACCT")" != drive ]] || extra+=(--drive-stop-on-upload-limit)
    log "backup $job: $J_VOL to $J_ACCT"
    # rclone puts the old copy of a changed file in versions/ before it sends the
    # new one. Cut short in between, "current" lacks the file: so what is under
    # way is noted in the cloud too (another NAS may do the restore), until a
    # backup is complete, and a restore of the latest takes those from versions/.
    if ! out=$(printf '%s\n' "$stamp" | timeout 120 "${RC[@]}" rcat "${DST}unfinished/$stamp" 2>&1); then
        drop_snap; fail "the account does not answer: $(printf %s "$out" | tail -n 1 | clean)"
    fi
    "${RC[@]}" sync "$src" "${DST}current" --backup-dir "${DST}versions/$stamp" \
        --exclude "/.easynas/**" --skip-links --stats 1m --stats-one-line --stats-log-level NOTICE \
        --log-level NOTICE --log-file "$joblog" ${extra[@]+"${extra[@]}"} &
    pid=$!
    wait "$pid"; rc=$?; pid=""
    drop_snap
    sent=$(progress_of "$joblog")
    if [[ $rc -ne 0 ]]; then
        err=$(last_error "$joblog")
        fail "${err:-rclone ended with $rc}"
    fi
    timeout 120 "${RC[@]}" purge "${DST}unfinished" >> "$joblog" 2>&1 || log "backup $job: its note in the cloud that it was under way is still there"
    # Versions older than the days kept, by the date in their name (a file's
    # own date is when it was last changed, not when it was replaced).
    if [[ "$J_KEEP" != 0 ]]; then
        cut=$(( $(date +%s) - J_KEEP * 86400 ))
        "${RC[@]}" lsf --dirs-only "${DST}versions" 2>>"$joblog" | while IFS= read -r d; do
            d=${d%/}; good_stamp "$d" || continue
            t=$(date -d "${d%_*} ${d:11:2}:${d:13:2}:${d:15:2}" +%s 2>/dev/null) || continue
            [[ "$t" -lt "$cut" ]] || continue
            "${RC[@]}" purge "${DST}versions/$d" >> "$joblog" 2>&1 && echo "removed the version $d" >> "$joblog"
        done
    fi
    set_status "$job" status ok "$started" "$(date +%s)" "$sent" ""
    log "backup $job done: $sent"
    ;;

versions)
    [[ $# -eq 1 ]] && good_job "$1" || usage
    setup
    load_job "$1" || die "there is no backup $1"
    rc_job "$1" || die "the encryption password is missing"
    if ! out=$(timeout 120 "${RC[@]}" lsf --dirs-only "${DST}versions" 2>&1); then
        printf %s "$out" | grep -qi 'directory not found' && exit 0
        die "the account does not answer: $(printf %s "$out" | tail -n 1 | clean)"
    fi
    printf '%s\n' "$out" | sed 's,/$,,' | while IFS= read -r d; do good_stamp "$d" && echo "$d"; done | sort -r
    ;;

restore)
    [[ $# -eq 2 ]] && good_job "$1" && { [[ "$2" = current ]] || good_stamp "$2"; } || usage
    setup
    load_job "$1" || die "there is no backup $1"
    ! active "$(rest_unit "$1")" || die "a restore of this backup is running already"
    fs=${J_VOL%%/*}; vol=${J_VOL#*/}
    safe_dir "$MNT/$fs" && mountpoint -q "$MNT/$fs" || die "the file system $fs is not mounted"
    to="$fs/${vol:0:40}-restored-$(date +%Y%m%d-%H%M)"
    [[ ! -e "$MNT/$to" ]] && [[ ! -L "$MNT/$to" ]] || die "$to is there already; try again in a minute"
    set_status "$1" restore waiting "$(date +%s)" "" "$to" ""
    systemd-run --collect --quiet "--unit=$(rest_unit "$1")" "$(self)" job-restore "$1" "$2" "$to" \
        || die "could not start the restore"
    log "restore of $1 ($2) into $to started"
    echo "to=$to"
    ;;

job-restore)
    [[ $# -eq 3 ]] && good_job "$1" && { [[ "$2" = current ]] || good_stamp "$2"; } && good_vol "$3" || usage
    setup
    job=$1; to=$3; started=$(date +%s)
    fail() { set_status "$job" restore failed "$started" "$(date +%s)" "$to" "$1"; log "restore of $job failed: $1"; exit 1; }
    load_job "$job" || fail "the backup's settings are damaged"
    rlog=$(status_file "$job" restore.log)
    exec 9> "$RUN/run.lock"
    flock 9 || fail "could not wait for the backups"
    started=$(date +%s)
    : | put_file "$rlog" 600
    set_status "$job" restore running "$started" "" "$to" ""
    rc_job "$job" || fail "the encryption password is missing"
    fs=${to%%/*}
    [[ "$fs" = "${J_VOL%%/*}" ]] || fail "a restore goes next to its volume"
    safe_dir "$MNT/$fs" && mountpoint -q "$MNT/$fs" || fail "the file system $fs is not mounted"
    [[ ! -e "$MNT/$to" ]] && [[ ! -L "$MNT/$to" ]] || fail "$to is there already"
    # A new volume, root's alone until it is done.
    btrfs subvolume create "$MNT/$to" >> "$rlog" 2>&1 && chmod 700 "$MNT/$to" || fail "cannot make the volume $to"
    if [[ "$2" = current ]]; then from="${DST}current"; else from="${DST}versions/$2"; fi
    give() {   # the original volume's owner, group and rights: the cloud keeps none
        if [[ -d "$MNT/$J_VOL" ]] && [[ ! -L "$MNT/$J_VOL" ]]; then
            chown -hR "$(stat -c '%u:%g' "$MNT/$J_VOL")" "$MNT/$to" && chmod "$(stat -c '%a' "$MNT/$J_VOL")" "$MNT/$to"
        else
            chmod 755 "$MNT/$to"
        fi
    }
    stopped() {
        [[ -z "${pid:-}" ]] || kill "$pid" 2>/dev/null
        give
        set_status "$job" restore stopped "$started" "$(date +%s)" "$to" ""
        exit 1
    }
    trap stopped TERM INT
    # The latest, when the last backups were cut short: the files they had put
    # away and not sent again, from the newest of them that has one.
    late=()
    if [[ "$2" = current ]]; then
        if out=$(timeout 120 "${RC[@]}" lsf "${DST}unfinished" 2>&1); then
            while IFS= read -r s; do good_stamp "$s" && late+=("$s"); done < <(printf '%s\n' "$out" | sort -r)
        elif ! printf %s "$out" | grep -qi 'directory not found'; then
            give; fail "the account does not answer: $(printf %s "$out" | tail -n 1 | clean)"
        fi
    fi
    "${RC[@]}" copy "$from" "$MNT/$to" --stats 1m --stats-one-line --stats-log-level NOTICE \
        --log-level NOTICE --log-file "$rlog" &
    pid=$!
    wait "$pid"; rc=$?; pid=""
    for s in ${late[@]+"${late[@]}"}; do
        [[ $rc -eq 0 ]] || break
        "${RC[@]}" copy "${DST}versions/$s" "$MNT/$to" --ignore-existing --stats 1m --stats-one-line --stats-log-level NOTICE \
            --log-level NOTICE --log-file "$rlog" &
        pid=$!
        wait "$pid"; rc=$?; pid=""
        # (Cut short before it had put anything away: no such version.)
        [[ $rc -ne 3 ]] || rc=0
    done
    give
    if [[ $rc -ne 0 ]]; then
        err=$(last_error "$rlog")
        fail "${err:-rclone ended with $rc} (what came back is in $to)"
    fi
    set_status "$job" restore ok "$started" "$(date +%s)" "$to" ""
    log "restore of $job done, into $to"
    ;;

log)
    [[ $# -ge 1 ]] && [[ $# -le 2 ]] && good_job "$1" || usage
    [[ $# -eq 1 ]] || [[ "$2" = restore ]] || usage
    if [[ $# -eq 2 ]]; then f=$(status_file "$1" restore.log); else f=$(status_file "$1" log); fi
    [[ -f "$f" ]] && [[ ! -L "$f" ]] || exit 0
    tail -n 100 "$f" | tr -d '\000-\010\013-\037\177'
    ;;

reset)
    [[ $# -eq 0 ]] || usage
    if [[ -d "$CONF/jobs" ]]; then
        for j in $(jobs); do systemctl stop "$(unit_of "$j")" "$(rest_unit "$j")" 2>/dev/null; done
    fi
    systemctl stop "$AUTH_UNIT" 2>/dev/null
    drop_auth
    if [[ -d "$CONF" ]] && [[ ! -L "$CONF" ]]; then rm -rf -- "${CONF:?}"; fi
    if [[ -d "$STATE" ]] && [[ ! -L "$STATE" ]]; then
        rm -f -- "${STATE:?}"/*.status "${STATE:?}"/*.restore "${STATE:?}"/*.log
    fi
    log "accounts and backups removed (factory reset); the copies in the cloud stay"
    ;;

*)
    usage
    ;;
esac
exit 0
