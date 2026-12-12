# Tests for the MariaDB add-on's page: the databases are kept on a volume
# (there is no system-disk choice), MariaDB isn't started before it has one,
# and the database list is the query's output.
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
our \@EXPORT = qw(get_addon_info get_lang_text write_log get_mount_dir vol_info
                  get_service_status service_ctl root_query root_do root_feed);
our (\$ACTIVE, \@SERVICE, \@DBS, \@QUERY);
sub get_addon_info { return { name => \$_[0], program => \$_[0], service => 'mariadb.service', description => 'mariadb_desc' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl'; do '$root/lang/en-en/lang_english_mariadb.pl' } return %TEXT }
sub write_log      { }
sub get_mount_dir  { '/mnt' }
our %VOL = ('pool/data' => [256, 'data', 'pool', '1G']);
sub vol_info       { %VOL }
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

our (@SYS, $FSTAB);
BEGIN {
  *CORE::GLOBAL::system   = sub { push @SYS, [@_]; $? = 0; return 0 };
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
  ->element_exists('select[name="vol"] option[value="pool/data"]', 'the volumes are on offer')
  ->content_like(qr/Not chosen yet/);
reset_calls();
$t->post_ok('/mariadb?action=mariadbon')->content_like(qr/Choose a volume for the databases/);
is_deeply \@easynas::SERVICE, [], 'turning it on without a volume: not started';

# ---- the system disk can't be asked for
reset_calls();
$t->post_ok('/mariadb' => form => { action => 'setstorage', vol => 'internal' });
is_deeply \@SYS, [], 'setstorage internal: the script is not run';

# ---- choosing a volume
reset_calls();
$t->post_ok('/mariadb' => form => { action => 'setstorage', vol => 'pool/data' })->content_like(qr/Storage location updated/);
is_deeply \@SYS, [['/usr/bin/sudo', '/easynas/startup/mariadb-storage.sh', '/mnt/pool/data']], 'the storage script gets the volume';
is_deeply \@easynas::SERVICE, ['enable mariadb.service'], '...and it starts at boot';

# ---- on a volume, running
$FSTAB = $bound;
$easynas::ACTIVE = 1;
@easynas::DBS = ("information_schema\n", "mysql\n", "performance_schema\n", "shop\n", "sys\n");
reset_calls();
$t->get_ok('/mariadb')
  ->element_exists('a[href="?action=mariadboff"]', 'the switch')
  ->element_exists('a[href="?action=deletedb&dbname=shop"]', 'its database')
  ->element_exists_not('a[href="?action=deletedb&dbname=mysql"]', 'not the system ones')
  ->element_exists_not('.alert-warning')
  ->content_like(qr{pool/data});
is_deeply \@easynas::QUERY, ['databases'], 'the list is a query (its output only)';

# ---- an appliance from before: running on the system disk
$FSTAB = '';
$t->get_ok('/mariadb')
  ->element_exists('.alert-warning', 'warned that the databases are on the system disk')
  ->element_exists('a[href="?action=mariadboff"]', '...and it can still be turned off');

# ---- no volumes at all
%easynas::VOL = ();
$easynas::ACTIVE = 0;
$t->get_ok('/mariadb')->element_exists_not('select[name="vol"]')->element_exists('a[href="/volume"]', 'a way to the Volumes page');

done_testing;
