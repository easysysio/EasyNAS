#!/usr/bin/perl
# Tests for the LXC add-on's page: the container list, the Create form and
# what it hands lxc-helper.sh, delete/autostart/storage/terminal, and that it
# changes nothing on a GET.
#
# The controller and templates are the real ones, against a stub of the
# easynas helper module; system() and backticks are recorded instead of run.
#
# Run: prove -v t/lxc-web.t      (needs Mojolicious)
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
our \@EXPORT = qw(get_addon_info get_lang_text write_log get_mount_dir vol_info);
our \@LOG;
sub get_addon_info { return { name => \$_[0], program => \$_[0] } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl'; do '$root/lang/en-en/lang_english_lxc.pl' } return %TEXT }
sub write_log      { push \@LOG, [\@_] }
sub get_mount_dir  { '/mnt' }
our %VOL = ('pool/data' => [256, 'data', 'pool', '1G'], 'pool/media' => [257, 'media', 'pool', '1G']);
sub vol_info       { %VOL }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";

our (@SYS, @RC, %PIPE);
our @EXEC;   # set: exec runs this instead (the pseudo-terminal test)
BEGIN {
  *CORE::GLOBAL::exec     = sub { CORE::exec { $EXEC[0] } @EXEC if @EXEC; CORE::exec { $_[0] } @_ };
  *CORE::GLOBAL::system   = sub { push @SYS, [@_]; my $rc = shift(@RC) // 0; $? = $rc; return $rc };
  *CORE::GLOBAL::readpipe = sub { my ($cmd) = @_; for (sort keys %PIPE) { return wantarray ? (map {"$_\n"} split /\n/, $PIPE{$_}) : $PIPE{$_} if index($cmd, $_) >= 0 } return wantarray ? () : '' };
}
require "$root/lib/EasyNAS/Controller/lxc.pm";
our $IN = 1;   # whether the session is one the account still has (login.pm)
{ no warnings 'once'; *EasyNAS::Controller::Login::still_signed_in = sub { $IN }; }

my $state = $stub->child('state')->make_path;
my $fstab = $stub->child('fstab');
put_file($fstab, "LABEL=pool /mnt/pool btrfs rw 0 0\n");
$EasyNAS::Controller::Lxc::FSTAB = "$fstab";
$EasyNAS::Controller::Lxc::STATE  = "$state";
$EasyNAS::Controller::Lxc::IMAGES = $stub->child('images').'';
put_file($EasyNAS::Controller::Lxc::IMAGES, join '', map { "$_\n" }
  'debian;trixie;arm64;default;20260101_05:24;/images/debian/trixie/arm64/default/20260101_05:24/',
  'debian;trixie;amd64;default;20260101_05:24;/images/debian/trixie/amd64/default/20260101_05:24/',
  'debian;trixie;arm64;cloud;20260101_05:24;/images/debian/trixie/arm64/cloud/20260101_05:24/',
  'alpine;3.23;arm64;default;20260101_05:24;/images/alpine/3.23/arm64/default/20260101_05:24/',
  'ubuntu;noble;amd64;default;20260101_05:24;/images/ubuntu/noble/amd64/default/20260101_05:24/');

$PIPE{'uname -m'} = 'aarch64';
$PIPE{'lxc-helper.sh list'} = join "\n",
  'NAME  STATE   AUTOSTART IPV4',
  'web   RUNNING 1         10.0.3.17, 172.17.0.1 ',
  'db    STOPPED 0         -';

app->renderer->paths(["$stub", "$root/templates"]);
any '/lxc' => sub ($c) { EasyNAS::Controller::Lxc::view($c) };
websocket '/lxc/ws' => sub ($c) { EasyNAS::Controller::Lxc::ws($c) };
my $t = Test::Mojo->new;
my $helper = sub { [map { [@$_[2..$#$_]] } grep { ($_->[1] // '') eq '/easynas/startup/lxc-helper.sh' } @SYS] };

# ---- the list
$t->get_ok('/lxc')->status_is(200)
  ->content_like(qr{<td>web</td>\s*<td>RUNNING</td>\s*<td>10\.0\.3\.17, 172\.17\.0\.1</td>}, 'running, with its addresses')
  ->content_like(qr{<td>db</td>\s*<td>STOPPED</td>\s*<td>-</td>}, 'stopped')
  ->element_exists('a[data-post][href="?action=autostart&name=web&on=0"] i.fa-toggle-on', 'web starts at boot: the toggle turns it off')
  ->element_exists('a[data-post][href="?action=autostart&name=db&on=1"] i.fa-toggle-off', 'db does not')
  ->element_exists('a[href="?action=terminalmenu&name=web"][target="_blank"]:not([data-post])', 'the terminal opens in a tab of its own')
  ->element_exists_not('a[href*="action=terminalmenu&name=db"]', '...for a running container only')
  ->element_exists('a[data-post][href="?action=start&name=db"]')
  ->element_exists('a[data-post][href="?action=delete&name=db"]')
  ->content_like(qr/system disk, which a firmware update wipes/, 'warns: kept on the system disk');
unlike $t->tx->res->body, qr/location\.replace/, 'nothing being created: no reloading';

put_file("$state/new1", "creating\n");
put_file("$state/bad1", "failed\n");
$t->get_ok('/lxc')->content_like(qr{<td>new1</td>\s*<td><i class="fa fa-spinner})
  ->content_like(qr{<td>bad1</td>\s*<td class="text-danger">})
  ->element_exists('a[data-post][href="?action=delete&name=bad1"]', 'a failed one can be dismissed')
  ->element_exists('[data-refresh="5"]', 'looks again while one is being created');
unlink "$state/new1", "$state/bad1";

# ---- the Create form: this machine's default images only
$t->get_ok('/lxc?action=createlxcmenu')->status_is(200)
  ->element_exists('form[method="post"][action="/lxc"] input[name="action"][value="create"]')
  ->element_exists('option[value="debian:trixie"][selected]')
  ->element_exists('option[value="alpine:3.23"]')
  ->element_exists_not('option[value="ubuntu:noble"]', 'no amd64-only image on arm64')
  ->element_exists('#lxc-storage select[name="vol"][required] option[value="pool/data"]', 'no volume yet: the form asks for one')
  ->element_exists('#lxc-storage option[value="pool/media"]')
  ->element_exists('button[type="submit"]:not([disabled])');
{
  local %easynas::VOL = ();
  $t->get_ok('/lxc?action=createlxcmenu')->element_exists('#lxc-storage a[href="/folders"]', 'no volume at all: says to make one')
    ->element_exists('button[type="submit"][disabled]', '...and can\'t create');
}

# ---- create: the first one picks the volume
@SYS = ();
$t->post_ok('/lxc' => form => { action => 'create', name => 'box', image => 'debian:trixie' })->content_like(qr/Pick a folder/);
$t->post_ok('/lxc' => form => { action => 'create', name => 'box', image => 'debian:trixie', vol => 'pool/nope' })->content_like(qr/Pick a folder/);
$t->post_ok('/lxc' => form => { action => 'create', name => 'box', image => 'debian:trixie', vol => '../../etc' })->content_like(qr/Pick a folder/);
is scalar(@SYS), 0, 'not a volume: nothing ran';
@RC = (256);
$t->post_ok('/lxc' => form => { action => 'create', name => 'box', image => 'debian:trixie', vol => 'pool/data' })
  ->content_like(qr/Container storage was not changed/, 'the volume could not be set up: says so');
is_deeply $helper->(), [['storage', '/mnt/pool/data']];
@RC = (3 << 8);
$t->post_ok('/lxc' => form => { action => 'create', name => 'box', image => 'debian:trixie', vol => 'pool/data' })
  ->content_like(qr/choose Only administrators/, 'refused over its owner: says what to change')
  ->content_unlike(qr/Stop every container/);
ok !grep({ ($_->[2] // '') eq 'create-bg' } @SYS), '...and creates nothing';
@SYS = ();
$t->post_ok('/lxc' => form => { action => 'create', name => 'box', image => 'debian:trixie', network => 'lan', autostart => 1, vol => 'pool/data' })
  ->status_is(200)->content_like(qr/Downloading the image/);
is_deeply [map { [@$_[1..$#$_]] } @SYS],
  [['/easynas/startup/lxc-helper.sh', 'storage', '/mnt/pool/data'],
   ['/easynas/startup/lxc-helper.sh', 'create-bg', 'box', 'debian', 'trixie', 'arm64', 'lan', 1]],
  'puts containers on the volume, then has the helper create it in its own unit, as list arguments';

# ---- after that, every container goes to that volume
put_file($fstab, "LABEL=pool /mnt/pool btrfs rw 0 0\n/mnt/pool/data/lxc /var/lib/lxc none bind,x-systemd.requires-mounts-for=/mnt/pool 0 0 # easynas-lxc-storage\n");
$t->get_ok('/lxc?action=createlxcmenu')
  ->element_exists_not('#lxc-storage select', 'the volume is set: no choice')
  ->text_is('#lxc-storage .form-control-static b' => 'pool/data');
$t->get_ok('/lxc')->content_like(qr/Containers are kept on.*pool\/data/s)->content_unlike(qr/system disk, which a firmware update wipes/);
@SYS = ();
$t->post_ok('/lxc' => form => { action => 'create', name => 'box9', image => 'debian:trixie', vol => 'pool/media' });
is_deeply $helper->(), [['create-bg', 'box9', 'debian', 'trixie', 'arm64', 'nat', 0]], 'the volume is set: only the create runs, with no storage change, whatever the form says';
put_file($fstab, "LABEL=pool /mnt/pool btrfs rw 0 0\n");
@SYS = ();
$t->post_ok('/lxc' => form => { action => 'create', name => 'x;reboot', image => 'debian:trixie' })->content_like(qr/A name has letters/);
$t->post_ok('/lxc' => form => { action => 'create', name => 'web', image => 'debian:trixie' })->content_like(qr/already a container/);
$t->post_ok('/lxc' => form => { action => 'create', name => 'box2', image => 'ubuntu:noble' })->content_like(qr/Pick an image/, 'not an image for this machine');
$t->post_ok('/lxc' => form => { action => 'create', name => 'box2', image => 'debian:trixie;id' })->content_like(qr/Pick an image/);
is scalar(@SYS), 0, 'none of those ran anything';
$t->post_ok('/lxc' => form => { action => 'create', name => 'box3', image => 'alpine:3.23', network => 'bogus', vol => 'pool/data' });
is $SYS[-1][-2], 'nat', 'any other network is the private one';
is $SYS[-1][-1], 0, 'autostart off unless ticked';

# ---- delete, autostart, start
@SYS = ();
$t->post_ok('/lxc' => form => { action => 'delete', name => 'db' })->content_like(qr/Container deleted/);
$t->post_ok('/lxc' => form => { action => 'autostart', name => 'db', on => 1 });
$t->post_ok('/lxc' => form => { action => 'start', name => 'db' });
is_deeply $helper->(), [['delete', 'db'], ['autostart', 'db', 1], ['start', 'db']], 'helper calls';
@RC = (256);
$t->post_ok('/lxc' => form => { action => 'start', name => 'db' })->content_like(qr/reason is in \/var\/log\/easynas\/lxc\.log/, 'a failed start says where to look');
@RC = (3 << 8);
$t->post_ok('/lxc' => form => { action => 'start', name => 'db' })->content_like(qr/choose Only administrators/, 'a start refused over the volume says what to change');
@RC = (256);
$t->post_ok('/lxc' => form => { action => 'start', name => 'db' })->content_unlike(qr/choose Only administrators/, '...and only then');
@RC = (256);
$t->post_ok('/lxc' => form => { action => 'delete', name => 'db' })->content_like(qr/That did not work/, 'a failure is reported');

# ---- storage
$t->get_ok('/lxc?action=storagemenu')->status_is(200)->element_exists('select[name="vol"] option[value="pool/data"]')
  ->element_exists_not('input[value="internal"]', 'only volumes on offer');
@SYS = ();
$t->post_ok('/lxc' => form => { action => 'setstorage', vol => 'pool/media' })->content_like(qr{The containers are in pool/media\.});
$t->post_ok('/lxc' => form => { action => 'setstorage', vol => '../etc' })->content_like(qr/Pick a folder/);
$t->post_ok('/lxc' => form => { action => 'setstorage', vol => 'pool/nope' })->content_like(qr/Pick a folder/);
$t->post_ok('/lxc' => form => { action => 'setstorage', radio_sel => 'internal' })->content_like(qr/Pick a folder/, 'no going back to the system disk');
is_deeply $helper->(), [['storage', '/mnt/pool/media']], 'storage targets';
put_file($fstab, "LABEL=pool /mnt/pool btrfs rw 0 0\n/mnt/pool/data/lxc /var/lib/lxc none bind 0 0 # easynas-lxc-storage\n");
for my $w ([5, qr/Nothing was moved\. There is not enough free space/], [6, qr/Nothing was moved\. Stop every container first/]) {
  @RC = ($w->[0] << 8);
  $t->post_ok('/lxc' => form => { action => 'setstorage', vol => 'pool/media' })->element_exists('.alert-danger')->content_like($w->[1], "refused ($w->[0]): says why");
}
$helper->();
{ local $PIPE{'lxc-helper.sh list'} = "off STOPPED 0 -\nweb RUNNING 0 10.0.3.5\nice FROZEN 0 -";
  $t->get_ok('/lxc?action=storagemenu')->text_is('#lxc-running', 'Stop these containers first: ice, web', 'one that runs: the page says it first')
    ->element_exists('button[type=submit][disabled]');
  local $PIPE{'lxc-helper.sh list'} = "off STOPPED 0 -";
  $t->get_ok('/lxc?action=storagemenu')->element_exists_not('#lxc-running')->element_exists_not('button[type=submit][disabled]', 'all are stopped: they can move'); }
@RC = (4 << 8);
$t->post_ok('/lxc' => form => { action => 'setstorage', vol => 'pool/media' })->element_exists('.alert-danger')
  ->content_like(qr{Nothing was moved\. The containers are kept on pool/data, and its file system is not mounted}, 'their file system is not mounted: says so');

# ---- detach: only while there are none
@SYS = ();
$t->get_ok('/lxc?action=storagemenu')->element_exists_not('#lxc-detach', 'containers: no detaching');
$t->post_ok('/lxc' => form => { action => 'detach' })->content_like(qr/There are still containers/);
is_deeply $helper->(), [], '...not even when asked';
{
  local $PIPE{'lxc-helper.sh list'} = 'NAME  STATE   AUTOSTART IPV4';
  $t->get_ok('/lxc?action=storagemenu')->element_exists('#lxc-detach a[data-post][href="?action=detach"]', 'none: it can be detached')
    ->text_like('#lxc-detach p' => qr{Detach pool/data to});
  @SYS = ();
  $t->get_ok('/lxc?action=detach');
  is_deeply $helper->(), [], 'only by POST';
  @RC = (256);
  $t->post_ok('/lxc' => form => { action => 'detach' })->element_exists('.alert-danger', 'it failed: says so');
  @SYS = ();
  $t->post_ok('/lxc' => form => { action => 'detach' })->element_exists('.alert-success')->content_like(qr/folder is detached/);
  is_deeply $helper->(), [['detach']], 'what the helper is asked';
  my $was = Mojo::File->new("$fstab")->slurp;
  put_file($fstab, "LABEL=pool /mnt/pool btrfs rw 0 0\n");
  $t->get_ok('/lxc?action=storagemenu')->element_exists_not('#lxc-detach', 'no folder: nothing to detach');
  put_file($fstab, $was);
}

# ---- terminal
# The page: xterm.js, connecting back to /lxc/ws for this container.
$t->get_ok('/lxc?action=terminalmenu&name=web')->status_is(200)
  ->element_exists('#term')
  ->element_exists('script[src^="https://cdn.jsdelivr.net/npm/@xterm/xterm@5.5.0/"]', 'xterm.js, pinned')
  ->content_like(qr{var NAME = "web";})
  ->content_like(qr{'/lxc/ws\?name=' \+ encodeURIComponent\(NAME\)});
$t->get_ok('/lxc?action=terminalmenu&name=x%22%3Bboom')->content_unlike(qr/boom/, 'only a container name gets that far');

# The connection: the attach process is a socket pair here.
use Socket qw(AF_UNIX SOCK_STREAM PF_UNSPEC);
my ($ours, $theirs, @spawned);
$EasyNAS::Controller::Lxc::SPAWN = sub ($name) {
  push @spawned, $name;
  socketpair($ours, $theirs, AF_UNIX, SOCK_STREAM, PF_UNSPEC) or die $!;
  $ours->blocking(0);
  return ($ours, 0);
};
my $origin = $t->ua->server->url->path('')->to_string =~ s{/$}{}r;
my $settle = sub { Mojo::IOLoop->timer(0.2 => sub { Mojo::IOLoop->stop }); Mojo::IOLoop->start };

# (A handshake the server turns down, sent as the plain request it is.)
my %upgrade = (Upgrade => 'websocket', Connection => 'Upgrade', 'Sec-WebSocket-Version' => 13,
               'Sec-WebSocket-Key' => 'dGhlIHNhbXBsZSBub25jZQ==');
is $t->ua->get('/lxc/ws?name=web' => {%upgrade, Origin => 'https://evil.example'})->res->code, 403, 'a page from another site: refused';
is $t->ua->get('/lxc/ws?name=web' => {%upgrade})->res->code, 403, 'no origin: refused';
is $t->ua->get('/lxc/ws?name=../x' => {%upgrade, Origin => $origin})->res->code, 403, 'not a container name: refused';
is_deeply \@spawned, [], 'none of those started anything';

$t->websocket_ok('/lxc/ws?name=web' => {Origin => $origin}, 'from its own page: connected');
is_deeply \@spawned, ['web'], 'a shell in that container';
syswrite($theirs, "root\@web:~# ");
$t->message_ok->message_is({binary => "root\@web:~# "}, 'what the shell prints reaches the browser');
$t->send_ok({json => {t => 'r', c => 120, r => 40}})->send_ok({json => {t => 'p'}})
  ->send_ok({json => {t => 'i', d => "ls \x{e9}\r"}})->send_ok('not json')->send_ok({json => {t => 'i', d => {}}});
$settle->();
sysread($theirs, my $typed, 1000);
is $typed, "ls \xc3\xa9\r", 'what is typed reaches the shell (UTF-8); a resize, a ping and junk are not typed';
close $theirs;
$t->finished_ok(1005, 'the shell ended: the connection closes');
ok((grep { $_->[2] eq 'Terminal to container web closed' } @easynas::LOG), 'logged');

{
  local $main::IN = 0;
  $t->websocket_ok('/lxc/ws?name=web' => {Origin => $origin})->send_ok({json => {t => 'p'}});
  $t->finished_ok(1005, 'the password was changed meanwhile: the next ping ends it');
  $settle->();
  is sysread($theirs, my $none, 10), 0, '...and the shell';
}

$t->websocket_ok('/lxc/ws?name=web' => {Origin => $origin});
$t->finish_ok;
$settle->();
is sysread($theirs, my $eof, 10), 0, 'the tab closed: the shell is hung up';

# The real pseudo-terminal, with a shell standing in for lxc-attach.
SKIP: {
  skip 'needs IO::Pty', 6 unless eval { require IO::Pty; 1 };
  local $EasyNAS::Controller::Lxc::SPAWN = \&EasyNAS::Controller::Lxc::spawn_pty;
  local @EXEC = ('/bin/sh', '-c', 'echo "argv:$0 $*"; read x; stty size; echo "term:$TERM got:$x"; read y',
                 '/usr/bin/sudo', '/easynas/startup/lxc-helper.sh', 'attach', 'web');
  $t->websocket_ok('/lxc/ws?name=web' => {Origin => $origin});
  my $out = '';
  my $until = sub ($re) {
    while ($out !~ $re) {
      my ($got, $late);
      $t->tx->once(message => sub { $got = $_[1] });
      my $tid = Mojo::IOLoop->timer(5 => sub { $late = 1 });
      Mojo::IOLoop->one_tick until defined $got || $late;
      Mojo::IOLoop->remove($tid);
      last unless defined $got;
      $out .= $got;
    }
    return $out =~ $re;
  };
  ok $until->(qr{argv:/usr/bin/sudo /easynas/startup/lxc-helper\.sh attach web}), 'runs the helper\'s attach on it, through sudo';
  $t->send_ok({json => {t => 'r', c => 132, r => 43}})->send_ok({json => {t => 'i', d => "hello\r"}});
  ok $until->(qr{43 132\s+term:xterm-256color got:hello}), 'a real terminal: its size follows the page, typing reaches it';
  $t->send_ok({json => {t => 'i', d => "\r"}});
  $t->finished_ok(1005, 'the shell exits: the connection closes');
}

# ---- a GET changes nothing (the router also refuses it before the page runs)
@SYS = ();
$t->get_ok('/lxc?action=delete&name=web')->status_is(200);
$t->get_ok('/lxc?action=create&name=box&image=debian:trixie');
$t->get_ok('/lxc?action=terminal&name=web');
is_deeply [grep { $_->[1] ne '/usr/bin/curl' } @SYS], [], 'GETs ran nothing';

# ---- what Home shows: the running containers and their CPU, from the kernel
{
  my $cg = $stub->child('cgroup')->make_path;
  $EasyNAS::Controller::Lxc::CGROUP = "$cg";
  $EasyNAS::Controller::Lxc::PROC_STAT = $stub->child('stat').'';
  put_file($EasyNAS::Controller::Lxc::PROC_STAT, "cpu  9 9\ncpu0 1 1\ncpu1 1 1\ncpu2 1 1\ncpu3 1 1\nintr 5\n");
  my $home = \&EasyNAS::Controller::Lxc::home_widget;
  my $group = sub { my ($g, $used, $in) = @_; my $dir = $cg->child(split m{/}, $g)->make_path;
    put_file($dir->child('cpu.stat'), "usage_usec $used\nuser_usec 1\nsystem_usec 1\n") if defined $used;
    put_file($dir->child('cgroup.events'), 'populated ' . ($in // 1) . "\nfrozen 0\n") };
  my ($now, $slept, $during) = (1000, 0, undef);
  no warnings 'redefine';
  local *Time::HiRes::time  = sub { $now };
  local *Time::HiRes::sleep = sub { $slept++; $now += $_[0]; $during->() if $during };
  @SYS = ();
  is_deeply $home->(), { big => 'None running', sub => 'No container is running.' }, 'Home: none';
  $group->('lxc.payload.web', 5_000_000);
  $group->('lxc.payload.gone', 9_000_000, 0);
  $group->('lxc.monitor.web', 1);
  $group->('lxc.payload.web/lxc.payload.nested', 1);
  $group->('system.slice', 1);
  $during = sub { $group->('lxc.payload.web', 5_500_000) };
  my $h = $home->();
  is_deeply $h, { big => '1 running', sub => 'web 50%', percent => 50, rows => [{ name => 'web', text => '50% CPU', percent => 50 }] },
    'one: how much it took in a moment, of 4 cores; not one that has stopped, nor what runs inside it';
  is $slept, 1;
  $during = sub { $group->('system.slice/lxc.payload.db', 1_010_000) };
  $group->('system.slice/lxc.payload.db', 1_000_000);
  $group->('lxc.payload.web', 11_500_000);
  $now += 14.75;
  $h = $home->();
  is_deeply [@$h{qw(big sub percent)}], ['2 running', 'web 10%, db 1%', 11], 'the next time: since the last one, the busiest first; a new one, in another group, is measured';
  is $slept, 2;
  $group->('lxc.payload.web', 11_500_000);
  $group->('system.slice/lxc.payload.db', 1_010_000);
  $now += 0.05;
  is $home->()->{sub}, 'web 10%, db 1%', 'asked twice at once: the same answer';
  $now += 15;
  is $home->()->{sub}, 'db 0%, web 0%', 'idle';
  is $slept, 2, '...with no wait';
  $group->('lxc.payload.web', 100);
  $now += 15;
  $during = sub { $group->('lxc.payload.web', 10_100) };
  is $home->()->{sub}, 'web 1%, db 0%', 'started again: its count begins anew';
  $now += 3600;
  $during = undef;
  is $home->()->{sub}, 'db 0%, web 0%', 'not asked for an hour: measured now, not over the hour';
  is $slept, 4;
  $group->('lxc.payload.web', undef, 0); $group->('system.slice/lxc.payload.db', undef, 0);
  is $home->()->{big}, 'None running', 'all stopped';
  is_deeply \@SYS, [], '...and nothing was run for any of it';
}

done_testing;
