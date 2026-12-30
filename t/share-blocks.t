#!/usr/bin/perl
# Tests for drop_block and get_block (easynas.pm), which take one share, module
# or client out of a configuration file: also when its last line was edited
# away by hand, what follows is someone else's and stays.
#
# Run: prove -v t/share-blocks.t      (core Perl)
use strict;
use warnings;
use Test::More;
use FindBin;

open(my $fh, '<', "$FindBin::Bin/../lib/EasyNAS/Controller/easynas.pm") or die $!;
my $s = do { local $/; <$fh> };
for my $n (qw(drop_block get_block blocks)) { $s =~ /^(sub $n\b(?:[^\n]*\}\n|.*?^\}))/ms or die "no $n"; eval "$1 1" or die $@ }

my $global = "[global]\n\tworkgroup = HOME\n\n";
sub share { my ($n) = @_; return "#### $n ####\n[$n]\npath = /mnt/data/$n\ncomment = $n\n" }
my @of = (qr/^#### music ####\s*$/, qr/^comment = music\s*$/);
my $all = $global . share('docs') . share('music') . share('photos');
is drop_block($all, @of), $global . share('docs') . share('photos'), 'one share out, the others stay';
is get_block($all, @of), share('music'), 'the share itself';
is get_block($all, qr/^#### nosuch ####/, qr/^x/), '', 'one that is not there';
is drop_block($all, qr/^#### nosuch ####/, qr/^x/), $all, '...nothing goes';

(my $edited = $all) =~ s/^comment = music\n/comment = My music\n/m;
is drop_block($edited, @of), $global . share('docs') . share('photos'), 'its last line was changed by hand: only it goes';
is get_block($edited, @of), share('music') =~ s/comment = music/comment = My music/r, '...and it is read whole';
my $hand = "[backup]\npath = /mnt/data/backup\n";
is drop_block($global . share('music') =~ s/^comment.*\n//mr . $hand . share('docs'), @of), $global . $hand . share('docs'),
  '...also when a section written by hand follows';
my $left = $global . share('docs') . share('photos');
is drop_block($edited . $edited, @of), $left . $left, 'every one of that name';
is drop_block(undef, @of), '', 'no file';

my $clients = "#### ap ####\nclient ap {\n  secret = x\n}\n#### switch ####\nclient switch {\n}\n";
is drop_block($clients, qr/^#### ap ####\s*$/, qr/^\}/), "#### switch ####\nclient switch {\n}\n", 'a RADIUS client';
done_testing;
