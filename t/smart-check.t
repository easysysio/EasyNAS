#!/usr/bin/perl
# Tests for startup/smart-check.pl: what each disk says of its health, for the
# pages, and its weekly self-test. smartctl is a fake that answers in JSON, as
# the real one does with -j. Run: prove -v t/smart-check.t   (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp 'tempdir';
use File::Path 'make_path';
use FindBin;

my $script = "$FindBin::Bin/../startup/smart-check.pl";
my $d = tempdir(CLEANUP => 1);
my $r = "$d/root";
sub put   { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; return scalar(<$fh>) // '' }
sub kv    { my %h = slurp($_[0]) =~ /^(\w+)=(.*)$/mg; return \%h }
make_path("$d/bin", "$d/json", "$r/run", "$r/etc/easynas");
for (qw(sda sdb sdc nvme0n1 vda sdz)) { make_path("$r/sys/block/$_"); put("$r/sys/block/$_/size", $_ eq 'sdz' ? "0\n" : "1000\n") }
make_path("$r/sys/block/loop0"); put("$r/sys/block/loop0/size", "8\n");
put("$d/bin/smartctl", <<"SH");
#!/bin/sh
echo "smartctl \$*" >> $d/calls
for last; do :; done
n=\${last#/dev/}
case "\$1" in
  -t) exit \$(cat $d/test-rc 2>/dev/null || echo 0) ;;
esac
[ -e $d/asleep-\$n ] && exit 3
cat $d/json/\$n 2>/dev/null || { echo '{"smartctl":{"messages":[{"string":"Unable to detect device type","severity":"error"}]}}'; exit 1; }
exit \$(cat $d/rc-\$n 2>/dev/null || echo 0)
SH
chmod 0755, "$d/bin/smartctl";
@ENV{qw(EASYNAS_BIN_DIR EASYNAS_ROOT_PREFIX)} = ("$d/bin", $r);

sub ata {
  my (%o) = @_;
  my @attr = map { { id => $_->[0], name => $_->[1], raw => { value => $_->[2], string => "$_->[2]" . ($_->[0] == 5 ? '' : ' (x)') } } }
             [5, 'Reallocated_Sector_Ct', $o{re} // 0], [9, 'Power_On_Hours', 1234], [197, 'Current_Pending_Sector', $o{pe} // 0],
             [198, 'Offline_Uncorrectable', $o{un} // 0];
  my $j = { device => { name => '/dev/x', protocol => 'ATA' }, model_name => 'WDC WD40EFRX', serial_number => $o{serial} // 'WD-1',
            smart_support => { available => JSON::PP::true(), enabled => JSON::PP::true() },
            smart_status => { passed => $o{failed} ? JSON::PP::false() : JSON::PP::true() },
            ata_smart_attributes => { table => \@attr },
            ata_smart_data => { self_test => { status => $o{testing} ? { value => 249, string => 'in progress', remaining_percent => 90 } : { value => 0, string => 'completed without error' } } } };
  $j->{ata_smart_self_test_log} = { standard => { table => [ { type => { string => 'Short offline' }, status => { value => $o{test}, string => $o{test} ? 'Completed: read failure' : 'Completed without error', passed => $o{test} ? JSON::PP::false() : JSON::PP::true() } } ] } } if defined $o{test};
  return JSON::PP->new->encode($j);
}
require JSON::PP;
my $nvme = sub {
  my (%o) = @_;
  return JSON::PP->new->encode({ device => { protocol => 'NVMe' }, model_name => 'Samsung SSD 980', serial_number => 'S6', smart_status => { passed => JSON::PP::true() },
    nvme_smart_health_information_log => { critical_warning => $o{cw} // 0, media_errors => $o{me} // 0 },
    nvme_self_test_log => { current_self_test_operation => { value => 0 }, table => [ { self_test_code => { string => 'Short' }, self_test_result => { value => 0, string => 'Completed without error' } } ] } });
};
put("$d/json/sda", ata(serial => 'WD-A'));
put("$d/json/sdb", ata(serial => 'WD-B', re => 8, pe => 2));
put("$d/json/sdc", ata(serial => 'WD-C', failed => 1)); put("$d/rc-sdc", "8\n");
put("$d/json/nvme0n1", $nvme->());

my $NOW = 2_000_000_000;
sub run { unlink "$d/calls"; local $ENV{EASYNAS_NOW} = $_[0] // $NOW; my $out = `$^X $script 2>&1`; return ($? >> 8, slurp("$d/calls"), $out) }
my ($rc, $calls, $out) = run();
is $rc, 0, 'read';
my $o = "$r/run/easynas-smart";
is_deeply [sort map { s{.*/}{}r } glob("$o/*")], [qw(nvme0n1 sda sdb sdc vda)], 'a file for each disk; none for an empty or a loop device';
is +(stat $o)[2] & 0777, 0755, '...that the pages can read';
is +(stat "$o/sda")[2] & 0777, 0644;
my $a = kv("$o/sda");
is_deeply [@$a{qw(smart state passed reallocated pending uncorrectable model serial time)}], [1, 'good', 1, 0, 0, 0, 'WDC WD40EFRX', 'WD-A', $NOW], 'a good disk';
is_deeply [@{kv("$o/sdb")}{qw(state reallocated pending)}], ['wearing', 8, 2], 'one that had to move sectors: wearing';
is_deeply [@{kv("$o/sdc")}{qw(state passed)}], ['failing', 0], 'its verdict is FAILED: failing (whatever smartctl exits with)';
is_deeply [@{kv("$o/nvme0n1")}{qw(state media_errors critical_warning test test_passed)}], ['good', 0, 0, 'Short: Completed without error', 1], 'an NVMe disk';
is_deeply [@{kv("$o/vda")}{qw(smart state)}], [0, 'unknown'], 'no SMART (virtual): unknown, not bad';
# The weekly test: none started yet, so now, on each disk that has SMART.
is_deeply [sort grep { /-t short/ } split /\n/, $calls], [map { "smartctl -t short /dev/$_" } qw(nvme0n1 sda sdb sdc)], 'a self-test on each, the first time';
ok -e "$r/etc/easynas/smart/WD-A.test", '...noted, by serial';
is kv("$o/sda")->{test_started}, $NOW, '...and said';
like $out, qr/sda: its weekly short self-test started/, '...and logged';

($rc, $calls) = run($NOW + 3600);
unlike $calls, qr/-t short/, 'an hour later: no new test';
($rc, $calls) = run($NOW + 7 * 86400);
like $calls, qr{-t short /dev/sda$}m, 'a week later: again';

put("$d/json/sda", ata(serial => 'WD-A', testing => 1));
($rc, $calls) = run($NOW + 14 * 86400);
unlike $calls, qr{-t short /dev/sda$}m, 'one runs: no other';
is kv("$o/sda")->{testing}, 90, '...how much of it is left';
put("$d/json/sda", ata(serial => 'WD-A', test => 0x79));   # (0x7: it could not read; 0x9: with 90% to go)
(undef, undef, $out) = run($NOW + 14 * 86400);
is_deeply [@{kv("$o/sda")}{qw(state test test_passed)}], ['failing', 'Short offline: Completed: read failure', 0], 'its self-test failed: failing';
like $out, qr/sda: failing \(it was good\)/, '...logged when it changes';
put("$d/json/sda", ata(serial => 'WD-A', test => 0x10));
run($NOW + 14 * 86400);
is_deeply [@{kv("$o/sda")}{qw(state test_passed)}], ['good', ''], 'a test that was stopped: no verdict';
put("$d/json/sda", ata(serial => 'WD-A', test => 0));
run($NOW + 14 * 86400);
is kv("$o/sda")->{test_passed}, 1, 'one that passed';

put("$d/json/nvme0n1", $nvme->(me => 3));
run(); is kv("$o/nvme0n1")->{state}, 'wearing', 'NVMe media errors: wearing';
put("$d/json/nvme0n1", $nvme->(cw => 2));
run(); is kv("$o/nvme0n1")->{state}, 'good', 'too warm: no more than that';
put("$d/json/nvme0n1", $nvme->(cw => 4));
run(); is kv("$o/nvme0n1")->{state}, 'failing', 'its reliability degraded: failing';

# Asleep: not woken; what it said stays.
my $before = slurp("$o/sdb");
put("$d/asleep-sdb", '');
($rc, $calls) = run($NOW + 30 * 86400);
like $calls, qr{-n standby,3 /dev/sdb$}m, 'asked not to wake it';
unlike $calls, qr{-t short /dev/sdb}, '...no test for it';
is slurp("$o/sdb"), $before, '...and what it said stays';
unlink "$d/asleep-sdb";

# A disk that can't test is not asked every hour.
put("$d/test-rc", "4\n");
(undef, $calls, $out) = run($NOW + 60 * 86400);
like $out, qr/could not start a self-test/, 'a disk that cannot test: said';
(undef, $calls) = run($NOW + 60 * 86400 + 3600);
unlike $calls, qr/-t short/, '...and not asked again within the week';
unlink "$d/test-rc";

# Gone.
unlink "$d/json/sdc"; system('rm', '-r', "$r/sys/block/sdc");
run();
ok !-e "$o/sdc", 'a disk that is gone: its file too';
done_testing;
