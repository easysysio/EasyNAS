#!/bin/bash
#========================================================================
# cloud-auth-spike.sh
#
# Spike for the 2.2 Cloud Backup add-on (docs/cloud-backup-design.md): on a
# THROWAWAY EasyNAS VM, sign in to Google Drive, Box or Dropbox the way the
# page will (no browser on the NAS), then try a backup with versions, and one
# with encryption, in a folder of its own in that account.
#
# This is a test harness, NOT appliance code. It needs rclone
# (zypper install rclone) and keeps everything in a folder under /root.
#
# Usage (as root):
#   ./cloud-auth-spike.sh drive|box|dropbox
#   ./cloud-auth-spike.sh drive|box|dropbox --clean   delete its cloud folder
#   CLIENT_ID=<id> ./cloud-auth-spike.sh drive          with your own app's key
#       (a Google Cloud "Desktop app" client; it asks for the client secret).
#       rclone's own Google key is shared by every rclone user and often hits
#       Google's limit on new sign-ins (403 rate_limit_exceeded).
#
# What it checks:
#   1. rclone's local link leads to the provider's approval page.
#   2. The address the browser ends at, pasted here, gives a token.
#   3. A backup, a change and a deletion: the old copies are in versions/.
#   4. The same with encryption: the cloud shows only scrambled names, and the
#      file comes back the same.
#
#========================================================================
set -u
P=${1:-}
case "$P" in drive|box|dropbox) ;; *) echo "usage: $0 drive|box|dropbox [--clean]"; exit 2 ;; esac
[[ "$(id -u)" = 0 ]] || { echo "run it as root"; exit 2; }
command -v rclone >/dev/null || { echo "rclone is not installed: zypper install rclone"; exit 2; }
command -v curl >/dev/null || { echo "curl is not installed"; exit 2; }

W=/root/cloud-spike-$P
mkdir -p "$W" && chmod 700 "$W"
CONF=$W/rclone.conf
R="rclone --config $CONF"
DIR=EasyNAS-spike
ok()   { echo "  OK   $*"; }
bad()  { echo "  FAIL $*"; FAILED=1; }
FAILED=0
echo "rclone: $(rclone version | head -1)"

# ---- 1 and 2: sign in, unless done before
if [[ ! -s "$CONF" ]]; then
  CID=${CLIENT_ID:-}; CSEC=
  if [[ -n "$CID" ]]; then
    case "$CID" in *[!A-Za-z0-9._-]*) echo "that client ID has odd characters"; exit 2 ;; esac
    printf 'Client secret for %s: ' "$CID"; read -rs CSEC; echo
    case "$CSEC" in ''|*[!A-Za-z0-9._-]*) echo "that client secret is empty or has odd characters"; exit 2 ;; esac
  fi
  OPT='{'
  SEP=
  [[ "$P" = drive ]] && { OPT="$OPT\"scope\":\"drive.file\""; SEP=,; }
  [[ -n "$CID" ]] && OPT="$OPT$SEP\"client_id\":\"$CID\",\"client_secret\":\"$CSEC\""
  OPT="$OPT}"
  # rclone reads it as URL-safe base64 without the "=" padding.
  B64=$(printf %s "$OPT" | base64 -w0 | tr '+/' '-_' | tr -d '=')
  umask 077; : > "$W/auth.out"
  timeout 600 rclone authorize "$P" "$B64" --auth-no-open-browser > "$W/auth.out" 2>&1 &
  PID=$!
  LOCAL=
  for _ in $(seq 30); do
    # rclone's listener on this machine ([h]ttp: no literal URL to flag).
    LOCAL=$(grep -o '[h]ttp://127\.0\.0\.1:53682/auth?state=[A-Za-z0-9_-]*' "$W/auth.out" | head -1)
    [[ -n "$LOCAL" ]] && break; sleep 1
  done
  [[ -n "$LOCAL" ]] || { echo "rclone printed no local link:"; cat "$W/auth.out"; kill $PID 2>/dev/null; exit 1; }
  ok "rclone listens: $LOCAL"
  URL=$(curl -s -o /dev/null -w '%{redirect_url}' "$LOCAL")
  case "$URL" in
    https://*) ok "it leads to ${URL%%\?*}" ;;
    *) bad "the local link leads nowhere ($URL)"; kill $PID 2>/dev/null; exit 1 ;;
  esac
  echo
  echo "Open this in a browser on your computer, and approve:"
  echo
  echo "$URL"
  echo
  echo "The browser then ends at an address starting http://127.0.0.1:53682/"
  echo "(or localhost) that doesn't load. Copy that whole address and paste it here:"
  read -r BACK
  case "$BACK" in *\?*state=*code=*|*\?*code=*state=*) ;; *) bad "that address has no state and code"; kill $PID 2>/dev/null; exit 1 ;; esac
  Q=${BACK#*\?}
  curl -s -o "$W/callback.html" "http://127.0.0.1:53682/?$Q"
  wait $PID
  # Between the markers: the token as JSON (older rclone), or (1.76) a
  # URL-safe base64 JSON map whose "token" is that JSON as a string.
  RAW=$(awk '/--->/{f=1;next} /<---End paste/{f=0} f' "$W/auth.out" | tr -d '\n\r ')
  case "$RAW" in
    \{*) TOKEN=$RAW ;;
    *) TOKEN=$(printf %s "$RAW" | perl -MMIME::Base64 -MJSON::PP -e '
         local $/; my $b = <STDIN>; $b =~ tr{-_}{+/}; $b .= "=" x ((4 - length($b) % 4) % 4);
         my $m = eval { decode_json(decode_base64($b)) } || {};
         print ref $m eq "HASH" && defined $m->{token} ? $m->{token} : "";') ;;
  esac
  # What rclone said, without the token.
  SAID=$(awk '/--->/{f=1;next} /<---End paste/{f=0;next} !f' "$W/auth.out")
  rm -f "$W/auth.out"
  case "$TOKEN" in
    \{*access_token*refresh_token*\}|\{*refresh_token*access_token*\}) ok "got a token with a refresh token (kept in $CONF, not printed)" ;;
    \{*access_token*\}) bad "got a token but no refresh token: it would stop working within the hour"; exit 1 ;;
    *) bad "no token; rclone said (token left out):"; echo "$SAID"; exit 1 ;;
  esac
  {
    echo "[cloud]"
    echo "type = $P"
    [[ "$P" = drive ]] && echo "scope = drive.file"
    [[ -n "$CID" ]] && { echo "client_id = $CID"; echo "client_secret = $CSEC"; }
    echo "token = $TOKEN"
    echo
    echo "[secret]"
    echo "type = crypt"
    echo "remote = cloud:$DIR/encrypted"
    echo "password = $(rclone obscure "spike-password-1")"
    echo "password2 = $(rclone obscure "spike-password-2")"
  } > "$CONF"
  chmod 600 "$CONF"
fi

if [[ "${2:-}" = --clean ]]; then
  $R purge "cloud:$DIR" && ok "deleted $DIR from the account"
  rm -rf "$W"; exit 0
fi

# ---- 3: backup with versions
SRC=$W/volume; rm -rf "$SRC"; mkdir -p "$SRC/sub"
echo one > "$SRC/a.txt"; echo two > "$SRC/sub/b.txt"; head -c 3000000 /dev/urandom > "$SRC/big.bin"
T1=$(date +%Y-%m-%d_%H%M%S)
$R sync "$SRC" "cloud:$DIR/plain/current" --backup-dir "cloud:$DIR/plain/versions/$T1" \
  && ok "first backup" || bad "first backup"
echo changed > "$SRC/a.txt"; rm "$SRC/sub/b.txt"
sleep 1; T2=$(date +%Y-%m-%d_%H%M%S)
$R sync "$SRC" "cloud:$DIR/plain/current" --backup-dir "cloud:$DIR/plain/versions/$T2" \
  && ok "second backup" || bad "second backup"
[[ "$($R cat "cloud:$DIR/plain/current/a.txt")" = changed ]] && ok "the new a.txt is in current/" || bad "current/a.txt"
[[ "$($R cat "cloud:$DIR/plain/versions/$T2/a.txt")" = one ]] && ok "the old a.txt is in versions/$T2" || bad "versions/a.txt"
[[ "$($R cat "cloud:$DIR/plain/versions/$T2/sub/b.txt")" = two ]] && ok "the deleted b.txt is in versions/$T2" || bad "versions/sub/b.txt"
$R lsf "cloud:$DIR/plain/current/sub/b.txt" 2>/dev/null | grep -q . && bad "b.txt still in current/" || ok "b.txt gone from current/"
$R delete --min-age 1d "cloud:$DIR/plain/versions" && ok "deleting old versions runs (none old enough)" || bad "delete --min-age"

# ---- 4: encrypted
$R sync "$SRC" "secret:current" && ok "encrypted backup" || bad "encrypted backup"
NAMES=$($R lsf -R "cloud:$DIR/encrypted")
echo "$NAMES" | grep -q 'a\.txt\|big\.bin' && bad "the cloud shows real names" || ok "the cloud shows only scrambled names"
rm -rf "$W/back"; $R copy "secret:current" "$W/back" && cmp -s "$SRC/big.bin" "$W/back/big.bin" \
  && ok "big.bin restored the same" || bad "restore of big.bin"

# ---- token renewal is written back
grep -q '"expiry"' "$CONF" && ok "the token has an expiry rclone renews" || echo "  note: no expiry in the token"
$R about cloud: 2>/dev/null | head -3

echo
[[ "$FAILED" = 0 ]] && echo "ALL OK. To delete the test folder from the account: $0 $P --clean" || echo "SOME CHECKS FAILED"
exit "$FAILED"
