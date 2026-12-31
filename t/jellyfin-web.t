#!/usr/bin/perl
# Tests for the Jellyfin page: what it shows in each state, and what it asks
# the root helper for.
#
# The controller and template are the real ones, against a stub of the easynas
# helper module; the calls to startup/jellyfin-helper.sh are caught.
#
# Run: prove -v t/jellyfin-web.t      (needs Mojolicious)
BEGIN {
  our (@DID, $RC, $STATUS);
  ($RC, $STATUS) = (0, '');
  *CORE::GLOBAL::system   = sub { push @DID, [@_]; return $RC << 8 };
  *CORE::GLOBAL::readpipe = sub { push @DID, [$_[0]]; return split /^/, $STATUS };
}
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';
our (@DID, $RC, $STATUS);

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
our (\$ACTIVE, %VOL, \@CTL) = (0);
my %TEXT;
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0], service => 'easynas-jellyfin.service' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do "$root/lang/en-en/lang_english_\$_.pl" for qw(easynas jellyfin) } return %TEXT }
sub get_mount_dir  { '$stub/mnt' }
sub vol_info       { %VOL }
our %FS; sub fs_info { %FS }
sub get_service_status { \$ACTIVE }
sub service_ctl    { push \@CTL, "\@_"; return 1 }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
for (['films', 0755], ['music', 0750], ['private', 0700], ['apps', 0755]) {
  $stub->child("mnt/pool/$_->[0]")->make_path;
  chmod $_->[1], $stub->child("mnt/pool/$_->[0]")->to_string;
}
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/jellyfin.pm";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/jellyfin' => sub ($c) { $c->session(is_auth => 1) unless $c->param('out'); EasyNAS::Controller::Jellyfin::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;
my $HELPER = '/easynas/startup/jellyfin-helper.sh';
my $asked = sub { [map { [@$_[2 .. $#$_]] } grep { $_->[0] eq '/usr/bin/sudo' && $_->[1] eq $HELPER } @DID] };

$t->get_ok('/jellyfin?out=1')->status_is(302);
is_deeply \@DID, [], 'not signed in: nothing is run';

# ---- before it is set up
%easynas::FS = (ROOT => []);
$t->get_ok('/jellyfin')->status_is(200)->element_exists('#jellyfin-no-fs a[href="/filesystem"]', 'no filesystem: the way to make one')
  ->element_exists_not('form');
%easynas::FS = (ROOT => [], pool => []);
$t->get_ok('/jellyfin')->status_is(200)->element_exists('#jellyfin-first a[href="/folders"]', 'nothing to play yet: the way to make a volume');
%easynas::VOL = map { ("pool/$_" => [1]) } qw(films music private apps);
$t->get_ok('/jellyfin')->status_is(200)->element_exists('#jellyfin-first', 'the first form')
  ->element_exists_not('#jellyfin-open')->element_exists_not('a[href*="jellyfinon"]', 'nothing to turn on yet');
$t->element_exists('#jellyfin-first input[type=hidden][name=fs][value=pool]', 'one filesystem: nothing to choose')->element_exists_not('select');
$easynas::FS{tank} = $easynas::FS{'bad name'} = [];
$t->get_ok('/jellyfin');
is_deeply $t->tx->res->dom->find('#jellyfin-first select[name=fs] option')->map('text')->to_array, [qw(pool tank)], 'more than one: a choice, without the system disk';
is $t->tx->res->dom->find('#jellyfin-first input[name=media]')->size, 4, 'what to play';

@DID = ();
$t->post_ok('/jellyfin' => form => {action => 'install', first => 1, fs => 'pool', media => ['pool/films', 'pool/music']})->status_is(200);
is_deeply $asked->(), [[qw(media pool/films pool/music)], [qw(install pool)]], 'the media, then the download';

for my $bad ('', '/etc', 'pool/../x', 'pool/a b', '-n', "pool/apps\nx", "pool/apps\n") {
  @DID = ();
  $t->post_ok('/jellyfin' => form => {action => 'install', fs => $bad})->element_exists('.alert-danger');
  $t->post_ok('/jellyfin' => form => {action => 'setmedia', media => ['pool/films', $bad]})->element_exists('.alert-danger');
  is_deeply $asked->(), [], 'a made-up volume goes no further';
}
$RC = 3;
$t->post_ok('/jellyfin' => form => {action => 'install', fs => 'pool'})->text_like('.alert-danger', qr/must belong to root/, 'the wrong owner is explained');
$RC = 6;
$t->post_ok('/jellyfin' => form => {action => 'install', fs => 'pool'})->text_like('.alert-danger', qr/Nothing was moved\. Turn Jellyfin off first/, 'one that is on is explained');
$RC = 5;
$t->post_ok('/jellyfin' => form => {action => 'install', fs => 'pool'})->text_like('.alert-danger', qr/Nothing was moved\. There is not enough free space/, 'too little space is explained');
$RC = 0;

# ---- while it is downloaded
$STATUS = "volume=pool/apps\nversion=\nmedia=pool/films\nstate=downloading\n";
$t->get_ok('/jellyfin')->text_like('#jellyfin-busy', qr/being downloaded/)->element_exists_not('form', 'nothing to change meanwhile')
  ->element_exists('[data-refresh="5"]', 'the page looks again by itself');
$STATUS =~ s/downloading/moving/;
$t->get_ok('/jellyfin')->text_like('#jellyfin-busy', qr/moving/);
$STATUS =~ s/moving/full/;
$t->get_ok('/jellyfin')->text_like('#jellyfin-failed', qr/ran out of space, so nothing was changed/, 'out of space: said on the page')->element_exists_not('#jellyfin-busy');
$STATUS =~ s/full/failed/;
$t->get_ok('/jellyfin')->text_like('#jellyfin-failed', qr{/var/log/easynas/jellyfin\.log})
  ->element_exists('#jellyfin-retry input[name=fs][value="pool/apps"]', 'again, where it was')->element_exists_not('a[href*="jellyfinon"]', 'not there: no switch');

# ---- installed
$STATUS = "volume=pool/apps\nversion=12.4\nmedia=pool/films\nmedia=pool/music\nmedia=pool/private\nmedia=away/vol\nstate=idle\n";
$t->get_ok('/jellyfin')->content_like(qr/12\.4/)->element_exists('a[data-post][href="?action=jellyfinon"]', 'off: a switch')
  ->element_exists_not('#jellyfin-open');
$easynas::ACTIVE = 1;
$easynas::VOL{'pool/spare'} = [1];
$t->get_ok('/jellyfin')->element_exists('a[data-post][href="?action=jellyfinoff"]', 'on')
  ->element_exists('#jellyfin-open[href="http://127.0.0.1:8096/"]', 'the way there, at the address EasyNAS was opened at')
  ->text_is('#jellyfin-on b', 'pool/apps', 'where it is')->element_exists_not('#jellyfin-retry')
  ->element_exists_not('#jellyfin-media input[value="pool/apps"]', 'its own volume is not one to play from');
$t->text_like('#jellyfin-running', qr/Turn it off first/, 'on: it says to turn it off before a move')
  ->element_exists('#jellyfin-move button[disabled]', '...and does not move');
$easynas::ACTIVE = 0;
$t->get_ok('/jellyfin')->element_exists_not('#jellyfin-running')->element_exists_not('#jellyfin-move button[disabled]', 'off: it can move');
$easynas::ACTIVE = 1;
is_deeply $t->tx->res->dom->find('#jellyfin-move option')->map('text')->to_array, [qw(pool tank pool/spare)], 'where it can move: a folder of its own on either file system, or one with no media';
$t->element_exists('#jellyfin-move optgroup[label="One of your folders"] option[value="pool/spare"]')->element_exists_not('#jellyfin-nowhere');
delete $easynas::FS{tank}; delete $easynas::VOL{'pool/spare'};
{
  local $STATUS = $STATUS =~ s{pool/apps}{pool/jellyfin}r;
  { local $easynas::VOL{'pool/jellyfin'} = [1]; delete local $easynas::VOL{'pool/apps'};
    $t->get_ok('/jellyfin')->element_exists_not('#jellyfin-move', 'nowhere else: no move')
      ->element_exists('#jellyfin-nowhere a[href="/folders"]', '...and it says so, with a way to make a place'); }
  $t->get_ok('/jellyfin')->element_exists('#jellyfin-move option[value="pool"]', 'its own folder is gone: it can be made again');
}
is_deeply $t->tx->res->dom->find('#jellyfin-media input[name=media][checked]')->map(attr => 'value')->to_array,
  [qw(away/vol pool/films pool/music pool/private)], 'the media it has, with one whose pool is away';
my $gid = (stat $stub->child('mnt/pool/music')->to_string)[5];
$t->text_is('#jellyfin-unreadable b', join(', ', 'away/vol', ($gid ? () : 'pool/music'), 'pool/private'), 'the ones it cannot read');
{ # With an access list (the Shared folders page), those every user can open.
  no warnings 'redefine';
  my %who = (films => [['group', 'users', 'ro'], ['user', 'alice', 'rw']], music => [['user', 'alice', 'rw']], private => [['group', 'users', 'rw']]);
  local *EasyNAS::Controller::Jellyfin::get_group_default = sub { 'users' };
  local *EasyNAS::Controller::Jellyfin::folder_access = sub { $_[0] eq 'pool' && $who{$_[1]} ? { list => 1, who => $who{$_[1]}, others => '' } : undef };
  $t->get_ok('/jellyfin')->text_is('#jellyfin-unreadable b', 'away/vol, pool/music', 'with an access list: the ones for only some people');
}

# ---- updates
$t->get_ok('/jellyfin')->element_exists('button#jellyfin-update[disabled]', 'not asked yet: nothing to update')->text_like('#jellyfin-newest', qr/has not looked/);
{ local $STATUS = $STATUS . "update=none\n";
  $t->get_ok('/jellyfin')->element_exists('button#jellyfin-update[disabled]', 'the newest: the button is off')->text_like('#jellyfin-newest', qr/You have the newest/)
    ->element_exists('#jellyfin-check[data-post][href="?action=check"]'); }
{ local $STATUS = $STATUS . "update=12.5\n";
  $t->get_ok('/jellyfin')->element_exists('a#jellyfin-update[data-post][href="?action=update"]', 'a newer one: the button is on')->text_is('#jellyfin-newer b', 'Jellyfin 12.5 is available.')
    ->element_exists_not('#jellyfin-newest'); }
{ local $STATUS = $STATUS . "update=12.4\n";
  $t->get_ok('/jellyfin')->element_exists('a#jellyfin-update')->text_like('#jellyfin-newer b', qr/update for this version/, 'the same version, made again'); }
@DID = ();
$t->post_ok('/jellyfin' => form => {action => 'check'})->element_exists_not('.alert-danger');
is_deeply $asked->(), [['check']], 'Check now asks the helper';
$RC = 1;
$t->post_ok('/jellyfin' => form => {action => 'check'})->text_like('.alert-danger', qr/could not find out/, '...and says when it could not');
$RC = 0;

@DID = ();
$t->post_ok('/jellyfin' => form => {action => 'setmedia', media => ['pool/films']})->element_exists('.alert-success');
$t->post_ok('/jellyfin' => form => {action => 'setmedia'})->element_exists('.alert-success', 'none at all');
$t->post_ok('/jellyfin' => form => {action => 'install', fs => 'tank'})->status_is(200);
$t->post_ok('/jellyfin' => form => {action => 'update'})->status_is(200);
is_deeply $asked->(), [[qw(media pool/films)], ['media'], [qw(install tank)], ['update']], 'what each button asks for';
$RC = 1;
$t->post_ok('/jellyfin' => form => {action => 'update'})->element_exists('.alert-danger', 'an update that could not start is said');
$RC = 0;
@easynas::CTL = (); @DID = ();
$t->post_ok('/jellyfin' => form => {action => 'jellyfinoff'});
is_deeply $asked->(), [], 'off: nothing asked of the helper';
$t->post_ok('/jellyfin' => form => {action => 'jellyfinon'});
is_deeply \@easynas::CTL, [map { "$_ easynas-jellyfin.service" } qw(stop disable start enable)], 'off and on';
is_deeply $asked->(), [['clear']], 'on: an old failure is not said any more';

# Every text the page and the controller use is there, in every language.
my %used;
for my $f ("$root/templates/easynas/jellyfin.html.ep", "$root/lib/EasyNAS/Controller/jellyfin.pm") {
  my $s = Mojo::File->new($f)->slurp;
  $used{$1} = 1 while $s =~ /'((?:about_)?jellyfin_[a-z_]+|about_jellyfin)'/g;
}
ok keys %used > 20, 'texts found';
for my $f (glob "$root/lang/*/*_jellyfin.pl") {
  (my $core = $f) =~ s/_jellyfin\.pl$/_easynas.pl/;
  my $s = join '', map { Mojo::File->new($_)->slurp } $f, $core;
  is_deeply [grep { $s !~ /^\$TEXT\{'$_'\}/m } sort keys %used], [], Mojo::File->new($f)->basename;
}

done_testing;
