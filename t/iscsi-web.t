# Tests for the iSCSI add-on's page: a target's disk file goes on iSCSI's own
# volume on a filesystem (the root helper makes it), or on a volume picked;
# a place others can write in is refused, and the page says which and how to
# fix it.
#
# The controller and templates are the real ones, against a stub of the
# easynas helper module; root_do is recorded instead of run.
#
# Run: prove -v t/iscsi-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw(get_addon_info get_lang_text write_log get_mount_dir vol_info fs_info
                  get_service_status service_ctl root_query root_do);
our (\@DO, \$OK, \$ERR);
sub get_addon_info { return { name => \$_[0], program => \$_[0], service => 'tgtd.service', description => 'iscsi_desc' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl'; do '$root/lang/en-en/lang_english_iscsi.pl' } return %TEXT }
sub write_log      { }
sub get_mount_dir  { '/mnt' }
our %VOL = ('pool/data' => [256, 'data', 'pool', '1G'], 'pool/iscsi' => [257, 'iscsi', 'pool', '1G'], 'ROOT/x' => [258, 'x', 'ROOT', '1G']);
sub vol_info       { %VOL }
our %FS = (pool => [], two => [], ROOT => []);
sub fs_info        { %FS }
our \$ACTIVE = 1;
sub get_service_status { \$ACTIVE }
sub service_ctl    { }
sub root_query     { () }
sub root_do        { push \@DO, [\@_]; return (\$OK // 1, \$ERR) }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/iscsi.pm";

app->renderer->paths(["$stub", "$root/templates"]);
any '/iscsi' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Iscsi::view($c) };
my $t = Test::Mojo->new;
my %add = (action => 'add', target => 'iqn.2026-01.nas:disk1', name => 'disk1', size => '2', size_type => 'G');

# ---- the form: its own volume on a filesystem, or one of the admin's
$t->get_ok('/iscsi?action=createmenu')->status_is(200)
  ->element_exists('select[name="vol"] optgroup option[value="pool"]', 'a volume of its own on a filesystem is on offer')
  ->element_exists('select[name="vol"] option[value="two"]')
  ->element_exists('select[name="vol"] option[value="pool/data"]', '...and the volumes')
  ->element_exists_not('option[value="ROOT"]', '...not the system\'s')
  ->element_exists_not('option[value="ROOT/x"]')
  ->element_exists_not('option[value="pool/iscsi"]', '...nor its own volume as one of the admin\'s')
  ->content_like(qr/A folder of its own \(iscsi\), made on/)
  ->element_exists('#iscsi-nocow input[type=checkbox][name=nocow][value=1]:not([checked])', 'no copy-on-write: offered, off')
  ->text_like('#iscsi-nocow .help-block' => qr/no longer checks this file for damage/, '...with what it costs');

# ---- on a filesystem: "-" for the volume
@easynas::DO = ();
$t->post_ok('/iscsi' => form => { %add, vol => 'pool' })->status_is(200);
is_deeply \@easynas::DO, [['iscsi', 'create', 'pool', '-', 'disk1', '2G', 'iqn.2026-01.nas:disk1']], 'its own volume: "-"';
@easynas::DO = ();
$t->post_ok('/iscsi' => form => { %add, vol => 'pool', nocow => 1 })->status_is(200);
is_deeply \@easynas::DO, [['iscsi', 'create-nocow', 'pool', '-', 'disk1', '2G', 'iqn.2026-01.nas:disk1']], 'no copy-on-write, when ticked';
@easynas::DO = ();
$t->post_ok('/iscsi' => form => { %add, vol => 'pool', nocow => 'yes' });
is $easynas::DO[0][1], 'create', '...and only then';
# ---- the service off: said so, nothing made
@easynas::DO = ();
$easynas::ACTIVE = 0;
$t->post_ok('/iscsi' => form => { %add, vol => 'pool' })->status_is(200)
  ->content_like(qr/The iSCSI service is off, so the target was not added/);
is_deeply \@easynas::DO, [], '...nothing made';
$easynas::ACTIVE = 1;
# ---- on a volume
@easynas::DO = ();
$t->post_ok('/iscsi' => form => { %add, vol => 'pool/data', acl => '192.168.1.0/24' });
is_deeply \@easynas::DO, [['iscsi', 'create', 'pool', 'data', 'disk1', '2G', 'iqn.2026-01.nas:disk1', '192.168.1.0/24']], 'a volume picked';

# ---- not asked for
for my $bad (qw(ROOT BOOT ROOT/x -x a/b/c a/.. /a a/), 'a b', '') {
  @easynas::DO = ();
  $t->post_ok('/iscsi' => form => { %add, vol => $bad })->content_like(qr/Invalid target parameters/);
  is_deeply \@easynas::DO, [], "vol \"$bad\": the helper is not run";
}

# ---- refused: which place, and how to fix it
for my $case (['easynas-root: the volume pool/data must belong to root and not be writable by others',
               qr{The folder pool/data must belong to root.*Shared folders page, or open this one and choose Only administrators}s, 'a volume'],
              ['easynas-root: the file system two must belong to root and not be writable by others',
               qr{The file system two must belong to root.*chown root:root /mnt/two; chmod 755 /mnt/two}s, 'a filesystem'],
              ['easynas-root: the file system two is not mounted', qr/The file system two is not mounted/, 'not mounted'],
              ['easynas-root: tgt-setup-lun failed', qr/iSCSI LUN create failed/, 'anything else']) {
  local ($easynas::OK, $easynas::ERR) = (0, $case->[0]);
  $t->post_ok('/iscsi' => form => { %add, vol => 'two' })->content_like($case->[1], "refused, $case->[2]: says so");
}

done_testing;
