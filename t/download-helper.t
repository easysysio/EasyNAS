#!/usr/bin/perl
# Tests for startup/download-helper.sh, the root side of Download Station:
# what it accepts (it comes through sudo), the volume it may write in, and the
# config aria2 gets. Against fake systemctl and chown, and paths in a temp dir.
#
# Run: prove -v t/download-helper.t      (core Perl, a POSIX shell, GNU stat)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

`stat -c %u / 2>&1`;
plan skip_all => 'needs GNU stat' unless $? == 0;

my $script = abs_path(dirname(__FILE__) . '/../startup/download-helper.sh');
my $d = abs_path(tempdir(CLEANUP => 1));
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }
mkdir "$d/$_" or die "$_: $!" for qw(bin etc state mnt mnt/pool mnt/open);
chmod 0755, "$d/mnt", "$d/mnt/pool";
chmod 0777, "$d/mnt/open";
my $gid = (split ' ', $()[0];
my $group = getgrgid($gid);
for (['dl', 0775], ['closed', 0755], ['films', 0770]) {
  mkdir "$d/mnt/pool/$_->[0]"; chmod $_->[1], "$d/mnt/pool/$_->[0]";
}
mkdir "$d/mnt/open/vol"; chmod 0775, "$d/mnt/open/vol";
symlink "$d/mnt/pool/dl", "$d/mnt/pool/link";
# A volume of root's group: when this runs as a user, its own group isn't 0,
# so a volume of gid 0 can't be made here; vol_ok's "not root's group" is
# checked by the volume whose group is 0 only when run as root.

# Every fake logs "<tool> <args>" to calls.
put("$d/bin/$_", "#!/bin/sh\necho \"$_ \$*\" >> $d/calls\n[ -e $d/fail-$_ ] && exit 1\nexit 0\n") for qw(systemctl chown);
put("$d/bin/systemctl", "#!/bin/sh\n[ \"\$1\" = is-active ] && { cat $d/on 2>/dev/null || echo inactive; exit; }\necho \"systemctl \$*\" >> $d/calls\n[ -e $d/fail-systemctl ] && exit 1\nexit 0\n");
put("$d/bin/setpriv", "#!/bin/sh\necho \"setpriv \$1 \$2 \$3\" >> $d/calls\n[ -e $d/fail-setpriv ] && exit 1\nwhile [ \"\$1\" != -- ]; do shift; done\nshift\nexec \"\$@\"\n");
chmod 0755, glob("$d/bin/*");

$ENV{EASYNAS_TEST_PATH}       = "$d/bin:$ENV{PATH}";
$ENV{EASYNAS_MNT}             = "$d/mnt";
$ENV{EASYNAS_DOWNLOAD_CONF}   = "$d/etc/download.conf";
$ENV{EASYNAS_DOWNLOAD_ARIA}   = "$d/etc/aria2.conf";
$ENV{EASYNAS_DOWNLOAD_SECRET} = "$d/etc/download.secret";
$ENV{EASYNAS_DOWNLOAD_DROPIN} = "$d/etc/dropin";
$ENV{EASYNAS_DOWNLOAD_STATE}  = "$d/state";
$ENV{EASYNAS_DOWNLOAD_LOG}    = "$d/log";
my $conf = "$d/etc/download.conf";

sub run {
  unlink "$d/calls";
  my $pid = open(my $o, '-|') // die "fork: $!";
  if (!$pid) { open STDERR, '>&', \*STDOUT; exec '/bin/sh', $script, @_ }
  my $out = do { local $/; <$o> } // '';
  close $o;
  return ($? >> 8, $out);
}
sub calls { slurp("$d/calls") // '' }

my ($rc, $out);
($rc, $out) = run();
is $rc, 2, 'no command: usage';
($rc, $out) = run('rm', '-rf');
is $rc, 2, 'an unknown one: usage';

# ---- status before anything is set
($rc, $out) = run('status');
is $rc, 0, 'status';
is $out, "volume=\nmax_active=3\ndown_limit=0\nup_limit=0\nseed_ratio=1.0\nbt_port=6881\nwritable=no\n", '...the defaults, and nowhere to write';
($rc, $out) = run('status', 'x');
is $rc, 2, '...takes nothing';

# ---- set
($rc, $out) = run('set', 'volume=pool/dl');
is $rc, 0, 'set a volume' or diag $out;
is slurp($conf), "# EasyNAS Download Station: written by download-helper.sh\nvolume=pool/dl\nmax_active=3\ndown_limit=0\nup_limit=0\nseed_ratio=1.0\nbt_port=6881\n",
  '...saved, with the other settings as they were';
is slurp("$d/etc/dropin/easynas.conf"), "# Written by download-helper.sh: the one volume Download Station writes in.\n[Service]\nGroup=$group\nBindPaths=$d/mnt/pool/dl\n",
  '...the unit sees only that volume, and has its group';
is calls(), "systemctl daemon-reload\nsystemctl try-restart easynas-download.service\n", '...and a running one starts again';
like slurp("$d/log"), qr/settings: volume/, '...in its log';
unlike slurp($script), qr/^continue=true/m, 'a new download never goes on with a file that is there';

($rc, $out) = run('set', 'max_active=5', 'down_limit=0', 'up_limit=250', 'seed_ratio=2.5', 'bt_port=51413');
is $rc, 0, 'set the rest';
is slurp($conf), "# EasyNAS Download Station: written by download-helper.sh\nvolume=pool/dl\nmax_active=5\ndown_limit=0\nup_limit=250\nseed_ratio=2.5\nbt_port=51413\n",
  '...the volume kept';
($rc, $out) = run('status');
is $out, "volume=pool/dl\nmax_active=5\ndown_limit=0\nup_limit=250\nseed_ratio=2.5\nbt_port=51413\nwritable=yes\n", 'status: as saved';

# ---- another volume: only while it is off, and the unfinished downloads follow
{
  my $was = slurp($conf);
  my $hash = 'ab' x 20;
  my $list = "https://example.org/a.iso\thttps://mirror.example.org/a.iso\n gid=1\n dir=$d/mnt/pool/dl\n out=dir=x\n"
           . "$d/mnt/pool/dl/$hash.torrent\n gid=2\n pause=true\n dir=$d/mnt/pool/dl\n"
           . "magnet:?xt=urn:btih:$hash\n gid=3\n dir=$d/mnt/pool/dl\n";
  my $session = "$d/state/aria2.session";
  put($session, $list);
  put("$d/mnt/pool/dl/$hash.torrent", 'd8:announce');
  for my $on (qw(active activating deactivating)) {
    put("$d/on", "$on\n");
    ($rc, $out) = run('set', 'volume=pool/films', 'max_active=7');
    is $rc, 6, "another volume while it is $on: 6";
    is slurp($conf), $was, '...nothing is saved';
    is calls(), '', '...nothing run';
  }
  ($rc) = run('set', 'volume=pool/dl', 'max_active=5');
  is $rc, 0, 'on: the same volume is no change';
  is slurp($session), $list, '...and its list is left alone';
  unlink "$d/on";
  ($rc) = run('set', 'volume=pool/dl');
  is slurp($session), $list, 'off, the same volume: the list is as it was';
  put("$d/fail-setpriv", '');
  ($rc) = run('set', 'volume=pool/films');
  unlink "$d/fail-setpriv";
  is $rc, 1, 'the list cannot be changed: refused';
  is slurp($conf), $was, '...and nothing is saved';
  ($rc, $out) = run('set', 'volume=pool/films');
  is $rc, 0, 'off: another volume' or diag $out;
  is slurp($session), $list =~ s{\Q$d\E/mnt/pool/dl}{$d/mnt/pool/films}gr, '...the unfinished downloads go there';
  is slurp("$d/mnt/pool/films/$hash.torrent"), 'd8:announce', '...with the .torrent file';
  ok -e "$d/mnt/pool/dl/$hash.torrent", '...what is in the old one stays';
  like calls(), qr/^setpriv --reuid=easynas-download --regid=$gid --groups=$gid,$gid$/m, '...done as the account, not as root';
  # As aria2 writes it when they all go to the folder in its settings: no dir=.
  unlink "$d/mnt/pool/films/$hash.torrent";
  my $plain = "https://example.org/a.iso\t\n gid=1\n$d/mnt/pool/dl/$hash.torrent\n gid=2\n";
  put($conf, $was); put($session, $plain); calls();
  put("$d/bin/cp", "#!/bin/sh\necho 'cp: No space left on device' >&2; exit 1\n"); chmod 0755, "$d/bin/cp";
  ($rc) = run('set', 'volume=pool/films');
  unlink "$d/bin/cp";
  is $rc, 1, 'the .torrent file cannot be copied: refused';
  is slurp($session), $plain, '...the list is as it was';
  is slurp($conf), $was, '...and nothing is saved';
  ($rc) = run('set', 'volume=pool/films');
  is $rc, 0, 'a list with no directories in it';
  is slurp($session), $plain =~ s{\Q$d\E/mnt/pool/dl}{$d/mnt/pool/films}r, '...the torrent goes along too';
  is slurp("$d/mnt/pool/films/$hash.torrent"), 'd8:announce', '...with its .torrent file';
  like slurp("$d/log"), qr{unfinished downloads start again in pool/films\n[^\n]*settings: volume\n\z}, '...in its log';
  put($session, "https://example.org/a.iso\t\n gid=1\n"); calls();
  ($rc) = run('set', 'volume=pool/dl');
  unlike calls(), qr/setpriv/, 'only links: nothing to change in the list';
  put($conf, $was);
  unlink $session; symlink $conf, $session;
  ($rc) = run('set', 'volume=pool/dl');
  unlike calls(), qr/setpriv/, 'a list that is a link: not touched';
  unlink $session;
  is slurp($conf), $was, 'back as it was';
}

my $before = slurp($conf);
for my $bad (['volume=pool/closed', qr/writable by its group/], ['volume=pool/link', qr/writable by its group/], ['volume=open/vol', qr/writable by its group/],
             ['volume=pool/nothere', qr/writable/], ['volume=../etc', qr/not a value/], ['volume=pool/dl/../..', qr/not a value/],
             ["volume=pool/dl\nx", qr/not a value/], ['volume=-x/y', qr/not a value/],
             ['max_active=0', qr/not a value/], ['max_active=21', qr/not a value/], ['max_active=3x', qr/not a value/],
             ['down_limit=-1', qr/not a value/], ['up_limit=1000001', qr/not a value/], ['up_limit=99999999999999999999', qr/not a value/],
             ['seed_ratio=10.5', qr/not a value/], ['seed_ratio=1.25', qr/not a value/], ['seed_ratio=', qr/not a value/],
             ['bt_port=80', qr/not a value/], ['bt_port=6800', qr/not a value/], ['bt_port=65536', qr/not a value/],
             ['dir=/etc', qr/no setting/], ['on-download-complete=/bin/sh', qr/no setting/], ['volume', qr/not a value/]) {
  ($rc, $out) = run('set', 'max_active=4', $bad->[0]);
  isnt $rc, 0, "refused: $bad->[0]";
  like $out, $bad->[1], '...says why';
}
is slurp($conf), $before, '...and nothing was changed';
($rc, $out) = run('set');
is $rc, 2, 'set: needs something';
put("$d/fail-systemctl", '');
($rc, $out) = run('set', 'max_active=4');
isnt $rc, 0, 'did not start again: says so';
like $out, qr/daemon-reload failed|did not start again/;
unlink "$d/fail-systemctl";

# A file that someone changed by hand is read line by line, checked again.
put($conf, "volume=pool/dl\nmax_active=99\nbt_port=\$(reboot)\nseed_ratio=0\n`id`\n");
($rc, $out) = run('status');
is $out, "volume=pool/dl\nmax_active=3\ndown_limit=0\nup_limit=0\nseed_ratio=0\nbt_port=6881\nwritable=yes\n", 'what is not right: its default';

# ---- prepare (the unit's ExecStartPre)
run('set', 'volume=pool/dl', 'seed_ratio=1.5', 'max_active=2', 'down_limit=500');
($rc, $out) = run('prepare');
is $rc, 0, 'prepare' or diag $out;
my $secret = slurp("$d/etc/download.secret");
like $secret, qr/^[A-Za-z0-9]{32}\n\z/, '...a secret for the page';
is sprintf('%o', (stat "$d/etc/download.secret")[2] & 07777), '640', '...readable by the web interface\'s group only';
my $aria = slurp("$d/etc/aria2.conf");
like $aria, qr{^dir=\Q$d\E/mnt/pool/dl$}m, 'aria2: downloads into the volume';
like $aria, qr/^rpc-listen-all=false$/m, '...answers on this machine only';
like $aria, qr/^rpc-secret=\Q${\ substr($secret, 0, 32)}\E$/m, '...with the secret';
like $aria, qr/^max-concurrent-downloads=2$/m, '...the settings';
like $aria, qr/^max-overall-download-limit=500K$/m;
like $aria, qr/^max-overall-upload-limit=0K$/m;
like $aria, qr/^seed-ratio=1\.5$/m;
like $aria, qr/^listen-port=6881$/m;
like $aria, qr{^input-file=\Q$d\E/state/aria2\.session$}m, '...and keeps its list';
unlike $aria, qr/^on-|hook|^log=/m, 'no programs run when a download ends';
is sprintf('%o', (stat "$d/etc/aria2.conf")[2] & 07777), '400', '...read only';
like calls(), qr/^chown easynas-download \S*aria2\.conf\S*$/m, '...the account\'s own (it runs with the volume\'s group)';
like calls(), qr/^chown root:easynas \S*download\.secret\S*$/m, 'the secret: the web interface\'s group';
like calls(), qr/^chown easynas-download \Q$d\E\/state\/aria2\.session$/m, 'the list: the account\'s';
ok -e "$d/state/aria2.session", '...there before aria2 starts';
($rc, $out) = run('prepare');
is slurp("$d/etc/download.secret"), $secret, 'the secret stays the same';
run('set', 'seed_ratio=0');
run('prepare');
like slurp("$d/etc/aria2.conf"), qr/^seed-time=0$/m, 'no seeding: stops when done';
unlike slurp("$d/etc/aria2.conf"), qr/^seed-ratio=/m;

put("$d/etc/dropin/easynas.conf", "[Service]\nBindPaths=$d/mnt/pool/films\n");
($rc, $out) = run('prepare');
isnt $rc, 0, 'the unit\'s volume changed by hand: not started';
like $out, qr/turn Download Station on again/, '...says what to do';
run('set', 'volume=pool/dl');
chmod 0755, "$d/mnt/pool/dl";
($rc, $out) = run('prepare');
isnt $rc, 0, 'a volume it can no longer write in: not started';
like $out, qr/writable by its group/;
chmod 0775, "$d/mnt/pool/dl";
my $other = (grep { defined getgrgid($_) && $_ != $gid } split(' ', $)), 0)[0];
SKIP: {
  skip 'no second group to give the volume', 2 unless defined $other && chown(-1, $other, "$d/mnt/pool/dl");
  ($rc, $out) = run('prepare');
  isnt $rc, 0, 'the volume\'s group changed: not started with the old one';
  like $out, qr/its group changed/;
  chown -1, $gid, "$d/mnt/pool/dl";
}
put($conf, "max_active=3\n");
($rc, $out) = run('prepare');
isnt $rc, 0, 'no volume: not started';
like $out, qr/pick one on the Download Station page/;

# ---- reset
run('set', 'volume=pool/dl');
run('prepare');
put("$d/mnt/pool/dl/a.iso", 'x');
($rc, $out) = run('reset');
is $rc, 0, 'reset';
like calls(), qr/^systemctl disable --now easynas-download\.service$/m, '...stopped and off';
ok !-e $_, "...$_ gone" for $conf, "$d/etc/aria2.conf", "$d/etc/download.secret", "$d/etc/dropin/easynas.conf", "$d/state/aria2.session";
ok !-d "$d/etc/dropin", '...its directory too';
ok -e "$d/mnt/pool/dl/a.iso", '...what was downloaded stays';

done_testing;
