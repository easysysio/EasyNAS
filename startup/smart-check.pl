#!/usr/bin/perl
#========================================================================
# smart-check.pl -- what each disk says of its own health (SMART), for the
# pages to read without running smartctl themselves; and a short self-test of
# each disk once a week. easynas-smart.timer runs it a minute after each start
# and then every hour.
#
# A disk that sleeps is not woken: what it said last stays, and its test waits
# until it is up. A disk without SMART (most virtual ones) is "unknown".
#
# /run/easynas-smart/<disk>, readable by all, one key=value a line:
#   time            when it was read
#   model, serial
#   smart           1: the disk has SMART; 0: it hasn't, or it couldn't be read
#   state           good | wearing | failing | unknown
#   passed          its own verdict: 1 PASSED, 0 FAILED, "" not given
#   reallocated, pending, uncorrectable, media_errors, critical_warning
#                   the counts that tell a disk is starting to go ("" not given)
#   test, test_passed, testing
#                   its last self-test as it says it ("" none yet), 1/0/"",
#                   and how much of a running one is left (%)
#   test_started    when this program last started one (epoch, 0 never)
# /etc/easynas/smart/<serial>.test, root's: when its last test was started,
# kept over restarts.
#
#   wearing: sectors it had to move away from or can't read, or NVMe media
#            errors. Some disks live long with a few; more of them means it goes.
#   failing: its verdict is FAILED, its last self-test failed, or (NVMe) it
#            warns of its spare, its reliability, or that it went read-only.
#
# Runs as root. This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
use strict;
use warnings;
use JSON::PP ();
use POSIX ();

$ENV{PATH} = '/usr/sbin:/usr/bin:/sbin:/bin' unless defined $ENV{EASYNAS_BIN_DIR};
$ENV{LC_ALL} = 'C';

# t/smart-check.t points these elsewhere.
my $BIN    = defined $ENV{EASYNAS_BIN_DIR} ? "$ENV{EASYNAS_BIN_DIR}/" : '';
my $PREFIX = $ENV{EASYNAS_ROOT_PREFIX} // '';
my $OUT    = "$PREFIX/run/easynas-smart";
my $KEEP   = "$PREFIX/etc/easynas/smart";
my $NOW    = $ENV{EASYNAS_NOW} // time;
my $WEEK   = 7 * 24 * 3600;
my $STANDBY = 3;          # smartctl's exit status for "asleep: not read"

$| = 1;
sub say_log { print "smart: @_\n" }

sub smartctl {            # (exit status, output); no shell
  my @args = @_;
  my $pid = open(my $fh, '-|') // return (1, '');
  if (!$pid) { open(STDERR, '>', '/dev/null'); no warnings 'exec'; exec { "${BIN}smartctl" } 'smartctl', @args; POSIX::_exit(127) }
  local $/;
  my $s = <$fh> // '';
  close $fh;
  return ($? >> 8, $s);
}

sub read_kv {
  my ($f) = @_;
  my %h;
  open(my $fh, '<', $f) or return;
  while (my $l = <$fh>) { $h{$1} = $2 if $l =~ /^(\w+)=(.*)$/ }
  close $fh;
  return \%h;
}

sub write_kv {            # in one step: a page never reads half of it
  my ($f, $h) = @_;
  open(my $fh, '>', "$f.new") or return;
  print $fh map { my $v = $h->{$_} // ''; $v =~ s/[\r\n]/ /g; "$_=$v\n" } sort keys %$h;
  close $fh;
  chmod 0644, "$f.new";
  rename "$f.new", $f;
}

# The disks, as the pages list them.
sub disks {
  opendir(my $dh, "$PREFIX/sys/block") or return ();
  my @d = sort grep { /^(?:(?:[shv]|xv)d[a-z]+|nvme\d+n\d+|mmcblk\d+)$/ } readdir $dh;
  closedir $dh;
  return grep { my $fh; open($fh, '<', "$PREFIX/sys/block/$_/size") && (<$fh> // 0) =~ /^[1-9]/ } @d;
}

sub num { my ($v) = @_; return '' unless defined $v; return $v =~ /^\s*(\d+)/ ? $1 : '' }

sub read_disk {
  my ($name, $old) = @_;
  my ($rc, $out) = smartctl('-j', '-a', '-n', "standby,$STANDBY", "/dev/$name");
  return undef if $rc == $STANDBY;
  my $j = eval { JSON::PP->new->decode($out) } // {};
  my %h = (time => $NOW, model => $j->{model_name} // '', serial => $j->{serial_number} // '',
           test_started => $old->{test_started} // 0);
  my $has = $j->{smart_status} || $j->{nvme_smart_health_information_log} || $j->{ata_smart_attributes};
  $h{smart} = ($has && (($j->{smart_support} // {})->{available} // 1)) ? 1 : 0;
  $h{passed} = exists(($j->{smart_status} // {})->{passed}) ? ($j->{smart_status}{passed} ? 1 : 0) : '';

  my %attr = map { ($_->{id} // 0) => $_ } @{ ($j->{ata_smart_attributes} // {})->{table} // [] };
  my $raw = sub { my $a = $attr{$_[0]} or return ''; return num(($a->{raw} // {})->{string} // ($a->{raw} // {})->{value}) };
  $h{reallocated}   = $raw->(5);
  $h{reallocated}   = num($j->{scsi_grown_defect_list}) if $h{reallocated} eq '';
  $h{pending}       = $raw->(197);
  $h{uncorrectable} = $raw->(198);
  my $nv = $j->{nvme_smart_health_information_log} // {};
  $h{media_errors}     = num($nv->{media_errors});
  $h{critical_warning} = num($nv->{critical_warning});

  # Its last self-test: ATA's log is newest first; so is NVMe's.
  @h{qw(test test_passed testing)} = ('', '', '');
  if (my ($t) = @{ (($j->{ata_smart_self_test_log} // {})->{standard} // {})->{table} // [] }) {
    my $v = ($t->{status} // {})->{value} // 0;
    $h{test} = join(': ', grep { $_ ne '' } ($t->{type} // {})->{string} // '', ($t->{status} // {})->{string} // '');
    # The byte's upper half is the result; the lower, what was left to test.
    my $r = $v >> 4;
    $h{test_passed} = $r == 0 ? 1 : ($r >= 3 && $r <= 8) ? 0 : '';
  }
  my $st = (($j->{ata_smart_data} // {})->{self_test} // {})->{status} // {};
  $h{testing} = $st->{remaining_percent} // '' if (($st->{value} // 0) >> 4) == 15;
  my $nl = $j->{nvme_self_test_log} // {};
  if (my ($t) = @{ $nl->{table} // [] }) {
    my $v = ($t->{self_test_result} // {})->{value} // 0;
    $h{test} = join(': ', grep { $_ ne '' } ($t->{self_test_code} // {})->{string} // '', ($t->{self_test_result} // {})->{string} // '');
    $h{test_passed} = ($v == 0) ? 1 : ($v >= 5 && $v <= 7) ? 0 : '';
  }
  if ((($nl->{current_self_test_operation} // {})->{value} // 0) != 0) {
    my $done = $nl->{current_self_test_completion_percent};
    $h{testing} = defined $done ? 100 - $done : 50;
  }

  $h{state} = !$h{smart} ? 'unknown'
            : ($h{passed} eq '0' || $h{test_passed} eq '0' || (($h{critical_warning} || 0) & (1 | 4 | 8))) ? 'failing'
            : (grep { ($h{$_} || 0) > 0 } qw(reallocated pending uncorrectable media_errors)) ? 'wearing'
            : 'good';
  return \%h;
}

# A short self-test, a week after the last one this program started.
sub test_due {
  my ($name, $h) = @_;
  return unless $h->{smart} && $h->{testing} eq '';
  my $id = $h->{serial} ne '' ? $h->{serial} : $name;
  $id =~ s/[^A-Za-z0-9_.-]/_/g;
  my $f = "$KEEP/$id.test";
  my $last = 0;
  if (open(my $fh, '<', $f)) { ($last) = (<$fh> // '') =~ /^(\d+)/; $last //= 0; close $fh }
  $h->{test_started} = $last;
  return if $NOW - $last < $WEEK;
  my ($rc) = smartctl('-t', 'short', "/dev/$name");
  say_log("$name: " . ($rc == 0 ? 'its weekly short self-test started' : "it could not start a self-test ($rc); again in a week"));
  # Also when it couldn't: a disk that can't test is not asked every hour.
  if (open(my $fh, '>', $f)) { print $fh "$NOW\n"; close $fh }
  $h->{test_started} = $NOW;
  $h->{testing} = 100 if $rc == 0;
}

-d $OUT or mkdir($OUT, 0755) or die "smart-check: $OUT: $!\n";
chmod 0755, $OUT;
-d $KEEP or mkdir($KEEP, 0755);
my %seen;
for my $name (disks()) {
  $seen{$name} = 1;
  my $old = read_kv("$OUT/$name") // {};
  my $h = read_disk($name, $old) or next;          # asleep: as it was
  say_log("$name: $h->{state} (it was " . ($old->{state} // "not read") . ")") if ($old->{state} // $h->{state}) ne $h->{state};
  test_due($name, $h);
  write_kv("$OUT/$name", $h);
}
# Disks no longer there.
opendir(my $dh, $OUT);
unlink map { "$OUT/$_" } grep { !/^\./ && !$seen{$_} } readdir $dh;
closedir $dh;
exit 0;
