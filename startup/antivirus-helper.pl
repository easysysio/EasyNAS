#!/usr/bin/perl
#========================================================================
# antivirus-helper.pl -- the root side of the Antivirus add-on.
#
# Looks for malware in the shared folders with ClamAV (openSUSE's package).
# The page (antivirus.pm) runs this with sudo, so every argument is checked
# here. What is found is only reported: a file goes to quarantine, comes back
# or is deleted when the administrator says so.
#
#   status
#       What the page shows, one thing a line, tab-separated. A path is given
#       with everything but A-Za-z0-9._/- as %XX: people name their files.
#       memory=<MB in all> <MB free> <MB a scan needs free>
#       signatures=<from when> <version>
#       update=<running|ok|failed> <when> <error>
#       settings=<all|fs/vol,...> <never|daily|weekly> <day 0-6> <hour 0-23>
#       folder=<fs/vol>             one there is to scan
#       scan=<result> <start> <end> <files> <bytes> <found> <too big>
#            <not read> <folder being scanned> <error>
#            result: updating|loading|running|ok|failed|stopped|interrupted
#       found=<id> <when> <what it is> <size> <path>
#       kept=<fs> <id> <when> <what it is> <size> <path>     in quarantine
#       trusted=<sha256> <when> <what it was taken for> <path>
#   set <all|fs/vol,...> <never|daily|weekly> <day> <hour>
#   scan, stop, update            exit 6: not enough memory to scan
#   quarantine <id>...            exit 7: it changed since the scan
#   trust <id>...                 not malware: don't report it again
#   untrust <sha256>
#   restore <fs> <id>             back where it was, and trusted
#                                 exit 8: its folder is gone; 9: one is there
#   delete <fs> <id>...           from quarantine, for good
#   reset                         factory reset, or the add-on is removed
#   due, prepare, update-needed, update-done, job-scan     the units' own
#
# Who does what (the units are in easynas.spec):
#   easynas-antivirus-clamd.service  ClamAV's scanner, as easynas-antivirus:
#       it may read every file, write none and has no network. It takes over
#       1 GB of memory, so it is there only while something is scanned.
#   easynas-antivirus-scan.service   job-scan below: walks the folders, asks
#       the scanner about each file by its path, and keeps what it says. The
#       path is never read back from the scanner's answer: a file's name can
#       hold anything, even something that looks like an answer.
#   easynas-antivirus-update.service freshclam: the virus signatures, as
#       easynas-antivirus.
#   easynas-antivirus.timer          every hour: due.
#   The first three are in system-antivirus.slice, which may use half of the
#   processor (start below) and gives way to everything else.
#
# Where things are (root's, unless said):
#   /etc/easynas/antivirus           settings; trusted (sha256 of the files the
#                                    administrator said are no malware)
#   /var/lib/easynas/antivirus       status, found, update (0700: they hold
#                                    the names of people's files)
#   /var/lib/easynas/antivirus.count how many are found, for Home
#   /var/lib/easynas-antivirus       the signatures (easynas-antivirus's)
#   /run/easynas-antivirus           clamd.conf, freshclam.conf
#   /mnt/<fs>/.easynas-quarantine    <id>.file and <id>.info (0700): on the
#                                    file system it came from
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);
use Fcntl qw(:DEFAULT :flock :mode);
use IO::Socket::UNIX;
use POSIX qw(strftime mktime);

umask 077;
delete @ENV{qw(IFS CDPATH ENV BASH_ENV PERL5LIB PERL5OPT)};
$ENV{LC_ALL} = 'C';
$ENV{PATH} = '/usr/sbin:/usr/bin:/sbin:/bin';

# t/antivirus-helper.t points these elsewhere (sudo drops them).
my $PREFIX = $ENV{EASYNAS_ROOT_PREFIX} // '';
my $BIN    = $ENV{EASYNAS_BIN_DIR};
my $TEST   = defined $BIN;
sub bin { my ($n, $path) = @_; return $TEST ? "$BIN/$n" : $path }
my $SYSTEMCTL = bin('systemctl', '/usr/bin/systemctl');
my $NOTIFY    = bin('notify', '/easynas/startup/notify.pl');

my $MNT     = "$PREFIX/mnt";
my $CONF    = "$PREFIX/etc/easynas/antivirus";
my $STATE   = "$PREFIX/var/lib/easynas/antivirus";
my $DB      = "$PREFIX/var/lib/easynas-antivirus";
my $RUN     = "$PREFIX/run/easynas-antivirus";
my $SOCKET  = $ENV{EASYNAS_CLAMD_SOCKET} // "$PREFIX/run/easynas-antivirus-clamd/clamd.sock";
my $LOG     = "$PREFIX/var/log/easynas/antivirus.log";
my $QDIR    = '.easynas-quarantine';

my $U_CLAMD  = 'easynas-antivirus-clamd.service';
my $U_SCAN   = 'easynas-antivirus-scan.service';
my $U_UPDATE = 'easynas-antivirus-update.service';
my $U_TIMER  = 'easynas-antivirus.timer';
my $SLICE    = 'system-antivirus.slice';  # the three units above are in it
my $CPU      = 50;                        # how much of the processor they may use together, in %

my $MAX_MB   = 100;                       # a larger file isn't scanned (ClamAV's own default)
my $MAX_SIZE = ($ENV{EASYNAS_AV_MAX} // $MAX_MB * 1024 * 1024) + 0;
$MAX_SIZE    = $MAX_MB * 1024 * 1024 unless $TEST;
my $NEED_MB  = 1500;                      # free, to start the scanner
my $ROOMY_MB = 2900;                      # in all: enough to also try new signatures before they are used
my $MAX_FOUND = 5000;                     # kept in the list
my $OLD_SECS = 7 * 86400;                 # signatures older than this: an alert
my $READY_SECS = $TEST ? 5 : 600;         # for the scanner to load its signatures

my $VOL_RE = qr{[A-Za-z0-9_][A-Za-z0-9_-]{0,63}/[A-Za-z0-9_][A-Za-z0-9_.-]{0,63}};
my $FS_RE  = qr{[A-Za-z0-9_][A-Za-z0-9_-]{0,63}};
my $ID_RE  = qr{[0-9a-f]{16}};
my $KEPT_RE = qr{[0-9]{9,11}-[0-9a-f]{8}};
my $SHA_RE = qr{[0-9a-f]{64}};

sub say_log {
  my ($what) = @_;
  if (sysopen(my $fh, $LOG, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW, 0640)) {
    print $fh strftime('%F %T', localtime), " [antivirus] $what\n";
    close $fh;
  }
}
sub fail  { my ($why, $rc) = @_; say_log($why); print STDERR "$why\n"; exit($rc // 1) }
sub usage { print STDERR "usage: antivirus-helper.pl status|set|scan|stop|update|quarantine|trust|untrust|restore|delete|reset ...\n"; exit 2 }

# ---- files of ours
# Root's directory, not writable by others; made when it isn't there.
sub own_dir {
  my ($d, $mode) = @_;
  mkdir($d, $mode) unless lstat($d);
  my @s = lstat($d);
  fail("$d must be root's, and not writable by others") unless @s && S_ISDIR($s[2]) && $s[4] == $> && !($s[2] & 022);
  return $d;
}
sub setup {
  own_dir($CONF, 0700);
  (my $parent = $STATE) =~ s{/[^/]+\z}{};
  mkdir $parent, 0755 unless -d $parent;        # (the web interface reads others' in there)
  chmod 0755, $parent if -d $parent && !-l $parent && ((stat $parent)[2] & 05) != 05;
  own_dir($STATE, 0700);
}
sub slurp {
  my ($f, $max) = @_;
  sysopen(my $fh, $f, O_RDONLY | O_NOFOLLOW | O_NONBLOCK) or return undef;
  return undef unless -f $fh;
  binmode $fh;
  my $s = '';
  while (length($s) < ($max // 64 * 1024 * 1024)) { my $n = sysread($fh, $s, 65536, length $s); last unless $n }
  close $fh;
  return $s;
}
sub lines { my $s = slurp($_[0]); return defined $s ? split(/\n/, $s) : () }
sub put {
  my ($f, $text, $mode) = @_;
  my $tmp = "$f.tmp$$";
  unlink $tmp;
  my $ok = sysopen(my $fh, $tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, $mode // 0600);
  # (chmod: the umask would keep a file for others from them)
  $ok &&= binmode($fh) && (print $fh $text) && chmod($mode // 0600, $fh) && close($fh) && rename($tmp, $f);
  unless ($ok) { my $e = $!; unlink $tmp; fail("cannot write $f: $e") }
}
sub kv { my %h; for (lines($_[0])) { $h{$1} = $2 if /^([a-z_]+)=(.*)$/ } return \%h }
sub put_kv { my ($f, $h) = @_; put($f, join '', map { "$_=" . clean($h->{$_}) . "\n" } sort keys %$h) }
sub clean { my ($s) = @_; $s //= ''; $s =~ s/[\x00-\x1f\x7f]+/ /g; $s =~ s/^ +| +\z//g; return substr($s, 0, 400) }
sub enc { my ($s) = @_; $s =~ s{([^A-Za-z0-9._/-])}{sprintf '%%%02X', ord $1}ge; return $s }
sub dec { my ($s) = @_; $s =~ s/%([0-9A-F]{2})/chr hex $1/ge; return $s }
# One change of the lists at a time, held until the program (or the block) ends.
sub lock_lists {
  sysopen(my $fh, "$STATE/lock", O_WRONLY | O_CREAT | O_NOFOLLOW, 0600) or fail("cannot lock $STATE: $!");
  flock($fh, LOCK_EX);
  return $fh;
}

# ---- the units
sub ctl { no warnings 'exec'; return system { $SYSTEMCTL } $SYSTEMCTL, @_ }

# Start a unit, with the cap on what it and the others use of the processor.
# (systemd counts in % of one core, so it depends on how many there are.)
sub start {
  my ($unit) = @_;
  my $cores = grep { /^cpu\d/ } lines("$PREFIX/proc/stat");
  ctl('set-property', '--runtime', $SLICE, 'CPUQuota=' . $CPU * ($cores || 1) . '%') == 0
    or say_log('the processor use of a scan could not be limited');
  return ctl('start', '--no-block', $unit);
}
# Running, starting, or waiting for another one to be done.
sub busy {
  my ($unit) = @_;
  my $pid = open(my $fh, '-|') // return 0;
  if (!$pid) { no warnings 'exec'; exec { $SYSTEMCTL } $SYSTEMCTL, 'show', '-p', 'ActiveState', '-p', 'Job', $unit; POSIX::_exit(127) }
  my %h = map { /^(\w+)=(.*)$/ ? ($1 => $2) : () } <$fh>;
  close $fh;
  return 1 if ($h{ActiveState} // '') =~ /^(?:active|activating|reloading|deactivating)$/;
  return ($h{Job} // '') =~ /^[1-9]/ ? 1 : 0;
}

# ---- the settings
sub settings {
  my $c = kv("$CONF/settings");
  my @f = grep { /\A$VOL_RE\z/ } split /,/, $c->{folders} // '';
  my $is = sub { my ($k, $re, $else) = @_; my $v = $c->{$k} // ''; return $v =~ /\A$re\z/ ? $v : $else };
  return { all => $is->('all', qr/[01]/, 1), folders => \@f, schedule => $is->('schedule', qr/daily|weekly/, 'never'),
           day => $is->('day', qr/[0-6]/, 0), hour => $is->('hour', qr/[0-9]|1[0-9]|2[0-3]/, 2), since => $is->('since', qr/\d{1,12}/, 0) };
}
sub names_in {
  my ($d) = @_;
  opendir(my $dh, $d) or return ();
  my @n = sort grep { !/^\.\.?\z/ } readdir $dh;
  closedir $dh;
  return @n;
}
# The file systems that are mounted, and the shared folders in them (each the
# top of a Btrfs subvolume: inode 256).
sub file_systems {
  my @mnt = stat($MNT) or return ();
  return grep { my @s = lstat("$MNT/$_"); /\A$FS_RE\z/ && !/\A(?:ROOT|BOOT)\z/ && @s && S_ISDIR($s[2]) && ($TEST || $s[0] != $mnt[0]) } names_in($MNT);
}
sub folders {
  my @all;
  for my $fs (file_systems()) {
    push @all, map { "$fs/$_" } grep { my @s = lstat("$MNT/$fs/$_"); "$fs/$_" =~ /\A$VOL_RE\z/ && @s && S_ISDIR($s[2]) && ($TEST || $s[1] == 256) } names_in("$MNT/$fs");
  }
  return @all;
}

sub memory {
  my %m = map { /^(\w+):\s+(\d+) kB/ ? ($1 => int($2 / 1024)) : () } lines("$PREFIX/proc/meminfo");
  return ($m{MemTotal} // 0, ($m{MemAvailable} // 0) + ($m{SwapFree} // 0));
}

# When the signatures are from, and their version: the first line of ClamAV's
# file says it ("ClamAV-VDB:26 Dec 2026 06-30 -0500:27865:...").
sub signatures {
  my @best;
  for my $f (qw(daily.cld daily.cvd)) {
    my $head = slurp("$DB/$f", 512) // next;
    my ($d, $mon, $y, $h, $m, $sign, $zh, $zm, $v) = $head =~ /^ClamAV-VDB:(\d{1,2}) (\w{3}) (\d{4}) (\d\d)-(\d\d) ([+-])(\d\d)(\d\d):(\d+):/ or next;
    my $n = index('JanFebMarAprMayJunJulAugSepOctNovDec', $mon);
    next if $n < 0 || $n % 3;
    local $ENV{TZ} = 'UTC'; POSIX::tzset();
    my $t = mktime(0, $m, $h, $d, $n / 3, $y - 1900);
    $t -= ($sign eq '-' ? -1 : 1) * ($zh * 3600 + $zm * 60) if defined $t;
    @best = ($t, $v) if defined $t && (!@best || $v > $best[1]);
  }
  delete $ENV{TZ}; POSIX::tzset();
  return @best;
}

# ---- what was found: id => [when, what it is, size, path, sha256]
sub read_found {
  my %f;
  for (lines("$STATE/found")) {
    my ($id, $when, $sig, $size, $path, $sha) = split /\t/, $_, -1;
    $f{$id} = [$when, $sig, $size, dec($path), $sha] if defined $sha && $id =~ /\A$ID_RE\z/ && $sha =~ /\A$SHA_RE\z/;
  }
  return \%f;
}
sub write_found {
  my ($f) = @_;
  put("$STATE/found", join '', map { my $e = $f->{$_}; join("\t", $_, @$e[0 .. 2], enc($e->[3]), $e->[4]) . "\n" }
    sort { $f->{$a}[3] cmp $f->{$b}[3] } keys %$f);
  put("$STATE.count", keys(%$f) . "\n", 0644);     # how many, for Home: no names in it
}
# What the administrator trusts: sha256 => [when, what it was taken for, path]
sub read_trusted {
  my %t;
  for (lines("$CONF/trusted")) {
    my ($sha, $when, $sig, $path) = split /\t/, $_, -1;
    $t{$sha} = [$when, $sig, dec($path)] if defined $path && $sha =~ /\A$SHA_RE\z/;
  }
  return \%t;
}
sub write_trusted {
  my ($t) = @_;
  put("$CONF/trusted", join '', map { join("\t", $_, @{ $t->{$_} }[0, 1], enc($t->{$_}[2])) . "\n" } sort keys %$t);
}
sub id_of { return substr(sha256_hex($_[0]), 0, 16) }

# ---- people's folders
# Others can change what is in there while root works, so no path is used
# twice: root goes in one directory at a time, never through a link, and then
# works on names in the directory it is in.
sub go_in {   # <fs/vol/dir...>: 1, or 0 when it isn't there (or is a link)
  my ($dir) = @_;
  chdir($MNT) or return 0;
  for my $n (split m{/}, $dir) {
    return 0 if $n eq '' || $n eq '.' || $n eq '..';
    my @want = lstat($n);
    return 0 unless @want && S_ISDIR($want[2]);
    opendir(my $dh, $n) or return 0;
    my @got = stat($dh);
    return 0 unless $got[0] == $want[0] && $got[1] == $want[1];
    chdir($dh) or return 0;
  }
  return 1;
}
# The folder and the name of a path found by a scan.
sub split_path {
  my ($p) = @_;
  my ($dir, $name) = $p =~ m{\A($VOL_RE(?:/.+)?)/([^/]+)\z}s or return ();
  return () if $name eq '.' || $name eq '..';
  return ($dir, $name);
}
# Copies one open file into another; the sha256 of what was copied, or undef.
sub copy_fh {
  my ($in, $out) = @_;
  my $sha = Digest::SHA->new(256);
  while (1) {
    my $n = sysread($in, my $buf, 1 << 20);
    return undef unless defined $n;
    last unless $n;
    $sha->add($buf);
    next unless $out;
    for (my $off = 0; $off < $n;) { my $w = syswrite($out, $buf, $n - $off, $off); return undef unless $w; $off += $w }
  }
  return $sha->hexdigest;
}

# The quarantine of a file system, or undef when there is none.
sub quarantine_dir {
  my ($fs, $make) = @_;
  my @s = lstat("$MNT/$fs");
  return undef unless @s && S_ISDIR($s[2]) && $s[4] == $> && !($s[2] & 022) && grep { $_ eq $fs } file_systems();
  my $d = "$MNT/$fs/$QDIR";
  mkdir($d, 0700) if $make && !lstat($d);
  @s = lstat($d);
  return @s && S_ISDIR($s[2]) && $s[4] == $> && !($s[2] & 077) ? $d : undef;
}
sub kept_info {   # [when, what it is, size, path, sha256, uid, gid, mode, mtime]
  my ($d, $id) = @_;
  my ($l) = lines("$d/$id.info");
  my @e = split /\t/, $l // '', -1;
  return undef unless @e == 9 && $e[4] =~ /\A$SHA_RE\z/ && !grep { !/\A\d{1,20}\z/ } @e[0, 2, 5 .. 8];
  $e[3] = dec($e[3]);
  return \@e;
}

########## what the page asks for ##########

sub status {
  my @mem = memory();
  print join("\t", "memory=$mem[0]", $mem[1], $NEED_MB), "\n";
  my @sig = signatures();
  print join("\t", "signatures=$sig[0]", $sig[1]), "\n" if @sig;
  my $updating = busy($U_UPDATE);
  my $u = kv("$STATE/update");
  if ($updating) { print "update=running\t\t\n" }
  elsif (($u->{result} // '') =~ /^(?:ok|failed)$/) { print join("\t", "update=$u->{result}", $u->{when} // '', $u->{error} // ''), "\n" }
  my $c = settings();
  print join("\t", 'settings=' . ($c->{all} ? 'all' : join(',', @{ $c->{folders} })), @$c{qw(schedule day hour)}), "\n";
  print "folder=$_\n" for folders();
  my $s = kv("$STATE/status");
  if (my $r = $s->{result}) {
    if ($r =~ /^(?:waiting|running)$/) {
      if (!busy($U_SCAN)) { $r = 'interrupted' }
      elsif ($r eq 'waiting') { $r = $updating ? 'updating' : 'loading' }
    }
    print join("\t", "scan=$r", map { $s->{$_} // '' } qw(start end files bytes found big unread now error)), "\n";
  }
  my $f = read_found();
  print join("\t", "found=$_", @{ $f->{$_} }[0 .. 2], enc($f->{$_}[3])), "\n" for sort { $f->{$a}[3] cmp $f->{$b}[3] } keys %$f;
  for my $fs (file_systems()) {
    my $d = quarantine_dir($fs, 0) // next;
    for my $id (sort { $b cmp $a } map { /\A($KEPT_RE)\.info\z/ ? $1 : () } names_in($d)) {
      my $e = kept_info($d, $id) // next;
      print join("\t", "kept=$fs", $id, @$e[0 .. 2], enc($e->[3])), "\n";
    }
  }
  my $t = read_trusted();
  print join("\t", "trusted=$_", @{ $t->{$_} }[0, 1], enc($t->{$_}[2])), "\n" for sort { $t->{$a}[2] cmp $t->{$b}[2] } keys %$t;
}

sub set_settings {
  my ($folders, $schedule, $day, $hour) = @_;
  usage() unless @_ == 4 && $schedule =~ /\A(?:never|daily|weekly)\z/ && $day =~ /\A[0-6]\z/ && $hour =~ /\A(?:[0-9]|1[0-9]|2[0-3])\z/;
  my @f;
  unless ($folders eq 'all') {
    @f = split /,/, $folders, -1;
    my %there = map { $_ => 1 } folders();
    for (@f) { usage() unless /\A$VOL_RE\z/; fail("there is no folder $_") unless $there{$_} }
    usage() unless @f;
  }
  setup();
  # (since: a scan that was due before the schedule was there isn't late)
  put_kv("$CONF/settings", { all => @f ? 0 : 1, folders => join(',', @f), schedule => $schedule, day => $day, hour => $hour, since => time });
  ctl('--quiet', 'enable', '--now', $U_TIMER) == 0 or say_log("could not turn on $U_TIMER");
  say_log('settings: ' . (@f ? join(', ', @f) : 'all folders') . ", $schedule at $hour:00");
}

# Starts a scan. For the timer: what stops it is kept, and told.
sub start_scan {
  setup();
  fail('a scan is running already') if busy($U_SCAN);
  my (undef, $free) = memory();
  fail("there is not enough free memory to scan: $free MB, and ClamAV needs $NEED_MB MB", 6) if $free < $NEED_MB;
  put_kv("$STATE/status", { result => 'waiting', start => time });
  if (start($U_SCAN) != 0) {
    put_kv("$STATE/status", { result => 'failed', start => time, end => time, error => 'the scan could not be started' });
    fail('the scan could not be started');
  }
}
sub stop_scan {
  setup();
  ctl('stop', $U_SCAN);
  my $s = kv("$STATE/status");
  put_kv("$STATE/status", { %$s, result => 'stopped', end => time, now => '' }) if ($s->{result} // '') =~ /^(?:waiting|running)$/;
  say_log('the scan was stopped');
}

# From the shared folder into the quarantine. The file has to be the one that
# was scanned: its content is compared, not its name.
sub quarantine {
  my @ids = @_;
  usage() if !@ids || @ids > 500 || grep { !/\A$ID_RE\z/ } @ids;
  setup();
  my $lock = lock_lists();
  my $f = read_found();
  my ($rc, @why) = (0);
  my $no = sub { my ($code, $why) = @_; $rc = $code if !$rc || $code == 1; push @why, $why; say_log($why) };
  for my $id (@ids) {
    my $e = $f->{$id} or next;                     # (moved already)
    my $shown = clean($e->[3]);
    my ($dir, $name) = split_path($e->[3]) or do { delete $f->{$id}; next };
    my ($fs) = $dir =~ m{\A([^/]+)/};
    my $q = quarantine_dir($fs, 1) or do { $no->(1, "cannot make the quarantine on $fs"); next };
    unless (go_in($dir) && lstat($name)) { $no->(7, "$shown is not there any more"); delete $f->{$id}; next }
    sysopen(my $in, $name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK) or do { $no->(7, "$shown is not a file any more"); delete $f->{$id}; next };
    binmode $in;
    my @s = stat($in);
    unless (S_ISREG($s[2]) && $s[7] <= $MAX_SIZE) { $no->(7, "$shown changed since the scan"); next }
    my $kid = sprintf '%d-%s', time, substr(sha256_hex($e->[3] . rand() . $$), 0, 8);
    my $out;
    unless (sysopen($out, "$q/$kid.file", O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0600)) { $no->(1, "cannot write in the quarantine on $fs: $!"); next }
    binmode $out;
    my $sha = copy_fh($in, $out);
    my $closed = close $out;
    if (!defined $sha || !$closed) { my $err = $!; unlink "$q/$kid.file"; $no->(1, "$shown could not be moved: $err"); next }
    if ($sha ne $e->[4]) { unlink "$q/$kid.file"; $no->(7, "$shown changed since the scan"); next }
    put("$q/$kid.info", join("\t", time, $e->[1], $s[7], enc($e->[3]), $sha, $s[4], $s[5], S_IMODE($s[2]), $s[9]) . "\n");
    # Out of the folder, if that name still is this file.
    my @now = lstat($name);
    unless (@now && $now[0] == $s[0] && $now[1] == $s[1] && unlink($name)) {
      unlink "$q/$kid.file", "$q/$kid.info";
      $no->(7, "$shown changed since the scan");
      next;
    }
    say_log("quarantine: $shown ($e->[1])");
    delete $f->{$id};
  }
  write_found($f);
  if (@why) { print STDERR "$_\n" for @why; exit $rc }
}

sub trust {
  my @ids = @_;
  usage() if !@ids || @ids > 500 || grep { !/\A$ID_RE\z/ } @ids;
  setup();
  my $lock = lock_lists();
  my ($f, $t) = (read_found(), read_trusted());
  for my $id (@ids) {
    my $e = delete $f->{$id} or next;
    $t->{$e->[4]} = [time, $e->[1], $e->[3]];
    say_log('trusted: ' . clean($e->[3]) . " ($e->[1])");
    # the same file elsewhere, too
    delete @$f{ grep { $f->{$_}[4] eq $e->[4] } keys %$f };
  }
  write_trusted($t);
  write_found($f);
}
sub untrust {
  my ($sha) = @_;
  usage() unless @_ == 1 && $sha =~ /\A$SHA_RE\z/;
  setup();
  my $lock = lock_lists();
  my $t = read_trusted();
  my $e = delete $t->{$sha} or return;
  write_trusted($t);
  say_log('no longer trusted: ' . clean($e->[2]));
}

# Back where it was, with its owner and rights, never over another file. It
# would be found again, so it is trusted from now on.
sub restore {
  my ($fs, $id) = @_;
  usage() unless @_ == 2 && $fs =~ /\A$FS_RE\z/ && $id =~ /\A$KEPT_RE\z/;
  setup();
  my $lock = lock_lists();
  my $q = quarantine_dir($fs, 0) or fail("there is no quarantine on $fs");
  my $e = kept_info($q, $id) or fail('that file is not in the quarantine');
  my ($when, $sig, $size, $path, $sha, $uid, $gid, $mode, $mtime) = @$e;
  my $shown = clean($path);
  my ($dir, $name) = split_path($path) or fail('that file is not in the quarantine');
  fail('that file is from another file system') unless index($dir, "$fs/") == 0;
  sysopen(my $in, "$q/$id.file", O_RDONLY | O_NOFOLLOW) or fail("cannot read $shown in the quarantine: $!");
  binmode $in;
  fail("the folder $shown was in is gone", 8) unless go_in($dir);
  fail("there is a file $shown already", 9) if lstat($name);
  my $tmp = sprintf '.easynas-restore-%s', substr(sha256_hex($id . rand() . $$ . time), 0, 16);
  sysopen(my $out, $tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0600) or fail("cannot write next to $shown: $!");
  binmode $out;
  my $got = copy_fh($in, $out);
  # (the owner first: a change of owner drops set-user-ID; never given back)
  my $ok = defined $got && $got eq $sha && ($TEST || chown($uid, $gid, $out)) && chmod($mode & 0777, $out) && utime($mtime, $mtime, $out) && close($out);
  my $linked = $ok && link($tmp, $name);
  my $err = $!;
  unlink $tmp;
  fail("there is a file $shown already", 9) if $ok && !$linked && lstat($name);
  fail("$shown could not be put back: $err") unless $linked;
  my $t = read_trusted();
  $t->{$sha} = [time, $sig, $path];
  write_trusted($t);
  unlink "$q/$id.file", "$q/$id.info";
  say_log("restored and trusted: $shown ($sig)");
}

sub delete_kept {
  my ($fs, @ids) = @_;
  usage() if !defined $fs || $fs !~ /\A$FS_RE\z/ || !@ids || @ids > 500 || grep { !/\A$KEPT_RE\z/ } @ids;
  setup();
  my $lock = lock_lists();
  my $q = quarantine_dir($fs, 0) or fail("there is no quarantine on $fs");
  for my $id (@ids) {
    my $e = kept_info($q, $id);
    next unless lstat("$q/$id.file") || lstat("$q/$id.info");
    unlink "$q/$id.file";
    fail("could not delete it: $!") if lstat("$q/$id.file");
    unlink "$q/$id.info";
    say_log('deleted from quarantine: ' . clean($e ? $e->[3] : $id));
  }
}

########## the units ##########

# The programs' settings, made anew each time they start.
sub prepare {
  my ($total) = memory();
  mkdir $RUN, 0755 unless lstat($RUN);
  own_dir($RUN, 0755);
  chmod 0755, $RUN;
  my $test = $total >= $ROOMY_MB ? 'yes' : 'no';
  my $big = $MAX_MB * 4;
  put("$RUN/clamd.conf", <<"CLAMD", 0644);
# Made by antivirus-helper.pl at each start.
LocalSocket $PREFIX/run/easynas-antivirus-clamd/clamd.sock
LocalSocketMode 600
DatabaseDirectory $DB
TemporaryDirectory /var/cache/easynas-antivirus
Foreground yes
MaxThreads 2
MaxFileSize ${MAX_MB}M
MaxScanSize ${big}M
MaxScanTime 600000
FollowDirectorySymlinks no
FollowFileSymlinks no
ConcurrentDatabaseReload no
ExitOnOOM yes
CLAMD
  put("$RUN/freshclam.conf", <<"FRESHCLAM", 0644);
# Made by antivirus-helper.pl at each start.
DatabaseDirectory $DB
DatabaseOwner easynas-antivirus
DatabaseMirror database.clamav.net
UpdateLogFile $DB/update.log
TestDatabases $test
ConnectTimeout 30
MaxAttempts 3
FRESHCLAM
}

# Not when it was done less than an hour ago: ClamAV's servers block those who
# ask too often.
sub update_needed {
  my $u = kv("$STATE/update");
  my $age = time - (($u->{when} // '') =~ /^(\d+)$/ ? $1 : 0);
  exit 1 if ($u->{result} // '') eq 'ok' && $age >= 0 && $age < 3600 && signatures();
  unlink "$DB/update.log";
}
sub update_done {
  my $r = $ENV{SERVICE_RESULT} // '';
  return if $r eq 'exec-condition';
  setup();
  my $old = kv("$STATE/update");
  my %u = (result => $r eq 'success' ? 'ok' : 'failed', when => time, error => '', told => $old->{told} // '');
  if ($r ne 'success') {
    my ($line) = reverse grep { /ERROR|WARNING/ } split /\n/, slurp("$DB/update.log", 256 * 1024) // '';
    ($u{error} = clean($line // '')) =~ s/^.*?(?:ERROR|WARNING): *//;
    $u{error} ||= 'the update did not finish';
    say_log("the signatures were not updated: $u{error}");
  }
  # Signatures that stay old are told of once.
  my ($from) = signatures();
  if (defined $from && time - $from < $OLD_SECS) { $u{told} = '' }
  elsif (defined $from && !$u{told}) {
    $u{told} = 1;
    post_notice('alert', 'antivirus.signatures', 'The virus signatures are ' . int((time - $from) / 86400) . ' days old',
      "They could not be updated: " . ($u{error} || 'no newer ones came') . '. New malware may not be found. See the Antivirus page.');
  }
  put_kv("$STATE/update", \%u);
}
sub post_notice { no warnings 'exec'; system { $NOTIFY } $NOTIFY, 'add', @_ }

# When the scan should last have started, by the schedule; undef: never.
sub last_due {
  my ($c) = @_;
  return undef if $c->{schedule} eq 'never';
  my @t = localtime;
  for my $back (0 .. 7) {
    my $at = mktime(0, 0, $c->{hour}, $t[3] - $back, $t[4], $t[5], 0, 0, -1);
    next if !defined $at || $at > time;
    return $at if $c->{schedule} eq 'daily' || (localtime $at)[6] == $c->{day};
  }
  return undef;
}
sub due {
  setup();
  my $u = kv("$STATE/update");
  my $age = time - (($u->{when} // '') =~ /^(\d+)$/ ? $1 : 0);
  # (a scan updates them first)
  start($U_UPDATE) if $age < 0 || $age > (($u->{result} // '') eq 'ok' ? 22 : 3) * 3600;
  my $c = settings();
  my $at = last_due($c) // return;
  my $s = kv("$STATE/status");
  my $last = ($s->{start} // '') =~ /^(\d+)$/ ? $1 : 0;
  $last = $c->{since} if $c->{since} > $last;
  return if $last >= $at || busy($U_SCAN);
  my (undef, $free) = memory();
  if ($free < $NEED_MB) {
    my $why = "there was not enough free memory: $free MB, and ClamAV needs $NEED_MB MB";
    put_kv("$STATE/status", { result => 'failed', start => time, end => time, error => $why });
    say_log("the scan was not started: $why");
    post_notice('alert', 'antivirus.scan', 'The virus scan did not start', ucfirst("$why. See the Antivirus page."));
    return;
  }
  start_scan();
}

########## the scan ##########

my %S;          # the status, as it is written
my $wrote = 0;
sub progress { my ($now) = @_; return if !$now && time - $wrote < 2; $wrote = time; put_kv("$STATE/status", \%S) }

# One question to the scanner, one answer; undef when it is gone.
sub ask {
  my ($q) = @_;
  my $sock = IO::Socket::UNIX->new(Peer => $SOCKET) or return undef;
  my $r = '';
  my $ok = eval {
    local $SIG{ALRM} = sub { die "time\n" };
    local $SIG{PIPE} = 'IGNORE';
    alarm 900;
    my $m = "z$q\0";
    for (my $off = 0; $off < length $m;) { my $w = syswrite($sock, $m, length($m) - $off, $off); die "gone\n" unless $w; $off += $w }
    while (index($r, "\0") < 0) { my $n = sysread($sock, $r, 65536, length $r); die "gone\n" unless $n }
    alarm 0;
    1;
  };
  alarm 0;
  close $sock;
  return $ok ? $r =~ s/\0.*\z//sr : undef;
}
sub wait_ready {
  my $end = time + $READY_SECS;
  while (time < $end) {
    return 1 if (ask('PING') // '') eq 'PONG';
    return 0 unless busy($U_CLAMD);
    select undef, undef, undef, $TEST ? 0.1 : 1;
  }
  return 0;
}

sub job_scan {
  setup();
  my $c = settings();
  my %there = map { $_ => 1 } folders();
  my @do = $c->{all} ? sort keys %there : grep { $there{$_} } @{ $c->{folders} };
  my $asked = kv("$STATE/status")->{start} // '';
  %S = (result => 'waiting', start => $asked =~ /^\d+$/ ? $asked : time, files => 0, bytes => 0, found => 0, big => 0, unread => 0, now => '', error => '', end => '');
  progress(1);
  my $end = sub { my ($r, $why) = @_; @S{qw(result end now error)} = ($r, time, '', $why // ''); progress(1) };
  my $bad = sub {
    my ($why) = @_;
    $end->('failed', $why);
    say_log("the scan failed: $why");
    post_notice('alert', 'antivirus.scan', 'The virus scan failed', ucfirst("$why. See the Antivirus page."));
    exit 1;
  };
  local $SIG{TERM} = local $SIG{INT} = sub { $end->('stopped'); exit 0 };
  $bad->('there is no folder to scan') unless @do;
  $bad->(signatures() ? 'the scanner did not start; it may not have had enough memory' : 'there are no virus signatures yet: they could not be downloaded') unless wait_ready();
  $S{result} = 'running';
  say_log('scan started: ' . join(', ', @do));

  my $before = read_found();
  my $trusted = read_trusted();
  my (%now, @new, $crashes);
  $crashes = 0;
  my $one = sub {
    my ($rel, $size) = @_;
    my $path = "$MNT/$rel";
    my $r = ask("SCAN $path");
    if (!defined $r) {
      # The scanner is gone (systemd starts it again): this file is not tried twice.
      $S{unread}++;
      say_log('the scanner stopped while it read ' . clean($rel));
      $bad->('the scanner kept stopping; it may not have enough memory') if ++$crashes > 3 || !wait_ready();
      return;
    }
    # "<path>: OK", "<path>: <what it is> FOUND" or "<path>: <why> ERROR":
    # what comes after the last ": " is the scanner's, whatever the path holds.
    $r = substr($r, rindex($r, ': ') + 2) if index($r, ': ') >= 0;
    if ($r eq 'OK') { $S{files}++; $S{bytes} += $size; return }
    my ($sig) = $r =~ /\A([\x20-\x7e]{1,200}) FOUND\z/ or do { $S{unread}++; return };
    $S{files}++; $S{bytes} += $size;
    my ($dir, $name) = split_path($rel) or return;
    my $sha;
    if (go_in($dir) && sysopen(my $in, $name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)) { binmode $in; $sha = copy_fh($in) if -f $in && -s _ <= $MAX_SIZE }
    chdir '/';
    return unless defined $sha && !$trusted->{$sha};
    my $id = id_of($rel);
    $now{$id} = 1;
    $S{found}++;
    my $lock = lock_lists();
    my $f = read_found();                          # (the page may have changed it meanwhile)
    return if !$f->{$id} && keys %$f >= $MAX_FOUND;
    push @new, $rel unless $before->{$id} && $before->{$id}[4] eq $sha;
    $f->{$id} = [$f->{$id} ? $f->{$id}[0] : time, $sig =~ s/\t/ /gr, $size, $rel, $sha];
    write_found($f);
    say_log('found: ' . clean($rel) . " ($sig)");
  };

  for my $vol (@do) {
    $S{now} = $vol;
    my @top = lstat("$MNT/$vol");
    next unless @top && S_ISDIR($top[2]);
    my @dirs = ($vol);
    while (defined(my $d = pop @dirs)) {
      my $dh;
      unless (opendir($dh, "$MNT/$d")) { $S{unread}++; next }
      while (defined(my $n = readdir $dh)) {
        next if $n eq '.' || $n eq '..' || ($d eq $vol && $n eq '.easynas');
        my @s = lstat("$MNT/$d/$n") or next;
        next if $s[0] != $top[0];                  # another file system or subvolume
        if (S_ISDIR($s[2])) { push @dirs, "$d/$n" }
        elsif (!S_ISREG($s[2]) || $s[7] == 0) { next }
        elsif ($s[7] > $MAX_SIZE) { $S{big}++ }
        else { $one->("$d/$n", $s[7]) }
        progress();
      }
      closedir $dh;
    }
    # What this folder had and has no more; and what can't be there any more.
    my $lock = lock_lists();
    my $f = read_found();
    delete @$f{ grep { !$now{$_} && index($f->{$_}[3], "$vol/") == 0 } keys %$f };
    write_found($f);
  }
  {
    my $lock = lock_lists();
    my $f = read_found();
    delete @$f{ grep { !lstat("$MNT/$f->{$_}[3]") } keys %$f };
    write_found($f);
  }
  $end->('ok');
  my $done = "$S{files} files scanned" . ($S{big} ? ", $S{big} larger than $MAX_MB MB left out" : '') . ($S{unread} ? ", $S{unread} could not be read" : '');
  say_log("scan done: $S{found} found; $done");
  if (@new) {
    my $n = @new;
    post_notice('alert', 'antivirus.found', $n == 1 ? 'An infected file was found' : "$n infected files were found",
      join(', ', map { clean($_) } @new[0 .. ($n > 3 ? 2 : $n - 1)]) . ($n > 3 ? ' and ' . ($n - 3) . ' more' : '') . '. See the Antivirus page.');
  }
  elsif (!$S{found}) { post_notice('message', 'antivirus.scan', 'The virus scan found nothing', "$done.") }
}

# Factory reset, or the add-on is removed. What is in quarantine stays, as the
# folders do.
sub reset_all {
  ctl('stop', $U_SCAN, $U_CLAMD, $U_UPDATE);
  for my $d ($CONF, $STATE) {
    my @s = lstat($d);
    next unless @s && S_ISDIR($s[2]) && $s[4] == $>;
    unlink map { "$d/$_" } grep { /\A(?:settings|trusted|status|found|update|lock)\z/ } names_in($d);
  }
  unlink "$STATE.count";
  say_log('settings and results removed; what is in quarantine stays');
}

my $cmd = shift @ARGV // usage();
my %none = (status => \&status, scan => \&start_scan, stop => \&stop_scan, prepare => \&prepare, due => \&due, 'update-needed' => \&update_needed,
            'update-done' => \&update_done, 'job-scan' => \&job_scan, reset => \&reset_all,
            update => sub { setup(); start($U_UPDATE) == 0 or fail('the update could not be started') });
my %some = (set => \&set_settings, quarantine => \&quarantine, trust => \&trust, untrust => \&untrust, restore => \&restore, delete => \&delete_kept);
if ($none{$cmd}) { usage() if @ARGV; $none{$cmd}->() }
elsif ($some{$cmd}) { $some{$cmd}->(@ARGV) }
else { usage() }
exit 0;
