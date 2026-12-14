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
for my $tool (qw(systemctl umount mount cp chown mariadb-install-db mysql_install_db)) {
  put("$d/bin/$tool", "#!/bin/sh\necho \"$tool \$*\" >> $d/calls\n[ -e $d/fail-$tool ] && exit 1\nexit 0\n");
}
put("$d/bin/mountpoint", "#!/bin/sh\necho \"mountpoint \$*\" >> $d/calls\n[ -e $d/mounted ]\n");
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

sub run { unlink "$d/calls"; system('/bin/sh', $script, @_); my $rc = $? >> 8; return ($rc, slurp("$d/calls") // '') }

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
like $calls, qr/^systemctl start mariadb\.service$/m, 'and is started';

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

# ---- no way back to the system disk
($rc, $calls) = run('internal');
is $rc, 2, 'refused: internal';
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
  ok $rc == 1 || $rc == 2, "refused: " . ($bad =~ s/\n/\\n/gr);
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
  is $rc, 1, "a volume: $name, refused";
  unlike $calls, qr/^(?:systemctl|umount|mount|cp|chown) /m, '...nothing run, nothing changed';
}
ok !-e "$d/elsewhere", 'nothing made through the link';
is slurp("$d/fstab"), $before, 'the bind line is as it was';
chmod 0777, "$d/mnt/pool";
($rc) = run("$d/mnt/pool/data2");
is $rc, 1, 'a filesystem others can write in: refused';
chmod 0755, "$d/mnt/pool";
is slurp("$d/fstab"), $before, '...and the bind line is as it was';

# ---- a failure after the change starts
put("$d/fail-mount", '');
($rc, $calls) = run("$d/mnt/pool/data2");
is $rc, 1, 'a failed bind mount fails';
unlink "$d/fail-mount";

done_testing;
