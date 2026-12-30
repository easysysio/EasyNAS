#!/usr/bin/perl
# Tests for the Download Station page: what it shows, what it asks aria2 for
# (its own interface, caught here), and what it asks startup/download-helper.sh.
#
# The controller and template are the real ones, against a stub of the easynas
# helper module.
#
# Run: prove -v t/download-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
use MIME::Base64 qw(decode_base64);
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
our (\$ACTIVE, \$START, %VOL, \@CTL, \@LOG) = (0, 1);
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0], service => 'easynas-download.service' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do "$root/lang/en-en/lang_english_\$_.pl" for qw(easynas download) } return %TEXT }
sub vol_info       { %VOL }
sub get_service_status { \$ACTIVE }
sub service_ctl    { push \@CTL, "\@_"; return \$_[0] eq 'start' ? \$START : 1 }
sub write_log      { push \@LOG, "\@_[1,2]" }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/download.pm";

# aria2, as the page sees it.
our (@RPC, %ANSWER, @HELP, $HELP_RC, $HELP_OUT);
my $STATUS = "volume=pool/dl\nmax_active=3\ndown_limit=0\nup_limit=50\nseed_ratio=1.0\nbt_port=6881\nwritable=yes\n";
($HELP_RC, $HELP_OUT) = (0, $STATUS);
$EasyNAS::Controller::Download::rpc = sub {
  my ($m, @p) = @_;
  push @RPC, [$m, @p];
  my $a = $ANSWER{$m};
  return ref $a eq 'CODE' ? $a->(@p) : defined $a ? ($a) : ('OK');
};
$EasyNAS::Controller::Download::helper = sub {
  push @HELP, [@_];
  return $_[0] eq 'status' ? (0, $HELP_OUT) : ($HELP_RC, $HELP_RC ? "the volume pool/x must be writable by its group\n" : '');
};

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/download' => sub ($c) { $c->session(is_auth => 1) unless $c->param('out'); EasyNAS::Controller::Download::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;
my $methods = sub { my @m = map { $_->[0] } @RPC; @RPC = (); join ' ', @m };
sub helps { my @h = map { join ' ', @$_ } grep { $_->[0] ne 'status' } @HELP; @HELP = (); \@h }

$t->get_ok('/download?out=1')->status_is(302);
is $methods->(), '', 'not signed in: aria2 is not asked';

# ---- off
%easynas::VOL = map { ("pool/$_" => [1]) } qw(dl films);
$HELP_OUT = "volume=\nmax_active=3\ndown_limit=0\nup_limit=0\nseed_ratio=1.0\nbt_port=6881\nwritable=no\n";
$t->get_ok('/download')->status_is(200)->element_exists('#dl-off', 'off: says so')->text_like('#dl-off', qr/Pick the folder/, '...and what to do first')
  ->element_exists_not('textarea[name=links]', '...no form to add')->element_exists('a[data-post][href="?action=downloadon"]', 'the switch');
is $methods->(), '', '...and aria2 is not asked';
is_deeply $t->tx->res->dom->find('select[name=volume] option')->map(attr => 'value')->to_array, ['', 'pool/dl', 'pool/films'], 'the volumes to pick from';
$t->post_ok('/download' => form => { action => 'downloadon' })->status_is(200)->content_like(qr/Pick the folder to download to first/);
is_deeply \@easynas::CTL, [], '...not started without a volume';

$HELP_OUT = $STATUS;
@HELP = ();
$t->post_ok('/download' => form => { action => 'downloadon' })->status_is(200);
is_deeply \@easynas::CTL, ['start easynas-download.service', 'enable easynas-download.service'], 'with one: started and enabled';
is_deeply helps(), ['set volume=pool/dl'], '...its volume saved again first (its group may have changed)';
@easynas::CTL = ();
$HELP_RC = 1;
$t->post_ok('/download' => form => { action => 'downloadon' })->content_like(qr/was not started: the volume pool\/x must be writable/, 'the volume no longer fits: says why');
is_deeply \@easynas::CTL, [], '...and does not start';
$HELP_RC = 0;
@easynas::CTL = ();
$easynas::START = 0;
$t->post_ok('/download' => form => { action => 'downloadon' })->content_like(qr/did not start/, 'did not start: says so');
is_deeply \@easynas::CTL, ['start easynas-download.service'], '...and is not enabled';
@easynas::CTL = ();

# ---- the settings
@HELP = ();
$t->post_ok('/download' => form => { action => 'setsettings', volume => 'pool/dl', max_active => 5, down_limit => 0, up_limit => 100, seed_ratio => '1.5', bt_port => 51413 })
  ->status_is(200)->content_like(qr/Saved/);
is_deeply helps(), ['set volume=pool/dl max_active=5 down_limit=0 up_limit=100 seed_ratio=1.5 bt_port=51413'], 'saved through the helper';
for my $bad ([volume => '../etc'], [volume => ''], [max_active => 0], [max_active => 21], [down_limit => -1], [down_limit => 'x'],
             [up_limit => 1000001], [seed_ratio => 11], [seed_ratio => '1.55'], [bt_port => 80], [bt_port => 6800], [bt_port => 70000]) {
  my %f = (action => 'setsettings', volume => 'pool/dl', max_active => 3, down_limit => 0, up_limit => 0, seed_ratio => 1, bt_port => 6881, @$bad);
  $t->post_ok('/download' => form => \%f)->status_is(200)->element_exists('.alert-danger', "refused: @$bad");
}
is_deeply helps(), [], '...none of them reach the helper';
$HELP_RC = 6;
$t->post_ok('/download' => form => { action => 'setsettings', volume => 'pool/films', max_active => 3, down_limit => 0, up_limit => 0, seed_ratio => 0, bt_port => 6881 })
  ->content_like(qr/Nothing was saved\. Turn Download Station off first/, 'another folder while it is on: says why');
$HELP_RC = 0;
$t->get_ok('/download')->element_exists('select[name=volume]', 'off: the folder can be changed')->element_exists('#dl-volume-off')->element_exists_not('#dl-volume-on');
{
  local $easynas::ACTIVE = 1;
  local %ANSWER = map { $_ => [] } qw(tellActive tellWaiting tellStopped);
  $t->get_ok('/download')->element_exists('#dl-volume[disabled]:not([name])', 'on: it cannot')
    ->element_exists('input[type=hidden][name=volume][value="pool/dl"]', '...and the other settings are saved with the one it has')
    ->text_like('#dl-volume-on', qr/turn Download Station off first/, '...it says why');
  $methods->();
}
@HELP = ();
$HELP_RC = 1;
$t->post_ok('/download' => form => { action => 'setsettings', volume => 'pool/x', max_active => 3, down_limit => 0, up_limit => 0, seed_ratio => 0, bt_port => 6881 })
  ->content_like(qr/were not saved: the volume pool\/x must be writable/, 'the helper refused: says why')
  ->content_like(qr/addEventListener\('DOMContentLoaded', function \(\) \{ \$\('#tab-settings'\)\.tab\('show'\)/, '...on the Settings tab, once jQuery is there');
$HELP_RC = 0;
@HELP = ();
$HELP_OUT = $STATUS =~ s/writable=yes/writable=no/r;
$t->get_ok('/download')->content_like(qr/cannot write in this folder now/, 'a volume it cannot write in: says so');
$HELP_OUT = $STATUS;

# ---- on: the list
$easynas::ACTIVE = 1;
my $mk = sub { my %d = @_; return { gid => $d{gid}, status => $d{status} // 'active', totalLength => $d{total} // 0, completedLength => $d{done} // 0,
  downloadSpeed => $d{speed} // 0, uploadSpeed => $d{up} // 0, files => $d{files} // [], ($d{bt} ? (bittorrent => $d{bt}) : ()),
  ($d{err} ? (errorMessage => $d{err}) : ()), seeder => $d{seeder} // 'false', followedBy => $d{followed} // [] } };
%ANSWER = (
  tellActive  => [$mk->(gid => 'a' x 16, total => 2097152, done => 1048576, speed => 1048576, files => [{ path => '/mnt/pool/dl/ubuntu.iso' }]),
                  $mk->(gid => 'b' x 16, total => 100, done => 100, up => 2048, seeder => 'true', bt => { info => { name => 'A <b>torrent</b>' } })],
  tellWaiting => [$mk->(gid => 'c' x 16, status => 'paused', files => [{ path => '', uris => [{ uri => 'magnet:?xt=urn:btih:x&dn=Some+Film' }] }])],
  tellStopped => [$mk->(gid => 'd' x 16, status => 'error', err => 'Resource not found', files => [{ path => '', uris => [{ uri => 'https://example.org/f.zip?x=1' }] }]),
                  $mk->(gid => 'e' x 16, status => 'complete', followed => ['b' x 16], files => [{ path => '[METADATA]x' }]),
                  $mk->(gid => 'f' x 16, status => 'removed')],
);
$t->get_ok('/download')->status_is(200)->element_exists('textarea[name=links]', 'on: the form to add')
  ->element_exists('form[enctype="multipart/form-data"] input[type=file][name=torrent]', '...and a .torrent file');
is $methods->(), 'tellActive tellWaiting tellStopped', 'the list from aria2';
my @rows = $t->tx->res->dom->find('#dl-rows tr')->each;
is_deeply [map { $_->attr('data-gid') } @rows], ['a' x 16, 'b' x 16, 'c' x 16, 'd' x 16], 'each download; not the removed one, nor a magnet link\'s first step';
like $rows[0]->all_text, qr/ubuntu\.iso\s+2\.0 MB\s+50%\s+1\.0 MB\/s\s+0m 01s\s+Downloading/, 'a link: its name, size, progress, speed, time left';
like $rows[1]->at('td')->to_string, qr/A &lt;b&gt;torrent&lt;\/b&gt;/, 'a torrent: its name, as text';
like $rows[1]->all_text, qr/2\.0 KB\/s\s+Seeding/, '...sharing once done';
like $rows[2]->all_text, qr/magnet: Some Film.*Paused/s, 'a magnet link: the name it gives';
ok $rows[2]->at('a[href="?action=resume&gid=' . ('c' x 16) . '"]'), '...and resume';
ok $rows[0]->at('a[href="?action=pause&gid=' . ('a' x 16) . '"]'), 'pause';
like $rows[3]->all_text, qr/f\.zip.*Resource not found.*Failed/s, 'a failed one: why';
ok !$rows[3]->at('a[href*="action=pause"]'), '...nothing to pause';
ok $rows[$_]->at('a[href^="?action=remove&gid="]'), "row $_: remove" for 0 .. 3;

$t->get_ok('/download?action=status')->status_is(200)->json_is('/running', 1)->json_is('/downloads/0/name', 'ubuntu.iso')
  ->json_is('/downloads/1/state', 'seeding')->json_is('/downloads/3/error', 'Resource not found');
is scalar @{ $t->tx->res->json->{downloads} }, 4, 'the script\'s list: the same';
$methods->();
$ANSWER{tellActive} = sub { (undef, 'not running') };
$t->get_ok('/download?action=status')->json_is('/running', 0)->json_is('/downloads', []);
$t->get_ok('/download')->text_like('#dl-rows td', qr/starting, or not answering/, 'not answering: says so');
$ANSWER{tellActive} = [];
$ANSWER{tellWaiting} = $ANSWER{tellStopped} = [];
$t->get_ok('/download')->text_like('#dl-rows td', qr/Nothing to download/, 'empty: says so');
$methods->();

# ---- adding
$t->post_ok('/download' => form => { action => 'add', links => "  https://example.org/a.iso \n\nmagnet:?xt=urn:btih:abc&dn=x\nftp://host/f\n" })
  ->status_is(200)->content_like(qr/Added: 3/);
is_deeply [grep { $_->[0] eq 'addUri' } @RPC], [['addUri', ['https://example.org/a.iso']], ['addUri', ['magnet:?xt=urn:btih:abc&dn=x']], ['addUri', ['ftp://host/f']]],
  'each link, one by one';
@RPC = ();
for my $bad ('file:///etc/passwd', 'http://', 'javascript:alert(1)', 'https://a b', 'sftp://x/y', 'magnet:', "https://x/" . ('a' x 8200)) {
  $t->post_ok('/download' => form => { action => 'add', links => "https://ok.example/1\n$bad" })->element_exists('.alert-danger', "refused: " . substr($bad, 0, 30));
}
is $methods->() =~ /addUri/ ? 'asked' : 'none', 'none', '...and nothing is added when one is wrong';
$t->post_ok('/download' => form => { action => 'add', links => '' })->content_like(qr/Give a link/, 'nothing given');
my $torrent = "d8:announce3:url4:infod4:name1:xee";
$t->post_ok('/download' => form => { action => 'add', torrent => { content => $torrent, filename => 'x.torrent' } })->content_like(qr/Added\./);
my ($add) = grep { $_->[0] eq 'addTorrent' } @RPC;
is decode_base64($add->[1]), $torrent, 'a .torrent file: sent as it is';
@RPC = ();
$t->post_ok('/download' => form => { action => 'add', torrent => { content => "<html>", filename => 'x.torrent' } })->content_like(qr/not a \.torrent file/);
is $methods->() =~ /addTorrent/ ? 1 : 0, 0, '...not one: not sent';
$ANSWER{addUri} = sub { (undef, 'Invalid URI') };
$t->post_ok('/download' => form => { action => 'add', links => 'https://example.org/x' })->content_like(qr/did not take it: Invalid URI/, 'aria2 refused: says why');
delete $ANSWER{addUri};

# ---- one download, and all
$ANSWER{tellStatus} = sub { +{ status => 'active' } };
for (['pause', 'pause'], ['resume', 'unpause'], ['remove', 'forceRemove']) {
  @RPC = ();
  $t->post_ok('/download' => form => { action => $_->[0], gid => '0123456789abcdef' })->status_is(200)->element_exists_not('.alert-danger');
  is_deeply [grep { $_->[0] !~ /^tell(?:Active|Waiting|Stopped)$/ } @RPC], [['tellStatus', '0123456789abcdef', ['status']], [$_->[1], '0123456789abcdef']], "$_->[0]: $_->[1]";
}
$ANSWER{tellStatus} = sub { +{ status => 'complete' } };
@RPC = ();
$t->post_ok('/download' => form => { action => 'remove', gid => '0123456789abcdef' });
ok grep({ $_->[0] eq 'removeDownloadResult' } @RPC), 'remove a finished one: out of the list (its files stay)';
@RPC = ();
$t->post_ok('/download' => form => { action => 'pause', gid => '../x' })->content_like(qr/not in the list/, 'a bad id: refused');
is $methods->() =~ /pause/ ? 1 : 0, 0, '...and not sent';
$ANSWER{tellStatus} = sub { (undef, 'GID not found') };
$t->post_ok('/download' => form => { action => 'pause', gid => 'fedcba9876543210' })->content_like(qr/not in the list/, 'one that is gone: says so');
for (['pauseall', 'pauseAll'], ['resumeall', 'unpauseAll']) {
  @RPC = ();
  $t->post_ok('/download' => form => { action => $_->[0] })->status_is(200);
  is $RPC[0][0], $_->[1], "$_->[0]: $_->[1]";
}

# ---- clear finished
{
  my $bt = { info => { name => 'T' } };
  my @active = ($mk->(gid => 'a' x 16, total => 100, done => 50, bt => $bt), $mk->(gid => 'b' x 16, total => 100, done => 100, seeder => 'true', bt => $bt));
  local $ANSWER{tellActive}  = sub { [@active] };
  local $ANSWER{tellWaiting} = [$mk->(gid => 'c' x 16, status => 'paused', total => 100, done => 100, bt => $bt),
                                $mk->(gid => 'd' x 16, status => 'paused', total => 100, done => 99, bt => $bt),
                                $mk->(gid => '1' x 16, status => 'paused')];
  local $ANSWER{tellStopped} = [$mk->(gid => 'e' x 16, status => 'complete'), $mk->(gid => 'f' x 16, status => 'error', err => 'x'),
                                $mk->(gid => '2' x 16, status => 'complete', followed => ['b' x 16]), $mk->(gid => '3' x 16, status => 'removed')];
  local $ANSWER{forceRemove} = sub { @active = grep { $_->{gid} ne 'b' x 16 } @active; 'ok' };
  local $ANSWER{purgeDownloadResult} = 'OK';
  @RPC = ();
  $t->post_ok('/download' => form => { action => 'clear' })->status_is(200)
    ->text_like('.alert-success', qr/Cleared from the list: 4/, 'clear finished: finished, failed, and torrents all here');
  is_deeply [grep { $_->[0] =~ /^(?:forceRemove|purge)/ } @RPC], [['forceRemove', 'b' x 16], ['forceRemove', 'c' x 16], ['purgeDownloadResult']],
    '...the shared ones are stopped first; not what is still to download';
  $ANSWER{forceRemove} = sub { (undef, 'no such thing') };
  $t->post_ok('/download' => form => { action => 'clear' })->text_like('.alert-danger', qr/could not do that: no such thing/, 'aria2 refused: says why');
  $ANSWER{tellWaiting} = $ANSWER{tellStopped} = [];
  $t->post_ok('/download' => form => { action => 'clear' })->text_like('.alert-success', qr/Nothing on the list is finished/, 'nothing finished: says so');
  $ANSWER{tellActive} = sub { (undef, 'not running') };
  $t->post_ok('/download' => form => { action => 'clear' })->text_like('.alert-danger', qr/could not do that: not running/, 'not answering: says so');
}

# ---- off again
@easynas::CTL = ();
$t->post_ok('/download' => form => { action => 'downloadoff' })->status_is(200);
is_deeply \@easynas::CTL, ['stop easynas-download.service', 'disable easynas-download.service'], 'off: stopped and disabled';

done_testing;
