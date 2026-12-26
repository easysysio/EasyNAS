#!/usr/bin/perl
# Tests for startup/antivirus-helper.pl, the root side of the Antivirus add-on:
# what it accepts (it comes through sudo), what a scan finds, and that a file
# goes to quarantine and back without following what people put in its way.
# Against a scanner of our own on a socket, fake systemctl and notify.pl, and
# a small NAS in a temp dir.
#
# Run: prove -v t/antivirus-helper.t      (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);
use IO::Socket::UNIX;
use POSIX qw(strftime);

my $script = abs_path(dirname(__FILE__) . '/../startup/antivirus-helper.pl');
my $d = abs_path(tempdir('avXXXXXX', TMPDIR => 1, CLEANUP => 1));
umask 022;
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; binmode $fh; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; binmode $fh; local $/; my $s = <$fh>; close $fh; $s }
sub mkdirs { my $p = ''; for (split m{/}, $_[0]) { $p .= "$_/"; mkdir $p unless -d $p } }
mkdirs("$d/$_") for qw(bin unit proc etc/easynas var/lib/easynas-antivirus var/log/easynas run mnt/pool/docs/sub mnt/pool/films mnt/other/music outside);

# systemctl: says a unit is active while <unit>/<name> is there; the rest is logged.
put("$d/bin/systemctl", <<"SH");
#!/bin/sh
if [ "\$1" = show ]; then
  for u in "\$@"; do :; done
  if [ -e "$d/unit/\$u" ]; then echo ActiveState=active; else echo ActiveState=inactive; fi
  exit 0
fi
echo "systemctl \$*" >> $d/calls
[ ! -e $d/fail ]
SH
put("$d/bin/notify", "#!/bin/sh\nfor a in \"\$@\"; do printf '%s|' \"\$a\"; done >> $d/notices\necho >> $d/notices\n");
chmod 0755, "$d/bin/systemctl", "$d/bin/notify";
sub memory_is { my ($all, $free) = @_; put("$d/proc/meminfo", sprintf "MemTotal: %d kB\nMemFree: 1 kB\nMemAvailable: %d kB\nSwapFree: 0 kB\n", $all * 1024, $free * 1024) }
memory_is(8000, 6000);
my $CORES = join '', "cpu  1 1\n", map({ "cpu$_ 1 1\n" } 0 .. 3), "intr 1\n";
put("$d/proc/stat", $CORES);

$ENV{EASYNAS_ROOT_PREFIX} = $d;
$ENV{EASYNAS_BIN_DIR}     = "$d/bin";
$ENV{EASYNAS_CLAMD_SOCKET} = "$d/s";
$ENV{EASYNAS_AV_MAX}      = 2000;
sub run {
  unlink "$d/calls", "$d/notices" unless ($_[0] // '') eq 'status';
  my $pid = open(my $fh, '-|') // die $!;
  if (!$pid) { open(STDERR, '>&', \*STDOUT); exec $^X, $script, @_; exit 127 }
  local $/; my $out = <$fh> // ''; close $fh;
  return ($? >> 8, $out);
}
sub status { my ($rc, $out) = run('status'); is $rc, 0, 'status' unless $rc == 0; return $out }
sub entries { my ($k, $out) = @_; $out //= status(); return map { [split /\t/, $_, -1] } $out =~ /^$k=(.*)$/mg }

# The scanner: EICAR in a file is malware, CRASH ends it, BAD can't be read.
my $scanner;
sub scanner_on {
  unlink "$d/s";
  my $l = IO::Socket::UNIX->new(Local => "$d/s", Listen => 5) or die "socket: $!";
  $scanner = fork() // die $!;
  if (!$scanner) {
    while (my $c = $l->accept) {
      my $q = '';
      while (index($q, "\0") < 0) { last unless sysread($c, $q, 4096, length $q) }
      $q =~ s/\0.*//s;
      my $say = 'UNKNOWN COMMAND';
      if ($q eq 'zPING') { $say = 'PONG' }
      elsif ($q =~ /\AzSCAN (.*)\z/s) {
        my $p = $1; my $s = slurp($p) // '';
        open my $o, '>>', "$d/scanned"; print $o "$p\n"; close $o;
        if ($s =~ /CRASH/) { close $c; next }
        $say = "$p: " . ($s =~ /EICAR/ ? 'Eicar-Test-Signature FOUND' : $s =~ /BAD/ ? "Can't open file or directory ERROR" : 'OK');
      }
      syswrite $c, "$say\0"; close $c;
    }
    POSIX::_exit(0);
  }
}
END { my $rc = $?; kill 'KILL', $scanner if $scanner; $? = $rc }
sub scan { unlink "$d/scanned"; return run('job-scan') }

# ---- what it accepts
for ([], ['nope'], ['status', 'x'], ['set', 'all'], ['set', 'all', 'hourly', 0, 2], ['set', 'all', 'daily', 7, 2], ['set', 'all', 'daily', 0, 24],
     ['set', '../etc', 'daily', 0, 2], ['set', 'pool/docs/sub', 'daily', 0, 2], ['set', "pool/docs\n", 'daily', 0, 2], ['set', '', 'never', 0, 2], ['set', 'pool/docs,', 'never', 0, 2],
     ['quarantine'], ['quarantine', '../x'], ['quarantine', "0123456789abcdef\n"], ['trust', 'x'], ['untrust', 'abc'], ['restore', 'pool'], ['restore', '..', '1700000000-0123abcd'],
     ['restore', 'pool', '../../etc/passwd'], ['delete', 'pool'], ['delete', 'pool', '*'], ['delete', '-rf', '1700000000-0123abcd']) {
  my ($rc) = run(@$_);
  is $rc, 2, 'refused: ' . join(' ', map { s/\n/\\n/r } @$_);
}
ok !-e "$d/etc/easynas/antivirus", '...and nothing was made';

# ---- a new one
my $s = status();
like $s, qr/^memory=8000\t6000\t1500$/m, 'the memory';
like $s, qr/^settings=all\tnever\t0\t2$/m, 'every folder, no schedule';
is_deeply [map { $_->[0] } entries('folder', $s)], [qw(other/music pool/docs pool/films)], 'the folders';
unlike $s, qr/^(?:signatures|scan|found|kept|trusted|update)=/m, 'nothing else yet';

put("$d/var/lib/easynas-antivirus/daily.cvd", 'ClamAV-VDB:26 Dec 2026 06-30 -0500:27865:2076000:90:abc:def:svc:1' . "\0" x 100);
like status(), qr/^signatures=1798284600\t27865$/m, 'when the signatures are from (UTC), and their version';

# ---- the settings
is((run('set', 'pool/nothere', 'daily', 0, 2))[0], 1, 'a folder that is not there');
is((run('set', 'pool/docs,other/music', 'weekly', 3, 4))[0], 0, 'two folders, weekly');
like slurp("$d/calls"), qr/enable --now easynas-antivirus\.timer/, '...the timer is on';
like status(), qr{^settings=pool/docs,other/music\tweekly\t3\t4$}m, '...as saved';
is((stat "$d/etc/easynas/antivirus")[2] & 0777, 0700, 'root\'s only');
is((stat "$d/var/lib/easynas/antivirus")[2] & 0777, 0700, '...what was found, too');
is((run('set', 'all', 'never', 0, 2))[0], 0, 'every folder again');

# ---- a scan
memory_is(900, 700);
is((run('scan'))[0], 6, 'not enough memory: not started');
memory_is(8000, 6000);
is((run('scan'))[0], 0, 'started');
is slurp("$d/calls"), "systemctl set-property --runtime system-antivirus.slice CPUQuota=200%\nsystemctl start --no-block easynas-antivirus-scan.service\n", '...as a unit, with half of the 4 cores at most';
put("$d/proc/stat", "cpu  1 1\ncpu0 1 1\nintr 1\n"); run('scan'); like slurp("$d/calls"), qr/CPUQuota=50%\n/, '...or half of the only one';
put("$d/proc/stat", $CORES);
is((entries('scan'))[0][0], 'interrupted', 'not running any more: interrupted');
put("$d/unit/easynas-antivirus-scan.service", '');
is((entries('scan'))[0][0], 'loading', 'running: the scanner loads its signatures');
put("$d/unit/easynas-antivirus-update.service", '');
is((entries('scan'))[0][0], 'updating', '...or gets newer ones first');
is((run('scan'))[0], 1, 'a second one: refused');
unlink glob("$d/unit/*");
my ($rc, $out) = scan();
is $rc, 1, 'no scanner: failed';
is((entries('scan'))[0][0], 'failed');
like slurp("$d/notices"), qr/^add\|alert\|antivirus\.scan\|The virus scan failed\|The scanner did not start/, '...an alert';

my $E = 'X5O EICAR';
my $odd = "a: OK\nb %41 \xc3\xa9.txt";       # a name that looks like an answer
put("$d/mnt/pool/docs/good.txt", 'fine');
put("$d/mnt/pool/docs/bad.txt", $E);
put("$d/mnt/pool/docs/sub/$odd", $E);
put("$d/mnt/pool/docs/empty", '');
put("$d/mnt/pool/docs/big", 'x' x 3000);
put("$d/mnt/pool/docs/unread", 'BAD');
put("$d/mnt/other/music/song", 'la la');
put("$d/outside/secret", $E);
symlink "$d/outside", "$d/mnt/pool/docs/link";
symlink "$d/outside/secret", "$d/mnt/pool/docs/linkfile";
mkdirs("$d/mnt/pool/docs/.easynas"); put("$d/mnt/pool/docs/.easynas/smb.share", $E);
scanner_on();
($rc, $out) = scan();
is $rc, 0, 'a scan' or diag $out;
my ($r) = entries('scan');
is_deeply [@$r[0, 3 .. 7]], ['ok', 4, 27, 2, 1, 1], 'files, bytes, found, too big, not read';
unlike slurp("$d/scanned"), qr/link|outside|\.easynas|empty|big/, 'no links followed, nor EasyNAS\'s own files';
my @f = entries('found');
is_deeply [map { $_->[4] } @f], ['pool/docs/bad.txt', 'pool/docs/sub/a%3A%20OK%0Ab%20%2541%20%C3%A9.txt'], 'the two found, by path, whatever the name';
is $f[0][2], 'Eicar-Test-Signature', 'what it is';
is slurp("$d/var/lib/easynas/antivirus.count"), "2\n", 'how many, for Home';
is((stat _)[2] & 0777, 0644, '...which can read it') if stat "$d/var/lib/easynas/antivirus.count";
like slurp("$d/notices"), qr/^add\|alert\|antivirus\.found\|2 infected files were found\|pool\/docs\/bad\.txt, .*See the Antivirus page\.\|$/, 'one alert, on one line';
ok -e "$d/mnt/pool/docs/bad.txt", 'nothing was moved';
scan();
ok !defined slurp("$d/notices"), 'the same ones again: no new alert';

# ---- quarantine
my ($bad, $strange) = map { $_->[0] } @f;
put("$d/mnt/pool/docs/bad.txt", "$E changed");
is((run('quarantine', $bad))[0], 7, 'changed since the scan: not moved');
is slurp("$d/mnt/pool/docs/bad.txt"), "$E changed", '...it is as it was';
is_deeply [glob "$d/mnt/pool/.easynas-quarantine/*"], [], '...and no copy is left';
put("$d/mnt/pool/docs/bad.txt", $E);
chmod 0640, "$d/mnt/pool/docs/bad.txt"; utime 1700000000, 1700000000, "$d/mnt/pool/docs/bad.txt";
is((run('quarantine', $bad, $strange))[0], 0, 'both moved');
ok !-e "$d/mnt/pool/docs/bad.txt" && !-e "$d/mnt/pool/docs/sub/$odd", '...out of the folders';
is((stat "$d/mnt/pool/.easynas-quarantine")[2] & 0777, 0700, 'the quarantine is root\'s only');
is scalar(entries('found')), 0, 'none left to decide on';
my %k = map { $_->[5] => $_ } entries('kept');
is_deeply [sort keys %k], ['pool/docs/bad.txt', 'pool/docs/sub/a%3A%20OK%0Ab%20%2541%20%C3%A9.txt'], 'both are in quarantine';
unlike join(' ', map { $_->[0] } entries('folder')), qr/quarantine/, 'it is no shared folder';

# ---- and back
put("$d/mnt/pool/docs/bad.txt", 'a new one');
is((run('restore', 'pool', $k{'pool/docs/bad.txt'}[1]))[0], 9, 'one with that name is there: not over it');
is slurp("$d/mnt/pool/docs/bad.txt"), 'a new one';
unlink "$d/mnt/pool/docs/bad.txt";
is((run('restore', 'pool', $k{'pool/docs/bad.txt'}[1]))[0], 0, 'restored');
is slurp("$d/mnt/pool/docs/bad.txt"), $E, '...the same';
is_deeply [((stat "$d/mnt/pool/docs/bad.txt")[2] & 07777), (stat _)[9]], [0640, 1700000000], '...its rights and time, too';
is_deeply [grep { /restore/ } glob "$d/mnt/pool/docs/.*"], [], '...nothing left behind';
is scalar(entries('trusted')), 1, '...and trusted';
scan();
is scalar(entries('found')), 0, '...so it is not found again';
my ($t) = entries('trusted');
is((run('untrust', $t->[0]))[0], 0, 'not trusted any more');
scan();
is_deeply [map { $_->[4] } entries('found')], ['pool/docs/bad.txt'], '...found again';

# ---- what people put in the way
my $sub = $k{(grep { /sub/ } keys %k)[0]}[1];
rename "$d/mnt/pool/docs/sub", "$d/mnt/pool/docs/was"; symlink "$d/outside", "$d/mnt/pool/docs/sub";
is((run('restore', 'pool', $sub))[0], 8, 'its folder is a link now: not restored through it');
is_deeply [glob "$d/outside/*"], ["$d/outside/secret"], '...nothing was written there';
unlink "$d/mnt/pool/docs/sub"; rename "$d/mnt/pool/docs/was", "$d/mnt/pool/docs/sub";
unlink "$d/mnt/pool/docs/bad.txt"; symlink "$d/outside/secret", "$d/mnt/pool/docs/bad.txt";
is((run('quarantine', $bad))[0], 7, 'the file is a link now: not moved');
ok -e "$d/outside/secret", '...what it points to is still there';
unlink "$d/mnt/pool/docs/bad.txt"; put("$d/mnt/pool/docs/bad.txt", $E);
put("$d/mnt/pool/films/copy", $E);
scan();
rename "$d/mnt/pool/.easynas-quarantine", "$d/kept"; symlink "$d/outside", "$d/mnt/pool/.easynas-quarantine";
is((run('quarantine', $bad))[0], 1, 'a quarantine that is a link: not used');
is_deeply [glob "$d/outside/*"], ["$d/outside/secret"], '...nothing was written there';
unlink "$d/mnt/pool/.easynas-quarantine"; rename "$d/kept", "$d/mnt/pool/.easynas-quarantine";

# ---- trusted, deleted, gone
is scalar(entries('found')), 2, 'two of the same';
is((run('trust', $bad))[0], 0, 'not malware');
is scalar(entries('found')), 0, '...nor the other copy';
is((run('delete', 'pool', $sub))[0], 0, 'deleted from quarantine');
is_deeply [glob "$d/mnt/pool/.easynas-quarantine/*"], [], '...for good';
run('untrust', (entries('trusted'))[0][0]);
scan();
is scalar(entries('found')), 2;
unlink "$d/mnt/pool/films/copy";
is((run('quarantine', (grep { $_->[4] =~ /copy/ } entries('found'))[0][0]))[0], 7, 'deleted meanwhile: said so');
is_deeply [map { $_->[4] } entries('found')], ['pool/docs/bad.txt'], '...and off the list';
unlink "$d/mnt/pool/docs/bad.txt";
scan();
is scalar(entries('found')), 0, 'a scan takes off what is gone';
like slurp("$d/notices"), qr/^add\|message\|antivirus\.scan\|The virus scan found nothing\|2 files scanned, 1 larger than 100 MB left out, 1 could not be read\.\|/, 'nothing found: a message';

# ---- a file the scanner can't take
put("$d/mnt/pool/docs/killer", 'CRASH');
put("$d/unit/easynas-antivirus-clamd.service", '');
($rc) = scan();
is $rc, 0, 'the scanner stopped on a file: the scan goes on';
is((entries('scan'))[0][7], 2, '...that one is not read');
put("$d/mnt/pool/docs/killer$_", 'CRASH') for 1 .. 4;
is((scan())[0], 1, 'it keeps stopping: the scan ends');
like slurp("$d/notices"), qr/The virus scan failed\|The scanner kept stopping/, '...with an alert';
unlink glob("$d/mnt/pool/docs/killer*");

# ---- the timer
my $at = sub { my ($h) = @_; put("$d/var/lib/easynas/antivirus/update", "result=ok\nwhen=" . (time - $h * 3600) . "\n") };
my $now = (localtime)[2];
my $settings = sub { my ($k, $since) = @_; put("$d/etc/easynas/antivirus/settings", "all=1\nfolders=\nschedule=$k\nday=" . (localtime)[6] . "\nhour=$now\nsince=$since\n") };
my $last = sub { put("$d/var/lib/easynas/antivirus/status", "result=ok\nstart=$_[0]\nend=$_[0]\n") };
$at->(0.5); $settings->('never', 0); $last->(0);
run('due'); ok !defined slurp("$d/calls"), 'nothing due';
$at->(23); run('due'); is slurp("$d/calls"), "systemctl set-property --runtime system-antivirus.slice CPUQuota=200%\nsystemctl start --no-block easynas-antivirus-update.service\n", 'the signatures once a day';
$at->(0.5);
for my $k (qw(daily weekly)) {
  $settings->($k, 0); $last->(time - 8 * 86400);
  run('due'); like slurp("$d/calls") // '', qr/start --no-block easynas-antivirus-scan/, "$k: due";
  $last->(time); run('due'); ok !defined slurp("$d/calls"), '...once';
  $settings->($k, time + 1); $last->(0);
  run('due'); ok !defined slurp("$d/calls"), '...and not for a time before it was asked for';
}
$settings->('daily', 0); $last->(0); memory_is(900, 700);
run('due'); ok !defined slurp("$d/calls"), 'not enough memory: not started';
like slurp("$d/notices"), qr/did not start\|There was not enough free memory: 700 MB/, '...an alert says so';
run('due'); ok !defined slurp("$d/notices"), '...once, not every hour';

# ---- the units' own
run('prepare');
like slurp("$d/run/easynas-antivirus/freshclam.conf"), qr/^TestDatabases no$/m, 'little memory: new signatures are not loaded twice';
memory_is(8000, 6000); run('prepare');
like slurp("$d/run/easynas-antivirus/freshclam.conf"), qr/^TestDatabases yes$/m, 'enough: they are tried first';
like slurp("$d/run/easynas-antivirus/clamd.conf"), qr/^FollowFileSymlinks no$/m, 'the scanner follows no links';
is((stat "$d/run/easynas-antivirus/$_")[2] & 0777, 0644, "$_: the scanner's account can read it") for qw(clamd.conf freshclam.conf);
is((run('update-needed'))[0], 1, 'updated an hour ago or less: not asked for again');
$at->(2); is((run('update-needed'))[0], 0, '...later: yes');
{
  local $ENV{SERVICE_RESULT} = 'exit-code';
  put("$d/var/lib/easynas-antivirus/update.log", "ERROR: Can't download daily.cvd from database.clamav.net\n");
  run('update-done');
  like status(), qr/^update=failed\t\d+\tCan't download daily\.cvd/m, 'an update that failed, and why';
  put("$d/var/lib/easynas-antivirus/daily.cvd", 'ClamAV-VDB:' . strftime('%d %b %Y %H-%M', gmtime(time - 9 * 86400)) . ' +0000:27000:1:90:a:b:c:1');
  run('update-done');
  like slurp("$d/notices"), qr/^add\|alert\|antivirus\.signatures\|The virus signatures are 9 days old/, 'old signatures: an alert';
  run('update-done'); ok !defined slurp("$d/notices"), '...once';
}
{ local $ENV{SERVICE_RESULT} = 'success'; run('update-done'); like status(), qr/^update=ok\t\d+\t$/m, 'an update' }

# ---- stop, reset
put("$d/var/lib/easynas/antivirus/status", "result=running\nstart=" . time . "\n");
is((run('stop'))[0], 0, 'stopped');
is((entries('scan'))[0][0], 'stopped', '...and says so');
put("$d/mnt/pool/docs/bad.txt", $E); scan(); run('quarantine', (entries('found'))[0][0]);
is((run('reset'))[0], 0, 'reset');
like slurp("$d/calls"), qr/stop easynas-antivirus-scan\.service/, '...nothing is left running';
$s = status();
unlike $s, qr/^(?:scan|found|trusted|update)=/m, '...nothing is known any more';
like $s, qr/^settings=all\tnever/m;
is scalar(entries('kept', $s)), 1, '...what is in quarantine stays';

done_testing;
