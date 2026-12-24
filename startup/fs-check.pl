#!/usr/bin/perl
#========================================================================
# fs-check.pl -- the regular check (btrfs scrub) of every file system: reads
# everything on its disks, compares it with the checksums, and repairs what
# has a good copy (RAID 1, 10, 5, 6, and DUP).
#
#   fs-check.pl due                  check the ones whose turn it is
#       Run every night by easynas-check.timer (on the next start, when the
#       NAS was off). One at a time: they may share a controller. One with a
#       balance, a disk replacement, the removal of a disk or a check running waits for another night.
#   fs-check.pl run <mount point>    check this one now, and wait for it
#       The File System page's "Check now", in its own unit (easynas-root).
#   fs-check.pl every <uuid> <weekly|monthly|quarterly|never>
#
# In /etc/easynas/checks, root's (conf-perms.sh), read by easynas.pm (fs_check):
#   <uuid>.every   how often; monthly when there is none
#   <uuid>.last    the last check that finished: time=<when it started>,
#                  fixed=<errors repaired>, damaged=<errors that could not be>,
#                  and a file=<volume/path> line for each damaged file the
#                  kernel named
# What counts is what btrfs says about its last scrub, so one started from a
# shell or by btrfsmaintenance (which does the system disk) counts too. One
# that was stopped, or cut off by a shutdown, doesn't: it goes on from there
# the next night.
#
# Runs as root. This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
use strict;
use warnings;
use Fcntl qw(:mode);
use POSIX qw(mktime);

$ENV{PATH} = '/usr/sbin:/usr/bin:/sbin:/bin' unless defined $ENV{EASYNAS_BIN_DIR};
$ENV{LC_ALL} = 'C';        # btrfs's words and dates are read below

# t/fs-check.t points these elsewhere.
my $BIN    = defined $ENV{EASYNAS_BIN_DIR} ? "$ENV{EASYNAS_BIN_DIR}/" : '';
my $PREFIX = $ENV{EASYNAS_ROOT_PREFIX} // '';
my $DIR    = "$PREFIX/etc/easynas/checks";
my $NOW    = $ENV{EASYNAS_NOW} // time;

my $UUID_RE = qr/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}/;
my %DAYS    = (weekly => 7, monthly => 30, quarterly => 91, never => 0);
my %MONTH; @MONTH{qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)} = 0 .. 11;
my $MAX_FILES = 100;

$| = 1;
sub say_log { print scalar(localtime), " check: @_\n" }
sub usage   { print STDERR "usage: fs-check.pl due | run <mount point> | every <uuid> <weekly|monthly|quarterly|never>\n"; exit 2 }

sub output {        # a program's output, no shell
  my ($prog, @args) = @_;
  my $pid = open(my $fh, '-|') // return '';
  if (!$pid) { open(STDERR, '>&', \*STDOUT); no warnings 'exec'; exec { "$BIN$prog" } $prog, @args; POSIX::_exit(127) }
  local $/;
  my $s = <$fh>;
  close $fh;
  return $s // '';
}

sub read_file { my ($f) = @_; open(my $fh, '<', $f) or return ''; local $/; my $s = <$fh>; close $fh; return $s // '' }

# In root's own directory, so nothing can be waiting at the name.
sub write_file {
  my ($name, $text) = @_;
  my @st = lstat($DIR);
  die "fs-check: $DIR is not root's\n" unless @st && S_ISDIR($st[2]) && $st[4] == $> && !($st[2] & 022);
  open(my $fh, '>', "$DIR/.$name.new") or die "fs-check: $DIR/$name: $!\n";
  print $fh $text;
  close $fh or die "fs-check: $DIR/$name: $!\n";
  chmod 0644, "$DIR/.$name.new";
  rename("$DIR/.$name.new", "$DIR/$name") or die "fs-check: $DIR/$name: $!\n";
}

# The mounted file systems EasyNAS manages: mount point => read-only?
sub mounts {
  my %m;
  for (split /\n/, read_file("$PREFIX/proc/mounts")) {
    my (undef, $mp, $type, $opts) = split ' ';
    next unless defined $opts && $type eq 'btrfs';
    next unless $mp eq ($PREFIX eq '' ? '/' : $PREFIX) || $mp =~ m{^\Q$PREFIX\E/mnt/[A-Za-z0-9_][A-Za-z0-9_-]{0,63}$};
    $m{$mp} = $opts =~ /(?:^|,)ro(?:,|$)/ ? 1 : 0;
  }
  return %m;
}

# (uuid, member devices without /dev/)
sub members {
  my ($mp) = @_;
  my $s = output('btrfs', 'filesystem', 'show', $mp);
  my ($uuid) = $s =~ /uuid:\s*($UUID_RE)/i or return ();
  return (lc $uuid, $s =~ m{\bpath\s+/dev/(\S+)}g);
}

# What btrfs knows about the last scrub: state ("running", "finished",
# "aborted", "interrupted" or "" for none), time, fixed, damaged.
sub scrub_status {
  my ($mp) = @_;
  my $s = output('btrfs', 'scrub', 'status', '-R', $mp);
  my %r = (state => '', time => 0);
  $r{state} = lc $1 if $s =~ /^Status:\s+(\w+)/m;
  if ($s =~ /^Scrub (?:started|resumed):\s+\w+\s+(\w{3})\s+(\d+)\s+(\d+):(\d+):(\d+)\s+(\d{4})/m && exists $MONTH{$1}) {
    $r{time} = mktime($5, $4, $3, $2, $MONTH{$1}, $6 - 1900, 0, 0, -1) // 0;
  }
  $r{fixed}   = $s =~ /^\s*corrected_errors:\s+(\d+)/m     ? $1 : 0;
  $r{damaged} = $s =~ /^\s*uncorrectable_errors:\s+(\d+)/m ? $1 : 0;
  return \%r;
}

# The files the kernel named while it looked: "... at logical N on dev D,
# physical N, root <subvolume>, inode N, ... (path: <path in it>)".
sub damaged_files {
  my ($mp, $since, @devs) = @_;
  my %dev = map { $_ => 1 } @devs;
  my %vol = (5 => '');
  for (split /\n/, output('btrfs', 'subvolume', 'list', $mp)) { $vol{$1} = "$2/" if /^ID (\d+) .*? path (.*)$/ }
  my (%seen, @files);
  for (split /\n/, output('journalctl', '-k', '-q', '-o', 'cat', '--no-pager', '--since', "\@$since")) {
    next unless /BTRFS \w+ \(device ([\w-]+)[^)]*\):.* at logical \d+ .*\broot (\d+), inode \d+,.*?\(path: (.*)\)\s*$/ && $dev{$1};
    my $f = ($vol{$2} // '') . $3;
    $f =~ s/[[:cntrl:]]/?/g;
    push @files, $f unless $seen{$f}++;
    last if @files >= $MAX_FILES;
  }
  return @files;
}

sub last_time { my ($uuid) = @_; return read_file("$DIR/$uuid.last") =~ /^time=(\d+)$/m ? $1 : 0 }

# Note a finished scrub we don't have yet. True when the last one finished.
sub record {
  my ($mp, $uuid, @devs) = @_;
  my $s = scrub_status($mp);
  return 0 unless $s->{state} eq 'finished' && $s->{time};
  return 1 if $s->{time} <= last_time($uuid);
  my @files = $s->{damaged} ? damaged_files($mp, $s->{time}, @devs) : ();
  write_file("$uuid.last", "time=$s->{time}\nfixed=$s->{fixed}\ndamaged=$s->{damaged}\n" . join('', map { "file=$_\n" } @files));
  say_log("$mp: $s->{fixed} errors repaired, $s->{damaged} could not be", @files ? (': ', join(', ', @files)) : ());
  return 1;
}

sub check {
  my ($mp, $ro) = @_;
  my ($uuid, @devs) = members($mp);
  if (!defined $uuid) { say_log("$mp: not a mounted btrfs file system"); return 0 }
  my $s = scrub_status($mp);
  my @ro = $ro ? ('-r') : ();
  say_log("$mp: started");
  # Go on with one that was cut short, unless it is too long ago.
  my $rc = 2;
  if ($s->{state} =~ /^(?:aborted|interrupted)$/ && $NOW - $s->{time} < 7 * 86400) {
    $rc = system({ "${BIN}btrfs" } 'btrfs', 'scrub', 'resume', '-B', @ro, $mp) >> 8;
  }
  $rc = system({ "${BIN}btrfs" } 'btrfs', 'scrub', 'start', '-B', @ro, $mp) >> 8 if $rc == 2;   # 2: nothing to resume
  return 1 if record($mp, $uuid, @devs);
  say_log("$mp: did not finish (btrfs: $rc)");
  return 0;
}

sub every { my ($uuid) = @_; my ($e) = split /\n/, read_file("$DIR/$uuid.every"); return defined $e && exists $DAYS{$e} ? $e : 'monthly' }

sub busy {
  my ($mp) = @_;
  return 'a check'   if scrub_status($mp)->{state} eq 'running';
  return 'a balance' if output('btrfs', 'balance', 'status', $mp) =~ /running|paused/i;
  my $r = output('btrfs', 'replace', 'status', '-1', $mp);
  return 'a disk replacement' if $r =~ /% done/ && $r !~ /finished|never started|canceled/i;
  my ($uuid) = output('btrfs', 'filesystem', 'show', $mp) =~ /uuid:\s*($UUID_RE)/;
  return 'the removal of a disk' if defined $uuid && read_file("$PREFIX/sys/fs/btrfs/$uuid/exclusive_operation") =~ /^device remove/;
  return '';
}

my ($cmd, @a) = @ARGV;
$cmd //= '';
if ($cmd eq 'every') {
  usage() unless @a == 2 && $a[0] =~ /\A$UUID_RE\z/ && exists $DAYS{$a[1]};
  write_file("$a[0].every", "$a[1]\n");
}
elsif ($cmd eq 'run') {
  usage() unless @a == 1;
  my %m = mounts();
  if (!exists $m{$a[0]}) { print STDERR "fs-check: $a[0] is not a mounted file system\n"; exit 2 }
  exit(check($a[0], $m{$a[0]}) ? 0 : 1);
}
elsif ($cmd eq 'due') {
  usage() if @a;
  my %m = mounts();
  for my $mp (sort keys %m) {
    my ($uuid, @devs) = members($mp);
    next unless defined $uuid;
    record($mp, $uuid, @devs);
    my $days = $DAYS{every($uuid)} or next;
    # Half a day early counts, or each one would come a night later.
    next if $NOW - last_time($uuid) < $days * 86400 - 43200;
    my $busy = busy($mp);
    if ($busy) { say_log("$mp: $busy is running; another night"); next }
    check($mp, $m{$mp});
  }
}
else { usage() }
exit 0;
