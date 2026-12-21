#!/usr/bin/perl
# easynas.pm's domain accounts: the list the root helper keeps, read only
# while this NAS is in a domain; the one check of who is a person; and the
# Users and Groups pages' lists, where an added account the domain no longer
# has shows as missing. (A real domain account can't be faked here: getpwnam
# reads this machine's own accounts.)
#
# Run: prove -v t/domain-accounts.t      (needs Number::Bytes::Human)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../lib/EasyNAS/Controller";

plan skip_all => "needs $_" for grep { !eval "require $_; 1" } qw(Number::Bytes::Human);
require easynas;
easynas->import;

my $d = tempdir(CLEANUP => 1);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
$easynas::DIR_CONF  = "$d/easynas-directory.conf";
$easynas::DIR_ACCTS = "$d/easynas-directory-accounts";

put($easynas::DIR_ACCTS, "# EasyNAS\nuser 1011448 alice\ngroup 1011447 staff\nuser 1000 local\nuser 1011449 bad;name\nother 1011450 x\nuser 1011451 bob\n");

# An account's groups while joined: the NAS's own only. winbind can give a
# local account a domain user's groups when the names match.
{
  no warnings 'redefine';
  my %gid = (users => 100, staff => 1000, wheel => 10, domain_users => 1000513, lab_staff => 1011447, 'BUILTIN\\users' => 900001, nosuch => undef);
  local *easynas::group_gid = sub { $gid{$_[0]} };
  is easynas::nas_groups_only('users domain_users staff lab_staff BUILTIN\\users wheel nosuch', { users => 1, staff => 1 }),
     'users staff wheel nosuch', 'the domain\'s groups and winbind\'s BUILTIN ones are left out';
  is easynas::nas_groups_only('users domain_users lab_staff', { users => 1, lab_staff => 1 }),
     'users lab_staff', '...but not one added as a NAS group';
  is easynas::nas_groups_only('', {}), '', 'none: none';
}

# Not joined: no domain accounts, whatever the list says
ok !directory_joined(), 'no settings: not joined';
is_deeply domain_accounts(), { user => {}, group => {} }, '...so no domain accounts';
my %users = users_info();
ok !(grep { ($_->[5] // '') ne 'local' } values %users), '...and the Users page lists local accounts only';

put($easynas::DIR_CONF, "# dc = 192.168.7.11\nrealm = LAB.TEST\n");
ok !directory_joined(), 'settings without "security = ads": not joined';

put($easynas::DIR_CONF, "# dc = 192.168.7.11\nsecurity = ads\nrealm = LAB.TEST\nworkgroup = LAB\n");
ok directory_joined(), 'joined';
is_deeply domain_accounts(), { user => { 1011448 => 'alice', 1011451 => 'bob' }, group => { 1011447 => 'staff' } },
  '...the added accounts: only well-formed lines in the domain range';

# This machine has no such accounts: they show as missing, and are no person
%users = users_info();
SKIP: {
  skip 'this machine resolves uid 1011448', 4 if getpwuid(1011448);
  is_deeply $users{alice}, [1011448, 'alice', '', '', 0, 'missing'], 'an added user the domain no longer has: missing';
  ok $users{bob} && $users{bob}[5] eq 'missing', '...each of them';
  is person_uid('alice'), undef, '...and no person: no sign-in, no file manager';
  my %groups = groups_info();
  is_deeply $groups{staff}, [1011447, 'staff', 'missing'], 'an added group the domain no longer has: missing';
}
ok !(grep { $_->[0] =~ /^\d+$/ && $_->[0] > 60000 && $_->[0] < 1000000 } values %users), 'no service account (systemd\'s range) is listed';
is +(grep { ($_->[5] // '') eq 'local' } values %users) + 0, scalar(grep { $_->[0] >= 1000 && $_->[0] <= 60000 } values %users),
  'every local one is in 1000-60000';

# The person check
is person_uid('root'), undef, 'root is no person';
is person_uid('nobody'), undef, 'nobody is no person';
is person_uid('easynas'), undef, 'the service account is no person';
is person_uid('x;id'), undef, 'a name that is not one: no person';
is person_uid(undef), undef, 'no name: no person';
my ($local) = grep { $users{$_}[5] eq 'local' && $_ !~ /^(?:easynas|nobody)$/ } sort keys %users;
SKIP: {
  skip 'no account in 1000-60000 here', 1 unless $local;
  is person_uid($local), $users{$local}[0], "a local NAS account is a person ($local)";
}

done_testing;
