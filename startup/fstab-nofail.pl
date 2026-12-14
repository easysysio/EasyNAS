#!/usr/bin/perl
#========================================================================
# fstab-nofail.pl -- let the NAS start when a data disk is missing.
#
# A line in /etc/fstab without "nofail" is one the system can't start without:
# with a disk of a pool dead or unplugged, systemd stopped in its emergency
# mode, with no web interface to see why. This adds to the lines of the pools
# (/mnt/<name>) and of what is kept on them (the marked bind lines of
# mariadb-storage.sh and lxc-helper.sh), as the pages write them now:
#
#   nofail                             go on without it
#   x-systemd.before=local-fs.target   but wait for it first, as before: a
#                                      "nofail" mount is otherwise not waited
#                                      for, and a service could start too early
#   x-systemd.device-bound=no          (pools) stay mounted when one disk of it
#                                      goes; mounting one without a missing
#                                      disk isn't undone by systemd either
#
# firstboot.sh runs it, at each start and after an update. It changes nothing
# when the lines have it all. Runs as root.
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
use strict;
use warnings;

my $FSTAB = $ENV{EASYNAS_FSTAB} // '/etc/fstab';      # t/fstab-nofail.t
my @OPTS  = ('nofail', 'x-systemd.before=local-fs.target');
my @POOL  = (@OPTS, 'x-systemd.device-bound=no');

open(my $in, '<', $FSTAB) or exit 0;
my @lines = <$in>;
my @st = stat($in);
close $in;

my $changed = 0;
for my $l (@lines) {
  my ($head, $opts, $tail, @want);
  if ($l =~ m{^((?:LABEL|UUID)=\S+\s+/mnt/[A-Za-z0-9_-]+\s+btrfs\s+)(\S+)(.*)$}s) { ($head, $opts, $tail, @want) = ($1, $2, $3, @POOL) }
  elsif ($l =~ m{^(/\S+\s+/\S+\s+none\s+)(bind\S*)(.*# easynas-(?:mariadb|lxc)-storage\s*)$}s) { ($head, $opts, $tail, @want) = ($1, $2, $3, @OPTS) }
  else { next }
  my %has = map { $_ => 1 } split /,/, $opts;
  my @add = grep { !$has{$_} } @want or next;
  $l = $head . join(',', $opts, @add) . $tail;
  $changed = 1;
}
exit 0 unless $changed;

# In one step, so a power cut can't leave half a file.
my $new = "$FSTAB.easynas-new";
unlink $new;
open(my $out, '>', $new) or die "fstab-nofail: $new: $!\n";
print $out @lines;
close $out or do { my $e = $!; unlink $new; die "fstab-nofail: $new: $e\n" };
chmod $st[2] & 07777, $new;
rename($new, $FSTAB) or die "fstab-nofail: $FSTAB: $!\n";
exit 0;
