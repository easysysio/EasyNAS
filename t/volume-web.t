#!/usr/bin/perl
# Tests for who the Volumes page lets a volume belong to: the NAS's users and
# groups, and root (which containers, MariaDB and iSCSI need). The settings
# form shows the owner the volume has, so saving it changes nothing else.
#
# The controller and templates are the real ones, against a stub of the
# easynas helper module.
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
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
$stub->child('mnt/pool/data')->make_path;
chmod 0755, $stub->child('mnt/pool/data')->to_string;
unshift @INC, "$stub";

# Whoever runs the test owns the directory; these say who that is.
our ($OWNER, $GROUP);
# As the real ones: the number alone in scalar context, and root's is 0.
sub account { my ($id, $name) = @_; return wantarray ? (defined $id ? ($name, 'x', $id) : ()) : $id }
BEGIN {
  *CORE::GLOBAL::getpwuid = sub { defined $OWNER ? ($OWNER) : () };
  *CORE::GLOBAL::getgrgid = sub { defined $GROUP ? ($GROUP) : () };
  *CORE::GLOBAL::getpwnam = sub { my %id = (root => 0, alice => 1000, zoe => 1001); account($id{$_[0] // ''}, @_) };
  *CORE::GLOBAL::getgrnam = sub { my %id = (root => 0, users => 100); account($id{$_[0] // ''}, @_) };
}
require "$root/lib/EasyNAS/Controller/volume.pm";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/volume' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Volume::view($c) };
my $t = Test::Mojo->new;
my $options  = sub { my ($name) = @_; $t->tx->res->dom->find("select[name=$name] option")->map('text')->to_array };
my $selected = sub { my ($name) = @_; $t->tx->res->dom->find("select[name=$name] option[selected]")->map('text')->to_array };

for my $page ('createvolmenu', 'settingsmenu&fs=pool&vol=data') {
  ($OWNER, $GROUP) = ('alice', 'users');
  $t->get_ok("/volume?action=$page")->status_is(200);
  is_deeply $options->('user'),  [qw(alice zoe root)], "$page: the users by name, then root";
  is_deeply $options->('group'), [qw(users root)], '...and the groups';
}

# The settings form shows the owner as it is.
for (['zoe', 'users', 'zoe', 'users', 'a user'], ['root', 'root', 'root', 'root', 'root'],
     [undef, undef, 'root', 'root', 'a deleted user: root, not the first on the list']) {
  my ($o, $g, $want_u, $want_g, $what) = @$_;
  ($OWNER, $GROUP) = ($o, $g);
  $t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(200);
  is_deeply [$selected->('user'), $selected->('group')], [[$want_u], [$want_g]], "settings: owned by $what";
}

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
for (['nobody-here', 'users'], ['alice', 'no-such']) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => $_->[0], group => $_->[1]})
    ->text_like('.alert-danger', qr/existing user and group/);
  is_deeply \@easynas::DID, [], "$_->[0]:$_->[1]: no such account, nothing made";
}

# A new volume starts as the setup wizard makes one: root's, shared (read and
# write) by users -- so a share of it opens for everyone on the NAS.
$t->get_ok('/volume?action=createvolmenu')
  ->element_exists('select[name=user] option[selected]', 'new volume: an owner picked')
  ->text_is('select[name=user] option[selected]', 'root', '...root')
  ->text_is('select[name=group] option[selected]', 'users', '...its group users')
  ->element_exists('input[name=group_perm][value="read&write"][checked]', '...who may read and write')
  ->element_exists('input[name=others_perm][value=deny][checked]', '...and no one else');

# ...with a snapshot schedule, set when it is made.
$t->get_ok('/volume?action=createvolmenu')
  ->element_exists('#vol-create-snap input[name=scheduled][value=1]:not([checked])', 'new volume: a snapshot schedule, off')
  ->element_exists('#vol-create-snap input[name=hourly][value=24][max=168]', '...offering 24 hourly')
  ->element_exists('#vol-create-snap input[name=daily][value=14]')->element_exists('#vol-create-snap input[name=weekly][value=8]');
{ my $b = $t->tx->res->body;
  ok index($b, 'name="others_perm"') < index($b, 'id="vol-create-snap"'), '...last: after the owner and permissions'; }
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
($OWNER, $GROUP) = ('alice', 'users');
my $conf = $stub->child('snapconf');
$EasyNAS::Controller::Volume::SNAP_CONF = "$conf";
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(200)
  ->element_exists('#vol-snap-schedule input[name=scheduled][value=1]:not([checked])', 'no schedule: off')
  ->element_exists('#vol-snap-schedule input[name=hourly][value=24]', '...offering 24 hourly')
  ->element_exists('#vol-snap-schedule input[name=daily][value=14]')->element_exists('#vol-snap-schedule input[name=weekly][value=8]')
  ->element_exists('#vol-snap-none', '...and none taken');
$conf->child('pool')->make_path;
put_file($conf->child('pool', 'data'), "hourly=0\ndaily=7\nweekly=4\n");
my $sd = $stub->child('mnt/pool/.easynas-snapshots/data');
$sd->make_path;
$sd->child($_)->make_path for '@GMT-2026.12.16-08.00.00', '@GMT-2026.12.15-08.00.00', 'not-one';
put_file($sd->child('.manual'), "\@GMT-2026.12.15-08.00.00\n");
{
  local $ENV{TZ} = 'UTC';
  $t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(200)
    ->element_exists('#vol-snap-schedule input[name=scheduled]:checked', 'a schedule: on')
    ->element_exists('#vol-snap-schedule input[name=hourly][value=0]', '...with its numbers')
    ->element_exists('#vol-snap-schedule input[name=daily][value=7]')->element_exists('#vol-snap-schedule input[name=weekly][value=4]');
  is_deeply $t->tx->res->dom->find('#vol-snap-list tbody tr td:first-child')->map('text')->to_array,
    ['2026-12-16 08:00', '2026-12-15 08:00'], '...its snapshots, newest first, and only those';
  $t->element_exists('#vol-snap-list input[name=snapshot][value="@GMT-2026.12.16-08.00.00"]')
    ->element_exists('#vol-snap-list button[name=action][value=snapcopy]')->element_exists('#vol-snap-list button[name=action][value=snapdelete]')
    ->element_exists('#vol-snap-list button.vol-snap-rollback[name=action][value=snaprollback]', 'each snapshot: roll back to it');
  is_deeply $t->tx->res->dom->find('#vol-snap-list tbody tr')->map(sub { $_->at('.vol-snap-manual') ? 1 : 0 })->to_array,
    [0, 1], '...the one taken by hand marked so';
  $t->text_like('#vol-snap-list .vol-snap-manual' => qr/by hand/)
    ->element_exists('#vol-snap-take input[name=action][value=snaptake]', 'a button to take one now')
    ->text_like('#vol-snap-take .help-block' => qr/stays until you delete it/, '...saying it is kept');
}
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=../x')->status_is(302, 'a volume name that is none: the list');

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
  ->status_is(200)->text_like('.alert-success' => qr/schedule is saved/)->element_exists('#vol-snapshots', '...back on its settings');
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
    ->text_like('.alert-success' => qr{now the volume pool/data-20261216-0800});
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
$t->post_ok('/volume' => form => { action => 'snaprollback', fs => 'pool', vol => 'data', snapshot => '../x' })
  ->text_like('.alert-danger' => qr{could not be rolled back});
is_deeply \@easynas::DID, [], 'snaprollback of no snapshot: refused';
for my $bad ({ snapshot => '../../etc' }, { snapshot => '' }, { vol => '../x', snapshot => '@GMT-2026.12.16-08.00.00' },
             { fs => 'ROOT', snapshot => '@GMT-2026.12.16-08.00.00' }) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'snapdelete', fs => 'pool', vol => 'data', %$bad })->element_exists('.alert-danger');
  is_deeply \@easynas::DID, [], "snapdelete @{[ %$bad ]}: refused";
}

# one now, by hand
@easynas::DID = ();
$SMB = "#### data ####\n[data]\npath = $stub/mnt/pool/data\n";
$t->post_ok('/volume' => form => { action => 'snaptake', fs => 'pool', vol => 'data' })
  ->text_like('.alert-success' => qr{Snapshot of pool/data taken})->element_exists('#vol-snapshots', '...back on its settings');
is_deeply \@easynas::DID, [[qw(snap take pool data)]], 'snaptake';
like $SMB, qr{shadow:snapdir for}, '...its Samba shares get Previous Versions';
{
  no warnings 'redefine';
  local *EasyNAS::Controller::Volume::root_do = sub { push @easynas::DID, [@_]; (0, 'no') };
  $t->post_ok('/volume' => form => { action => 'snaptake', fs => 'pool', vol => 'data' })
    ->text_like('.alert-danger' => qr{snapshot of pool/data could not be taken}, '...a failure says so');
}
# ...from the camera in the volume list: one now, and the list again
{
no warnings 'redefine';
local *EasyNAS::Controller::Volume::vol_info = sub { ('pool/data' => [256, 'data', 'pool', '9.0G']) };
$t->get_ok('/volume')->element_exists('a.vol-snap-take[data-post][href*="action=snaptake"][href*="back=list"][href*="vol=data"][href*="fs=pool"]',
  'the list: the camera takes a snapshot now, by POST')
  ->element_exists_not('a[href*="createsnapshotmenu"]', '...no more form for it');
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'snaptake', back => 'list', fs => 'pool', vol => 'data' })
  ->text_like('.alert-success' => qr{Snapshot of pool/data taken})
  ->element_exists_not('#vol-snapshots', '...and the list again, not its settings')
  ->element_exists('a.vol-snap-take');
is_deeply \@easynas::DID, [[qw(snap take pool data)]], '...through the root helper';
}
$t->get_ok('/volume?action=createsnapshotmenu&fs=pool&vol=data')->element_exists_not('form input[value=createsnapshot]', 'the old form is gone');
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'createsnapshot', fs => 'pool', vol => 'data', name => 'x' });
is_deeply \@easynas::DID, [], '...and its action does nothing'; 
for my $bad ({ vol => '../x' }, { fs => 'ROOT' }) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'snaptake', fs => 'pool', vol => 'data', %$bad })->element_exists('.alert-danger');
  is_deeply \@easynas::DID, [], "snaptake @{[ %$bad ]}: refused";
}

# ---- size limits (quotas)
($OWNER, $GROUP) = ('alice', 'users');
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(200)
  ->element_exists('#vol-limit-off', 'quotas off: no limit to set')
  ->element_exists('#vol-limit-off a[href="/filesystem?action=settingsmenu&fs=pool#tab-quota"]', '...a link to turn them on')
  ->element_exists_not('#vol-limit-form');
$stub->child('mnt/pool/other')->make_path;
our $QUOTAS = { 5 => [16384, undef], 256 => [1610612736, 10737418240], 257 => [0, undef] };
{
  no warnings 'redefine';
  *EasyNAS::Controller::Volume::fs_quotas  = sub { $_[0] eq "$stub/mnt/pool" ? $QUOTAS : undef };
  *EasyNAS::Controller::Volume::root_query = sub { $_[0] eq 'subvolumes' ? ("ID 256 gen 9 top level 5 path data\n", "ID 257 gen 9 top level 5 path other\n") : () };
  *EasyNAS::Controller::Volume::size_text  = sub { sprintf '%.1fG', $_[0] / 1024**3 };
  *EasyNAS::Controller::Volume::vol_info   = sub { ('pool/data' => [256, 'data', 'pool', '9.0G'], 'pool/other' => [257, 'other', 'pool', '1.0G']) };
}
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(200)
  ->element_exists('#vol-limit-form input[name=limit][value=10]', 'its limit: 10 GB')
  ->element_exists('#vol-limit-form select[name=unit] option[value=GB][selected]')
  ->text_like('#vol-limit .help-block' => qr/Counted now: 1\.5G\./, '...and what is counted');
$QUOTAS->{256}[1] = 2 * 1024**4;
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')
  ->element_exists('#vol-limit-form input[name=limit][value=2]', '2 TB')->element_exists('#vol-limit-form select[name=unit] option[value=TB][selected]');
$QUOTAS->{256}[1] = int(1.5 * 1024**3);
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->element_exists('#vol-limit-form input[name=limit][value="1.5"]', '1.5 GB');
$t->get_ok('/volume?action=settingsmenu&fs=pool&vol=other')
  ->element_exists('#vol-limit-form input[name=limit][value=""]', 'no limit: empty');

$t->get_ok('/volume')->status_is(200);
is_deeply $t->tx->res->dom->find('#dataTables-example tbody tr td:nth-child(6)')->map('text')->to_array,
  ['1.5G of 1.5G', ''], 'the list: each limit, what is counted of it';

for (['500', 'GB', 500 * 1024**3], ['1.5', 'TB', int(1.5 * 1024**4)], [' 2,5 ', 'GB', int(2.5 * 1024**3)], ['', 'GB', 'none']) {
  my ($n, $u, $bytes) = @$_;
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'savelimit', fs => 'pool', vol => 'data', limit => $n, unit => $u })
    ->status_is(200)->element_exists('.alert-success')->element_exists('#vol-limit', '...back on its settings');
  is_deeply \@easynas::DID, [['vol', 'limit', 'pool', 'data', $bytes], ['sizes']], "limit \"$n\" $u: $bytes, and the shares' sizes";
}
for my $bad (['0', 'GB'], ['-1', 'GB'], ['1e3', 'GB'], ['10', 'PB'], ['ten', 'GB'], ['1234567', 'GB']) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => { action => 'savelimit', fs => 'pool', vol => 'data', limit => $bad->[0], unit => $bad->[1] })
    ->text_like('.alert-danger' => qr/number above 0/);
  is_deeply \@easynas::DID, [], "limit @$bad: refused";
}
@easynas::DID = ();
$t->post_ok('/volume' => form => { action => 'savelimit', fs => 'ROOT', vol => 'data', limit => 1, unit => 'GB' })->element_exists('.alert-danger');
is_deeply \@easynas::DID, [], 'not on the system';

# ...and when a volume is made
{
  no warnings 'redefine';
  *EasyNAS::Controller::Volume::fs_info = sub { (ROOT => [], pool => [], cold => []) };
  *EasyNAS::Controller::Volume::mounted = sub { 'Mounted' };
}
$t->get_ok('/volume?action=createvolmenu')->status_is(200)
  ->element_exists('#vol-create-limit input[name=limit]', 'a new volume: a size limit');
is_deeply $t->tx->res->dom->find('#vol-create-fs option')->map(sub { $_->text . ($_->attr('data-quota') ? '+' : '') })->to_array,
  ['cold', 'pool+'], '...only where quotas are on (pool, not cold)';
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
{
  no warnings 'redefine';
  *EasyNAS::Controller::Volume::fs_quotas = sub { undef };
}
$t->get_ok('/volume?action=createvolmenu')->status_is(200)->element_exists_not('#vol-create-limit', 'no quotas anywhere: no limit offered');

done_testing;
