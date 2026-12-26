#!/usr/bin/perl
# Tests for what is done to a volume (volume.pm): made, given an owner and
# permissions, a size limit, a snapshot schedule and snapshots. The Shared
# folders page (t/folders-web.t) and the setup wizard (t/wizard-web.t) call
# these with their forms as the request; here a bare route does.
#
# The module is the real one, against a stub of the easynas helper module.
#
# Run: prove -v t/volume-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }

open(my $real, '<', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
my ($exports) = do { local $/; <$real> } =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
close $real;
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our \@DID;
sub get_addon_info { return { name => \$_[0], program => \$_[0] } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl' } return %TEXT }
sub get_mount_dir  { '$stub/mnt' }
sub users_info  { (zoe => [1001, 'zoe', '', 'users', 0], alice => [1000, 'alice', '', 'users', 0]) }
sub groups_info { (users => [100, 'users']) }
sub get_group_default { 'users' }
sub fs_info     { (ROOT => [], pool => []) }
sub vol_info    { () }
sub root_do     { push \@DID, [\@_]; return (1, '') }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('mnt/pool/data')->make_path;
chmod 0755, $stub->child('mnt/pool/data')->to_string;
unshift @INC, "$stub";

# As the real ones: the number alone in scalar context, and root's is 0.
sub account { my ($id, $name) = @_; return wantarray ? (defined $id ? ($name, 'x', $id) : ()) : $id }
BEGIN {
  *CORE::GLOBAL::getpwnam = sub { my %id = (root => 0, alice => 1000, zoe => 1001); account($id{$_[0] // ''}, @_) };
  *CORE::GLOBAL::getgrnam = sub { my %id = (root => 0, users => 100); account($id{$_[0] // ''}, @_) };
}
require "$root/lib/EasyNAS/Controller/volume.pm";

app->secrets(['test']);
any '/volume' => sub ($c) {
  my $do = $c->param('action');
  my ($fs, $vol) = map { $c->param($_) // '' } qw(fs vol);
  no strict 'refs';
  ${"EasyNAS::Controller::Volume::$_"} = '' for qw(result msg);
  $do =~ /^snap/ ? EasyNAS::Controller::Volume::snap_do($c, $do, $fs, $vol) : &{"EasyNAS::Controller::Volume::$do"}($c);
  my ($res, $msg) = map { ${"EasyNAS::Controller::Volume::$_"} } qw(result msg);
  $c->render(inline => '<div class="alert-<%= $res eq "success" ? "success" : "danger" %>"><%= $msg %></div>', res => $res, msg => $msg);
};
my $t = Test::Mojo->new;

# ---- who one can belong to: the NAS's users or groups by name, then root
is_deeply EasyNAS::Controller::Volume::owners(easynas::users_info()), [qw(alice zoe root)], 'the users by name, then root';
is_deeply EasyNAS::Controller::Volume::owners(easynas::groups_info()), [qw(users root)], '...and the groups';

# What containers, MariaDB and iSCSI ask for can be set here.
@easynas::DID = ();
$t->post_ok('/volume' => form => {action => 'savevol', fs => 'pool', vol => 'data', user => 'root', group => 'root',
  user_perm => 'read&write', group_perm => 'read', others_perm => 'read'})->status_is(200);
is_deeply \@easynas::DID, [[qw(vol owner pool data root root 755)]], 'owner root, mode 755';

# ...and for a new volume.
for (['root', 'root'], ['alice', 'users']) {
  my ($u, $g) = @$_;
  @easynas::DID = ();
  $t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => $u, group => $g,
    user_perm => 'read&write', group_perm => 'read', others_perm => 'deny'})->status_is(200)->element_exists('.alert-success');
  is_deeply \@easynas::DID, [[qw(vol create pool new)], [qw(vol owner pool new), $u, $g, '750']], "a new volume of $u:$g";
}
# Its owner can't be set: anyone could read it, so it doesn't stay.
for my $gone (1, 0) {
  no warnings 'redefine';
  local *EasyNAS::Controller::Volume::root_do = sub { push @easynas::DID, [@_]; return $_[1] eq 'owner' || ($_[1] eq 'delete' && !$gone) ? (0, 'refused') : (1, '') };
  @easynas::DID = ();
  $t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => 'root', group => 'root', scheduled => 1, hourly => 1, daily => 0, weekly => 0})
    ->text_like('.alert-danger', $gone ? qr/was not made/ : qr{pool/new could not be set.*delete it before}, 'the owner can\'t be set: it is said' . ($gone ? '' : ', and that the folder is still there'));
  is_deeply [map { "@$_[0, 1]" } @easynas::DID], ['vol create', 'vol owner', 'vol delete'], '...the empty volume is deleted, and nothing more is done with it';
}
for (['nobody-here', 'users'], ['alice', 'no-such']) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => $_->[0], group => $_->[1]})
    ->text_like('.alert-danger', qr/existing user and group/);
  is_deeply \@easynas::DID, [], "$_->[0]:$_->[1]: no such account, nothing made";
}

# ...with a snapshot schedule, set when it is made.
@easynas::DID = ();
$t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => 'root', group => 'root',
  user_perm => 'read&write', scheduled => 1, hourly => 24, daily => ' 14 ', weekly => ''})->element_exists('.alert-success');
is_deeply \@easynas::DID, [[qw(vol create pool new)], [qw(vol owner pool new root root 700)], [qw(snap set pool new 24 14 0)]],
  '...ticked: the schedule is set once the volume is made';
@easynas::DID = ();
$t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => 'root', group => 'root',
  hourly => 24, daily => 14, weekly => 8});
ok !(grep { $_->[0] eq 'snap' } @easynas::DID), '...unticked: none';
@easynas::DID = ();
$t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => 'root', group => 'root',
  scheduled => 1, hourly => 169, daily => 0, weekly => 0})->text_like('.alert-danger' => qr/0 to 168/);
is_deeply \@easynas::DID, [], '...a number out of range: nothing made';

# ---- scheduled snapshots
my $conf = $stub->child('snapconf');
$EasyNAS::Controller::Volume::SNAP_CONF = "$conf";
is_deeply {EasyNAS::Controller::Volume::schedule_of('pool', 'data')}, {hourly => 0, daily => 0, weekly => 0}, 'no schedule';
is_deeply [EasyNAS::Controller::Volume::snapshots_of('pool', 'data')], [], '...and none taken';
$conf->child('pool')->make_path;
put_file($conf->child('pool', 'data'), "hourly=0\ndaily=7\nweekly=4\n");
my $sd = $stub->child('mnt/pool/.easynas-snapshots/data');
$sd->make_path;
$sd->child($_)->make_path for '@GMT-2026.12.16-08.00.00', '@GMT-2026.12.15-08.00.00', 'not-one';
put_file($sd->child('.manual'), "\@GMT-2026.12.15-08.00.00\n");
is_deeply {EasyNAS::Controller::Volume::schedule_of('pool', 'data')}, {hourly => 0, daily => 7, weekly => 4}, 'a schedule';
is_deeply [map { [@$_[0, 2]] } EasyNAS::Controller::Volume::snapshots_of('pool', 'data')],
  [['@GMT-2026.12.16-08.00.00', 0], ['@GMT-2026.12.15-08.00.00', 1]], 'its snapshots, newest first, only those, the one taken by hand marked';

# saving the schedule; the Samba shares of the volume get Previous Versions
our ($SMB, $RESTARTED) = ("#### data ####\n[data]\npath = $stub/mnt/pool/data\ncomment = data\n", 0);
{
  no warnings 'redefine';
  *EasyNAS::Controller::Volume::get_addon_info = sub { $_[0] eq 'samba' ? { config => '/etc/samba/smb.conf', service => 'smb.service' } : { name => $_[0] } };
  *EasyNAS::Controller::Volume::root_read  = sub { $SMB };
  *EasyNAS::Controller::Volume::root_write = sub { $SMB = $_[1]; 1 };
  *EasyNAS::Controller::Volume::samba_previous_versions = sub { $_[0] =~ /shadow/ ? $_[0] : "$_[0]shadow:snapdir for $_[1]\n" };
  *EasyNAS::Controller::Volume::get_service_status = sub { 1 };
  *EasyNAS::Controller::Volume::service_ctl = sub { $RESTARTED++ if "@_" eq 'restart smb.service'; 1 };
}
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'snapsave', fs => 'pool', vol => 'data', scheduled => 1, hourly => 24, daily => ' 14 ', weekly => '' })
  ->status_is(200)->text_like('.alert-success' => qr/schedule is saved/);
is_deeply \@easynas::DID, [[qw(snap set pool data 24 14 0)]], 'snapsave: the numbers, an empty one 0';
like $SMB, qr{shadow:snapdir for \Q$stub\E/mnt/pool/data$}m, '...its Samba shares get Previous Versions';
is $RESTARTED, 1, '...and Samba is restarted';
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'snapsave', fs => 'pool', vol => 'data', scheduled => 1, hourly => 24, daily => 14, weekly => 8 });
is $RESTARTED, 1, '...once: not again when they have it';
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'snapsave', fs => 'pool', vol => 'data', hourly => 24, daily => 14, weekly => 8 })
  ->text_like('.alert-success' => qr/No more snapshots are taken/);
is_deeply \@easynas::DID, [[qw(snap set pool data 0 0 0)]], 'unticked: no schedule';
for my $bad ({ hourly => 169 }, { daily => 367 }, { weekly => 261 }, { hourly => -1 }, { hourly => '1e2' }, { hourly => '0x1' }) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'snapsave', fs => 'pool', vol => 'data', scheduled => 1, hourly => 1, daily => 1, weekly => 1, %$bad })
    ->text_like('.alert-danger' => qr/0 to 168/);
  is_deeply \@easynas::DID, [], "...@{[ %$bad ]}: refused, nothing saved";
}

# one snapshot: delete, copy
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'snapdelete', fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.15-08.00.00' })
  ->text_like('.alert-success' => qr/snapshot is deleted/);
is_deeply \@easynas::DID, [['snap', 'delete', 'pool', 'data', '@GMT-2026.12.15-08.00.00']], 'snapdelete';
{
  local $ENV{TZ} = 'UTC';
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'snapcopy', fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.16-08.00.00' })
    ->text_like('.alert-success' => qr{now the folder pool/data-20261216-0800});
  is_deeply \@easynas::DID, [['snap', 'copy', 'pool', 'data', '@GMT-2026.12.16-08.00.00', 'data-20261216-0800']], 'snapcopy: named after when it was taken';
}
# rolled back: Samba and NFS, when running, restarted (they had the old one)
{
  local $ENV{TZ} = 'UTC';
  no warnings 'redefine';
  my @svc;
  local *EasyNAS::Controller::Volume::get_addon_info = sub { { name => $_[0], service => "$_[0].service" } };
  local *EasyNAS::Controller::Volume::get_service_status = sub { $_[0] eq 'samba.service' };
  local *EasyNAS::Controller::Volume::service_ctl = sub { push @svc, [@_] };
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'snaprollback', fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.16-08.00.00' })
    ->text_like('.alert-success' => qr{pool/data is back to how it was on 2026-12-16 08:00\. What it held before is kept as a snapshot taken by hand});
  is_deeply \@easynas::DID, [['snap', 'rollback', 'pool', 'data', '@GMT-2026.12.16-08.00.00']], 'snaprollback';
  is_deeply \@svc, [['restart', 'samba.service']], '...Samba restarted (NFS not running: left)';
  @svc = ();
  local *EasyNAS::Controller::Volume::root_do = sub { push @easynas::DID, [@_]; (0, "easynas-root: pool/data is in use by mariadbd(557), jellyfin(90)\n") };
  $t->post_ok('/volume' => form => { action => 'snaprollback', fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.16-08.00.00' })
    ->text_like('.alert-danger' => qr{pool/data is in use \(mariadbd\(557\), jellyfin\(90\)\), so it was not rolled back});
  is_deeply \@svc, [], '...refused: nothing restarted';
  local *EasyNAS::Controller::Volume::root_do = sub { (0, "easynas-root: pool/data is in use: mounted at /var/lib/mysql\n") };
  $t->post_ok('/volume' => form => { action => 'snaprollback', fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.16-08.00.00' })
    ->text_like('.alert-danger' => qr{is in use \(/var/lib/mysql\)});
  local *EasyNAS::Controller::Volume::root_do = sub { (0, "easynas-root: btrfs failed\n") };
  $t->post_ok('/volume' => form => { action => 'snaprollback', fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.16-08.00.00' })
    ->text_like('.alert-danger' => qr{pool/data could not be rolled back\. Its files were not changed});
}
@easynas::DID = ();
{
  no warnings 'redefine';
  local *EasyNAS::Controller::Volume::root_do = sub { (1, 'easynas-root: pool/data: who may open what is in it was not set') };
  for my $do ('snaprollback', 'snapcopy') {
    $t->post_ok('/volume' => form => { action => $do, fs => 'pool', vol => 'data', snapshot => '@GMT-2026.12.16-08.00.00' })
      ->text_like('.alert-danger', qr/choose who can open the folder again/, "$do: done, but not who can open the files in it: said");
  }
  @easynas::DID = ();
}
$t->post_ok('/volume' => form => { action => 'snaprollback', fs => 'pool', vol => 'data', snapshot => '../x' })
  ->text_like('.alert-danger' => qr{could not be rolled back});
is_deeply \@easynas::DID, [], 'snaprollback of no snapshot: refused';
for my $bad ({ snapshot => '../../etc' }, { snapshot => '' }) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'snapdelete', fs => 'pool', vol => 'data', %$bad })->element_exists('.alert-danger');
  is_deeply \@easynas::DID, [], "snapdelete @{[ %$bad ]}: refused";
}

# one now, by hand
@easynas::DID = ();
$SMB = "#### data ####\n[data]\npath = $stub/mnt/pool/data\n";
$t->post_ok('/volume' => form => { action => 'snaptake', fs => 'pool', vol => 'data' })
  ->text_like('.alert-success' => qr{Snapshot of pool/data taken});
is_deeply \@easynas::DID, [[qw(snap take pool data)]], 'snaptake';
like $SMB, qr{shadow:snapdir for}, '...its Samba shares get Previous Versions';
{
  no warnings 'redefine';
  local *EasyNAS::Controller::Volume::root_do = sub { push @easynas::DID, [@_]; (0, 'no') };
  $t->post_ok('/volume' => form => { action => 'snaptake', fs => 'pool', vol => 'data' })
    ->text_like('.alert-danger' => qr{snapshot of pool/data could not be taken}, '...a failure says so');
}
# ---- size limits (quotas)
$stub->child('mnt/pool/other')->make_path;
is EasyNAS::Controller::Volume::quota_of('pool', 'data'), undef, 'quotas off: none';
our $QUOTAS = { 5 => [16384, undef], 256 => [1610612736, 10737418240], 257 => [0, undef] };
{
  no warnings 'redefine';
  *EasyNAS::Controller::Volume::fs_quotas  = sub { $_[0] eq "$stub/mnt/pool" ? $QUOTAS : undef };
  *EasyNAS::Controller::Volume::root_query = sub { $_[0] eq 'subvolumes' ? ("ID 256 gen 9 top level 5 path data\n", "ID 257 gen 9 top level 5 path other\n") : () };
}
is_deeply EasyNAS::Controller::Volume::quota_of('pool', 'data'), [1610612736, 10737418240], 'what is counted, and the limit';
is_deeply EasyNAS::Controller::Volume::quota_of('pool', 'other'), [0, undef], '...none';
for (['500', 'GB', 500 * 1024**3], ['1.5', 'TB', int(1.5 * 1024**4)], [' 2,5 ', 'GB', int(2.5 * 1024**3)], ['', 'GB', 'none']) {
  my ($n, $u, $bytes) = @$_;
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'save_limit', fs => 'pool', vol => 'data', limit => $n, unit => $u })
    ->status_is(200)->element_exists('.alert-success');
  is_deeply \@easynas::DID, [['vol', 'limit', 'pool', 'data', $bytes], ['sizes']], "limit \"$n\" $u: $bytes, and the shares' sizes";
}
for my $bad (['0', 'GB'], ['-1', 'GB'], ['1e3', 'GB'], ['10', 'PB'], ['ten', 'GB'], ['1234567', 'GB']) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'save_limit', fs => 'pool', vol => 'data', limit => $bad->[0], unit => $bad->[1] })
    ->text_like('.alert-danger' => qr/number above 0/);
  is_deeply \@easynas::DID, [], "limit @$bad: refused";
}
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'save_limit', fs => 'ROOT', vol => 'data', limit => 1, unit => 'GB' })->element_exists('.alert-danger');
is_deeply \@easynas::DID, [], 'not on the system';

# ...and when a volume is made
my %new = (action => 'createvol', fs => 'pool', name => 'new', user => 'alice', group => 'users',
           user_perm => 'read&write', group_perm => 'read', others_perm => 'deny');
@easynas::DID = ();
$t->post_ok('/volume' => form => { %new, limit => '20', unit => 'GB' })->element_exists('.alert-success');
is_deeply \@easynas::DID, [[qw(vol create pool new)], [qw(vol owner pool new alice users 750)], ['vol', 'limit', 'pool', 'new', 20 * 1024**3], ['sizes']],
  'made with its limit';
@easynas::DID = ();
$t->post_ok('/volume' => form => { %new, limit => '' })->element_exists('.alert-success');
is_deeply \@easynas::DID, [[qw(vol create pool new)], [qw(vol owner pool new alice users 750)]], '...or none';
@easynas::DID = ();
$t->post_ok('/volume' => form => { %new, limit => 'lots', unit => 'GB' })->text_like('.alert-danger' => qr/number above 0/);
is_deeply \@easynas::DID, [], 'a limit that is none: nothing made';

done_testing;
