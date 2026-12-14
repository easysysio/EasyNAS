#!/usr/bin/perl
# Tests for startup/fstab-nofail.pl: lines of data disks in /etc/fstab must not
# keep the NAS from starting. Run: prove -v t/fstab-nofail.t   (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp 'tempdir';
use FindBin;

my $script = "$FindBin::Bin/../startup/fstab-nofail.pl";
my $d = tempdir(CLEANUP => 1);
my $f = $ENV{EASYNAS_FSTAB} = "$d/fstab";
sub put   { open my $fh, '>', $f or die $!; print $fh $_[0]; close $fh }
sub slurp { open my $fh, '<', $f or die $!; local $/; return scalar <$fh> }
sub run   { return system($^X, $script) >> 8 }

my $rest = join '', map { "$_\n" }
  '# a comment about LABEL=data /mnt/data btrfs rw 0 0', 'LABEL=ROOT / btrfs defaults 0 0', 'LABEL=EFI /boot/efi vfat defaults 0 0',
  'LABEL=CONFIG /config ext4 defaults 0 2', '/config/easynas /etc/easynas none bind,x-systemd.requires-mounts-for=/config 0 0',
  'LABEL=swap swap swap defaults 0 0', '/dev/sdx1 /mnt/usb ext4 defaults 0 0', '/a /b none bind 0 0', '';
put($rest);
my $inode = (stat $f)[1];
is run(), 0, 'nothing of ours in it';
is slurp(), $rest, '...left as it is';
is +(stat $f)[1], $inode, '...and not written again';

my $o = 'nofail,x-systemd.before=local-fs.target';
put($rest . <<'EOF');
LABEL=data /mnt/data btrfs rw,compress=zstd,ssd 0 0
UUID=11111111-2222-3333-4444-555555555555 /mnt/old btrfs defaults 0 0
LABEL=nofail	/mnt/nofail	btrfs	ro	0 0
/mnt/data/db/mariadb /var/lib/mysql none bind,x-systemd.requires-mounts-for=/mnt/data 0 0 # easynas-mariadb-storage
/mnt/data/ct/lxc /var/lib/lxc none bind,x-systemd.requires-mounts-for=/mnt/data 0 0 # easynas-lxc-storage
LABEL=last /mnt/last btrfs rw 0 0
EOF
chmod 0644, $f;
is run(), 0, 'the lines older releases wrote';
my $want = $rest . <<"EOF";
LABEL=data /mnt/data btrfs rw,compress=zstd,ssd,$o,x-systemd.device-bound=no 0 0
UUID=11111111-2222-3333-4444-555555555555 /mnt/old btrfs defaults,$o,x-systemd.device-bound=no 0 0
LABEL=nofail	/mnt/nofail	btrfs	ro,$o,x-systemd.device-bound=no	0 0
/mnt/data/db/mariadb /var/lib/mysql none bind,x-systemd.requires-mounts-for=/mnt/data,$o 0 0 # easynas-mariadb-storage
/mnt/data/ct/lxc /var/lib/lxc none bind,x-systemd.requires-mounts-for=/mnt/data,$o 0 0 # easynas-lxc-storage
LABEL=last /mnt/last btrfs rw,$o,x-systemd.device-bound=no 0 0
EOF
is slurp(), $want, 'go on without the pools and what is on them; every other line as it was';
is +(stat $f)[2] & 0777, 0644, '...readable as before';
ok !-e "$f.easynas-new", '...nothing left behind';
$inode = (stat $f)[1];
is run(), 0, 'again';
is slurp(), $want, '...nothing twice';
is +(stat $f)[1], $inode, '...nothing written';

# Only what is missing is added; what the pages and scripts write has it all.
put("LABEL=a /mnt/a btrfs rw,nofail 0 0\n");
run();
is slurp(), "LABEL=a /mnt/a btrfs rw,nofail,x-systemd.before=local-fs.target,x-systemd.device-bound=no 0 0\n", 'one that has some of it';
my $src = do { open my $fh, '<', "$FindBin::Bin/../lib/EasyNAS/Controller/filesystem.pm" or die $!; local $/; <$fh> };
like $src, qr/btrfs \$optstr,\Q$o\E,x-systemd\.device-bound=no 0 0/, 'the File System page writes the same';
for my $s (qw(mariadb-storage.sh lxc-helper.sh)) {
  my $t = do { open my $fh, '<', "$FindBin::Bin/../startup/$s" or die $!; local $/; <$fh> };
  like $t, qr/'%s %s none bind,x-systemd\.requires-mounts-for=%s,\Q$o\E 0 0 %s\\n'/, "$s too";
}
unlink $f;
is run(), 0, 'no fstab: no complaint';
done_testing;
