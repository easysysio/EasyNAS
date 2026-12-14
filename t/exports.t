#!/usr/bin/perl
# The pages call easynas.pm's functions by their bare names, so each one they
# use must be in its @EXPORT. One that isn't is only noticed when the page
# gets to the call: the filesystem settings page was an error page in 2.0.0 to
# 2.0.3 (mount_table).
#
# Run: prove -v t/exports.t      (core Perl)
use strict;
use warnings;
use Test::More;
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
sub slurp { open(my $fh, '<', $_[0]) or die "$_[0]: $!"; local $/; my $s = <$fh>; $s =~ s/^\s*#.*$//mg; return $s }

my $module = slurp("$root/lib/EasyNAS/Controller/easynas.pm");
my ($list) = $module =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
my %exported = map { $_ => 1 } split ' ', $list;
my %defined  = map { $_ => 1 } $module =~ /^sub (\w+)/mg;
ok $defined{$_}, "$_ is exported, and there is one" for sort keys %exported;

for my $f ("$root/lib/EasyNAS.pm", glob("$root/lib/EasyNAS/Controller/*.pm"), glob("$root/templates/*/*.ep")) {
  next if $f =~ m{/easynas\.pm$};
  my $s = slurp($f);
  my %own = map { $_ => 1 } $s =~ /\bsub (\w+)/g;
  my @missing = grep { !$exported{$_} && !$own{$_} && $s =~ /(?<![\w:>\$\@%'"{-])&?$_\s*\(/ } sort keys %defined;
  is "@missing", '', substr($f, length($root) + 1) . ' calls nothing that is not exported';
}

done_testing;
