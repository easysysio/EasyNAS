#!/usr/bin/perl
# Tests for the Network page's form: going from DHCP to a static address and
# back, with the values NetworkManager reports and the ones the form sends.
#
# The controller and templates are the real ones, against a stub of the
# easynas helper module.
#
# Run: prove -v t/network-web.t      (needs Mojolicious)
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
our %NET;
sub get_addon_info     { return { name => \$_[0], program => \$_[0], service => 'NetworkManager' } }
sub get_lang_text      { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl' } return %TEXT }
sub get_service_status { 1 }
sub networks_info      { %NET }
sub root_do            { push \@DID, [\@_]; return (1, '') }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/network.pm";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/network' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Network::view($c) };
my $t = Test::Mojo->new;
my $mask = sub { $t->tx->res->dom->find('select[name=subnet] option[selected]')->map('text')->to_array };

%easynas::NET = (
  eth0 => ['eth0', 'ethernet', '(connected)', '192.168.1.20/24', '192.168.1.20', 24, '192.168.1.1', '192.168.1.1', '', '', 'auto'],
  eth1 => ['eth1', 'ethernet', '(connected)', '10.0.0.5/29',     '10.0.0.5',     29, '',            '',            '', '', 'manual'],
  eth2 => ['eth2', 'ethernet', '(unavailable)', '', '', '', '', '', '', '', ''],
);

for my $if (qw(eth0 eth1 eth2)) {
  $t->get_ok("/network?action=editmenu&interface=$if")->status_is(200);
  # An element the script can't find stops it, and the fields stay locked.
  my $page = $t->tx->res->dom;
  my $script = $page->find('script')->map('all_text')->join("\n")->to_string;
  my @ids = $script =~ /document\.getElementById\('([^']+)'\)/g;
  my ($list) = $script =~ /const fields = \[([^\]]*)\]/;
  push @ids, ($list // '') =~ /'([^']+)'/g;
  ok @ids >= 7, "$if: the script's elements found";
  is_deeply [grep { !$page->at("#$_") } @ids], [], '...and every one is on the page';
}

$t->get_ok('/network?action=editmenu&interface=eth0');
$t->element_exists('#dhcp[checked]', 'DHCP is shown as DHCP')->element_exists_not('#static[checked]');
is_deeply $mask->(), ['255.255.255.0'], 'the mask it has';
$t->get_ok('/network?action=editmenu&interface=eth1');
$t->element_exists('#static[checked]', 'static is shown as static');
is_deeply $mask->(), ['255.255.255.248'], 'a /29 is shown as one';
$t->get_ok('/network?action=editmenu&interface=eth2');
is_deeply $mask->(), ['255.255.255.0'], 'no address yet: the usual mask';

# The page follows the NAS only when it was opened at the address being changed
# (the test's own connection is to 127.0.0.1).
$t->get_ok('/network?action=editmenu&interface=eth0')->element_exists('form[data-here=""]', 'opened at another address: an ordinary form');
{
  local $easynas::NET{eth0}[4] = '127.0.0.1';
  $t->get_ok('/network?action=editmenu&interface=eth0')->element_exists('form[data-here="127.0.0.1"]', 'opened at this one: the page follows');
  $t->text_like('#moving-static', qr/new one in a few seconds/)->element_exists('#moving[hidden]', '...and says so only when it does');
}
for my $bad ('', 'nope') {
  $t->get_ok("/network?action=editmenu&interface=$bad")->element_exists('form[data-here=""]', "no such interface ('$bad')");
}

@easynas::DID = ();
$t->post_ok('/network' => form => {action => 'save', interface => 'eth0', network => 'manual',
  ip => '192.168.1.50', subnet => 24, gateway => '192.168.1.1', dns1 => '192.168.1.1', dns2 => ''})->status_is(200)
  ->element_exists('#network-saved', 'the answer says it was saved, where the script looks for it');
$t->post_ok('/network' => form => {action => 'save', interface => 'eth0', network => 'auto'})->status_is(200);
is_deeply \@easynas::DID, [[qw(net eth0 manual 192.168.1.50 24 192.168.1.1 192.168.1.1 -)], [qw(net eth0 auto)]],
  'static and DHCP, as the root helper takes them';

done_testing;
