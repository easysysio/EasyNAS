#!/usr/bin/perl
# Tests for startup/cloudbackup-helper.sh, which backs volumes up to the cloud
# with rclone as root: what it accepts (it comes through sudo), the sign-in,
# where it keeps the accounts and the backups, what rclone is asked to do, and
# that the token and the encryption password show up nowhere else. Against
# fake rclone, systemctl, systemd-run, curl and btrfs commands and paths in a
# temp dir.
#
# Run: prove -v t/cloudbackup-helper.t      (core Perl, bash, GNU stat and date)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);
use MIME::Base64 qw(encode_base64 decode_base64);

`stat -c %u / 2>&1`;
plan skip_all => 'needs GNU stat' unless $? == 0;
`date -d \@0 +%s 2>&1`;
plan skip_all => 'needs GNU date' unless $? == 0;

my $script = abs_path(dirname(__FILE__) . '/../startup/cloudbackup-helper.sh');
my $d = abs_path(tempdir(CLEANUP => 1));
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }
sub mode { my @s = stat $_[0]; return @s ? sprintf('%o', $s[2] & 07777) : '' }
mkdir "$d/$_" or die "$_: $!" for qw(bin mnt etc mnt/pool mnt/open mnt/away);
for my $v (qw(pool/docs pool/photos open/vol away/vol)) { mkdir "$d/mnt/$v"; chmod 0755, "$d/mnt/$v" }
chmod 0755, "$d/mnt", "$d/mnt/pool", "$d/mnt/away";
chmod 0777, "$d/mnt/open";
chmod 0750, "$d/mnt/pool/docs";

# The token as rclone 1.76 prints it: URL-safe base64 of {"token":"<JSON>"}.
my $TOKEN = '{"access_token":"ya29.SECRET-ACCESS","token_type":"Bearer","refresh_token":"1//SECRET-REFRESH","expiry":"2026-12-15T20:55:46Z"}';
my $blob = sub { (my $b = encode_base64($_[0], '')) =~ tr{+/}{-_}; $b =~ s/=+$//; $b };
(my $tj = $TOKEN) =~ s/(["\\])/\\$1/g;
put("$d/blob", $blob->(qq({"token":"$tj"})) . "\n");
put("$d/blob-norefresh", $blob->(q({"token":"{\"access_token\":\"ya29.x\"}"})) . "\n");

# Every fake logs "<tool> <args>" to calls.
put("$d/bin/$_", "#!/bin/sh\necho \"$_ \$*\" >> $d/calls\n[ -e $d/fail-$_ ] && exit 1\nexit 0\n") for qw(chown flock);
put("$d/bin/timeout", "#!/bin/sh\nshift\nexec \"\$\@\"\n");
put("$d/bin/hostname", "#!/bin/sh\necho nas-1\n");
put("$d/bin/mountpoint", "#!/bin/sh\ncase \"\$2\" in */away) exit 1 ;; esac\nexit 0\n");
put("$d/bin/btrfs", <<"SH");
#!/bin/sh
echo "btrfs \$*" >> $d/calls
case "\$2" in
  snapshot) [ ! -e $d/fail-snapshot ] && mkdir "\$5" ;;
  delete) rmdir "\$3" ;;
  create) mkdir "\$3" ;;
esac
SH
put("$d/bin/systemctl", <<"SH");
#!/bin/sh
echo "systemctl \$*" >> $d/calls
case "\$*" in
  *is-active*auth*) [ -s $d/auth.pid ] && kill -0 "\$(cat $d/auth.pid)" 2>/dev/null ;;
  *is-active*) for u; do :; done; [ -e "$d/active-\$u" ] ;;
  stop*auth*) [ ! -s $d/auth.pid ] || kill "\$(cat $d/auth.pid)" 2>/dev/null; rm -f $d/auth.pid; exit 0 ;;
  *) [ ! -e $d/fail-systemctl ] ;;
esac
SH
# Only the sign-in is run, in the background, as systemd would.
put("$d/bin/systemd-run", <<"SH");
#!/bin/sh
echo "systemd-run \$*" >> $d/calls
[ ! -e $d/fail-systemd-run ] || exit 1
case "\$*" in *--unit=easynas-cloudbackup-auth*) ;; *) exit 0 ;; esac
while [ \$# -gt 0 ]; do case "\$1" in -p) shift 2 ;; -*) shift ;; *) break ;; esac; done
"\$\@" > /dev/null 2>&1 &
echo \$! > $d/auth.pid
SH
put("$d/bin/curl", <<"SH");
#!/bin/sh
echo "curl \$*" >> $d/calls
for a; do u=\$a; done
case "\$*" in
  *redirect_url*) [ -e $d/no-redirect ] || printf '%s' 'https://accounts.google.com/o/oauth2/auth?client_id=x&state=ST123' ;;
  *) touch $d/callback ;;
esac
SH
put("$d/bin/rclone", <<"SH");
#!/bin/bash
echo "rclone \$*" >> $d/calls
[ -z "\${RCLONE_CONFIG_EASYNAS_CRYPT_TYPE:-}" ] || echo "crypt \$RCLONE_CONFIG_EASYNAS_CRYPT_TYPE \$RCLONE_CONFIG_EASYNAS_CRYPT_REMOTE \$RCLONE_CONFIG_EASYNAS_CRYPT_PASSWORD" >> $d/calls
logf=/dev/null; prev=""; for a; do [ "\$prev" = --log-file ] && logf=\$a; prev=\$a; done
cmd=\$1
[ "\$cmd" != --config ] || cmd=\$3
case "\$cmd" in
  authorize)
    echo "NOTICE: Please go to the following link: http://127.0.0.1:53682/auth?state=ST123"
    for i in \$(seq 100); do [ -e $d/callback ] && break; sleep 0.1; done
    [ -e $d/callback ] || exit 1
    echo "NOTICE: Got code"
    echo "Paste the following into your remote machine --->"
    if [ -e $d/no-refresh ]; then cat $d/blob-norefresh; else cat $d/blob; fi
    echo "<---End paste" ;;
  obscure) read -r pw; echo "OBSCURED-\${#pw}" ;;
  mkdir) [ ! -e $d/fail-mkdir ] || exit 1 ;;
  about) echo '{"total":100,"used":40,"free":60}' ;;
  sync)
    if [ -e $d/fail-sync ]; then echo "2026/12/15 20:00:00 ERROR : a.txt: Failed to copy: quota exceeded" >> "\$logf"; exit 7; fi
    echo "2026/12/15 20:00:00 NOTICE:     1.500 MiB / 1.500 MiB, 100%, 1.000 MiB/s, ETA 0s" >> "\$logf" ;;
  lsf)
    for u; do :; done
    case "\$u" in
      *versions) ;;
      *unfinished) [ -e $d/unfinished ] || { echo "directory not found" >&2; exit 3; }; cat $d/unfinished; exit 0 ;;
      *) case "\$u" in *current) f=$d/current ;; *) f=$d/earlier ;; esac
         [ ! -e $d/fail-lsf ] || { echo "couldn't connect" >&2; exit 1; }
         [ -e "\$f" ] || { echo "directory not found" >&2; exit 3; }
         cat "\$f"; exit 0 ;;
    esac
    if [ -e $d/no-versions ]; then echo "directory not found" >&2; exit 3; fi
    cat $d/versions 2>/dev/null ;;
  rcat) [ ! -e $d/fail-rcat ] || { echo 'quota exceeded' >&2; exit 1; }; cat >/dev/null ;;
  copy) [ "\$4" = "\${4%/versions/2020-02-0*}" ] || touch $d/late; to=\$5; touch "\$to/restored.txt" ;;
esac
exit 0
SH
chmod 0755, glob("$d/bin/*");

$ENV{EASYNAS_TEST_PATH}   = "$d/bin:$ENV{PATH}";
$ENV{EASYNAS_MNT}         = "$d/mnt";
$ENV{EASYNAS_CLOUD_CONF}  = "$d/etc/cloudbackup";
$ENV{EASYNAS_CLOUD_STATE} = "$d/state";
$ENV{EASYNAS_CLOUD_RUN}   = "$d/run";
$ENV{EASYNAS_CLOUD_LOG}   = "$d/log";
my $C = "$d/etc/cloudbackup";

# run([stdin,] args...) -> (exit code, stdout, stderr)
sub run {
  my $in = ref $_[0] ? ${ shift() } : '';
  put("$d/in", $in);
  my $q = join ' ', map { my $a = $_; $a =~ s/'/'\\''/g; "'$a'" } @_;
  system("/bin/bash '$script' $q < '$d/in' > '$d/out' 2> '$d/err'");
  return ($? >> 8, slurp("$d/out") // '', slurp("$d/err") // '');
}
sub calls { my $c = slurp("$d/calls") // ''; unlink "$d/calls"; return $c }

# ---- what is refused
is((run())[0], 2, 'no command: usage');
for my $a (['auth-start', 'onedrive'], ['auth-start', 'drive', 'mine'], ['account-del', 'drive0'], ['account-del', '../x'],
           ['job-add', 'drive1', 'ROOT/x', 0, 'daily', 0, 2, 30, 0], ['job-add', 'drive1', 'pool/docs', 2, 'daily', 0, 2, 30, 0],
           ['job-add', 'drive1', 'pool/docs', 0, 'hourly', 0, 2, 30, 0], ['job-add', 'drive1', 'pool/docs', 0, 'daily', 7, 2, 30, 0],
           ['job-add', 'drive1', 'pool/docs', 0, 'daily', 0, 24, 30, 0], ['job-add', 'drive1', 'pool/../etc', 0, 'daily', 0, 2, 30, 0],
           ['job-add', 'drive1', "pool/docs\nx", 0, 'daily', 0, 2, 30, 0], ['job-set', 'job1', 'daily', 0, 2, 3651, 0],
           ['run', 'job0'], ['run', 'jobx'], ['restore', 'job1', 'yesterday'], ['log', 'job1', 'other'], ['job-run', '../job1']) {
  is((run(@$a))[0], 2, "refused: @$a");
}
ok !-e $C, '...and nothing was made';
my ($rc, $out) = run('status');
is "$rc|$out", '0|', 'status with nothing set up: nothing';

# ---- signing in
($rc, $out) = run('auth-start', 'drive');
is $rc, 0, 'sign-in started';
is $out, "url=https://accounts.google.com/o/oauth2/auth?client_id=x&state=ST123\n", '...and it says where to approve';
my $c = calls();
like $c, qr{systemd-run --collect --quiet --unit=easynas-cloudbackup-auth.service -p RuntimeMaxSec=900 \S+ job-auth}, '...rclone waits in a unit of its own';
my ($b64) = $c =~ /rclone authorize drive (\S+) --auth-no-open-browser/;
(my $std = $b64 // '') =~ tr{-_}{+/};
$std .= '=' x ((4 - length($std) % 4) % 4);
like decode_base64($std), qr{^\{"scope":"drive\.file","client_id":"\d+-\w+\.apps\.googleusercontent\.com","client_secret":"GOCSPX-[\w-]+"\}$},
  '...for Drive, with access to its own files only, and EasyNAS\'s own key';
like $c, qr{curl .*http://127\.0\.0\.1:53682/auth\?state=ST123}, '...the link it printed was followed';
is mode($C), '700', 'the settings are root\'s alone';
is mode("$d/run/auth.req"), '600', '...and so is the sign-in';
($rc, $out) = run('status');
like $out, qr{^auth=waiting\tdrive\thttps://accounts\.google\.com/\S+state=ST123$}m, 'the page sees the sign-in waiting';

for my $bad ('', 'http://127.0.0.1:53682/', 'http://127.0.0.1:53682/?state=OTHER&code=4/abc',
             'http://127.0.0.1:53682/?state=ST123&error=access_denied', 'http://127.0.0.1:53682/?state=ST123&code=4/a b;rm -rf') {
  ($rc, undef, my $err) = run(\"$bad\n", 'auth-finish');
  is $rc, 3, "not the address: '$bad'";
}
ok -e "$d/run/auth.url", '...and the sign-in still waits';
($rc, $out, my $err) = run(\"http://127.0.0.1:53682/?state=ST123&iss=https://accounts.google.com&code=4/0Abc-_x&scope=https://www.googleapis.com/auth/drive.file\n", 'auth-finish');
is $rc, 0, 'the right address: signed in' or diag $err;
is $out, "account=drive1\n", '...as the account drive1';
$c = calls();
like $c, qr{curl .*http://127\.0\.0\.1:53682/\?state=ST123&iss=https://accounts\.google\.com&code=4/0Abc-_x}, '...the address went to rclone, on the NAS';
like $c, qr{rclone --config \Q$C\E/accounts/drive1\.conf mkdir drive1:EasyNAS}, '...and EasyNAS made its folder there';
my $conf = slurp("$C/accounts/drive1.conf");
like $conf, qr{^\[drive1\]\ntype = drive\nscope = drive\.file\nclient_id = \d+-\w+\.apps\.googleusercontent\.com\nclient_secret = GOCSPX-[\w-]+\ntoken = \Q$TOKEN\E\n\z},
  'the account, with its token and the key that renews it, for rclone';
like slurp("$C/accounts/drive1.info"), qr{ownkey=0}, '...EasyNAS\'s key, not marked as the admin\'s own';
is mode("$C/accounts/drive1.conf"), '600', '...which only root can read';
ok !glob("$d/run/auth.*"), 'the sign-in is cleared away';
unlike join('', map { slurp($_) // '' } "$d/log", "$d/out", "$d/err"), qr/SECRET/, 'the token is in no log and nothing shown';

# own key, a second account
($rc, undef, $err) = run(\"short\nGOCSPX-abc\n", 'auth-start', 'drive', 'own');
is $rc, 1, 'own key: a client ID that cannot be one is refused';
unlink "$d/callback";
($rc) = run(\"123-abc.apps.googleusercontent.com\nGOCSPX-secret_1\n", 'auth-start', 'drive', 'own');
is $rc, 0, 'own key: sign-in started';
like calls(), qr{rclone authorize drive (\S+)}, '...';
like slurp("$d/run/auth.req"), qr{client_id=123-abc\.apps\.googleusercontent\.com\nclient_secret=GOCSPX-secret_1}, '...with the key';
($rc, $out) = run(\"http://127.0.0.1:53682/?state=ST123&code=4/x\n", 'auth-finish');
is $out, "account=drive2\n", '...signed in as drive2';
like slurp("$C/accounts/drive2.conf"), qr{client_id = 123-abc\.apps\.googleusercontent\.com\nclient_secret = GOCSPX-secret_1\n}, '...rclone renews the token with that key';
like slurp("$C/accounts/drive2.info"), qr{ownkey=1}, '...and the page can say so';

# no refresh token; no folder
for my $case (['no-refresh', qr/no lasting access/], ['fail-mkdir', qr/could not make its folder/]) {
  unlink "$d/callback"; put("$d/$case->[0]", '');
  run('auth-start', 'box');
  ($rc, $out, $err) = run(\"http://127.0.0.1:53682/?state=ST123&code=x\n", 'auth-finish');
  is $rc, 1, "$case->[0]: no account" or diag "out=$out err=$err";
  like $err, $case->[1], '...and why';
  ok !-e "$C/accounts/box1.conf", '...none is kept';
  unlink "$d/$case->[0]";
}
unlink "$d/callback";
($rc, undef, $err) = run(\"http://127.0.0.1:53682/?state=ST123&code=x\n", 'auth-finish');
is $rc, 1, 'finishing with no sign-in waiting';
run('auth-start', 'dropbox'); run('auth-cancel');
ok !glob("$d/run/auth.*"), 'a sign-in can be cancelled';
($rc, $out) = run('status');
unlike $out, qr/^auth=/m, '...and the page no longer sees it';
like $out, qr{^account=drive1\tdrive\t\d+\t0\naccount=drive2\tdrive\t\d+\t1$}m, 'status: the accounts';

($rc, $out) = run('account-test', 'drive1');
is "$rc|$out", "0|total=100\nused=40\nfree=60\n", 'how much the account has';
calls();

# ---- backups
($rc, $out, $err) = run('job-add', 'drive1', 'pool/docs', 0, 'daily', 0, 2, 30, 0);
is "$rc|$out", "0|job=job1\n", 'a backup of pool/docs to drive1' or diag $err;
like calls(), qr{lsf drive1:EasyNAS/nas-1/pool/docs\n}, '...the account was looked at first';
like slurp("$C/jobs/job1.conf"), qr{\Aaccount=drive1\nvolume=pool/docs\npath=EasyNAS/nas-1/pool/docs\nencrypt=0\nschedule=daily\nday=0\nhour=2\nkeep=30\nbwlimit=0\ncreated=\d+\n\z}, '...its settings';
is((run('job-add', 'drive1', 'pool/docs', 0, 'weekly', 3, 2, 30, 0))[0], 5, 'the same volume to the same account again: refused');
is((run('job-add', 'drive9', 'pool/docs', 0, 'daily', 0, 2, 30, 0))[0], 1, 'an account that is not there: refused');
is((run('job-add', 'drive1', 'pool/none', 0, 'daily', 0, 2, 30, 0))[0], 1, 'a volume that is not there: refused');
is((run('job-add', 'drive1', 'open/vol', 0, 'daily', 0, 2, 30, 0))[0], 1, 'a file system anyone can change: refused');
($rc, undef, $err) = run(\"short\n", 'job-add', 'drive2', 'pool/photos', 1, 'manual', 0, 0, 0, 0);
is $rc, 1, 'encrypted, with a password too short: refused';
($rc, $out) = run(\"correct horse battery\n", 'job-add', 'drive1', 'pool/photos', 1, 'manual', 0, 0, 0, 0);
is $out, "job=job2\n", 'encrypted, of pool/photos';
is slurp("$C/jobs/job2.key"), "password=OBSCURED-21\n", '...the password, as rclone obscures it';
is mode("$C/jobs/job2.key"), '600', '...which only root can read';
unlike join('', map { slurp($_) // '' } "$d/log", "$C/jobs/job2.conf", "$d/calls"), qr/horse/, '...and is nowhere in plain';
run('job-add', 'drive1', 'away/vol', 0, 'manual', 0, 0, 0, 0);
# the account has a backup of the same folder from before
mkdir "$d/mnt/pool/again"; chmod 0755, "$d/mnt/pool/again";
put("$d/earlier", "current/\nversions/\n");
($rc, $out) = run('job-add', 'drive1', 'pool/again', 0, 'daily', 0, 2, 30, 0);
is "$rc|$out", "0|job=job4\nfound=1\n", 'an earlier backup is there: added, and said';
like slurp("$C/jobs/job4.conf"), qr/^schedule=manual$/m, '...but it runs only when asked';
run('job-del', 'job4'); unlink "$d/earlier";
put("$d/fail-lsf", '');
($rc, undef, $err) = run(\"correct horse battery\n", 'job-add', 'drive1', 'pool/again', 1, 'daily', 0, 2, 30, 0);
is $rc, 1, 'whether there is one can\'t be told: not added';
like $err, qr/does not answer: couldn't connect/, '...and why';
ok !-e "$C/jobs/job4.conf" && !-e "$C/jobs/job4.key", '...nothing is left of it';
unlink "$d/fail-lsf";

is((run('job-set', 'job1', 'weekly', 3, 4, 7, 50))[0], 0, 'a backup changed');
like slurp("$C/jobs/job1.conf"), qr{account=drive1\nvolume=pool/docs\npath=EasyNAS/nas-1/pool/docs\nencrypt=0\nschedule=weekly\nday=3\nhour=4\nkeep=7\nbwlimit=50\n}, '...only what can change';
($rc, undef, $err) = run('account-del', 'drive1');
is $rc, 4, 'an account a backup uses stays';
is((run('account-del', 'drive2'))[0], 0, 'one no backup uses goes');
ok !-e "$C/accounts/drive2.conf", '...with its token';

calls();
($rc) = run('run', 'job1');
is $rc, 0, 'back up now';
like calls(), qr{systemctl start --no-block easynas-cloudbackup\@job1\.service}, '...in its unit';
like slurp("$d/state/job1.status"), qr{^result=waiting$}m, '...waiting to start';
is mode("$d/state/job1.status"), '644', '...which the Dashboard can read';

# the run itself
my $now = time;
put("$d/versions", "2020-01-01_000000/\n" . POSIX::strftime('%Y-%m-%d_%H%M%S', localtime $now) . "/\nnot-a-version/\n");
use POSIX ();
($rc, undef, $err) = run('job-run', 'job1');
is $rc, 0, 'the backup ran' or diag $err;
$c = calls();
like $c, qr{btrfs subvolume snapshot -r \Q$d/mnt/pool/docs $d/mnt/pool/.easynas-cloudbackup/job1\E}, '...from a read-only snapshot';
like $c, qr{rclone --config \Q$C\E/accounts/drive1\.conf sync \Q$d/mnt/pool/.easynas-cloudbackup/job1\E drive1:EasyNAS/nas-1/pool/docs/current --backup-dir drive1:EasyNAS/nas-1/pool/docs/versions/\d{4}-\d\d-\d\d_\d{6} --exclude /\.easynas/\*\* --skip-links .* --bwlimit 6250000B --drive-stop-on-upload-limit}, '...to current/, the replaced files to a dated folder, at most 50 Mbit/s';
like $c, qr{btrfs subvolume delete \Q$d/mnt/pool/.easynas-cloudbackup/job1\E}, '...and the snapshot went';
like $c, qr{rclone .* purge drive1:EasyNAS/nas-1/pool/docs/versions/2020-01-01_000000\n}, 'a version older than the days kept went';
unlike $c, qr{purge .*versions/(?!2020)}, '...and only that one';
like $c, qr{rcat drive1:EasyNAS/nas-1/pool/docs/unfinished/(\d{4}-\d\d-\d\d_\d{6})\n(?:.*\n)*?.*sync .*--backup-dir drive1:EasyNAS/nas-1/pool/docs/versions/\1 (?:.*\n)*?.*purge drive1:EasyNAS/nas-1/pool/docs/unfinished\n}, 'noted in the cloud that it is under way, until it is complete';
ok !-e "$d/mnt/pool/.easynas-cloudbackup/job1", 'no snapshot is left';
is mode("$d/mnt/pool/.easynas-cloudbackup"), '700', '...and where they are made is root\'s alone';
($rc, $out) = run('status');
like $out, qr{^run=job1\tok\t\d+\t\d+\t1\.500 MiB / 1\.500 MiB, 100%, 1\.000 MiB/s, ETA 0s\t$}m, 'the page sees it done, and how much';
like $out, qr{^job=job1\tdrive1\tpool/docs\t0\tweekly\t3\t4\t7\t50\t\d+$}m, '...and the backup';

($rc) = run('job-run', 'job2');
$c = calls();
like $c, qr{crypt crypt drive1:EasyNAS/nas-1/pool/photos OBSCURED-21}, 'encrypted: rclone gets the password from its environment';
like $c, qr{sync \Q$d/mnt/pool/.easynas-cloudbackup/job2\E easynas_crypt:current --backup-dir easynas_crypt:versions/}, '...and writes through it';
unlike $c, qr{bwlimit}, '...with no limit set, none';
unlike $c, qr{purge .*versions}, '...versions kept for ever: none removed';

# an empty folder, and a copy with files in it
put("$d/current", "a.txt\n");
($rc) = run('job-run', 'job1');
is $rc, 1, 'the folder is empty and its copy is not: not backed up';
$c = calls();
unlike $c, qr{ (?:sync|purge) }, '...nothing changes in the cloud';
like $c, qr{btrfs subvolume delete \Q$d/mnt/pool/.easynas-cloudbackup/job1\E}, '...and the snapshot went';
($rc, $out) = run('status');
like $out, qr{^run=job1\tfailed\t\d+\t\d+\t\tthe folder is empty, and its copy in the cloud is not}m, '...the page says why';
put("$d/fail-lsf", '');
is((run('job-run', 'job1'))[0], 1, '...nor when the copy can\'t be seen');
unlike calls(), qr{ sync }, '...nothing sent';
unlink "$d/fail-lsf";
put("$d/fail-snapshot", ''); put("$d/mnt/pool/docs/b.txt", "b\n");
is((run('job-run', 'job1'))[0], 0, 'with a file in it: backed up');
unlink "$d/fail-snapshot", "$d/mnt/pool/docs/b.txt", "$d/current"; calls();

put("$d/fail-sync", '');
($rc) = run('job-run', 'job1');
is $rc, 1, 'a backup that fails';
($rc, $out) = run('status');
like $out, qr{^run=job1\tfailed\t\d+\t\d+\t\ta\.txt: Failed to copy: quota exceeded$}m, '...says why';
unlike calls(), qr{purge .*unfinished}, '...and stays noted as not complete';
unlink "$d/fail-sync";
put("$d/fail-rcat", '');
is((run('job-run', 'job1'))[0], 1, 'it can\'t be noted: not backed up');
unlike calls(), qr{ sync }, '...nothing changes in the cloud';
unlink "$d/fail-rcat";
put("$d/fail-snapshot", '');
($rc) = run('job-run', 'job1');
is $rc, 0, 'no snapshot: the volume as it is';
like calls(), qr{sync \Q$d/mnt/pool/docs\E drive1:}, '...is backed up';
unlink "$d/fail-snapshot";
($rc) = run('job-run', 'job3');
($rc, $out) = run('status');
like $out, qr{^run=job3\tfailed\t.*\tthe file system away is not mounted$}m, 'a file system that is not mounted: not backed up';
unlike calls(), qr{sync}, '...nothing was sent';

# a run cut short (the NAS restarted while it ran) says so
put("$d/state/job2.status", "result=running\nstart=1\nend=\nsent=\nerror=\n");
($rc, $out) = run('status');
like $out, qr{^run=job2\tinterrupted\t1\t}m, 'a run whose unit is gone was interrupted';
put("$d/state/job2.restore", "result=running\nstart=1\nend=\nto=pool/photos-restored-1\nerror=\n");
($rc, $out) = run('status');
like $out, qr{^restore=job2\tinterrupted\t1\t\tpool/photos-restored-1\t$}m, '...and a restore too';
unlink "$d/state/job2.restore";
put("$d/active-easynas-cloudbackup\@job2.service", '');
put("$d/state/job2.log", "x NOTICE:   20.000 MiB / 1.000 GiB, 2%, 1.000 MiB/s, ETA 16m\n");
($rc, $out) = run('status');
like $out, qr{^run=job2\trunning\t1\t}m, '...one still in its unit runs';
like $out, qr{^progress=job2\t20\.000 MiB / 1\.000 GiB, 2%, 1\.000 MiB/s, ETA 16m$}m, '...and how far it is';
unlink "$d/active-easynas-cloudbackup\@job2.service";

# stop
put("$d/state/job1.status", "result=running\nstart=5\nend=\nsent=\nerror=\n");
calls();
($rc) = run('stop', 'job1');
like calls(), qr{systemctl stop easynas-cloudbackup\@job1\.service easynas-cloudbackup-restore-job1\.service}, 'stop';
like slurp("$d/state/job1.status"), qr{result=stopped\nstart=5\n}, '...and it says so';

# ---- leftover snapshots go, when no backup is running
mkdir "$d/mnt/pool/.easynas-cloudbackup/$_" for qw(job1 job7 other);
put("$d/fail-flock", '');
calls();
run('due');
unlike calls(), qr{subvolume delete}, 'a backup is running: its snapshots stay';
unlink "$d/fail-flock";
run('due');
$c = calls();
like $c, qr{flock -n 9}, '...as the lock says';
like $c, qr{btrfs subvolume delete \Q$d/mnt/pool/.easynas-cloudbackup/job1\E\n}, 'none is running: one left by a backup cut short goes';
like $c, qr{btrfs subvolume delete \Q$d/mnt/pool/.easynas-cloudbackup/job7\E\n}, '...also of a backup since deleted';
unlike $c, qr{delete \S*other}, '...and only those';
rmdir "$d/mnt/pool/.easynas-cloudbackup/other";
chmod 0777, "$d/mnt/open";
mkdir "$d/mnt/open/.easynas-cloudbackup"; chmod 0777, "$d/mnt/open/.easynas-cloudbackup"; mkdir "$d/mnt/open/.easynas-cloudbackup/job1";
run('due');
unlike calls(), qr{delete \S*open}, '...never in a folder others can write in';

# ---- when they run
put("$C/jobs/job1.conf", slurp("$C/jobs/job1.conf") =~ s/schedule=weekly/schedule=daily/r =~ s/hour=4/hour=0/r =~ s/created=\d+/created=1/r);
unlink "$d/state/job1.status";
($rc) = run('due');
like calls(), qr{systemctl start --no-block easynas-cloudbackup\@job1\.service}, 'due: a daily backup that has not run since it was due starts';
($rc) = run('due');
unlike calls(), qr{start --no-block}, '...but not again once it has';
put("$C/jobs/job1.conf", slurp("$C/jobs/job1.conf") =~ s/created=1/created=${\ (time + 100)}/r);
unlink "$d/state/job1.status";
run('due');
unlike calls(), qr{start --no-block}, 'one added after it was due waits for the next time';
like slurp("$C/jobs/job2.conf"), qr/schedule=manual/, '(job2 runs when asked)';

# ---- versions and restore
($rc, $out) = run('versions', 'job1');
like $out, qr{\A\d{4}-\d\d-\d\d_\d{6}\n2020-01-01_000000\n\z}, 'the versions, newest first';
put("$d/no-versions", '');
($rc, $out) = run('versions', 'job1');
is "$rc|$out", '0|', 'none yet: none';
unlink "$d/no-versions";
calls();
($rc, $out, $err) = run('restore', 'job1', '2020-01-01_000000');
like $out, qr{\Ato=pool/docs-restored-\d{8}-\d{4}\n\z}, 'restore: into a new volume next to it' or diag $err;
my ($to) = $out =~ /to=(\S+)/;
like calls(), qr{systemd-run --collect --quiet --unit=easynas-cloudbackup-restore-job1\.service \S+ job-restore job1 2020-01-01_000000 \Q$to\E}, '...in a unit of its own';
($rc, undef, $err) = run('job-restore', 'job1', '2020-01-01_000000', $to);
is $rc, 0, 'the restore ran' or diag $err;
$c = calls();
like $c, qr{btrfs subvolume create \Q$d/mnt/$to\E}, '...into a volume it made';
like $c, qr{rclone .* copy drive1:EasyNAS/nas-1/pool/docs/versions/2020-01-01_000000 \Q$d/mnt/$to\E}, '...from that version';
like $c, qr{chown -hR $< *:\d+ \Q$d/mnt/$to\E}, '...then given the volume\'s owner';
is mode("$d/mnt/$to"), '750', '...and its rights';
ok -e "$d/mnt/$to/restored.txt", '...with what came back';
($rc, $out) = run('status');
like $out, qr{^restore=job1\tok\t\d+\t\d+\t\Q$to\E\t$}m, 'the page sees it done';
put("$d/unfinished", "2020-02-01_000000\n2020-02-03_000000\nx\n"); calls();
($rc, undef, $err) = run('job-restore', 'job1', 'current', "$to-2");
is $rc, 0, 'the latest, with two backups cut short' or diag $err;
like calls(), qr{copy \S+/current \S+ (?:.*\n)+?.*copy \S+/versions/2020-02-03_000000 \S+ --ignore-existing.*\n(?:.*\n)*?.*copy \S+/versions/2020-02-01_000000 \S+ --ignore-existing}, '...then what they had put away, the newest first';
unlink "$d/unfinished";
is((run('job-restore', 'job1', 'current', $to))[0], 1, 'not into a volume that is there');
is((run('job-restore', 'job1', 'current', 'open/x'))[0], 1, 'not on another file system');
ok !-e "$d/mnt/open/x", '...nothing made there';

($rc, $out) = run('log', 'job1');
like $out, qr/MiB/, 'the log of the last run';

# ---- damaged settings, links
put("$C/jobs/job9.conf", "account=drive1\nvolume=pool/docs\npath=EasyNAS/nas-1/../../x\nencrypt=0\nschedule=daily\nday=0\nhour=0\nkeep=0\nbwlimit=0\ncreated=1\n");
($rc, $out) = run('status');
unlike $out, qr/job9/, 'a backup with a path that leaves its folder is ignored';
is((run('job-run', 'job9'))[0], 1, '...and does not run');
unlink "$C/jobs/job9.conf";

# ---- removing
($rc) = run('job-del', 'job1');
ok !-e "$C/jobs/job1.conf" && !-e "$d/state/job1.status" && !-e "$d/state/job1.log", 'a backup removed, with its state';
like calls(), qr{systemctl stop easynas-cloudbackup\@job1\.service}, '...stopped first';
is((run('account-del', 'drive1'))[0], 4, 'the account is still used by job2');
($rc) = run('reset');
ok !-e $C, 'factory reset: the accounts and backups go';
ok !glob("$d/state/*.status"), '...with their state';

# the settings directory must be root's
mkdir "$d/etc/other"; chmod 0777, "$d/etc/other";
symlink "$d/etc/other", $C;
($rc, undef, $err) = run('job-add', 'drive1', 'pool/docs', 0, 'daily', 0, 2, 30, 0);
is $rc, 1, 'settings in a link: refused';
like $err, qr/must be root's/, '...and why';
ok !-e "$d/etc/other/accounts", '...nothing made there';

done_testing;
