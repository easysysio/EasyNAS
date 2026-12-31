#!/usr/bin/perl
# Who may open a volume (easynas-root vol access), with the real setfacl,
# getfacl and find on a real file system: what the list says, that new files
# and folders get it whatever made them, that what was there gets it too, and
# that the file manager sees it. Skipped where there are no POSIX ACLs or no
# account in the NAS's range (a Mac).
#
# Run: prove -v t/volume-access.t      (core Perl; the "acl" package)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;

my %prog;
for my $p (qw(setfacl getfacl find chown sh)) { ($prog{$p}) = grep { -x } map { "$_/$p" } split /:/, $ENV{PATH} }
plan skip_all => 'needs setfacl and getfacl' unless $prog{setfacl} && $prog{getfacl};
my ($me, $uid) = (getpwuid($>))[0, 2];
plan skip_all => 'needs to run as a NAS-range account' unless $uid >= 1000 && $uid <= 60000 && $me ne 'easynas';

my $d = tempdir(CLEANUP => 1);
my $helper = "$FindBin::Bin/../startup/easynas-root";
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
mkdir "$d/$_" or die for qw(bin root root/mnt root/mnt/data);
my $v = "$d/root/mnt/data/projects";
mkdir $v or die;
symlink($prog{$_}, "$d/bin/$_") for keys %prog;
# systemd-run: what it would run, at once
put("$d/bin/systemd-run", "#!/bin/sh\nwhile [ \"\$1\" != -- ]; do shift; done\nshift\nexec \"\$@\"\n");
put("$d/systemctl", "#!/bin/sh\nexit 0\n");
chmod 0755, "$d/bin/systemd-run", "$d/systemctl";
@ENV{qw(EASYNAS_ROOT_PREFIX EASYNAS_BIN_DIR EASYNAS_SYSTEMCTL EASYNAS_ADDONS_DIR)} = ("$d/root", "$d/bin", "$d/systemctl", $d);
plan skip_all => 'no POSIX ACLs on this file system' if system("setfacl -m u:$uid:rwx '$v' 2>/dev/null") != 0;
system('setfacl', '-b', $v);

sub helper { open(my $p, '-|', $^X, $helper, @_) or die; local $/; my $o = <$p> // ''; close $p; return ($? >> 8, $o) }
sub acl { my ($f, @o) = @_; open(my $p, '-|', $prog{getfacl}, '-n', '-p', '-c', '-E', @o, '--', $f) or die; my @l = grep { /\S/ } <$p>; close $p; chomp @l; return join ' ', sort @l }

mkdir "$v/old" or die; mkdir "$v/.easynas" or die;
put("$v/old/letter.txt", "x"); put("$v/old/run.sh", "x"); put("$d/outside", "x");
chmod 0755, "$v/old/run.sh"; chmod 0600, "$v/old/letter.txt"; chmod 0755, "$v/.easynas"; chmod 0600, "$d/outside";
symlink("$d/outside", "$v/old/link");

my ($rc, $out) = helper(qw(vol access data projects), "user:$me:ro");
is $rc, 0, 'a list is set';
($rc, $out) = helper(qw(vol access data projects));
like $out, qr/\Alist\nuser $me r[ow]\n\z/, '...and read back: a list, of this one account';
is acl($v, '-a'), "group::--- mask::rwx other::--- user:$uid:r-x user::rwx", 'the volume: only who is listed';
is acl($v, '-d'), "group::--- mask::rwx other::--- user:$uid:r-x user::rwx", '...for what will be made in it too';
is acl("$v/old", '-a'), "group::--- mask::rwx other::--- user:$uid:r-x user::rwx", 'a folder that was there';
is acl("$v/old", '-d'), acl($v, '-d'), '...passes it on';
is acl("$v/old/letter.txt"), "group::--- mask::rw- other::--- user:$uid:r-- user::rw-", '...a file in it';
is acl("$v/old/run.sh"), "group::--- mask::rwx other::--- user:$uid:r-x user::rwx", '...a program stays one';
is $rc, 0, '...by the NAS\'s root, who owns them now (here the test\'s own account)';
is acl("$v/.easynas"), 'group::r-x other::r-x user::rwx', 'EasyNAS\'s own directory is left alone';
is sprintf('%o', (stat "$d/outside")[2] & 07777), '600', '...and so is what a link points to';

helper(qw(vol access data projects), "user:$me:rw");
{ my $old = umask 077; put("$v/new.txt", 'x'); mkdir "$v/newdir"; umask $old; }
is acl("$v/new.txt"), "group::--- mask::rw- other::--- user:$uid:rwx user::rw-", 'a new file: whoever may write in the folder may write in it, whatever the umask';
is acl("$v/newdir", '-d'), acl($v, '-d'), '...a new folder passes the list on';

# The File Manager: what is copied or moved in from another folder gets the list
# too, as if it had been made here.
{
  my $p = "$d/root/mnt/data/plain";
  mkdir $p; mkdir "$p/box"; put("$p/$_", 'x') for qw(letter.txt run.sh box/in.txt);
  chmod 0600, "$p/letter.txt", "$p/box/in.txt"; chmod 0755, "$p/run.sh"; chmod 0700, "$p/box";
  symlink("$d/outside", "$p/box/link");
  my $files = sub { open(my $h, '-|', $^X, "$FindBin::Bin/../lib/EasyNAS/files-helper.pl", "$d/root/mnt", @_) or die; local $/; my $o = <$h>; close $h; return $o };
  like $files->('copy', 'data/projects', 'data/plain/letter.txt'), qr/"ok":1/, 'a private file copied into it';
  is acl("$v/letter.txt"), acl("$v/new.txt"), '...is open to who is listed';
  is sprintf('%o', (stat "$p/letter.txt")[2] & 07777), '600', '...the one it was copied from is as it was';
  like $files->('move', 'data/projects', 'data/plain/run.sh', 'data/plain/box'), qr/"ok":1/, 'a program and a folder moved into it';
  is acl("$v/run.sh"), "group::--- mask::rwx other::--- user:$uid:rwx user::rwx", '...a program stays one';
  is acl("$v/box"), acl("$v/newdir"), '...the folder';
  is acl("$v/box", '-d'), acl($v, '-d'), '...which passes it on';
  is acl("$v/box/in.txt"), acl("$v/new.txt"), '...and what is in it';
  is sprintf('%o', (stat "$d/outside")[2] & 07777), '600', '...not what a link in it points to';
}

# The Volumes page's owner and permissions take its place.
my $group = getgrgid((split ' ', $()[0]);
($rc) = helper(qw(vol owner data projects), $me, $group, '750');
is $rc, 0, 'an owner and a mode instead';
is acl($v), 'group::r-x other::--- user::rwx', '...the list is gone';
done_testing;
