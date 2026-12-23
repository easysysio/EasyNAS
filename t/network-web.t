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
use Mojo::JSON;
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
sub asset_url          { \$_[1] }
sub networks_info      { %NET }
sub root_do            { push \@DID, [\@_]; note_it('', \@_); return \$_[0] eq 'wifi' ? \@ANSWER : (1, '') }
# These run in a process of their own, so what they were asked goes to a file.
our \@ANSWER = (1, '');
our \$STATUS = 0;
sub note_it            { open(my \$fh, '>>', '$stub/asked') or die; print \$fh join('|', map { s/\\n/\\\\n/gr } \@_), "\\n"; close \$fh }
sub root_feed_status   { note_it(\@_); return (\$STATUS ? 0 : 1, \$STATUS, \$STATUS ? 'Error: no' : '') }
sub text_of            { require Encode; my \$t = Encode::decode('UTF-8', \$_[0]); \$t =~ s/[\\x00-\\x1f]/?/g; return \$t }
sub write_log          { push \@LOG, join ' ', \@_ }
our \@LOG;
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

# ---- Wi-Fi ----
my $asked = sub { my $f = "$stub/asked"; open(my $fh, '<', $f) or return ''; local $/; my $s = <$fh>; close $fh; unlink $f; return $s };
$asked->();
$t->get_ok('/network?action=editmenu&interface=eth0')->element_exists_not('#wifi-list', 'a cable has no Wi-Fi part');
$easynas::NET{wlan0} = ['wlan0', 'wifi', '(disconnected)', '', '', '', '', '', '', '', '', undef];
$t->get_ok('/network')->status_is(200)->content_like(qr/Choose a network/, 'a wireless card on no network');
$t->get_ok('/network?action=editmenu&interface=wlan0')->status_is(200)
  ->element_exists('#wifi-list', 'its page has the networks')
  ->element_exists_not('#networkedit', '...and no address yet')->element_exists_not('#wifi-forget', '...nor one to forget');
{
  my $page = $t->tx->res->dom;
  my $script = $page->find('script')->map('all_text')->join("\n")->to_string;
  my %ids = map { $_ => 1 } $script =~ /\bel\('([^']+)'\)/g;
  ok keys %ids > 15, 'the script\'s elements found';
  delete $ids{'wifi-forget'};
  is_deeply [grep { !$page->at("#$_") } sort keys %ids], [], '...and every one is on the page';
}
$easynas::NET{wlan0}[2] = '(connected)';
@{$easynas::NET{wlan0}}[4, 5, 10, 11] = ('10.0.0.9', 24, 'auto', "Caf\x{e9} <b>");
$t->get_ok('/network')->content_like(qr/Caf\x{e9} &lt;b&gt;/, 'the network it is on, as text');
$t->get_ok('/network?action=editmenu&interface=wlan0')->text_is('#wifi-current' => "Caf\x{e9} <b>")
  ->element_exists('#networkedit', '...its address can be set')->element_exists('#wifi-forget');

my $hex = unpack 'H*', "Caf\xc3\xa9";
@easynas::ANSWER = (1, "*\t80\twpa\t$hex\t5\n-\t40\topen\t41\t2.4\n-\tx\n");
$t->get_ok('/network?action=status&interface=wlan0')->status_is(200)->json_is('/ok' => 1)
  ->json_is('/networks/0' => {ssid => $hex, name => "Caf\x{e9}", signal => 80, security => 'wpa', ghz => 5, used => 1})
  ->json_is('/networks/1/name' => 'A')->json_hasnt('/networks/2');
is $asked->(), "|wifi|list|wlan0\n", '...as the root helper lists them';
@easynas::ANSWER = (0, 'no');
$t->get_ok('/network?action=status&interface=wlan0')->json_is('/ok' => 0, 'not listed: says so');
$asked->();

@easynas::ANSWER = (1, '');
@easynas::LOG = ();
$t->post_ok('/network' => form => {action => 'wifi', interface => 'wlan0', ssid => $hex, security => 'wpa', password => 'secret word'})
  ->status_is(200)->text_like('.alert-success' => qr/Connected to Caf\x{e9}/);
is $asked->(), "secret word|wifi|connect|wlan0|$hex|wpa\n", '...the password apart from the command';
unlike join("\n", @easynas::LOG), qr/secret/, '...and not in the log';
$t->post_ok('/network' => form => {action => 'wifi', interface => 'wlan0', hidden => 1, ssid => '41', name => "Caf\x{e9}", security => 'open'})->status_is(200);
is $asked->(), "|wifi|connect|wlan0|$hex|open|hidden\n", 'a hidden network, by its name';
for ([2, qr/8 to 63/], [3, qr/not right/], [4, qr/not found/], [1, qr/could not connect/]) {
  local $easynas::STATUS = $_->[0];
  $t->post_ok('/network' => form => {action => 'wifi', interface => 'wlan0', ssid => $hex, security => 'wpa', password => 'secretword'})
    ->text_like('.alert-danger' => $_->[1], "status $_->[0]: what went wrong")->content_unlike(qr/secretword/);
}
$asked->();
for my $bad ({ssid => 'zz'}, {ssid => ''}, {ssid => '41' x 33}, {hidden => 1, name => ''}, {ssid => '41', password => ''}, {ssid => '41', password => "p\x{e4}ssword"}) {
  $t->post_ok('/network' => form => {action => 'wifi', interface => 'wlan0', security => 'wpa', password => 'secretword', %$bad})->element_exists('.alert-danger');
}
is $asked->(), '', '...refused before the root helper';
$t->post_ok('/network' => form => {action => 'forget', interface => 'wlan0'})->element_exists('.alert-success');
is $asked->(), "|wifi|forget|wlan0\n", 'forget';

# ---- a card's status, beside its settings ----
{
  my $net = tempdir;
  $EasyNAS::Controller::Network::NET = "$net";
  my $card = sub ($if, %f) { for my $f (keys %f) { my $p = $net->child($if, split m{/}, $f); $p->dirname->make_path; put_file($p, "$f{$f}\n") } };
  $card->('eth0', operstate => 'up', speed => 1000, duplex => 'full', address => '02:11:32:4a:9c:05', 'statistics/rx_bytes' => 5_000_000_000,
    'statistics/tx_bytes' => 7, 'statistics/rx_errors' => 2, 'statistics/tx_errors' => 1);
  $card->('wlan0', operstate => 'up', address => '02:11:32:4a:9c:09', 'statistics/rx_bytes' => 1, 'statistics/tx_bytes' => 1);
  $card->('eth1', operstate => 'down', speed => -1, duplex => 'unknown');
  $card->('lo', operstate => 'unknown', carrier => 1);
  my $of = sub ($if) { $t->get_ok('/network', form => { action => 'stats', interface => $if })->status_is(200); my $d = $t->tx->res->json; ok delete $d->{time}, "$if: when"; $d };
  is_deeply $of->('eth0'), { connected => 1, speed => 1000, duplex => 'full', mac => '02:11:32:4a:9c:05', rx => 5_000_000_000, tx => 7, errors => 3 }, 'what the kernel says of a card';
  is_deeply [@{ $of->('wlan0') }{qw(connected speed duplex)}], [1, 0, ''], 'Wi-Fi: no speed to say';
  is_deeply [@{ $of->('eth1') }{qw(connected speed duplex rx errors)}], [0, 0, '', 0, 0], 'no cable in';
  $t->get_ok('/network', form => { action => 'stats', interface => $_ })->status_is(404, "no card: '$_'") for 'lo', 'eth9', '..', '../eth0', "eth0\n", '';

  $t->get_ok('/network?action=editmenu&interface=eth0')->element_exists('#networkedit')->element_exists('#card-status[data-interface="eth0"]', 'the box is there')
    ->element_exists('script[src^="/js/easynas-graph.js"] ~ script[src^="/js/easynas-card.js"]', '...with its scripts, the graph first');
  my $say = Mojo::JSON::from_json($t->tx->res->dom->at('#card-status')->attr('data-say'));
  is_deeply [grep { ($say->{$_} // '') eq '' } sort keys %$say], [], '...and its texts';
  my $page = $t->tx->res->dom;
  my $js = join '', map { curfile->dirname->dirname->child('public', 'js', "easynas-$_.js")->slurp } qw(card graph);
  my %uses = map { $_ => 1 } $js =~ /say\('(\w+)'/g, qw(connected not_connected full half);
  is_deeply [grep { !exists $say->{$_} } sort keys %uses], [], '...every one the script asks for';
  is_deeply [grep { !$page->at("#$_") } $js =~ /\bid\('([^']+)'\)/g], [], '...and every element it fills';
}

# ---- text_of, the real one: names are anyone's ----
{
  open(my $fh, '<:encoding(UTF-8)', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
  my ($code) = do { local $/; <$fh> } =~ /^(sub text_of\n.*?^\})/ms or die 'no text_of';
  eval "package RealText; no strict; $code; 1" or die $@;
  is RealText::text_of("Caf\xc3\xa9"), "Caf\x{e9}", 'UTF-8';
  is RealText::text_of("Caf\xe9"), "Caf\x{e9}", '...or Latin-1';
  is RealText::text_of("a\e[2Jb\n"), 'a?[2Jb?', '...no control characters';
  is RealText::text_of("a\xe2\x80\xaeb"), 'a?b', '...nor ones that turn the line around';
}

done_testing;
