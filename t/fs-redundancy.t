#!/usr/bin/perl
# Tests for startup/fs-redundancy.pl: a replaced disk, or one that is back,
# gets the copies it lacks. btrfs and fs-check are fakes that record what they
# are asked. Run: prove -v t/fs-redundancy.t   (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp 'tempdir';
use File::Path 'make_path';
use FindBin;

my $script = "$FindBin::Bin/../startup/fs-redundancy.pl";
my $d = tempdir(CLEANUP => 1);
my $u = '11111111-2222-3333-4444-555555555555';
sub put   { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; return scalar(<$fh>) // '' }
make_path("$d/bin", "$d/root/run", "$d/root/etc/easynas/checks", map { "$d/root/sys/fs/btrfs/$u/devinfo/$_" } 1, 2);
put("$d/bin/btrfs", <<"SH");
#!/bin/sh
echo "btrfs \$*" >> $d/calls
case "\$1 \$2" in "balance start"|"replace status") cat $d/root/run/easynas-redundancy-$u >> $d/pids 2>/dev/null || echo none >> $d/pids ;; esac
case "\$1 \$2" in
  "replace start") [ -e $d/too-small ] && { echo "ERROR: target device smaller than source device" >&2; exit 1; }; exit 0 ;;
  "replace status") n=\$(cat $d/n); echo \$((n+1)) > $d/n; [ \$n -lt 2 ] && echo "\$n.5% done, 0 write errs, 0 uncorr. read errs" || cat $d/end ;;
  "balance start"|"balance resume") [ -e $d/balance ] && . $d/balance ;;
  "filesystem df") cat $d/df ;;
  "filesystem show") echo "Label: 'data'  uuid: $u"; printf '\tdevid 1 size 4000 used 1000 path /dev/sdb\n\tdevid 2 size 4000 used 2000 path /dev/sdc\n' ;;
  "device remove") cat $d/root/run/easynas-remove-$u > $d/removing; . $d/remove ;;
esac
exit 0
SH
put("$d/bin/fs-check", "#!/bin/sh\necho \"fs-check \$*\" >> $d/calls\n[ ! -e $d/check-fails ]\n");
put("$d/bin/notify", "#!/bin/sh\nprintf '%s|' \"\$\@\" >> $d/notices\n");
chmod 0755, "$d/bin/btrfs", "$d/bin/fs-check", "$d/bin/notify";
@ENV{qw(EASYNAS_BIN_DIR EASYNAS_ROOT_PREFIX EASYNAS_WAIT)} = ("$d/bin", "$d/root", 0);

my $note = "$d/root/etc/easynas/checks/$u.degraded";
my $both = "Data, RAID1: total=1.00GiB, used=1\nData, single: total=1.00GiB, used=1\nSystem, DUP: total=1, used=1\nSystem, RAID1: total=1, used=1\n"
         . "Metadata, RAID1: total=1, used=1\nMetadata, DUP: total=1, used=1\nGlobalReserve, single: total=1, used=0\n";
my $clean = "Data, RAID1: total=1\nSystem, RAID1: total=1\nMetadata, RAID1: total=1\nGlobalReserve, single: total=1\n";
# Its exit status is "started"; its output closes when the rest is done too.
sub run {
  unlink "$d/calls"; put("$d/n", "0\n");
  my $out = `$^X $script @_ 2>&1`;
  return ($? >> 8, join('', grep { !/^btrfs filesystem|^btrfs replace status/ } split /^/, slurp("$d/calls")), $out);
}
sub missing { put("$d/root/sys/fs/btrfs/$u/devinfo/$_->[0]/missing", "$_->[1]\n") for [1, 0], [2, $_[0]] }

missing(0); put($note, ''); put("$d/df", $both);
put("$d/end", "Started on 14.Dec 10:00:00, finished on 14.Dec 10:10:00, 0 write errs, 0 uncorr. read errs\n");
my ($rc, $calls, $out) = run(qw(replace 2 /dev/sdd /mnt/data));
is $rc, 0, 'replace: started';
is $calls, "btrfs replace start -f 2 /dev/sdd /mnt/data\nbtrfs balance start -dconvert=raid1,soft -mconvert=raid1,soft /mnt/data\n",
  '...and, when done, what was written without the disk gets its second copy';
ok !-e $note, '...and the note goes';
my @pids = split /\n/, slurp("$d/pids");
ok @pids > 2 && !(grep { !/^\d+$/ || $_ ne $pids[0] } @pids), 'it says that it works, in every step' or diag "@pids";
ok !-e "$d/root/run/easynas-redundancy-$u", '...until it is done';

put($note, ''); put("$d/df", $clean);
(undef, $calls) = run(qw(replace /dev/sdb /dev/sdd /mnt/data));
is $calls, "btrfs replace start -f /dev/sdb /dev/sdd /mnt/data\n", 'all of it has two: no balance; the errors of the others stay';
ok !-e $note, '...no note';

put("$d/df", "Data, RAID5: total=1\nSystem, RAID1: total=1\nSystem, single: total=1\nMetadata, RAID1: total=1\n");
(undef, $calls) = run(qw(replace 2 /dev/sdd /mnt/data));
like $calls, qr/^btrfs balance start -mconvert=raid1,soft \/mnt\/data$/m, 'only the system part lacks one';

put("$d/df", $both);
put("$d/too-small", ''); put($note, '');
($rc, $calls, $out) = run(qw(replace 2 /dev/sdd /mnt/data));
is $rc, 1, 'btrfs refuses the new disk: not started';
unlike $calls, qr/balance/, '...and nothing else done';
ok !-e "$d/root/run/easynas-redundancy-$u", '...and it does not say it works';
like $out, qr/smaller than source/, '...with its reason in the log';
ok -e $note, '...the note stays';
unlink "$d/too-small";

# the balance after it is paused or stopped by someone: btrfs says 0 then
{
  my $end = slurp("$d/end");
  for my $how (qw(paused canceled)) {
    put("$d/df", $both); put($note, ''); put("$d/balance", "echo 'balance $how by user' >&2; exit 0\n");
    ($rc, $calls, $out) = run(qw(replace 2 /dev/sdd /mnt/data));
    like $calls, qr/^btrfs balance start -dconvert/m, "the copies are being made, and that is $how";
    ok -e $note, '...the note stays, for the next start or the button';
    like $out, qr/the balance did not finish.*$how by user/, '...as its log says';
  }
  unlink "$d/balance";
}

put("$d/end", "Started on 14.Dec 10:00:00, canceled on 14.Dec 10:01:00 at 3.0%, 0 write errs, 0 uncorr. read errs\n");
(undef, $calls) = run(qw(replace 2 /dev/sdd /mnt/data));
unlike $calls, qr/balance/, 'stopped: no balance';
ok -e $note, '...the note stays';

($rc, $calls) = run(qw(restore /mnt/data));
is $rc, 0, 'restore: started';
is $calls, "fs-check run /mnt/data\nbtrfs balance start -dconvert=raid1,soft -mconvert=raid1,soft /mnt/data\nbtrfs device stats -z /mnt/data\n", '...a check first, for what it missed; its errors forgotten';
ok !-e $note, '...and the note goes';
put($note, ''); put("$d/check-fails", '');
(undef, $calls) = run(qw(restore /mnt/data));
unlike $calls, qr/balance|stats/, 'the check was stopped: not done';
ok -e $note, '...the note stays';
unlink "$d/check-fails";

missing(1);
(undef, $calls) = run(qw(restore /mnt/data));
unlike $calls, qr/balance/, 'a disk missing still: nothing is converted to fewer copies';
ok -e $note, '...the note stays';

# ---- at the start: the mounted ones whose disk is back, by themselves
missing(0);
make_path("$d/root/proc", "$d/root/mnt/data");
my $mounts = "$d/root/proc/mounts";
put($mounts, "/dev/sda2 / btrfs rw 0 0\n/dev/sdb $d/root/mnt/data btrfs rw,degraded 0 0\n");
put($note, ''); put("$d/df", $both); unlink "$d/pids";
($rc, $calls) = run('due');
is $rc, 0, 'due: done';
is $calls, "fs-check run $d/root/mnt/data\nbtrfs balance start -dconvert=raid1,soft -mconvert=raid1,soft $d/root/mnt/data\nbtrfs device stats -z $d/root/mnt/data\n",
  '...restored, and waited for';
ok !-e $note, '...the note goes';
like slurp("$d/pids"), qr/^\d+$/m, '...it said it works meanwhile';
ok !-e "$d/root/run/easynas-redundancy-$u", '...and no longer';
($rc, $calls) = run('due');
is $calls, '', 'nothing noted: nothing to do';

put($note, '');
missing(1);
(undef, $calls, $out) = run('due');
is $calls, '', 'a disk missing still: it waits for the button';
like $out, qr/a disk is missing still/, '...and says so';
missing(0);
put($mounts, "/dev/sda2 / btrfs rw 0 0\n");
(undef, $calls, $out) = run('due');
is $calls, '', 'not mounted: later';
like $out, qr/not mounted/, '...and says so';
put($mounts, "/dev/sdb $d/root/mnt/data btrfs rw 0 0\n");
put("$d/root/run/easynas-redundancy-$u", "$$\n");
(undef, $calls) = run('due');
is $calls, '', 'at work on it already: not twice';
ok -e $note, '...the note stays';
unlink "$d/root/run/easynas-redundancy-$u";
put("$d/check-fails", '');
($rc, $calls) = run('due');
is $rc, 1, 'the check stopped: not done';
ok -e $note, '...the note stays, for the next start or the button';
unlink "$d/check-fails";

# ---- a disk is taken out
$ENV{EASYNAS_GRACE} = 1;
my $remove = sub {     # what btrfs does; then: status, how long that took, calls, output, notices
  my ($sh, $dev) = @_;
  put("$d/remove", $sh); unlink "$d/notices", "$d/removing", "$d/calls";
  my $start = time;
  # (its status when it has started or not; the output closes at the end)
  my $rc = system("$^X $script remove $dev /mnt/data > $d/out 2>&1") >> 8;
  my $took = time - $start;
  my $f = "$d/root/run/easynas-remove-$u";
  my $on = -e $f;
  for (1 .. 100) { last unless -e $f; select undef, undef, undef, 0.1 }
  return { rc => $rc, on => $on, took => $took, calls => slurp("$d/calls"), out => slurp("$d/out"), notices => slurp("$d/notices"), left => -e $f };
};
my $o = $remove->("echo done\n", '/dev/sdc');
is $o->{rc}, 0, 'a disk with little on it: out at once';
like $o->{calls}, qr{^btrfs device remove /dev/sdc /mnt/data$}m, '...by btrfs';
like slurp("$d/removing"), qr{^\d+ /dev/sdc 2000$}, '...noting which, and what was on it';
is $o->{notices}, "add|message|fs.remove.$u|sdc was removed from data|Its data is on the other disks. The disk is free now.|", '...a message says so';
ok !$o->{left}, '...and the note goes';

$o = $remove->("sleep 3\n", '/dev/sdc');
is $o->{rc}, 0, 'one that takes long: started';
ok $o->{took} < 3, '...not waited for';
ok $o->{on} && !$o->{left}, '...it says it works, until it is done';
like $o->{notices}, qr/^add\|message\|.*sdc was removed/, '...then the message';

$o = $remove->("echo \"ERROR: error removing device '/dev/sdc': unable to go below two devices on raid1\" >&2; exit 1\n", '/dev/sdc');
is $o->{rc}, 1, 'btrfs refuses: the page says so';
is $o->{notices}, '', '...no notice as well';
like $o->{out}, qr/not removed.*unable to go below two/, '...its reason is in the log';
ok !$o->{left}, '...no note';

$o = $remove->("sleep 2; echo \"ERROR: error removing device '/dev/sdc': No space left on device\" >&2; exit 1\n", '/dev/sdc');
is $o->{rc}, 0, 'it starts, and fails later';
like $o->{notices}, qr/^add\|alert\|fs\.remove\.$u\|sdc could not be removed from data\|It is still part of .*don't unplug it.*No space left on device\|$/, '...an alert, with the reason';

$o = $remove->("sleep 2; echo \"ERROR: error removing device '/dev/sdc': Operation canceled\" >&2; exit 1\n", '/dev/sdc');
is $o->{notices}, '', 'stopped: no notice';

$o = $remove->("exit 0\n", 'missing');
like slurp("$d/removing"), qr/^\d+ missing 0$/, 'the one that is gone';
like $o->{notices}, qr/\|The missing disk was removed from data\|/, '...its message';

# ---- a balance, or a conversion
my $balance = sub {
  my ($sh, @args) = @_;
  put("$d/balance", $sh); unlink "$d/notices", "$d/calls", "$d/ended";
  my $rc = system("($^X $script balance @args; echo \$? > $d/rc) 2>&1 | cat > $d/out; true") >> 8;   # to the end of it all
  return { rc => slurp("$d/rc") + 0, calls => join('', grep { !/^btrfs filesystem/ } split /^/, slurp("$d/calls")), notices => slurp("$d/notices"), out => slurp("$d/out") };
};
$o = $balance->("sleep 2; echo Done, had to relocate 5 out of 5 chunks\n", 'start', '/mnt/data');
is $o->{rc}, 0, 'a balance: started';
is $o->{calls}, "btrfs balance start --full-balance /mnt/data\n", '...without btrfs waiting first';
is $o->{notices}, "add|message|fs.balance.$u|The balance of data finished|Its data is spread over all its disks.|", '...a message at the end';
$o = $balance->("sleep 2; echo \"ERROR: error during balancing '/mnt/data': No space left on device\" >&2; exit 1\n", 'resume', '/mnt/data');
is $o->{calls}, "btrfs balance resume /mnt/data\n", 'one that was paused goes on';
like $o->{notices}, qr/^add\|alert\|fs\.balance\.$u\|The balance of data did not finish\|.*No space left on device\|$/, '...it fails: an alert, with the reason';
for my $by ('paused', 'canceled') {
  $o = $balance->("sleep 2; echo 'balance $by by user' >&2; exit 0\n", 'start', '/mnt/data');
  is $o->{notices}, '', "$by: no notice";
}
$o = $balance->("echo 'ERROR: unable to start balance with target data profile raid5' >&2; exit 1\n", 'convert', '/mnt/data', '--force', '-dconvert=raid5,soft', '-mconvert=raid1,soft');
is $o->{rc}, 1, 'a conversion btrfs refuses: the page says so';
is $o->{notices}, '', '...no notice as well';
is $o->{calls}, "btrfs balance start --force -dconvert=raid5,soft -mconvert=raid1,soft /mnt/data\n", '...as it was given';
$o = $balance->("exit 0\n", 'convert', '/mnt/data', '-dconvert=raid1,soft');
like $o->{notices}, qr/\|The RAID conversion of data finished\|\|$/, 'one that ends: a message';
unlink "$d/balance";

# ---- at the start: a disk that was replaced is connected again
{
  put("$d/bin/easynas-root", "#!/bin/sh\necho \"easynas-root \$*\" >> $d/calls\ncase \$3 in films) echo 'old copy: /dev/sdc' ;; bad) echo 'mount: no' >&2; exit 1 ;; esac\n");
  chmod 0755, "$d/bin/easynas-root"; unlink "$d/notices", $note;
  put("$d/root/etc/fstab", "LABEL=ROOT / btrfs ro 0 0\n# LABEL=no /mnt/no btrfs rw 0 0\nLABEL=bad /mnt/bad btrfs rw,nofail 0 0\nLABEL=films /mnt/films btrfs rw,nofail 0 0\n"
    . "LABEL=off /mnt/off btrfs noauto,rw 0 0\nLABEL=fine /mnt/fine btrfs defaults,nofail 0 0\n/mnt/films/x /var/lib/lxc none bind 0 0\n");
  ($rc, $calls, $out) = run('due');
  is $calls, join('', map { "easynas-root fs mount-start $_\n" } qw(bad films fine)), 'at the start: each that is mounted at the start is looked at';
  like slurp("$d/notices"), qr{^add\|alert\|fs\.oldcopy\.films\|An old copy of a disk of films is connected\|/dev/sdc: [^|]*\|$}, '...one alert, for the one with an old copy';
  like $out, qr/bad: mount: no/, '...one that fails: why, in the log';
  is $rc, 0, '...and it goes on';
  unlink "$d/root/etc/fstab", "$d/bin/easynas-root";
}

for my $bad ([], ['balance', 'start'], ['balance', 'stop', '/mnt/data'], ['balance', 'convert', '/mnt/data'], ['remove', 'missing'], ['due', 'x'], ['replace', 2, '/dev/sdd'], ['restore'], ['format', '/mnt/data']) { is +(run(@$bad))[0], 2, "usage: @$bad" }
done_testing;
