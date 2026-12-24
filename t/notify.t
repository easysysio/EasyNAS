#!/usr/bin/perl
# notify.pl: the alerts and messages it posts from what the other jobs leave
# behind, and the emails it sends (to a fake mail server here).
use strict;
use warnings;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use IO::Socket::INET;

my $script = "$FindBin::Bin/../startup/notify.pl";
my $d = tempdir(CLEANUP => 1);
my $r = "$d/root";
mkdir $_ for "$d/bin", $r, map { "$r$_" } qw(/etc /etc/easynas /etc/easynas/checks /etc/easynas/addons /etc/easynas/cloudbackup
  /etc/easynas/cloudbackup/jobs /run /run/easynas-smart /var /var/lib /var/lib/easynas /var/lib/easynas/cloudbackup);

sub put { my ($f, $s) = @_; open(my $fh, '>', $f) or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open(my $fh, '<', $f) or return ''; local $/; my $s = <$fh>; close $fh; return $s }

# Fake findmnt and btrfs: what they say comes from files in $d.
put("$d/bin/findmnt", "#!/bin/sh\nfor a; do last=\$a; done\ncase \"\$*\" in\n  *UUID,TARGET*) cat $d/mounts ;;\n  *SIZE,AVAIL*) cat $d/size-\$(basename \"\$last\") 2>/dev/null ;;\nesac\n");
put("$d/bin/btrfs", "#!/bin/sh\n# device stats <mnt>\nf=$d/stats-\$(basename \"\$3\"); [ -f \$f ] && cat \$f\nexit 0\n");
chmod 0755, "$d/bin/findmnt", "$d/bin/btrfs";
my $U1 = '11111111-2222-3333-4444-555555555555';
my $U2 = '66666666-7777-8888-9999-000000000000';
put("$d/mounts", "$U1 /mnt/data\n$U2 /mnt/media\n/x /\n");
put("$d/size-data", "1000 500\n");
put("$d/size-media", "1000 900\n");
put("$d/stats-data", "[/dev/sdb].write_io_errs    0\n[/dev/sdb].read_io_errs     0\n[/dev/sdb].corruption_errs  0\n");
put("$r/etc/hostname", "easynas\n");

my $now = 1_800_000_000;
sub run {
  local $ENV{EASYNAS_BIN_DIR} = "$d/bin";
  local $ENV{EASYNAS_ROOT_PREFIX} = $r;
  local $ENV{EASYNAS_NOW} = $now;
  local $ENV{PATH} = "$d/bin:$ENV{PATH}";
  open(my $p, '-|', $^X, $script, @_) or die $!;
  local $/; my $o = <$p>; close $p;
  return ($? >> 8, $o // '');
}
sub notices {      # [level, title, text, key], newest first
  my $dir = "$r/var/lib/easynas/notices";
  opendir(my $dh, $dir) or return ();
  my @n = map { my $t = slurp("$dir/$_"); my %h = $t =~ /^(\w+)=(.*)$/mg; [$h{time}, @h{qw(level title text key)}] }
          grep { /\.notice$/ } readdir $dh;
  return map { [@$_[1 .. 4]] } sort { $b->[0] <=> $a->[0] } @n;
}
sub titles { join "\n", map { "$_->[0]: $_->[1]" } notices() }
sub clear { unlink glob("$r/var/lib/easynas/notices/*.notice") }

# ===================== the first look: nothing old is new =====================
put("$r/etc/easynas/checks/$U1.last", "time=100\nfixed=0\ndamaged=0\n");
put("$r/var/lib/easynas/cloudbackup/j1.status", "result=ok\nstart=10\nend=20\nsent=1 GiB\n");
put("$r/etc/easynas/cloudbackup/jobs/j1.conf", "account=a1\nvolume=data/docs\n");
put("$r/etc/easynas/addons/easynas.updates", "<update name=\"a\"/><update name=\"b\"/>");
put("$r/run/easynas-smart/sda", "model=WD Red\nserial=WD-1\nstate=good\n");
my ($rc, $out) = run('watch');
is $rc, 0, 'watch: the first time';
is titles(), '', '...the check, backup and updates already there are not news';
like slurp("$r/var/lib/easynas/notify.state"), qr/^check\.$U1=100$/m, '...but noted';
is +(stat "$r/var/lib/easynas/notify.state")[2] & 0777, 0600, '...in a file only root reads';
is +(stat "$r/var/lib/easynas/notices")[2] & 0777, 0770, 'the notices: a directory the web interface (its group) can clear in';

($rc) = run('watch');
is titles(), '', 'nothing changed: nothing posted';

# ===================== the checks =====================
$now += 300;
put("$r/etc/easynas/checks/$U1.last", "time=200\nfixed=3\ndamaged=0\n");
run('watch');
is titles(), "message: The check of data finished", 'a check that finished: a message';
like +(notices())[0][2], qr/^3 error\(s\) were found and repaired/, '...with what it repaired';
clear();
$now += 300;
put("$r/etc/easynas/checks/$U2.last", "time=300\nfixed=0\ndamaged=2\nfile=media/a.mkv\nfile=media/b.mkv\n");
run('watch');
is titles(), "alert: The check of media found errors it could not repair", 'errors it could not repair: an alert';
like +(notices())[0][2], qr/Damaged: media\/a\.mkv, media\/b\.mkv\./, '...naming the files';
put("$r/etc/easynas/checks/$U2.last", "time=400\nfixed=0\ndamaged=0\n");
$now += 300;
run('watch');
is scalar(() = notices()), 1, 'a newer one on the same file system replaces the one not yet cleared';
is +(notices())[0][1], 'The check of media finished', '...the newest';
clear();

# ===================== a missing disk =====================
put("$r/etc/easynas/checks/$U1.degraded", '');
$now += 300;
run('watch');
is titles(), "alert: data is missing a disk", 'a disk missing: an alert';
clear(); $now += 300;
run('watch');
is titles(), '', '...once';
unlink "$r/etc/easynas/checks/$U1.degraded";
$now += 300;
run('watch');
is titles(), "message: data has all its disks again", 'back: a message';
clear();

# ===================== disk errors =====================
put("$d/stats-data", "[/dev/sdb].write_io_errs    0\n[/dev/sdb].read_io_errs     4\n[/dev/sdc].corruption_errs  1\n");
$now += 300;
run('watch');
is titles(), "alert: data has disk errors", 'errors counted: an alert';
like +(notices())[0][2], qr{^/dev/sdb: read 4; /dev/sdc: corruption 1\.}, '...which disk, which errors';
clear(); $now += 300;
run('watch');
is titles(), '', '...not again for the same count';
put("$d/stats-data", "[/dev/sdb].read_io_errs     6\n");
$now += 300;
run('watch');
is titles(), "alert: data has disk errors", '...again when there are more';
clear();
put("$d/stats-data", "[/dev/sdb].read_io_errs     0\n");
$now += 300;
run('watch');
is titles(), '', 'counts set back to 0 (all repaired): nothing';
put("$d/stats-data", "[/dev/sdb].read_io_errs     1\n");
$now += 300;
run('watch');
is titles(), "alert: data has disk errors", '...and the next error counts again';
clear();

# ===================== nearly full =====================
put("$d/size-media", "1000 95\n");
$now += 300;
run('watch');
is titles(), "alert: media is nearly full", '90% used and more: an alert';
like +(notices())[0][2], qr/^90% of it is used/, '...how full';
clear();
put("$d/size-media", "1000 120\n");
$now += 300;
run('watch');
is titles(), '', '...not again while it stays above 85%';
put("$d/size-media", "1000 200\n");
$now += 300;
run('watch');
put("$d/size-media", "1000 50\n");
$now += 300;
run('watch');
is titles(), "alert: media is nearly full", '...again once it was below 85% in between';
clear();

# ===================== disk health =====================
put("$r/run/easynas-smart/sda", "model=WD Red\nserial=WD-1\nstate=wearing\n");
$now += 300;
run('watch');
is titles(), "alert: Disk sda is wearing", 'a wearing disk: an alert';
like +(notices())[0][2], qr/^WD Red \(WD-1\) has sectors/, '...naming it';
clear(); $now += 300;
run('watch');
is titles(), '', '...once';
put("$r/run/easynas-smart/sda", "model=WD Red\nserial=WD-1\nstate=failing\n");
$now += 300;
run('watch');
is titles(), "alert: Disk sda is failing", 'then failing: another';
clear();

# ===================== cloud backups and updates =====================
put("$r/var/lib/easynas/cloudbackup/j1.status", "result=ok\nstart=30\nend=40\nsent=2 GiB\n");
$now += 300;
run('watch');
is titles(), "message: The cloud backup of data/docs finished", 'a backup that ended well: a message';
like +(notices())[0][2], qr/^Sent: 2 GiB\./, '...what it sent';
clear();
put("$r/var/lib/easynas/cloudbackup/j1.status", "result=failed\nstart=50\nend=60\nerror=quota exceeded\n");
$now += 300;
run('watch');
is titles(), "alert: The cloud backup of data/docs failed", 'one that failed: an alert';
like +(notices())[0][2], qr/^quota exceeded/, '...why';
clear();
put("$r/var/lib/easynas/cloudbackup/j1.status", "result=running\nstart=70\n");
$now += 300;
run('watch');
is titles(), '', 'one running: nothing yet';
put("$r/etc/easynas/addons/easynas.updates", "<update name=\"a\"/><update name=\"b\"/><update name=\"c\"/>");
$now += 300;
run('watch');
is titles(), "message: Updates are available", 'more updates: a message';
like +(notices())[0][2], qr/^3 update\(s\)/, '...how many';
clear();
my $release = sub { put("$r/etc/easynas/addons/easynas.updates", join '', map { qq{<update kind="package" name="$_->[0]" edition="$_->[1]" arch="noarch"/>} } @_); $now += 300; run('watch'); my $t = titles(); clear(); $t };
is $release->([a => '2.3.0-1'], [b => '2.3.0-4']), 'message: Updates are available', 'with their versions';
is $release->([a => '2.3.0-1'], [b => '2.3.0-4']), '', 'the same ones, cleared: not again';
is $release->([a => '2.4.0-1'], [b => '2.4.0-4']), 'message: Updates are available', 'the next release, as many of them: a message';
is $release->([b => '2.4.0-4']), '', 'one of them installed: nothing new';
put("$r/etc/easynas/addons/easynas.updates", '');
$now += 300;
run('watch');
is titles(), '', 'none left: nothing';

# ===================== Download Station =====================
# A fake aria2: answers each method with $d/aria2-<method>.json, and only with
# the secret.
my $SECRET = 'S' x 32;
my $asrv = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => 0, Listen => 5, ReuseAddr => 1) or die $!;
my $apid = fork() // die;
if (!$apid) {
  require JSON::PP;
  while (my $c = $asrv->accept) {
    my ($len, $line) = (0);
    while (defined($line = <$c>) && $line ne "\r\n") { $len = $1 if $line =~ /^Content-Length:\s*(\d+)/i }
    read($c, my $body, $len);
    my $req = eval { JSON::PP::decode_json($body) } // {};
    my ($m) = ($req->{method} // '') =~ /^aria2\.(\w+)$/;
    my $res = ($req->{params}[0] // '') ne "token:$SECRET" ? '{"id":"x","error":{"code":1,"message":"Unauthorized"}}'
            : '{"id":"x","result":' . (slurp("$d/aria2-$m.json") || '[]') . '}';
    print $c "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: " . length($res) . "\r\nConnection: close\r\n\r\n$res";
    close $c;
  }
  exit 0;
}
$ENV{EASYNAS_ARIA2_URL} = 'http://127.0.0.1:' . $asrv->sockport . '/jsonrpc';
put("$d/aria2-tellStopped.json", '[{"gid":"0000000000000001","status":"complete","dir":"/mnt/data/dl","files":[{"path":"/mnt/data/dl/old.iso"}]}]');
put("$d/aria2-tellActive.json", '[]');
$now += 300;
run('watch');
is titles(), '', 'Download Station without its secret: not asked';
put("$r/etc/easynas/download.secret", "$SECRET\n");
$now += 300;
run('watch');
is titles(), "message: Downloaded: old.iso", 'a download that finished since: a message';
like +(notices())[0][2], qr{^It is in data/dl\.$}, '...where it is';
is +(notices())[0][3], 'download.0000000000000001', '...its own key';
clear();
$now += 300;
run('watch');
is titles(), '', '...once';
put("$d/aria2-tellStopped.json", '[{"gid":"0000000000000001","status":"complete","dir":"/mnt/data/dl","files":[{"path":"/mnt/data/dl/old.iso"}]},'
  . '{"gid":"0000000000000002","status":"error","errorMessage":"Resource not found","files":[{"path":"","uris":[{"uri":"https://x/y"}]}]},'
  . '{"gid":"0000000000000003","status":"complete","followedBy":["0000000000000004"],"files":[{"path":"[METADATA]abc"}]},'
  . '{"gid":"0000000000000005","status":"removed","files":[]},'
  . '{"gid":"nothex","status":"complete","files":[]}]');
put("$d/aria2-tellActive.json", '[{"gid":"0000000000000004","status":"active","seeder":"true","bittorrent":{"info":{"name":"A Film"}},"dir":"/mnt/media/films","files":[]},'
  . '{"gid":"0000000000000006","status":"active","seeder":"false","files":[{"path":"/mnt/data/dl/big.iso"}]}]');
$now += 300;
run('watch');
is join("\n", sort split /\n/, titles()), "alert: A download failed: y\nmessage: Downloaded: A Film", 'a failed one (an alert), and a torrent done and being shared; not a magnet link\'s first step, nor one still going';
like join("\n", map { $_->[2] } notices()), qr/^Resource not found\. See the Download Station page\.$/m, '...why it failed';
clear();
put("$r/etc/easynas/download.secret", ('X' x 32) . "\n");
$now += 300;
run('watch');
is titles(), '', 'not answering (here: a wrong secret): nothing';
like slurp("$r/var/lib/easynas/notify.state"), qr/^dl\.0000000000000002=1$/m, '...and what was seen is kept';
put("$r/etc/easynas/download.secret", "$SECRET\n");
$now += 300;
run('watch');
is titles(), '', '...so nothing is posted again when it answers';
kill 'TERM', $apid;
waitpid($apid, 0);

# ===================== add =====================
($rc) = run(qw(add message test.one), 'Hello', 'there');
is $rc, 0, 'add: posts one';
is titles(), 'message: Hello', '...with its title';
($rc) = run(qw(add alert test.one), "Bad\nthing");
is titles(), 'alert: Bad thing', '...the same key replaces it (and a line break is a space)';
clear();
for my $bad ([qw(add)], [qw(add note k t)], [qw(add alert), 'a b', 't'], [qw(add alert k), ''], [qw(add alert k t x y)], [qw(bogus)], [qw(watch now)]) {
  ($rc) = run(@$bad);
  is $rc, 2, "refused: @$bad";
}
is titles(), '', '...nothing posted';

# ===================== email, through a fake mail server =====================
# It answers as a mail server would and keeps what it was sent; with
# $d/refuse-auth it refuses the password.
my $srv = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => 0, Listen => 5, ReuseAddr => 1) or die $!;
my $port = $srv->sockport;
my $pid = fork() // die;
if (!$pid) {
  while (my $c = $srv->accept) {
    $c->autoflush(1);
    open(my $log, '>>', "$d/smtp") or die;
    $log->autoflush(1);
    print $c "220 fake ESMTP\r\n";
    my $data = 0;
    while (my $l = <$c>) {
      print $log $l;
      if ($data) { if ($l eq ".\r\n") { $data = 0; print $c "250 queued\r\n" } next }
      if    ($l =~ /^EHLO/i) { print $c "250-fake\r\n250 AUTH PLAIN LOGIN\r\n" }
      elsif ($l =~ /^AUTH/i) { print $c (-e "$d/refuse-auth" ? "535 bad credentials\r\n" : "235 ok\r\n") }
      elsif ($l =~ /^DATA/i) { $data = 1; print $c "354 go on\r\n" }
      elsif ($l =~ /^QUIT/i) { print $c "221 bye\r\n"; last }
      else                   { print $c "250 ok\r\n" }
    }
    close $c;
  }
  exit 0;
}
close $srv;

put("$r/etc/easynas/notify.conf", "to=admin\@example.com\nfrom=nas\@example.com\nserver=127.0.0.1\nport=$port\nsecurity=none\nuser=nas\npassword=s3cret\nmessages=0\n");
($rc, $out) = run('mail-test');
is $rc, 0, 'mail-test: sent';
is $out, "sent\n", '...saying so';
my $s = slurp("$d/smtp");
like $s, qr/^AUTH PLAIN AG5hcwBzM2NyZXQ=\r$/m, '...signed in with the user name and password';
like $s, qr/^MAIL FROM:<nas\@example\.com>/m, '...from the address set';
like $s, qr/^RCPT TO:<admin\@example\.com>/m, '...to the address set';
like $s, qr/^Subject: \[EasyNAS easynas\] Test\r$/m, '...a test, from this NAS';
unlink "$d/smtp";

($rc) = run(qw(add alert test.mail), 'A disk failed', 'Replace it');
like slurp("$d/smtp"), qr/^Subject: \[EasyNAS easynas\] Alert: A disk failed\r$/m, 'an alert is emailed';
like slurp("$d/smtp"), qr/^Replace it\r$/m, '...with its text';
unlink "$d/smtp";
($rc) = run(qw(add message test.mail2), 'A check finished');
is slurp("$d/smtp"), '', 'a message is not (unless asked for)';
put("$r/etc/easynas/notify.conf", slurp("$r/etc/easynas/notify.conf") =~ s/^messages=0$/messages=1/mr);
($rc) = run(qw(add message test.mail3), 'A backup finished');
like slurp("$d/smtp"), qr/^Subject: \[EasyNAS easynas\] Message: A backup finished\r$/m, '...when asked for, it is';
unlink "$d/smtp";
like +(grep { $_->[1] eq 'A disk failed' } notices())[0][0], qr/alert/, 'emailed or not, each is on the bell too';
clear();

put("$d/refuse-auth", '');
($rc, $out) = run('mail-test');
is $rc, 1, 'a wrong password: mail-test fails';
like $out, qr/^the server refused the user name or password: bad credentials$/, '...saying why, in the server\'s words';
unlink "$d/refuse-auth";
($rc) = run(qw(add alert test.mail4), 'Still posted');
is titles(), 'alert: Still posted', 'an email that could not be sent: the notice is posted all the same';
clear();

put("$r/etc/easynas/notify.conf", "to=admin\@example.com\nserver=127.0.0.1\nport=1\nsecurity=none\n");
($rc, $out) = run('mail-test');
is $rc, 1, 'no mail server there';
like $out, qr/^could not reach 127\.0\.0\.1:1/, '...saying so';
for my $bad (["to=not-an-address\nserver=127.0.0.1\n", qr/^the address to send to is not an email address/],
             ["to=a\@b.c\nserver=bad;host\n", qr/^no mail server is set/]) {
  put("$r/etc/easynas/notify.conf", $bad->[0]);
  ($rc, $out) = run('mail-test');
  like $out, $bad->[1], "settings that can't work: $bad->[1]";
}
unlink "$r/etc/easynas/notify.conf";
($rc) = run(qw(add alert test.mail5), 'No email set');
is titles(), 'alert: No email set', 'no email set up: only the bell';

kill 'TERM', $pid;
waitpid($pid, 0);
# ---- many in the same second: none takes another's place
unlink "$r/etc/easynas/notify.conf";
clear();
run('add', 'alert', "disk.sd$_", "Disk $_ failed") for 'aa' .. 'cz';
is scalar(my @all = notices()), 78, 'alerts posted in the same second are all on the bell';
is scalar(grep { !/^\d{1,12}-[0-9a-f]{1,8}\.notice$/ } map { m{([^/]+)$} } glob("$r/var/lib/easynas/notices/*")), 0, '...under names the web interface takes';
clear();

done_testing;
