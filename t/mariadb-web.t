# Tests for the MariaDB add-on's page: the databases are kept on a volume of
# their own, on the filesystem picked here, or on a volume picked (there is no
# system-disk choice),
# MariaDB isn't started before it has one, and the database list is the
# query's output.
#
# The controller and template are the real ones, against a stub of the
# easynas helper module; system() and backticks are recorded instead of run.
#
# Run: prove -v t/mariadb-web.t      (needs Mojolicious)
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
                  get_service_status service_ctl root_query root_do root_feed);
our (\$ACTIVE, \@SERVICE, \@DBS, \@QUERY);
sub get_addon_info { return { name => \$_[0], program => \$_[0], service => 'mariadb.service', description => 'mariadb_desc' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl'; do '$root/lang/en-en/lang_english_mariadb.pl' } return %TEXT }
sub write_log      { }
sub get_mount_dir  { '/mnt' }
our %VOL = ('pool/data' => [256, 'data', 'pool', '1G']);
sub vol_info       { %VOL }
our %FS = (pool => [], two => [], ROOT => []);
sub fs_info        { %FS }
sub get_service_status { \$ACTIVE }
sub service_ctl    { push \@SERVICE, "\@_" }
sub root_query     { push \@QUERY, "\@_"; return \@DBS }
sub root_do        { return (1, '') }
sub root_feed      { 1 }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";

our (@SYS, $FSTAB, $AFTER, $RC);
BEGIN {
  *CORE::GLOBAL::system   = sub { push @SYS, [@_]; ($FSTAB, $AFTER) = ($AFTER) if defined $AFTER; $? = ($RC // 0) << 8; return $? };
  *CORE::GLOBAL::readpipe = sub { my ($cmd) = @_;
    my $out = $cmd =~ m{/etc/fstab} ? ($FSTAB // '') : $cmd =~ /--version/ ? "mariadb from 11.4.3-MariaDB\n" : '';
    return wantarray ? (map { "$_\n" } split /\n/, $out) : $out };
}
require "$root/lib/EasyNAS/Controller/mariadb.pm";

app->renderer->paths(["$stub", "$root/templates"]);
any '/mariadb' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Mariadb::view($c) };
my $t = Test::Mojo->new;
my $bound = "/mnt/pool/data/mariadb /var/lib/mysql none bind 0 0 # easynas-mariadb-storage\n";
sub reset_calls { @SYS = (); @easynas::SERVICE = (); @easynas::QUERY = () }

# ---- no volume yet
$easynas::ACTIVE = 0;
$t->get_ok('/mariadb')->status_is(200)
  ->element_exists_not('a[href="?action=mariadbon"]', 'no switch before there is a volume')
  ->element_exists('p.mariadb-pick', '...it says to choose one')
  ->element_exists_not('input[value="internal"]', 'no system-disk choice')
  ->element_exists('form#mariadb-storage select[name="to"] option[value="pool"]', 'a volume of their own on a filesystem is on offer')
  ->element_exists('select[name="to"] option[value="two"]')
  ->element_exists('select[name="to"] option[value="pool/data"]', '...and the volumes there are')
  ->element_exists_not('option[value="ROOT"]', '...not the system\'s')
  ->content_like(qr/Not chosen yet/)->content_like(qr/one of their own, mariadb/);
reset_calls();
$t->post_ok('/mariadb?action=mariadbon')->content_like(qr/Choose a file system for the databases/);
is_deeply \@easynas::SERVICE, [], 'turning it on without a volume: not started';

# ---- the system disk, or what is no filesystem's name, can't be asked for
for my $bad (qw(ROOT BOOT ROOT/x BOOT/x -x a/b/c a/.. a/.x ../a /a a/), 'a b', 'a/b c', '') {
  reset_calls();
  $t->post_ok('/mariadb' => form => { action => 'setstorage', to => $bad })->content_like(qr/Please choose a file system or a folder/);
  is_deeply \@SYS, [], "setstorage \"$bad\": the script is not run";
}

# ---- choosing a filesystem
reset_calls();
$FSTAB = '';
$AFTER = "/mnt/pool/mariadb/mariadb /var/lib/mysql none bind 0 0 # easynas-mariadb-storage\n";   # as the script leaves it
$t->post_ok('/mariadb' => form => { action => 'setstorage', to => 'pool' })->content_like(qr{The databases are on pool/mariadb\.});
is_deeply \@SYS, [['/usr/bin/sudo', '/easynas/startup/mariadb-storage.sh', 'pool']], 'the storage script gets the filesystem';
is_deeply \@easynas::SERVICE, ['enable mariadb.service'], '...and it starts at boot';
# ...or a volume
reset_calls();
$AFTER = $bound;
$t->post_ok('/mariadb' => form => { action => 'setstorage', to => 'pool/data' })->content_like(qr{The databases were moved to pool/data\. You can turn MariaDB on again});
is_deeply \@easynas::SERVICE, [], 'moved: it stays off';
is_deeply \@SYS, [['/usr/bin/sudo', '/easynas/startup/mariadb-storage.sh', '/mnt/pool/data']], 'the storage script gets the volume\'s path';
$FSTAB = '';

# ---- refused: why
for my $case ([3, qr{The file system two must belong to root.*chown root:root /mnt/two; chmod 755 /mnt/two}s, 'not root\'s'],
              [4, qr/The file system two is not mounted/, 'not mounted'],
              [8, qr/Nothing was moved\. Turn MariaDB off first/, 'it is on'],
              [7, qr/Nothing was moved\. There is not enough free space/, 'they do not fit'],
              [1, qr/journalctl -u easynas/, 'anything else']) {
  local $RC = $case->[0];
  reset_calls();
  $t->post_ok('/mariadb' => form => { action => 'setstorage', to => 'two' })->element_exists('.alert-danger')->content_like($case->[1], "refused, $case->[2]: says so");
  is_deeply \@easynas::SERVICE, [], '...not enabled';
}
{
  local $RC = 5;
  $t->post_ok('/mariadb' => form => { action => 'setstorage', to => 'pool/data' })
    ->content_like(qr{The folder pool/data must belong to root.*choose Only administrators}s, 'refused, a volume others can change: says so');
}

{
  local $RC = 6;
  local $FSTAB = $bound;
  $t->post_ok('/mariadb' => form => { action => 'setstorage', to => 'two' })->element_exists('.alert-danger')
    ->content_like(qr{Nothing was moved\. The databases are on pool/data, and its file system is not mounted}, 'refused, their file system is not mounted: says so');
}

# ---- on a volume, running
$FSTAB = $bound;
$easynas::ACTIVE = 1;
@easynas::DBS = ("information_schema\n", "mysql\n", "performance_schema\n", "shop\n", "sys\n");
reset_calls();
$t->get_ok('/mariadb')
  ->element_exists('a[href="?action=mariadboff"]', 'the switch')
  ->element_exists('a[href="?action=deletedb&dbname=shop"]', 'its database')
  ->element_exists_not('a[href="?action=deletedb&dbname=mysql"]', 'not the system ones')
  ->content_unlike(qr/The databases are on the system disk/)
  ->content_like(qr{pool/data})
  ->element_exists('form#mariadb-storage option[value="two"]', 'the other filesystem is offered')
  ->element_exists('option[value="pool"]', '...and a volume of their own on this one')
  ->element_exists_not('option[value="pool/data"]', '...not the volume they are on')
  ->content_like(qr/Move them there/)
  ->text_like('#mariadb-running', qr/Turn it off first/, 'on: it says to turn it off first')
  ->element_exists('#mariadb-storage button[type=submit][disabled]', '...and does not move them');
$easynas::ACTIVE = 0;
$t->get_ok('/mariadb')->element_exists_not('#mariadb-running')->element_exists_not('#mariadb-storage button[disabled]', 'off: they can move');
$easynas::ACTIVE = 1; reset_calls(); $t->get_ok('/mariadb');
is_deeply \@easynas::QUERY, ['databases'], 'the list is a query (its output only)';
{
  # on their own volume, on the only filesystem, with no other volume
  local %easynas::FS = (pool => [], ROOT => []);
  local %easynas::VOL = ('pool/mariadb' => [257, 'mariadb', 'pool', '1G']);
  local $FSTAB = "/mnt/pool/mariadb/mariadb /var/lib/mysql none bind 0 0 # easynas-mariadb-storage\n";
  $t->get_ok('/mariadb')->element_exists_not('form#mariadb-storage', 'nowhere else to go: no form')
    ->text_like('#mariadb-nowhere', qr/nowhere else to move them/, '...and it says so')
    ->element_exists('#mariadb-nowhere a[href="/folders"]', '...with a way to make a volume')
    ->element_exists('#mariadb-nowhere a[href="/filesystem"]', '...or a filesystem');
  # with another volume there, it is offered
  $easynas::VOL{'pool/data'} = [256, 'data', 'pool', '1G'];
  $t->get_ok('/mariadb')->element_exists('form#mariadb-storage option[value="pool/data"]', 'another volume: offered')
    ->element_exists_not('option[value="pool"]', '...not the own one they are on')
    ->element_exists_not('option[value="pool/mariadb"]');
}

# ---- an appliance from before: running on the system disk
$FSTAB = '';
$t->get_ok('/mariadb')
  ->content_like(qr/The databases are on the system disk/, 'warned that the databases are on the system disk')
  ->element_exists('a[href="?action=mariadboff"]', '...and it can still be turned off');

# ---- no filesystems at all
%easynas::FS = (ROOT => []);
$easynas::ACTIVE = 0;
$t->get_ok('/mariadb')->element_exists_not('form#mariadb-storage')->element_exists('#mariadb-no-fs a[href="/filesystem"]', 'a way to the File System page');

done_testing;
