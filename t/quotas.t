#!/usr/bin/perl
# Volume size limits: easynas.pm's fs_quotas reads "btrfs qgroup show --raw
# -r -e" (through easynas-root query qgroups), as it is there (taken out of
# it, so no other module is needed).
#
# Run: prove -v t/quotas.t      (core Perl)
use strict;
use warnings;
use Test::More;
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
open(my $fh, '<', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
my $module = do { local $/; <$fh> };
my ($src) = $module =~ /^(sub fs_quotas\n\{\n.*?^\}\n)/ms or die 'no fs_quotas in easynas.pm';
our ($OUT, @ASKED);
eval "package Q; sub root_query { push \@main::ASKED, [\@_]; split /^/, \$main::OUT } $src; 1" or die $@;

$OUT = <<'OUT';
Qgroupid    Referenced    Exclusive   Max referenced   Max exclusive   Path 
--------    ----------    ---------   --------------   -------------   ---- 
0/5              16384        16384             none            none   <toplevel>
0/256        1610612736   1610612736     10737418240            none   data
0/257                0            0             none            none   <stale>
1/100            12345        12345             none            none   
OUT
is_deeply Q::fs_quotas('/mnt/pool'), { 5 => [16384, undef], 256 => [1610612736, 10737418240], 257 => [0, undef] },
  'what each volume holds, and its limit (none: undef); not a group of them (1/100)';
is_deeply \@ASKED, [['qgroups', '/mnt/pool']], '...asked of the helper';
$OUT = "Qgroupid Referenced Exclusive Max referenced Max exclusive\n-------- ---------- --------- -------------- -------------\n0/5 16384 16384 none none\n";
is_deeply Q::fs_quotas('/mnt/pool'), { 5 => [16384, undef] }, 'without the Path column (older btrfs-progs)';
$OUT = '';
is Q::fs_quotas('/mnt/pool'), undef, 'quotas off (nothing said): undef';

done_testing;
