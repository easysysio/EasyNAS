#!/usr/bin/perl
# Tests for what follows Restart and Shutdown: a page that needs nothing more
# from the NAS, which is already stopping, and waits for it to be back.
#
# The controller, the template, the strings and the pictures are the real
# ones; power.sh is only recorded.
#
# Run: prove -v t/power-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

BEGIN { *CORE::GLOBAL::system = sub { push @main::SYS, "@_"; 0 } }

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
put_file($stub->child('easynas.pm'), <<"EOF");
package easynas;
use Exporter 'import';
our \@EXPORT = qw(get_addon_info get_lang_text write_log background);
our (\@LOG, \$BACKGROUND) = ();
\$BACKGROUND = 'rings';
sub background { \$BACKGROUND }
sub write_log { push \@LOG, [\@_] }
sub get_addon_info { return { name => 'power', program => 'power' } }
sub get_lang_text { our %TEXT; do '$root/lang/en-en/lang_english_easynas.pl' or die \$@ if !%TEXT; return %TEXT }
1;
EOF
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/power.pm";
my $boot = '0f8fad5b-d9cb-469f-a165-70867728950e';
$EasyNAS::Controller::Power::BOOT_ID = "$stub/boot_id";
put_file("$stub/boot_id", "$boot\n");

app->renderer->paths(["$root/templates"]);
app->static->paths(["$root/public"]);
any [qw(GET POST)] => '/power' => sub ($c) { EasyNAS::Controller::Power::view(bless $c, 'EasyNAS::Controller::Power') };
my $t = Test::Mojo->new;

$t->get_ok('/power')->status_is(302)->header_is(Location => '/', 'the page by itself, as after a reload: Home');
$t->post_ok('/power' => form => { action => 'reboot;id' })->status_is(302);
is_deeply \@main::SYS, [], '...and nothing goes down';
$t->get_ok('/power?action=status')->status_is(200)->json_is('' => { boot => $boot }, 'which start of the NAS this is');

for (['reboot', 'Restarting', 3], ['shutdown', 'Shutting down', 0]) {
  my ($action, $title, $steps) = @$_;
  for my $background (qw(rings mountains sea dunes)) {
    @main::SYS = ();
    $easynas::BACKGROUND = $background;
    $t->post_ok('/power' => form => { action => $action })->status_is(200)->text_is('#power-title', $title, "$action, $background: says so");
    is scalar @main::SYS, 1, '...asked for once';
    like $main::SYS[0], qr{/power\.sh \Q$action\E >}, '...with power.sh';
    my $html = $t->tx->res->text;
    my @asks = grep { !m{\A(?:/|data:.*)\z}s } map { my $a = $_; grep { defined } @$a{qw(src href)} } $t->tx->res->dom->find('[src], [href]')->map('attr')->each;
    push @asks, grep { !/\Adata:/ } $html =~ /url\(\s*["']?([^)]*)/g;
    push @asks, $html =~ /(\@import[^;]*)/g;
    is_deeply \@asks, [], '...and asks the NAS for no other file';
    my $pictures = () = $html =~ m{url\(data:image/svg\+xml;base64,[A-Za-z0-9+/=]{1000,}\)}g;
    is $pictures, $background eq 'rings' ? 0 : 2, '...its pictures are in it, by day and by night';
    is $t->tx->res->dom->find('ol li')->size, $steps, "...$steps steps";
  }
  my ($script) = $t->tx->res->text =~ /var S = (\{.*?\}), \$ = /s;
  my $S = Mojo::JSON::from_json($script // '{}');
  is $S->{boot}, $boot, 'the page knows which start it was';
  ok +(grep { length($S->{say}{$_}[0] // '') && length($S->{say}{$_}[1] // '') } qw(stopping gone back slow)) == 4, '...and what to say all along';
}
unlink "$stub/boot_id";
$t->get_ok('/power?action=status')->status_is(200)->json_is('' => { boot => '' }, 'not known: said so');
$t->post_ok('/power' => form => { action => 'reboot' })->status_is(200, '...and it restarts all the same');

done_testing;
