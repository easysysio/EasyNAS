#!/usr/bin/perl
# startup/samba-dfree: the size and free space Samba gives Windows for a
# share -- its volume's limit, when easynas-root sizes wrote one.
#
# Run: prove -v t/samba-dfree.t      (core Perl)
use strict;
use warnings;
use Test::More;
use Cwd qw(abs_path getcwd);
use File::Basename qw(dirname);
use File::Temp qw(tempdir);

my $script = abs_path(dirname(__FILE__) . '/../startup/samba-dfree');
my $d = abs_path(tempdir(CLEANUP => 1));
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }

my $r = "$d/root";
mkdir $_ for $r, "$r/mnt", "$r/mnt/data", "$r/mnt/data/vol", "$r/mnt/data/vol/sub", "$r/mnt/data/other",
             "$r/run", "$r/run/easynas", "$r/run/easynas/sizes", "$r/run/easynas/sizes/data", "$d/bin";
# The file system: 40 GB, 26 GB free (in 1024-byte blocks).
put("$d/bin/df", "#!/bin/sh\n[ -e $d/df-fail ] && exit 1\n"
               . "echo 'Filesystem 1024-blocks Used Available Capacity Mounted on'\n"
               . "echo '/dev/sdb 41943040 14680064 27262976 35% /mnt/data'\n");
chmod 0755, "$d/bin/df";
$ENV{EASYNAS_ROOT_PREFIX} = $r;
$ENV{EASYNAS_BIN_DIR}     = "$d/bin";

my $home = getcwd();
sub dfree {
  my ($dir, @arg) = @_;
  chdir $dir or die "$dir: $!";
  # (-T: smbd runs it with the user's effective uid and root's real one, and
  # Perl checks it as it does then)
  my $out = `$^X -T $script @arg`;
  my $rc = $? >> 8;
  chdir $home;
  return ($out, $rc);
}

my ($out, $rc) = dfree("$r/mnt/data/other", '.');
is $out, "41943040 27262976 1024\n", 'no limit: the file system\'s size and free space';

put("$r/run/easynas/sizes/data/vol", "1073741824 524288\n");
($out) = dfree("$r/mnt/data/vol", '.');
is $out, "1048576 1048064 1024\n", 'a 1 GB limit, 512 KB held: 1 GB, and what is left of it';
($out) = dfree("$r/mnt/data/vol", 'sub');
is $out, "1048576 1048064 1024\n", '...in a folder of the share too';
($out) = dfree("$r/mnt/data/vol/sub", '.');
is $out, "1048576 1048064 1024\n", '...and from inside it';

put("$r/run/easynas/sizes/data/vol", "107374182400 0\n");
($out) = dfree("$r/mnt/data/vol", '.');
is $out, "104857600 27262976 1024\n", 'a limit above what the file system has free: no more free than that';

put("$r/run/easynas/sizes/data/vol", "1073741824 2147483648\n");
($out) = dfree("$r/mnt/data/vol", '.');
is $out, "1048576 0 1024\n", 'more held than the limit: nothing free';

put("$r/run/easynas/sizes/data/vol", "junk\n");
($out) = dfree("$r/mnt/data/vol", '.');
is $out, "41943040 27262976 1024\n", 'a file it can\'t read: the file system\'s';

put("$d/df-fail", '');
($out, $rc) = dfree("$r/mnt/data/vol", '.');
is $out, '', 'df failing: nothing (Samba then asks the file system itself)';
isnt $rc, 0, '...and a failure';

done_testing;
