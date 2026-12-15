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
  "filesystem df") cat $d/df ;;
  "filesystem show") echo "Label: 'data'  uuid: $u" ;;
esac
exit 0
SH
put("$d/bin/fs-check", "#!/bin/sh\necho \"fs-check \$*\" >> $d/calls\n[ ! -e $d/check-fails ]\n");
chmod 0755, "$d/bin/btrfs", "$d/bin/fs-check";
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

for my $bad ([], ['due', 'x'], ['replace', 2, '/dev/sdd'], ['restore'], ['format', '/mnt/data']) { is +(run(@$bad))[0], 2, "usage: @$bad" }
done_testing;
