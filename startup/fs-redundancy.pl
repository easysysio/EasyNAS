#!/usr/bin/perl
#========================================================================
# fs-redundancy.pl -- give a file system that lost a disk its second copies
# back, take a disk out of one, and balance one. The root helper (easynas-root
# fs replace|restore|device-remove|balance|convert) runs it in a unit of its own; what it and
# btrfs say goes to balance.log.
#
#   fs-redundancy.pl replace <device | devid> <new device> <mount point>
#       btrfs replace: rebuild what was on the old disk, from the disk itself
#       or the other copies, on the new one. A disk that is gone has no device
#       name, so it is named by its number in the file system (devid). Returns
#       when btrfs has accepted the disks (1 when it didn't: the new one is
#       smaller, say) and goes on in the background.
#   fs-redundancy.pl restore <mount point>
#       For a disk that came back after the file system was in use without it:
#       a scrub gives it what it missed. Goes on in the background too. The
#       error counts of the disks start from 0 again when all was repaired:
#       those were its old copies.
#   fs-redundancy.pl remove <device | missing> <mount point>
#       btrfs device remove: move what is on the disk to the others, and let it
#       go. btrfs says nothing until it is done, which can take hours: what it
#       refuses at once (too few disks) is 1, and else this goes on in the
#       background, with a notice for the administrator at the end.
#       /run/easynas-remove-<uuid> says meanwhile, for the pages (easynas.pm,
#       fs_removing): this process, the disk, and the bytes that were on it.
#   fs-redundancy.pl balance start|resume <mount point>
#   fs-redundancy.pl balance convert <mount point> <btrfs's options>...
#       btrfs balance: the same way, 1 when btrfs refuses it, and a notice at
#       the end, unless it was paused or stopped. (One that goes on by itself
#       after a restart has none.)
#   fs-redundancy.pl due
#       At each start (easynas-restore.service): first mount what an old copy
#       of one of its disks (one that was replaced, and is connected again)
#       kept from being mounted, with a notice. Then restore, one after another,
#       the mounted file systems whose missing disk is back, as "restore" does,
#       and wait for it. One with a disk missing still waits for the button.
#
# replace, restore and due end with the conversion btrfs doesn't do by itself: what was written
# while too few disks were there has a single copy, and stays so, also on a
# complete RAID 1. Those parts only are converted ("soft").
#
# /etc/easynas/checks/<uuid>.degraded, made by the root helper when it mounts a
# file system without a disk, is removed when all is done.
#
# /run/easynas-redundancy-<uuid> holds the number of the process while it works,
# also between the steps, when btrfs itself has nothing to show: the pages
# don't offer to start it again then (easynas.pm, fs_restoring).
#
# Runs as root. This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
use strict;
use warnings;
use POSIX ();
use IO::Select;

$ENV{PATH} = '/usr/sbin:/usr/bin:/sbin:/bin' unless defined $ENV{EASYNAS_BIN_DIR};
$ENV{LC_ALL} = 'C';        # btrfs's words are read below

# t/fs-redundancy.t points these elsewhere, and doesn't wait.
my $BIN    = defined $ENV{EASYNAS_BIN_DIR} ? "$ENV{EASYNAS_BIN_DIR}/" : '';
my $PREFIX = $ENV{EASYNAS_ROOT_PREFIX} // '';
my $DIR    = "$PREFIX/etc/easynas/checks";
my $WAIT   = $ENV{EASYNAS_WAIT} // 5;
my $GRACE  = $ENV{EASYNAS_GRACE} // 3;    # seconds for btrfs to refuse a removal
my $CHECK  = defined $ENV{EASYNAS_BIN_DIR} ? "${BIN}fs-check" : '/easynas/startup/fs-check.pl';
my $ROOT   = defined $ENV{EASYNAS_BIN_DIR} ? "${BIN}easynas-root" : '/easynas/startup/easynas-root';
my $NOTIFY = defined $ENV{EASYNAS_BIN_DIR} ? "${BIN}notify" : '/easynas/startup/notify.pl';

$| = 1;
sub say_log { print scalar(localtime), " redundancy: @_\n" }
sub usage   { print STDERR "usage: fs-redundancy.pl replace <device|devid> <new device> <mount point> | restore <mount point> | remove <device|missing> <mount point> | balance start|resume|convert <mount point> [<option>...] | due\n"; exit 2 }
sub btrfs   { no warnings 'exec'; return system({ "${BIN}btrfs" } 'btrfs', @_) >> 8 }
sub output {
  my $pid = open(my $fh, '-|') // return wantarray ? ('', 1) : '';
  if (!$pid) { open(STDERR, '>&', \*STDOUT); no warnings 'exec'; exec { "${BIN}btrfs" } 'btrfs', @_; POSIX::_exit(127) }
  local $/;
  my $s = <$fh>;
  close $fh;
  return wantarray ? ($s // '', $? >> 8 || ($? ? 1 : 0)) : $s // '';
}

sub uuid_of { my ($mp) = @_; return (output('filesystem', 'show', $mp) =~ /uuid:\s*([0-9a-f-]{36})/)[0] }

# The rest runs on after this program has said yes (Type=forking), and after
# the note that it works is there.
my $RUN;
sub go_on {
  my ($uuid) = @_;
  my $f = defined $uuid ? "$PREFIX/run/easynas-redundancy-$uuid" : undef;
  pipe(my $r, my $w) or die "fs-redundancy: pipe: $!\n";
  my $pid = fork() // die "fs-redundancy: fork: $!\n";
  if ($pid) {
    if (defined $f) { unlink $f; if (open(my $n, '>', $f)) { print $n "$pid\n"; close $n } }
    POSIX::_exit(0);
  }
  close $w;
  <$r>;
  $RUN = $f;
  POSIX::setsid();
  open(STDIN, '<', '/dev/null');
}

END { unlink $RUN if defined $RUN }

# "Data, RAID1: ..." and "Data, single: ..." together: some of it was written
# without the disk. Convert to the one that has the most copies.
my %RANK; { my $n = 0; $RANK{$_} = ++$n for qw(single raid0 dup raid1 raid5 raid10 raid6 raid1c3 raid1c4) }
sub convert_rest {
  my ($mp) = @_;
  my %have;
  for (split /\n/, output('filesystem', 'df', $mp)) { $have{$1}{lc $2} = 1 if /^(Data|System|Metadata), (\w+):/ }
  my @args;
  for (['Data', '-dconvert'], ['Metadata', '-mconvert']) {      # -m takes System along
    my ($type, $opt) = @$_;
    my %p = %{$have{$type} // {}};
    my @p = sort { $RANK{$b} <=> $RANK{$a} } grep { $RANK{$_} } keys %p or next;
    push @args, "$opt=$p[0],soft" if @p > 1 || ($type eq 'Metadata' && grep { $_ ne $p[0] } keys %{$have{System} // {}});
  }
  if (!@args) { say_log("$mp: every part has its copies"); return 1 }
  say_log("$mp: balance @args");
  my ($said, $rc) = output('balance', 'start', @args, $mp);
  $said =~ s/\s+/ /g;
  # (Paused or stopped by someone, btrfs says 0 too.)
  my $done = $rc == 0 && $said !~ /(?:paused|cancell?ed) by user/i;
  say_log("$mp: " . ($done ? 'every part has its copies' : "the balance did not finish (btrfs: $rc): $said"));
  return $done;
}

sub all_there {   # no disk of it missing?
  my ($uuid) = @_;
  for my $f (glob("$PREFIX/sys/fs/btrfs/$uuid/devinfo/*/missing")) {
    open(my $fh, '<', $f) or next;
    my $m = <$fh> // 0;
    close $fh;
    return 0 if $m =~ /^1/;
  }
  return 1;
}

my ($cmd, @a) = @ARGV;
$cmd //= '';

# 1 when all of it has its copies again.
sub finish {
  my ($mp, $uuid, $restore) = @_;
  if (defined $uuid && !all_there($uuid)) { say_log("$mp: a disk is missing still"); return 0 }
  convert_rest($mp) or return 0;
  # A disk that came back gave errors for what it had missed, as the check
  # found and repaired them: they don't mean it is failing. Counted from now.
  if ($restore) { btrfs('device', 'stats', '-z', $mp) == 0 and say_log("$mp: its disks' error counts start again from 0") }
  unlink "$DIR/$uuid.degraded" if defined $uuid;
  return 1;
}

# A check gives the disk that came back what it missed; then as above.
sub restore {
  my ($mp, $uuid) = @_;
  { no warnings 'exec'; system({ $CHECK } $CHECK, 'run', $mp) == 0 or do { say_log("$mp: the check did not finish"); return 0 } }
  return finish($mp, $uuid, 1);
}

# Where a file system is mounted, by its uuid: /mnt/<its label>.
sub mount_of {
  my ($uuid) = @_;
  my ($label) = output('filesystem', 'show', $uuid) =~ /Label:\s*'([A-Za-z0-9_-]+)'/ or return;
  my $mp = "/mnt/$label";
  open(my $fh, '<', "$PREFIX/proc/mounts") or return;
  my $is = grep { my @f = split ' '; @f > 2 && $f[1] eq "$PREFIX$mp" && $f[2] eq 'btrfs' } <$fh>;
  close $fh;
  return $is ? "$PREFIX$mp" : undef;
}

sub busy {   # at work on it already?
  my ($uuid) = @_;
  open(my $fh, '<', "$PREFIX/run/easynas-redundancy-$uuid") or return 0;
  my ($pid) = (<$fh> // '') =~ /^(\d+)$/;
  close $fh;
  return defined $pid && kill(0, $pid);
}

# btrfs <args>, watched to its end: what it refuses at once ends this program
# with 1, for the page to say; else this program has said yes (0) and goes on
# in the background. Then: its status, what it said, and whether the page was
# still waiting. $begin runs before it.
sub watched {
  my ($begin, @args) = @_;
  pipe(my $r, my $w) or die "fs-redundancy: pipe: $!\n";
  my $pid = fork() // die "fs-redundancy: fork: $!\n";
  if ($pid) { close $w; POSIX::_exit((<$r> // '') =~ /^ok/ ? 0 : 1) }

  close $r;
  POSIX::setsid();
  open(STDIN, '<', '/dev/null');
  $begin->() if $begin;
  my $btrfs = open(my $out, '-|') // die "fs-redundancy: fork: $!\n";
  if (!$btrfs) { open(STDERR, '>&', \*STDOUT); no warnings 'exec'; exec { "${BIN}btrfs" } 'btrfs', @args; POSIX::_exit(127) }
  my ($said, $until, $sel) = ('', time + $GRACE, IO::Select->new($out));
  my $answer = sub { return unless defined $w; { local $SIG{PIPE} = 'IGNORE'; print $w "$_[0]\n"; close $w } undef $w };
  while (1) {
    if (defined $w) {
      my $left = $until - time;
      if ($left <= 0 || !$sel->can_read($left)) { $answer->('ok'); next }
    }
    last unless sysread($out, $said, 4096, length $said);
  }
  close $out;
  my $rc = $? >> 8 || ($? ? 1 : 0);
  $said =~ s/\s+/ /g; $said =~ s/^ | $//g;
  my $waiting = defined $w;
  $answer->($rc == 0 ? 'ok' : 'no');
  return ($rc, $said, $waiting);
}
sub label_of { my ($show, $mp) = @_; return $show =~ /Label:\s*'([^']+)'/ ? $1 : $mp }

# Take a disk out: 0 when it is out.
sub remove {
  my ($dev, $mp) = @_;
  my $show = output('filesystem', 'show', '--raw', $mp);
  my ($uuid) = $show =~ /uuid:\s*([0-9a-f-]{36})/;
  my ($used) = $show =~ /\bused\s+(\d+)\s+path\s+\Q$dev\E\s*$/m;
  my $label  = label_of($show, $mp);
  my ($rc, $said, $waiting) = watched(sub {
    return unless defined $uuid;
    my $f = "$PREFIX/run/easynas-remove-$uuid";
    unlink $f;
    if (open(my $n, '>', $f)) { print $n "$$ $dev ", $used // 0, "\n"; close $n; chmod 0644, $f; $RUN = $f }
  }, 'device', 'remove', $dev, $mp);
  my $name = $dev eq 'missing' ? 'The missing disk' : $dev =~ s{^/dev/}{}r;
  if ($rc == 0) {
    say_log("$mp: $dev is removed");
    notify('message', "fs.remove.$uuid", "$name was removed from $label",
           $dev eq 'missing' ? 'Its data is on the other disks again.' : 'Its data is on the other disks. The disk is free now.') if defined $uuid;
    return 0;
  }
  say_log("$mp: $dev is not removed (btrfs: $rc): $said");
  return 1 if $waiting || $said =~ /cancel/i;             # the page says so; someone stopped it
  notify('alert', "fs.remove.$uuid", "$name could not be removed from $label",
         ($dev eq 'missing' ? '' : "It is still part of the file system, so don't unplug it. ") . 'The other disks may not have room for its data.'
         . ($said ne '' ? " btrfs: $said" : '')) if defined $uuid;
  return 1;
}

# Balance it, go on with a paused balance, or convert it (what btrfs is given).
sub balance {
  my ($what, $mp, @how) = @_;
  my $show = output('filesystem', 'show', '--raw', $mp);
  my ($uuid) = $show =~ /uuid:\s*([0-9a-f-]{36})/;
  my $label  = label_of($show, $mp);
  my ($rc, $said, $waiting) = watched(undef, 'balance', $what eq 'resume' ? 'resume' : 'start', @how, $mp);
  say_log("$mp: $what: " . ($rc == 0 ? 'ended' : "did not finish (btrfs: $rc)") . ($said ne '' ? ": $said" : ''));
  return 0 if $said =~ /(?:paused|cancell?ed) by user/i;  # (btrfs says 0 then)
  my $title = $what eq 'convert' ? "The RAID conversion of $label" : "The balance of $label";
  if ($rc == 0) {
    notify('message', "fs.balance.$uuid", "$title finished",
           $what eq 'convert' ? '' : 'Its data is spread over all its disks.') if defined $uuid;
    return 0;
  }
  return 1 if $waiting;
  notify('alert', "fs.balance.$uuid", "$title did not finish",
         'The file system works as before. There may not be enough free space on its disks.' . ($said ne '' ? " btrfs: $said" : '')) if defined $uuid;
  return 1;
}
sub notify { no warnings 'exec'; system({ $NOTIFY } $NOTIFY, 'add', @_) == 0 or say_log("the notice was not posted: $_[2]") }

# The system mounts by name, and an old copy of a disk has that name too: it may
# have taken that one, which btrfs refuses.
sub mount_past_old_copies {
  open(my $fh, '<', "$PREFIX/etc/fstab") or return;
  my @names = map { m{^LABEL=([A-Za-z0-9_][A-Za-z0-9_-]*)\s+/mnt/\1\s+btrfs\s+(\S+)} && $2 !~ /(?:^|,)noauto(?:,|$)/ ? $1 : () } <$fh>;
  close $fh;
  for my $name (@names) {
    my $pid = open(my $o, '-|') // next;
    if (!$pid) { open(STDERR, '>&', \*STDOUT); { no warnings 'exec'; exec { $ROOT } $ROOT, 'fs', 'mount-start', $name; } POSIX::_exit(127) }
    my $said = do { local $/; <$o> } // '';
    close $o;
    say_log("$name: $_") for split /\n/, $said;
    my @old = $said =~ m{^old copy: (/dev/\w+)$}mg or next;
    notify('alert', "fs.oldcopy.$name", "An old copy of a disk of $name is connected",
           join(', ', @old) . ": this disk was replaced once. $name is mounted without it. Disconnect it, or click Format on it on the Disks page.");
  }
}

if ($cmd eq 'remove' && @a == 2) {
  my ($dev, $mp) = @a;
  say_log("$mp: remove $dev");
  exit(remove($dev, $mp));
}
elsif ($cmd eq 'balance' && (@a == 2 && $a[0] =~ /^(?:start|resume)$/ || @a > 2 && $a[0] eq 'convert')) {
  my ($what, $mp, @how) = @a;
  say_log("$mp: balance: $what @how");
  # Without filters btrfs waits 10 seconds first, with nothing to show.
  exit(balance($what, $mp, $what eq 'start' ? '--full-balance' : @how));
}
elsif ($cmd eq 'replace' && @a == 3) {
  my ($old, $new, $mp) = @a;
  say_log("$mp: replace $old with $new");
  my $uuid = uuid_of($mp);
  # Not -B: it checks the disks, then goes on in the background by itself.
  btrfs('replace', 'start', '-f', $old, $new, $mp) == 0 or do { say_log("$mp: btrfs did not start it"); exit 1 };
  go_on($uuid);
  my $s;
  do { sleep $WAIT; $s = output('replace', 'status', '-1', $mp) } while $s =~ /% done/ && $s !~ /finished|canceled|never started/i;
  $s =~ s/\s+/ /g;
  say_log("$mp: replace: $s");
  exit 1 unless $s =~ /finished/i;
  exit(finish($mp, $uuid) ? 0 : 1);
}
elsif ($cmd eq 'restore' && @a == 1) {
  my ($mp) = @a;
  say_log("$mp: restore");
  my $uuid = uuid_of($mp);
  go_on($uuid);
  exit(restore($mp, $uuid) ? 0 : 1);
}
elsif ($cmd eq 'due' && !@a) {
  my $ok = 1;
  mount_past_old_copies();
  for my $note (sort glob("$DIR/*.degraded")) {
    my ($uuid) = $note =~ m{/([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\.degraded$} or next;
    my $mp = mount_of($uuid);
    if (!defined $mp)       { say_log("$uuid: not mounted; its copies are restored once it is"); next }
    if (!all_there($uuid))  { say_log("$mp: a disk is missing still"); next }
    if (busy($uuid))        { next }
    say_log("$mp: all its disks are back: restore");
    my $f = "$PREFIX/run/easynas-redundancy-$uuid";
    if (open(my $n, '>', $f)) { print $n "$$\n"; close $n; $RUN = $f }
    restore($mp, $uuid) or $ok = 0;
    unlink $f; $RUN = undef;
  }
  exit($ok ? 0 : 1);
}
usage();
