#!/usr/bin/perl
# Tests for startup/fs-check.pl, the regular check (scrub) of the file
# systems, against a fake btrfs and journalctl and paths in a temp dir.
#
# Run: prove -v t/fs-check.t      (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path 'make_path';
use Cwd qw(abs_path);
use File::Basename qw(dirname);
use POSIX qw(strftime);

my $script = abs_path(dirname(__FILE__) . '/../startup/fs-check.pl');
my $d = abs_path(tempdir(CLEANUP => 1));
my $r = "$d/root";
mkdir $_ for "$d/bin", "$d/fs", $r, map { "$r$_" } qw(/proc /etc /etc/easynas /etc/easynas/checks /mnt);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }

# One directory per mount point, $d/fs/<name>: show, status (what scrub
# status says), after (what it says once a scrub has run), rc, balance.
put("$d/bin/btrfs", <<"SH");
#!/bin/sh
for mp in "\$@"; do :; done
f=$d/fs/\$(basename "\$mp")
case "\$1 \$2" in
  "filesystem show") cat \$f/show ;;
  "scrub status")    cat \$f/status 2>/dev/null ;;
  "balance status")  cat \$f/balance 2>/dev/null || echo "No balance found on '\$mp'" ;;
  "replace status")  cat \$f/replace 2>/dev/null || echo "Never started" ;;
  "subvolume list")  echo "ID 256 gen 9 top level 5 path films"; echo "ID 300 gen 9 top level 256 path films/snap 1" ;;
  "scrub start"|"scrub resume")
    echo "\$*" >> $d/calls
    [ "\$2" = resume ] && [ -e \$f/noresume ] && exit 2
    [ -e \$f/after ] && cp \$f/after \$f/status
    exit \$(cat \$f/rc 2>/dev/null || echo 0) ;;
esac
SH
put("$d/bin/journalctl", "#!/bin/sh\necho \"journalctl \$*\" >> $d/calls\ncat $d/journal\n");
chmod 0755, glob("$d/bin/*");
$ENV{EASYNAS_BIN_DIR} = "$d/bin";
$ENV{EASYNAS_ROOT_PREFIX} = $r;
my $now = 1_800_000_000;
$ENV{EASYNAS_NOW} = $now;
my $day = 86400;
my %uuid = (data => '11111111-2222-3333-4444-555555555555', films => 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee', root => 'cccccccc-2222-3333-4444-555555555555');

sub fs { my ($n, @devs) = @_; mkdir "$d/fs/$n"; put("$d/fs/$n/show", "Label: '$n'  uuid: $uuid{$n}\n\tTotal devices 1 FS bytes used 1G\n" . join '', map { "\tdevid    1 size 1G used 0 path /dev/$_\n" } @devs) }
fs(data => 'sdb', 'sdc'); fs(films => 'sdd'); fs(root => 'sda3');
sub status {
  my ($state, $time, %e) = @_;
  return "UUID:             x\nScrub started:    " . strftime('%a %b %e %H:%M:%S %Y', localtime $time) . "\nStatus:           $state\nDuration:         0:00:05\n"
    . "\tdata_extents_scrubbed: 4\n\tcsum_errors: 3\n\tuncorrectable_errors: " . ($e{damaged} // 0) . "\n\tunverified_errors: 0\n\tcorrected_errors: " . ($e{fixed} // 0) . "\n\tlast_physical: 9\n";
}
sub mounts { put("$r/proc/mounts", join '', map { "$_ 0 0\n" } "/dev/x $r/mnt/data btrfs rw,relatime", @_) }
sub run { unlink "$d/calls"; my $out = `$^X $script @_ 2>&1`; return ($? >> 8, slurp("$d/calls") // '', $out) }
my $checks = "$r/etc/easynas/checks";
sub last_of { slurp("$checks/$uuid{$_[0]}.last") }

# ---- refused
mounts();
for my $bad ('', 'now', 'run', "run $r/mnt/films", 'run /etc', 'every x weekly', "every $uuid{data} daily", "every $uuid{data}", 'due x') {
  my ($rc, $calls) = run($bad);
  is $rc, 2, "refused: $bad";
  is $calls, '', '...no scrub';
}

# ---- one, now
put("$d/fs/data/after", status('finished', $now));
my ($rc, $calls, $out) = run('run', "$r/mnt/data");
is $rc, 0, 'run' or diag $out;
is $calls, "scrub start -B $r/mnt/data\n", 'a scrub, waited for';
is last_of('data'), "time=$now\nfixed=0\ndamaged=0\n", '...and what it found';
is((stat "$checks/$uuid{data}.last")[2] & 0777, 0644, '...for the page to read');

$now += $day;
put("$d/fs/data/after", status('finished', $now, fixed => 2, damaged => 3));
put("$d/fs/data/rc", 3);
my $w = 'BTRFS warning (device sdc)';
put("$d/journal", <<"END");
BTRFS error (device sdc): unable to fixup (regular) error at logical 1 on dev /dev/sdc physical 1
$w: checksum error at logical 298844160 on dev /dev/sdc, physical 277872640, root 256, inode 257, offset 0, length 4096, links 1 (path: a film (2).mkv)
$w: checksum error at logical 298848256 on dev /dev/sdc, physical 277876736, root 256, inode 257, offset 4096, length 4096, links 1 (path: a film (2).mkv)
BTRFS warning (device sdb state C): scrub: checksum error at logical 2 on dev /dev/sdb, physical 2, root 300, inode 9, offset 0, length 4096, links 1 (path: b)
$w: i/o error at logical 3 on dev /dev/sdc, physical 3, root 5, inode 9, offset 0, length 4096, links 1 (path: top)
$w: checksum error at logical 4 on dev /dev/sdc, physical 4: metadata leaf (level 0) in tree 5
BTRFS warning (device sdz): checksum error at logical 4 on dev /dev/sdz, physical 4, root 5, inode 9, offset 0, length 4096, links 1 (path: another)
END
($rc, $calls) = run('run', "$r/mnt/data");
is $rc, 0, 'damage found: the check itself went well';
is last_of('data'), "time=$now\nfixed=2\ndamaged=3\nfile=films/a film (2).mkv\nfile=films/snap 1/b\nfile=top\n", '...the files, each once, with their volume; not another file system\'s';
like $calls, qr/^journalctl .*--since \@$now$/m, '...from the log since it started';
unlink "$d/fs/data/rc";

my $was = last_of('data');
put("$d/fs/data/after", status('aborted', $now + 60, damaged => 1));
($rc) = run('run', "$r/mnt/data");
is $rc, 1, 'stopped: not a check';
is last_of('data'), $was, '...the last one stands';

($rc, $calls) = run('run', "$r/mnt/data");
is $calls, "scrub resume -B $r/mnt/data\n", 'cut short: goes on from there';
put("$d/fs/data/noresume", '');
($rc, $calls) = run('run', "$r/mnt/data");
is $calls, "scrub resume -B $r/mnt/data\nscrub start -B $r/mnt/data\n", '...or starts again when btrfs cannot';
unlink "$d/fs/data/noresume";
put("$d/fs/data/status", status('interrupted', 1_700_000_000));
($rc, $calls) = run('run', "$r/mnt/data");
is $calls, "scrub start -B $r/mnt/data\n", 'cut short long ago: from the start';

mounts(); put("$r/proc/mounts", "/dev/x $r/mnt/data btrfs ro,relatime 0 0\n");
($rc, $calls) = run('run', "$r/mnt/data");
like $calls, qr/ -B -r /, 'mounted read-only: only looks';

# ---- whose turn it is
$now = 1_800_000_000;
unlink glob("$checks/*"), map { glob("$d/fs/*/$_") } qw(status after rc);
mounts("/dev/y $r/mnt/films btrfs rw", "/dev/z $r btrfs rw", "/dev/z $r/mnt/data/vol btrfs rw", "/dev/q $r/mnt/ext ext4 rw", "/dev/q $r/boot btrfs rw");
put("$d/fs/$_/after", status('finished', $now)) for qw(data films root);
($rc, $calls, $out) = run('due');
is $rc, 0, 'due' or diag $out;
is $calls, "scrub start -B $r\nscrub start -B $r/mnt/data\nscrub start -B $r/mnt/films\n", 'never checked: all of them, one by one; btrfs file systems only';
($rc, $calls) = run('due');
is $calls, '', 'all checked: nothing to do';

is +(run('every', $uuid{data}, 'weekly'))[0], 0, 'every week';
is +(run('every', $uuid{films}, 'never'))[0], 0, 'never';
is slurp("$checks/$uuid{data}.every"), "weekly\n";
my $turn = sub { my ($days) = @_; $ENV{EASYNAS_NOW} = $now + $days * $day; my (undef, $c) = run('due'); return join ' ', map { m{([^/\n]+)$} } split /\n/, $c };
is $turn->(6), '', 'after 6 days: none';
unlink glob("$d/fs/*/after");
is $turn->(6.9), 'data', 'a night a little short of 7 days: the weekly one';
is $turn->(29), 'data', 'after 29 days';
is $turn->(30), 'root data', 'after 30: the monthly one too, never the third';
run('every', $uuid{data}, 'quarterly');
is $turn->(89), 'root', 'every three months: not after 89';
is $turn->(91), 'root data', '...but after 91';

put("$d/fs/root/status", status('finished', $now + 80 * $day, fixed => 1));
is $turn->(91), 'data', 'one started some other way counts';
is last_of('root'), 'time=' . ($now + 80 * $day) . "\nfixed=1\ndamaged=0\n", '...with what it found';

put("$d/fs/data/balance", "Balance on '/mnt/data' is running\n");
is $turn->(91), '', 'a balance is running: another night';
unlink "$d/fs/data/balance"; put("$d/fs/data/replace", "12.5% done, 0 write errs, 0 uncorr. read errs\n");
is $turn->(91), '', '...a disk is being replaced: too';
unlink "$d/fs/data/replace"; make_path("$r/sys/fs/btrfs/$uuid{data}"); put("$r/sys/fs/btrfs/$uuid{data}/exclusive_operation", "device remove\n");
is $turn->(91), '', '...a disk is being removed: too';
put("$r/sys/fs/btrfs/$uuid{data}/exclusive_operation", "none\n"); put("$d/fs/data/status", status('running', $now));
is $turn->(91), '', '...a check is running: too';

chmod 0777, $checks;
is +(run('every', $uuid{data}, 'weekly'))[0] != 0, 1, 'a directory others can write in: nothing is written';
is slurp("$checks/$uuid{data}.every"), "quarterly\n";

done_testing;
