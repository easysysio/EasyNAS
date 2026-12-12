# Tests for the phpMyAdmin add-on's page: on/off, the link to it, and the
# update button. The controller and template are the real ones, against a stub
# of the easynas helper module.
#
# Run: prove -v t/phpmyadmin-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw(get_addon_info get_lang_text write_log get_service_status service_ctl root_do);
our (%ACTIVE, \$FAIL, \@SERVICE, \@ROOT);
sub get_addon_info { return { name => \$_[0], program => \$_[0], service => 'easynas-phpmyadmin.service', description => 'phpmyadmin' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl'; do '$root/lang/en-en/lang_english_phpmyadmin.pl' } return %TEXT }
sub write_log      { }
sub get_service_status { \$ACTIVE{\$_[0]} ? 1 : 0 }
sub service_ctl    { push \@SERVICE, "\@_"; return \$FAIL ? 0 : 1 }
sub root_do        { push \@ROOT, "\@_"; return (\$FAIL ? 0 : 1, '') }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/phpmyadmin.pm";

app->renderer->paths(["$stub", "$root/templates"]);
any '/phpmyadmin' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Phpmyadmin::view($c) };
my $t = Test::Mojo->new;
sub reset_calls { @easynas::SERVICE = (); @easynas::ROOT = (); $easynas::FAIL = 0 }

$t->get_ok('/phpmyadmin')->status_is(200)
  ->element_exists('a[data-post][href="?action=pmaon"]', 'off: the switch')
  ->element_exists_not('a.btn-primary', '...and no link to it')
  ->element_exists('.alert-warning a[href="/mariadb"]', 'MariaDB off: said, with the way there');

reset_calls();
$t->post_ok('/phpmyadmin?action=pmaon')->status_is(200);
is_deeply \@easynas::SERVICE, ['start easynas-phpmyadmin.service', 'enable easynas-phpmyadmin.service'], 'on: started, and at boot';
reset_calls(); $easynas::FAIL = 1;
$t->post_ok('/phpmyadmin?action=pmaon')->content_like(qr/could not be started/);
is_deeply \@easynas::SERVICE, ['start easynas-phpmyadmin.service'], '...not enabled when it did not start';

reset_calls();
%easynas::ACTIVE = ('easynas-phpmyadmin.service' => 1, 'mariadb.service' => 1);
$t->get_ok('/phpmyadmin' => { Host => 'nas.local:1443' })
  ->element_exists('a.btn-primary[href="https://nas.local:8443/"][target="_blank"]', 'the link: the same host, its own port')
  ->element_exists('a[href="?action=pmaoff"]')
  ->element_exists_not('.alert-warning');
$t->get_ok('/phpmyadmin' => { Host => '[fd00::5]:1443' })
  ->element_exists('a.btn-primary[href="https://[fd00::5]:8443/"]', 'an IPv6 address keeps its brackets');
reset_calls();
$t->post_ok('/phpmyadmin?action=pmaoff');
is_deeply \@easynas::SERVICE, ['stop easynas-phpmyadmin.service', 'disable easynas-phpmyadmin.service'], 'off';

reset_calls();
$t->post_ok('/phpmyadmin?action=update')->content_like(qr/update is running/);
is_deeply \@easynas::ROOT, ['addons enqueue update easynas-srv-phpmyadmin', 'addons start'], 'update: through the add-ons queue';
reset_calls(); $easynas::FAIL = 1;
$t->post_ok('/phpmyadmin?action=update')->content_like(qr/could not be started/);
is scalar(@easynas::ROOT), 1, '...not started when it was not queued';

done_testing;
