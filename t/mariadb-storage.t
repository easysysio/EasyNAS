#!/usr/bin/perl
# Tests for startup/mariadb-storage.sh, which keeps MariaDB's data on an EasyNAS
# volume: the target must be a safe volume (it comes through sudo, and ends up
# in /etc/fstab), and a refusal must leave the old bind line and mount alone.
# Against fake systemctl/mount/chown commands and paths in a temp dir.
#
# Run: prove -v t/mariadb-storage.t      (core Perl, a POSIX shell, GNU sed and stat)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $script = abs_path(dirname(__FILE__) . '/../startup/mariadb-storage.sh');
my $d = tempdir(CLEANUP => 1);
mkdir "$d/$_" or die "$_: $!" for qw(bin mysql mnt mnt/pool mnt/pool/data mnt/pool/data2);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }

# Every fake logs "<tool> <args>" to calls.
for my $tool (qw(systemctl umount mount cp chown mariadb-install-db mysql_install_db chattr)) {
  put("$d/bin/$tool", "#!/bin/sh\necho \"$tool \$*\" >> $d/calls\n[ -e $d/fail-$tool ] && { echo \"$tool: it went wrong\" >&2; exit 1; }\nexit 0\n");
}
# mountpoint: the data directory when "mounted" is there, a filesystem when
# "fs-mounted" is. btrfs makes a volume as a directory.
put("$d/bin/mountpoint", "#!/bin/sh\necho \"mountpoint \$*\" >> $d/calls\ncase \"\$2\" in */mysql) [ -e $d/mounted ] ;; *) [ -e $d/fs-mounted ] ;; esac\n");
# What the data takes and what is free (bytes), and the size limit of a folder.
put("$d/bin/du", "#!/bin/sh\ncat $d/du 2>/dev/null || echo \"1000 x\"\n");
put("$d/bin/df", "#!/bin/sh\necho Avail; cat $d/df 2>/dev/null || echo 5000\n");
put("$d/bin/sync", "#!/bin/sh\n[ ! -e $d/fail-sync ]\n");
put("$d/bin/btrfs", "#!/bin/sh\n[ \"\$1 \$2\" = 'qgroup show' ] && { cat $d/qgroup 2>/dev/null; exit; }\necho \"btrfs \$*\" >> $d/calls\n[ -e $d/fail-btrfs ] && exit 1\n[ \"\$1 \$2\" = 'subvolume create' ] && mkdir \"\$3\"\n");
# systemctl: MariaDB is off, unless "on" is there and says how.
put("$d/bin/systemctl", "#!/bin/sh\n[ \"\$1\" = is-active ] && { cat $d/on 2>/dev/null || echo inactive; exit; }\necho \"systemctl \$*\" >> $d/calls\n[ \"\$1\" != start ] || [ ! -e $d/fail-start ] || { rm $d/fail-start; exit 1; }\nexit 0\n");
chmod 0755, glob("$d/bin/*");
# The script is written for GNU sed and stat (the appliance's); on a Mac use gsed.
if ($^O eq 'darwin') {
  chomp(my $gsed = `command -v gsed 2>/dev/null`);
  plan skip_all => 'needs GNU sed (brew install gnu-sed)' unless $gsed;
  symlink $gsed, "$d/bin/sed";
  my $st = `stat -c %u / 2>&1`;
  plan skip_all => 'needs GNU stat (brew install coreutils)' unless $? == 0;
}
chmod 0755, "$d/mnt", "$d/mnt/pool", "$d/mnt/pool/data", "$d/mnt/pool/data2";

$ENV{PATH} = "$d/bin:$ENV{PATH}";
$ENV{EASYNAS_MARIADB_DATADIR} = "$d/mysql";
$ENV{EASYNAS_MARIADB_DROPIN} = "$d/dropin/easynas-storage.conf";
$ENV{EASYNAS_FSTAB} = "$d/fstab";
$ENV{EASYNAS_MNT} = "$d/mnt";
my $base = "/dev/sda1 /mnt/pool btrfs defaults 0 0\n";
put("$d/fstab", $base);
put("$d/fs-mounted", '');

# Its output goes to "out" (the journal, on the NAS).
sub run { unlink "$d/calls"; system('/bin/sh', '-c', "/bin/sh '$script' \"\$@\" > '$d/out' 2>&1", 'sh', @_); my $rc = $? >> 8; return ($rc, slurp("$d/calls") // '') }

# ---- a volume
my ($rc, $calls) = run("$d/mnt/pool/data");
is $rc, 0, 'to a volume';
ok -d "$d/mnt/pool/data/mariadb", '...its mariadb directory is made';
is((stat "$d/mnt/pool/data/mariadb")[2] & 07777, 0700, '...0700');
like $calls, qr{^chown mysql:mysql \Q$d\E/mnt/pool/data/mariadb$}m, '...mysql\'s';
like $calls, qr/^mariadb-install-db --user=mysql --datadir=\Q$d\E\/mnt\/pool\/data\/mariadb$/m, 'a new data directory is set up';
my $fstab = slurp("$d/fstab");
like $fstab, qr{^\Q$d\E/mnt/pool/data/mariadb \Q$d\E/mysql none bind,x-systemd\.requires-mounts-for=\Q$d\E/mnt/pool,nofail,x-systemd\.before=local-fs\.target 0 0 # easynas-mariadb-storage$}m,
     'one bind line, after the volume';
like $fstab, qr{^/dev/sda1 /mnt/pool}m, '...the other lines kept';
is slurp("$d/dropin/easynas-storage.conf"), "[Unit]\nRequiresMountsFor=$d/mysql\n", 'the service waits for it';
like $calls, qr/^systemctl start mariadb\.service\n\z/m, 'and is started, the first time';

# ---- another volume: the old line is replaced, the data copied
put("$d/mysql/mysql", '');   # (a file standing for the live database)
unlink "$d/mnt/pool/data/mariadb/mysql";
put("$d/mounted", '');
($rc, $calls) = run("$d/mnt/pool/data2");
is $rc, 0, 'to another volume';
is scalar(() = slurp("$d/fstab") =~ /easynas-mariadb-storage/g), 1, 'still one bind line';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/pool/data2/mariadb }m, '...the new one';
like $calls, qr/^umount \Q$d\E\/mysql$/m, 'the old bind is unmounted first';
unlink "$d/mounted";

# ---- back to a volume they were on before: the copy there is older
{
  my ($was, $drop) = (slurp("$d/fstab"), slurp("$d/dropin/easynas-storage.conf"));
  my $cp = slurp("$d/bin/cp");
  put("$d/bin/cp", "#!/bin/sh\necho \"cp \$*\" >> $d/calls\n[ -e $d/fail-cp ] && exit 1\nexec /bin/cp -R \"\$2\" \"\$3\"\n");
  my ($a, $b) = ("$d/mnt/pool/first", "$d/mnt/pool/second");
  for my $v ($a, $b) { mkdir $_ for $v, "$v/mariadb", "$v/mariadb/mysql"; chmod 0755, $v }
  put("$a/mariadb/shop", "old\n"); put("$b/mariadb/shop", "new\n");
  my $on_b = "/dev/sda1 /mnt/pool btrfs defaults 0 0\n$b/mariadb $d/mysql none bind 0 0 # easynas-mariadb-storage\n";
  put("$d/fstab", $on_b); put("$d/mounted", '');
  put("$d/fail-cp", '');
  ($rc, $calls) = run($a);
  is $rc, 1, 'the copy fails';
  is slurp("$d/fstab"), $on_b, '...the bind line is as it was';
  unlike $calls, qr/^(?:umount|mount) /m, '...they are still shown where they were';
  unlike $calls, qr/^systemctl start /m, '...and MariaDB is off, as before';
  is slurp("$a/mariadb/shop"), "old\n", '...the older copy is there';
  ok !-e "$a/mariadb.new", '...no half of one';
  unlink "$d/fail-cp";
  put("$d/fail-umount", '');
  ($rc, $calls) = run("$d/mnt/pool/data");
  is $rc, 1, 'they can\'t be unmounted';
  is slurp("$d/fstab"), $on_b, '...the bind line is as it was';
  unlike $calls, qr/^systemctl start /m, '...and MariaDB is off, as before';
  unlink "$d/fail-umount";
  for my $on (qw(active activating deactivating reloading)) {
    put("$d/on", "$on\n");
    ($rc, $calls) = run($a);
    is $rc, 8, "MariaDB is $on: 8";
    is $calls, '', '...nothing run';
  }
  unlink "$d/on";
  {
    my $copy = slurp("$d/bin/cp");
    put("$d/bin/cp", "#!/bin/sh\necho active > $d/on\n/bin/cp -R \"\$2\" \"\$3\"\n");
    ($rc, $calls) = run($a);
    is $rc, 8, 'turned on while they are copied: 8';
    unlike $calls, qr/^(?:umount|mount|systemctl) /m, '...nothing changed';
    ok !-e "$a/mariadb.new", '...nothing left';
    put("$d/bin/cp", $copy); unlink "$d/on";
  }
  put("$d/df", "1049\n");
  ($rc, $calls) = run($a);
  is $rc, 7, 'they do not fit: 7';
  unlike $calls, qr/^(?:cp|umount|mount|systemctl) /m, '...MariaDB goes on';
  unlink "$d/df";
  put("$d/qgroup", "0/300 4000 4000 5000 none\n");
  is((run($a))[0], 7, '...nor in what the size limit of the folder leaves');
  unlink "$d/qgroup";
  for my $w (['sync', 'they are not safely on the disk'], ['mount', 'the new place can\'t be shown'], ['start', 'MariaDB does not start on the new ones']) {
    put("$d/fail-$w->[0]", '');
    ($rc, $calls) = run($a);
    unlink "$d/fail-$w->[0]";
    is $rc, 1, $w->[1];
    is slurp("$d/fstab"), $on_b, '...the bind line is as it was';
    is slurp("$b/mariadb/shop"), "new\n", '...the databases are where they were';
    is slurp("$a/mariadb/shop"), "old\n", '...the older copy is where it was';
    is_deeply [glob("$a/mariadb.*")], [], '...and nothing is left beside it';
    unlike $calls, qr/^systemctl start mariadb\.service\n(?!systemctl stop)/m, '...and MariaDB is off, as before';
  }
  system('rm', '-rf', "$d/mnt/pool/data/mariadb", glob("$d/mnt/pool/data/mariadb.*"));
  ($rc, $calls) = run($a);
  is $rc, 0, 'back to the first volume';
  like $calls, qr/^systemctl start mariadb\.service\nsystemctl stop mariadb\.service\n\z/m, '...seen to start there, and off again';
  is slurp("$a/mariadb/shop"), "new\n", '...the databases as they are now';
  my @aside = glob("$a/mariadb.2*");
  is scalar(@aside), 1, '...the older ones beside them';
  is slurp("$aside[0]/shop"), "old\n", '...as they were';
  ok !-e "$b/mariadb", '...and moved: the old place is empty';
  ok -d $b, '...the volume itself stays';
  mkdir $_ for "$b/mariadb", "$b/mariadb/mysql"; put("$b/mariadb/shop", "new\n");
  # a NAS that was installed again: new, empty ones on the system disk
  unlink "$d/mounted";
  put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n");
  ($rc, $calls) = run($b);
  is "$rc " . slurp("$b/mariadb/shop"), "0 new\n", 'those found on the volume, when none are in use on another';
  unlike $calls, qr/^cp /m, '...nothing copied over them';
  put("$d/bin/cp", $cp); put("$d/fstab", $was); put("$d/dropin/easynas-storage.conf", $drop);
}

# ---- no way back to the system disk
($rc, $calls) = run('internal');
ok $rc == 2 || $rc == 4, 'refused: internal (no filesystem of that name is mounted)';
like slurp("$d/fstab"), qr/easynas-mariadb-storage/, '...the bind line stays';
unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown) /m, '...nothing run';

# ---- refused: shape (nothing changes)
run("$d/mnt/pool/data");
my $before = slurp("$d/fstab");
my $drop = slurp("$d/dropin/easynas-storage.conf");
for my $bad ('/etc', '/mnt/pool/data', "$d/mnt", "$d/mnt/pool", "$d/mnt/pool/data/mariadb", "$d/mnt/../etc", "$d/mnt/pool/..",
             "$d/mnt/pool/.", "$d/mnt/pool/data/..", "$d/mnt/pool/data extra", "$d/mnt/pool/da ta",
             "$d/mnt/pool/data /etc none bind 0 0 #", "$d/mnt/pool/data\n/etc /x none bind 0 0", "$d/mnt/pool/data;reboot",
             "$d/mnt/pool/\$(id)", "$d/mnt/nosuch/vol", "$d/mnt/pool/nosuch", 'relative', 'Internal', '', '-n') {
  ($rc, $calls) = run($bad);
  ok $rc >= 1 && $rc <= 4, "refused: " . ($bad =~ s/\n/\\n/gr);
  unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown) /m, '...nothing run';
}
($rc) = run("$d/mnt/pool/data", 'extra');
is $rc, 2, 'refused: a second argument';
($rc) = run();
is $rc, 2, 'refused: no argument';
is slurp("$d/fstab"), $before, 'the bind line is as it was';
is slurp("$d/dropin/easynas-storage.conf"), $drop, '...and the drop-in';

# ---- refused: a volume others can change, a link (nothing changes)
mkdir "$d/mnt/pool/shared"; chmod 0777, "$d/mnt/pool/shared";
mkdir "$d/mnt/pool/group"; chmod 0775, "$d/mnt/pool/group";
symlink "$d/mnt/pool/data", "$d/mnt/pool/link";
mkdir "$d/mnt/pool/linked"; chmod 0755, "$d/mnt/pool/linked";
symlink "$d/elsewhere", "$d/mnt/pool/linked/mariadb";
mkdir "$d/mnt/pool/plain"; chmod 0755, "$d/mnt/pool/plain";
put("$d/mnt/pool/plain/mariadb", "a file\n");
for my $name (qw(shared group link linked plain)) {
  ($rc, $calls) = run("$d/mnt/pool/$name");
  is $rc, ($name =~ /^(?:shared|group|link)$/ ? 5 : 1), "a volume: $name, refused" . ($name =~ /^(?:shared|group|link)$/ ? ' (5: others can change it)' : '');
  unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown) /m, '...nothing run, nothing changed';
}
ok !-e "$d/elsewhere", 'nothing made through the link';
is slurp("$d/fstab"), $before, 'the bind line is as it was';
chmod 0777, "$d/mnt/pool";
($rc) = run("$d/mnt/pool/data2");
is $rc, 3, 'a filesystem others can write in: refused, and said so';
chmod 0755, "$d/mnt/pool";
is slurp("$d/fstab"), $before, '...and the bind line is as it was';

# ---- a failure after the change starts
put("$d/fail-mount", '');
$before = slurp("$d/fstab");
($rc, $calls) = run("$d/mnt/pool/data2");
is $rc, 1, 'a failed bind mount fails';
like slurp("$d/out"), qr{bind mount of \Q$d\E/mnt/pool/data2/mariadb on \Q$d\E/mysql failed: mount: it went wrong}, '...and says why';
is slurp("$d/fstab"), $before, '...the old bind line put back';
is slurp("$d/dropin/easynas-storage.conf"), "[Unit]\nRequiresMountsFor=$d/mysql\n", '...and the service still waits for it';
unlink "$d/fail-mount";

# MariaDB never run: the place the data is shown at isn't there yet
{
  local $ENV{EASYNAS_MARIADB_DATADIR} = "$d/never";
  put("$d/fstab", $base);
  ($rc, $calls) = run("$d/mnt/pool/data2");
  is $rc, 0, 'no data directory yet';
  ok -d "$d/never", '...it is made';
  like $calls, qr{^mount \Q$d\E/never$}m, '...and the volume shown there';
  put("$d/fstab", $before);
}


# ---- given a filesystem: a volume of their own there
put("$d/fstab", $base);
put("$d/fs-mounted", '');
($rc, $calls) = run('pool');
is $rc, 0, 'a filesystem';
like $calls, qr{^btrfs subvolume create \Q$d\E/mnt/pool/mariadb$}m, '...its volume made: pool/mariadb';
is((stat "$d/mnt/pool/mariadb")[2] & 07777, 0755, '...root\'s, 0755');
like $calls, qr{^btrfs subvolume create \Q$d\E/mnt/pool/mariadb\nchattr \+C \Q$d\E/mnt/pool/mariadb$}m, '...without copy-on-write, set while it is empty';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/pool/mariadb/mariadb \Q$d\E/mysql none bind,x-systemd\.requires-mounts-for=\Q$d\E/mnt/pool,}m, '...and the databases on it';
($rc, $calls) = run('pool');
is $rc, 0, 'the same again';
unlike $calls, qr/^btrfs /m, '...no new volume';
unlike $calls, qr/^chattr /m, '...and nothing set on the one there';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/pool/mariadb/mariadb }m, '...the same one';

# on that filesystem already, on a volume of the admin's: to their own
put("$d/fstab", $base . "$d/mnt/pool/data2/mariadb $d/mysql none bind 0 0 # easynas-mariadb-storage\n");
($rc, $calls) = run('pool');
is $rc, 0, 'on it already, on another volume';
unlike $calls, qr/^btrfs /m, '...their own is there already';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/pool/mariadb/mariadb }m, '...moved onto it';
# and back to a volume picked
($rc, $calls) = run("$d/mnt/pool/data2");
is $rc, 0, 'a volume picked';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/pool/data2/mariadb }m, '...moved there';
# the databases' own filesystem was unmounted under them: nothing to copy from
{
  my $was = slurp("$d/fstab");
  put("$d/mounted", ''); unlink "$d/fs-mounted";
  for my $to ("$d/mnt/pool/data", 'pool') {
    ($rc, $calls) = run($to);
    is $rc, 6, "their filesystem is not mounted: 6 ($to)";
    unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown|btrfs) /m, '...nothing run';
    is slurp("$d/fstab"), $was, '...the bind line stays';
  }
  unlink "$d/mounted"; put("$d/fs-mounted", '');
}
# a volume on a filesystem not mounted, or the system's
unlink "$d/fs-mounted";
($rc, $calls) = run("$d/mnt/pool/data");
is $rc, 4, 'a volume on a filesystem not mounted: 4';
unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown) /m, '...nothing run';
put("$d/fs-mounted", '');
($rc) = run("$d/mnt/ROOT/x");
is $rc, 2, 'a volume on the system disk: refused';

# a volume "mariadb" that others can write in is someone else's: mariadb-2
mkdir "$d/mnt/two"; chmod 0755, "$d/mnt/two";
mkdir "$d/mnt/two/mariadb"; chmod 0777, "$d/mnt/two/mariadb";
($rc, $calls) = run('two');
is $rc, 0, 'another filesystem';
like $calls, qr{^btrfs subvolume create \Q$d\E/mnt/two/mariadb-2$}m, '...where "mariadb" is someone else\'s: mariadb-2';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/two/mariadb-2/mariadb }m, '...moved there';
is((stat "$d/mnt/two/mariadb")[2] & 07777, 0777, '...the other one left alone');

# refused, nothing changed
$before = slurp("$d/fstab");
chmod 0775, "$d/mnt/two";
($rc, $calls) = run('two');
is $rc, 3, 'a filesystem others can write in: 3';
unlike $calls, qr/^(?:btrfs|systemctl|umount|mount|cp|chown) /m, '...nothing run';
chmod 0755, "$d/mnt/two";
unlink "$d/fs-mounted";
($rc, $calls) = run('two');
is $rc, 4, 'not mounted: 4';
unlike $calls, qr/^(?:btrfs|systemctl|umount|mount|cp|chown) /m, '...nothing run';
put("$d/fs-mounted", '');
for my $bad (qw(ROOT BOOT -x a.b nosuch)) {
  ($rc, $calls) = run($bad);
  ok $rc == 2 || $rc == 4, "refused: $bad";
  unlike $calls, qr/^(?:btrfs|systemctl|umount|mount|cp|chown) /m, '...nothing run';
}
mkdir "$d/mnt/three"; chmod 0755, "$d/mnt/three";
put("$d/fail-btrfs", '');
($rc, $calls) = run('three');
is $rc, 1, 'a volume that cannot be made: 1';
unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown) /m, '...nothing else run';
unlink "$d/fail-btrfs";
is slurp("$d/fstab"), $before, 'the bind line is as it was';

done_testing;
