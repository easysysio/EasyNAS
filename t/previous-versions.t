#!/usr/bin/perl
# Samba shares show a volume's scheduled snapshots to Windows as Previous
# Versions: easynas.pm's samba_shadow_lines and samba_previous_versions, as
# they are there (taken out of it, so no other module is needed), and what
# the Samba page writes for a share.
#
# Run: prove -v t/previous-versions.t      (core Perl)
use strict;
use warnings;
use Test::More;
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
sub slurp { open(my $fh, '<', $_[0]) or die "$_[0]: $!"; local $/; return scalar <$fh> }
my $module = slurp("$root/lib/EasyNAS/Controller/easynas.pm");
for my $f (qw(samba_shadow_lines samba_previous_versions)) {
  my ($src) = $module =~ /^(sub $f\n\{\n.*?^\}\n)/ms or die "no $f in easynas.pm";
  eval "package PV; $src; 1" or die $@;
}

is PV::samba_shadow_lines('/mnt/data/docs'),
  "shadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\ndfree command = /easynas/startup/samba-dfree\n",
  'the snapshots of /mnt/data/docs, where easynas-root snap keeps them';

my $global = "[global]\n   workgroup = WORKGROUP\n";
my $recycled = "#### docs ####\n[docs]\npath = /mnt/data/docs\nread only = no\nvfs object = recycle\n"
             . "recycle:repository = recycle\ncomment = docs\n";
my $plain = "#### music ####\n[music]\npath = /mnt/data/docs\nguest ok = yes\ncomment = music\n";
my $other = "#### films ####\n[films]\npath = /mnt/data/docs2\ncomment = films\n";
my $conf = $global . $recycled . $other . $plain;
my $new = PV::samba_previous_versions($conf, '/mnt/data/docs');
is $new, $global
  . "#### docs ####\n[docs]\npath = /mnt/data/docs\nread only = no\nvfs objects = shadow_copy2 recycle\n"
  . "recycle:repository = recycle\nshadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\ndfree command = /easynas/startup/samba-dfree\ncomment = docs\n"
  . $other
  . "#### music ####\n[music]\npath = /mnt/data/docs\nguest ok = yes\nvfs objects = shadow_copy2\n"
  . "shadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\ndfree command = /easynas/startup/samba-dfree\ncomment = music\n",
  'every share of the volume gets them, with recycle kept; another volume\'s share (docs2) is left alone';
is PV::samba_previous_versions($new, '/mnt/data/docs'), $new, '...and once only';
my $v220 = "#### docs ####\n[docs]\npath = /mnt/data/docs\nvfs objects = shadow_copy2\n"
         . "shadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\ncomment = docs\n";
is PV::samba_previous_versions($v220, '/mnt/data/docs'),
  "#### docs ####\n[docs]\npath = /mnt/data/docs\nvfs objects = shadow_copy2\n"
  . "shadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\n"
  . "dfree command = /easynas/startup/samba-dfree\ncomment = docs\n",
  'a share with Previous Versions but not its size: only the size line is added';
is PV::samba_previous_versions($global, '/mnt/data/docs'), $global, 'no share of it: nothing changes';
is PV::samba_previous_versions(undef, '/mnt/data/docs'), undef, 'no smb.conf: none';

# The Samba page writes them in every share it saves.
my $samba = slurp("$root/lib/EasyNAS/Controller/samba.pm");
{
  my ($src) = $samba =~ /^(sub share_section \{\n.*?^\}\n)/ms or die 'no share_section in samba.pm';
  eval "package PV; $src; 1" or die $@;
}
my $lines = "shadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\n"
          . "dfree command = /easynas/startup/samba-dfree\n";
is PV::share_section('docs', '/mnt/data/docs', 'yes', 'no', 'no', 1, 'staff'),
  "#### docs ####\n[docs]\npath = /mnt/data/docs\nbrowsable = yes\nguest ok = no\nread only = no\n"
  . "force group = staff\nvalid users = \@staff\nwrite list = \@staff\nvfs objects = shadow_copy2 recycle\n$lines"
  . "recycle:repository = recycle\nrecycle:touch = Yes\nrecycle:keeptree = Yes\nrecycle:exclude_dir = recycle\ncomment = docs\n",
  'a share: Previous Versions, its size, its recycle bin';
is PV::share_section('docs', '/mnt/data/docs', 'yes', 'no', 'no', 1, 'staff', 1),
  "#### docs ####\n[docs]\npath = /mnt/data/docs\nbrowsable = yes\nguest ok = no\nread only = no\n"
  . "force group = staff\nvalid users = \@staff\nwrite list = \@staff\nvfs objects = catia fruit streams_xattr shadow_copy2\n$lines"
  . "fruit:time machine = yes\ncomment = docs\n",
  'a Time Machine share: the Apple modules first, Time Machine on, and no recycle bin';
like $samba, qr{fruit:time machine\\s\*=\\s\*yes}, '...which the Samba page reads back when the share is edited';
like $samba, qr/"shadow_copy2"/, 'the Samba page: shadow_copy2 in each share';
like $samba, qr/samba_shadow_lines\(\$path\)/, '...with the lines for its volume';
like $samba, qr{vfs objects\?\\s\*=\.\*\\brecycle\\b}, '...and it reads recycle back from either form';

done_testing;
