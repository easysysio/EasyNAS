#!/usr/bin/perl
# The NAS ID (docs/registration-design.md): firstboot.sh makes it once and
# keeps it. check_update.pl sends it with the statistics, unless they are off.
#
# Run: prove -v t/nas-id.t      (core Perl only)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
my $d = tempdir(CLEANUP => 1);
sub slurp { open(my $f, '<', $_[0]) or return undef; local $/; return <$f> }
sub put   { open(my $f, '>', $_[0]) or die "$_[0]: $!"; print $f $_[1]; close $f }

# firstboot.sh's function by itself (the rest needs a NAS).
my ($fn) = slurp("$root/startup/firstboot.sh") =~ /^(nas_id\(\) \{\n.*?^\}\n)/ms;
ok $fn, 'firstboot.sh makes the ID' or BAIL_OUT('no nas_id()');
$fn = "mv() { shift; command mv -f \"\$@\"; }\n$fn" if $^O eq 'darwin';    # its mv has no -T
sub make { my ($uuid) = @_; put("$d/uuid", $uuid);
  local $ENV{CONF_DIR} = $d; local $ENV{UUID_SOURCE} = "$d/uuid";
  system('bash', '-c', "umask 077\n${fn}nas_id"); return slurp("$d/nas.id") // '' }

my ($a, $b) = map { "$_\n" } qw(0f8fad5b-d9cb-469f-a165-70867728950e 7c9e6679-7425-40de-944b-e07fc1f90ae7);
is make($a), $a, 'the first start makes one';
is sprintf('%o', (stat "$d/nas.id")[2] & 07777), '644', '...the web interface can read it, only root write it';
is make($b), $a, 'the next start keeps it';
for my $bad ('', "not an id\n", "0f8fad5b-d9cb-469f-a165-70867728950e; reboot\n") {
  put("$d/nas.id", $bad);
  is make($b), $b, 'one that is no ID is made again';
}
put("$d/elsewhere", $a);
unlink "$d/nas.id"; symlink "$d/elsewhere", "$d/nas.id";
is make($b), $b, 'a link is replaced';
ok !-l "$d/nas.id", '...by a file';
is slurp("$d/elsewhere"), $a, '...and not written through';
put("$d/nas.id", '');
is make(''), '', 'nothing to make it from: no made-up one';
is_deeply [glob "$d/.seed.*"], [], 'nothing is left behind';

# check_update.pl's statistics by themselves, with a curl that only writes down
# how it was called.
my ($part) = slurp("$root/startup/check_update.pl") =~ /^(##### Statistics #.*?)^####### Refresh Repo/ms;
ok $part, 'check_update.pl sends statistics' or BAIL_OUT('no statistics');
put("$d/curl", "#!/bin/sh\necho \"\$*\" >> $d/calls\n");
chmod 0755, "$d/curl";
put("$d/version", "EasyNAS-9.9-1\n");
$part =~ s{/etc/easynas/}{$d/}g;
$part =~ s{/etc/ImageVersion}{$d/version};
$part =~ s{/usr/bin/cat}{cat}g;
$part =~ s{`curl}{`$d/curl}g;
sub calls { unlink "$d/calls"; eval "$part; 1" or die $@; return slurp("$d/calls") // '' }
put("$d/nas.id", $a);
like calls(), qr{\A.*--proto =https .*https://my\.easynas\.org/api/1/statistics -d nas=0f8fad5b-d9cb-469f-a165-70867728950e&arch=\w+&version=9\.9-1\n\z}, '...to the portal: the NAS ID, the processor type and the version, nothing else';
put("$d/version", "EasyNAS-9.9;reboot\n");
is calls(), '', '...nothing that is not a version: it goes into a command of root\'s';
put("$d/version", "EasyNAS-9.9-1\n");
put("$d/nas.id", "\$(reboot)\n");
is calls(), '', '...or not an ID';
unlink "$d/nas.id";
is calls(), '', '...and nothing when there is none';
put("$d/nas.id", $a);
like calls(), qr/nas=0f8f/, 'an ID again: sent again';
put("$d/stats.off", '');
is calls(), '', 'turned off: nobody is told anything';
done_testing;
