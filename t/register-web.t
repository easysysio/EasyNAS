#!/usr/bin/perl
# About's Register button: what POST /registration/... answers, from what the
# root helper says (t/register.t tests that one).
#
# Run: prove -v t/register-web.t      (needs Mojolicious)
use Mojo::Base -strict, -signatures;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite;

my $root = curfile->dirname->dirname;
my $stub = tempdir;
my ($said, @log) = ('');
{ open my $fh, '>', "$stub/easynas.pm" or die $!;
  print $fh "package easynas; use Exporter 'import'; our \@EXPORT = qw(root_do write_log);\nsub root_do { goto &main::helper }\nsub write_log { main::logged(\@_) }\n1;\n"; close $fh }
my $rc = 0;
sub helper (@a) { open my $fh, '>', "$stub/asked"; print $fh "@a"; close $fh; $? = $rc << 8; return ($rc ? 0 : 1, $said) }
sub logged (@a) { push @log, "@a" }
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/registration.pm";
push @{ app->routes->namespaces }, 'EasyNAS::Controller';
app->routes->post('/registration/<what>' => [what => [qw(start check)]])->to('registration#ask');
my $t = Test::Mojo->new;
my $asked = sub { open my $fh, '<', "$stub/asked" or return ''; local $/; <$fh> };
my $post = sub ($what, $status, $out, $json, $name) {
  ($rc, $said) = ($status, $out);
  $t->post_ok("/registration/$what")->status_is(200)->json_is('' => $json, $name);
};

$post->('start', 0, 'KXTP-4M7Q 900 https://my.easynas.org/add?code=KXTP-4M7Q',
  { ok => 1, code => 'KXTP-4M7Q', seconds => 900, url => 'https://my.easynas.org/add?code=KXTP-4M7Q' }, 'a code');
is $asked->(), 'register start', '...from the helper';
$post->('start', 0, 'KXTP-4M7Q 900 javascript:alert(1)', { ok => 0, why => 'failed' }, 'only a real address becomes a link');
$post->('start', 3, 'no answer', { ok => 0, why => 'unreachable' }, 'the portal is down');
like $log[-1], qr/ERROR registration: no answer/, '...the log says so';
$post->('start', 4, 'too often', { ok => 0, why => 'often' }, 'too often');
$post->('start', 5, 'x', { ok => 0, why => 'failed' }, 'anything else');
$post->('check', 0, $_, { ok => 1, state => $_ }, $_) for qw(none waiting expired registered ended);
is $asked->(), 'register check', '...asked of the helper';
ok +(grep { /INFO this NAS is registered/ } @log), 'registering is logged';
$post->('check', 0, "<b>x</b>", { ok => 0, why => 'failed' }, 'a word nobody knows');
$t->get_ok('/registration/start')->status_is(404, 'not by a link');
$t->post_ok('/registration/stop')->status_is(404);

done_testing;
