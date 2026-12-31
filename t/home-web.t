#!/usr/bin/perl
# Tests for Home: what it says about the NAS, its widgets, and what each
# administrator chose to see on it ("Edit Home").
#
# The controller, the template, the layout, easynas.pm (its settings file in a
# scratch directory) and the add-ons' files are the real ones; what the NAS
# would answer (file systems, disks, ...) is made up here.
#
# Run: prove -v t/home-web.t      (needs Mojolicious, Number::Bytes::Human)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojo::JSON qw(encode_json decode_json to_json);
use Mojolicious::Lite -signatures;
no warnings qw(once redefine);

plan skip_all => 'needs Number::Bytes::Human' unless eval { require Number::Bytes::Human; 1 };

my $root = curfile->dirname->dirname->to_abs;
my $tmp  = tempdir;
sub put { my ($f, $s) = @_; Mojo::File->new($f)->dirname->make_path; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; return <$fh> }

my $addons = $tmp->child('addons')->make_path;
$_->copy_to($addons) for Mojo::File->new("$root/addons")->list->each;
my $conf = $tmp->child('conf')->make_path;
my $pm = slurp("$root/lib/EasyNAS/Controller/easynas.pm");
$pm =~ s{"/easynas/addons"}{"$addons"} or die 'no $addons_dir';
$pm =~ s{"/easynas/lang"}{"$root/lang"} or die 'no $lang_dir';
$pm =~ s{"/etc/easynas"}{"$conf"} or die 'no $conf_dir';
put($tmp->child('easynas.pm'), $pm);
unshift @INC, "$tmp", "$root/lib";
require easynas;

# ---- the NAS
my (%FS, %DISK, @DF, @FSTAB, @BELL, @LOG, $UPDATES);
sub nas {
  # name => [uuid, state, size, used, free, percent, devices, path, mounted, raid]
  %FS = (ROOT => ['u0', 'good', '29.00GiB', '8.00GiB', '20.00GiB', 27, 1, '/dev/sda2', 'Mounted', 'JBOD'],
         data => ['u1', 'good', '8.00TiB', '3.00TiB', '2.50TiB', 37, 2, '/dev/sdb', 'Mounted', 'RAID1']);
  %DISK = (sda => 'good', sdb => 'good', sdc => 'good');
  @DF = ("Data, RAID1: total=2.00TiB, used=1.50TiB\n", "Data, single: total=8.00MiB, used=0.00B\n", "System, RAID1: total=32.00MiB, used=256.00KiB\n",
         "Metadata, RAID1: total=4.00GiB, used=2.00GiB\n", "GlobalReserve, single: total=512.00MiB, used=16.00KiB\n");
  @FSTAB = ("LABEL=ROOT / btrfs defaults 0 0\n", "LABEL=data /mnt/data btrfs rw,nofail 0 0\n");
  (@BELL, @LOG) = (); $UPDATES = 0;
}
nas();
{
  *easynas::fs_info = sub { %FS };
  *easynas::disk_list = sub { map { $_ => 'sat' } keys %DISK };
  *easynas::smart_state = sub { $DISK{$_[0]} ? { state => $DISK{$_[0]} } : {} };
  *easynas::root_query = sub { $_[0] eq 'btrfs-df' ? @DF : () };
  *easynas::root_lines = sub { @FSTAB };
  *easynas::notifications = sub { @BELL };
  *easynas::write_log = sub { push @LOG, "@_" };
  *easynas::cpu_info = sub { (model => 'X', cores => 4, usage => 5, load1 => 1, load5 => 1, load15 => 1) };
  *easynas::memory_info = sub { (total => '8.0G', used => '3.0G', available => '5.0G', percentage => 37, has_swap => 0) };
  *easynas::get_update_count = sub { $UPDATES };
  *easynas::easynas_info = sub { (version => '9.9-1', arc => 'x86_64') };
  *easynas::update_progress = sub { { state => '' } };
  *easynas::notice_needed = sub { 0 };
}
require "$root/lib/EasyNAS/Controller/dashboard.pm";
my $D = 'EasyNAS::Controller::Dashboard';
$EasyNAS::Controller::Dashboard::CLOUD_STATE = $tmp->child('cloud')->make_path->to_string;
$EasyNAS::Controller::Dashboard::AV_COUNT = "$tmp/antivirus.count";
$EasyNAS::Controller::Dashboard::PROC_NET = $tmp->child('net')->make_path->to_string;

app->secrets(['test']);
app->renderer->paths(["$root/templates"]);
app->static->paths(["$root/public"]);
my $user = 'admin';
under sub ($c) { $c->session(is_auth => 1, user => $user, role => 'admin') if $user ne ''; 1 };
get '/'     => sub ($c) { EasyNAS::Controller::Dashboard::view($c) };
post '/home' => sub ($c) { EasyNAS::Controller::Dashboard::save($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;
my $part = sub { my ($n) = @_; $t->get_ok("/?action=status&part=$n")->status_is(200)->tx->res->json };
my $state = sub { $part->('health')->{state} };
my $widget = sub { my ($n, $p) = @_; $part->($p // $n)->{widgets}{$n} };

# ---- the page
$t->get_ok('/')->status_is(200)->text_is('title', 'Home - EasyNAS')
  ->element_exists('#home-edit')->element_exists('h1#home-title')->element_exists_not('#home-updates')
  ->element_exists('script[src^="/js/easynas-home.js?v="]');
my $sees = sub { my ($q) = @_; join ' ', @{ $t->get_ok('/')->status_is(200)->tx->res->dom->find($q)->grep(sub { !exists $_->attr->{hidden} })->map(attr => 'data-name')->to_array } };
my $STANDARD = 'storage network antivirus cloudbackup download folders lxc disks cpu memory people messages';
is $sees->('.widget'), $STANDARD, 'the standard widgets';
$t->element_exists('#widget-system[hidden]', '...System, which is CPU and Memory in one, is there to be added');
is $sees->('.app[data-name]'), '', 'no app is a favourite by itself';
$t->element_exists('#home-apps[hidden]', '...so there is no line of them');
my @can = map { $_->attr('data-name') } @{ $t->tx->res->dom->find('.app[data-name][hidden]')->to_array };
is_deeply [grep { my $n = $_; !grep { $_ eq $n } @can } qw(files cloudbackup download jellyfin mariadb lxc)], [], '...the apps are there to be added';
is_deeply [grep { /\A(?:addons|samba|settings|users)\z/ } @can], [], '...apps only';
my $say = decode_json(Mojo::Util::encode('UTF-8', $t->tx->res->dom->at('#home-say')->text));
is_deeply [grep { !defined $say->{$_} || $say->{$_} eq '' } sort keys %$say], [], 'every text of the script is there';
my $js = slurp("$root/public/js/easynas-home.js") . slurp("$root/public/js/easynas-graph.js");
my %uses = map { $_ => 1 } $js =~ /say\('(\w+)'/g;
is_deeply [grep { !exists $say->{$_} } sort keys %uses], [], '...also those it asks for';
$UPDATES = 3;
$t->get_ok('/')->text_like('#home-updates[href="/addons"]', qr/Updates are ready to install: 3/, 'updates: said, with the way there');
$user = '';
$t->reset_session->get_ok('/?action=status&part=health')->status_is(302, 'not signed in: nothing');
$user = 'admin';

# ---- the line on top
nas();
is_deeply $state->(), { level => 'ok', title => 'Everything is working', text => 'One disk can fail without losing a file.', problems => [] }, 'all is well';
for my $c (["Data, RAID1C3: total=1.00TiB, used=1.00TiB\n", 'Two disks can fail without losing a file.'],
           ["Data, RAID5: total=1.00TiB, used=1.00TiB\n", 'One disk can fail without losing a file.'],
           ["Data, RAID0: total=1.00TiB, used=1.00TiB\n", 'data keeps one copy of each file: if a disk fails, files are lost.'],
           ["Data, RAID1: total=1.00TiB, used=1.00TiB\n" . "Data, single: total=1.00GiB, used=4.00KiB\n", 'data keeps one copy of each file: if a disk fails, files are lost.']) {
  @DF = ((split /^/, $c->[0]), "Metadata, RAID1C4: total=4.00GiB, used=2.00GiB\n");
  is $state->()->{text}, $c->[1], $c->[0] =~ s/\n/; /gr;
}
nas();
for my $c ([degraded => 'bad', 'data: a disk is missing'], [damaged => 'bad', 'data: some files are damaged'], [disk_failing => 'bad', 'data: a disk is failing'],
           [disk_errors => 'bad', 'data: a disk gave errors'], [one_copy => 'warn', 'data: some files have one copy only'],
           [insufficient => 'warn', 'data: too few disks'], [disk_wearing => 'warn', 'data: a disk is wearing out']) {
  $FS{data}[1] = $c->[0];
  my $s = $state->();
  is_deeply [@$s{qw(level title url)}], [$c->[1], $c->[2], '/filesystem?action=settingsmenu&fs=data'], "$c->[0]: said, and where to go";
  like $s->{text}, qr/^\S.*\.$/, '...with what to do';
}
$FS{data}[1] = 'a_new_state';
is $state->()->{title}, 'data: a_new_state', 'a state without a text: said all the same';
nas(); $FS{ROOT}[1] = 'disk_errors';
is $state->()->{title}, 'The system: a disk gave errors', 'the system disk has a name people know';
nas(); $FS{data}[5] = 91;
my $h = $part->('health');
is_deeply [@{ $h->{state} }{qw(level title text)}], ['warn', 'data is nearly full', '91% of it is used. Make room, or add a disk.'], 'nearly full';
is $h->{widgets}{storage}{level}, 'warn', '...in the widget too';
nas(); $FS{data}[8] = 'UnMounted'; @{$FS{data}}[2, 3, 4, 5] = ('', '', '', 0);
$h = $part->('health');
is $h->{state}{title}, 'data is not mounted', 'one that should be mounted and is not';
is $h->{widgets}{storage}{big}, 'Not mounted', '...in the widget too';
@FSTAB = ("LABEL=data /mnt/data btrfs rw,noauto 0 0\n");
is $state->()->{level}, 'ok', '...not one that is left to the administrator';
nas(); $FS{data}[1] = 'one_copy'; $FS{films} = [@{ $FS{data} }]; $FS{films}[1] = 'degraded';
put("$EasyNAS::Controller::Dashboard::CLOUD_STATE/job1.status", "result=failed\n");
my $s = $state->();
is_deeply [$s->{level}, $s->{title}, map { $_->{title} } @{ $s->{problems} }],
  ['bad', '3 things need your attention', 'films: a disk is missing', 'data: some files have one copy only', 'A cloud backup failed'], 'several: the worst first';
unlink "$EasyNAS::Controller::Dashboard::CLOUD_STATE/job1.status";
put($EasyNAS::Controller::Dashboard::AV_COUNT, "2\n");
ok scalar(grep { $_->{url} eq '/antivirus' && $_->{title} eq 'Infected files were found' } @{ $state->()->{problems} }), 'infected files: said';
put($EasyNAS::Controller::Dashboard::AV_COUNT, "0\n");
ok !scalar(grep { $_->{url} eq '/antivirus' } @{ $state->()->{problems} }), '...none left: not any more';
nas(); delete $FS{data};
$h = $part->('health');
is_deeply [@{ $h->{state} }{qw(level title url)}], ['info', 'Welcome to EasyNAS', '/wizard'], 'no storage yet: the way to the wizard';
is $h->{widgets}{storage}{big}, 'None yet', '...in the widget too';

# ---- Storage and Disks
nas();
$h = $part->('health')->{widgets};
is_deeply [@{ $h->{storage} }{qw(big sub percent level)}], ['2.5 TB free', '37% used', 37, ''], 'Storage';
is_deeply $h->{storage}{rows}, [{ name => 'data', percent => 37, level => '', text => '2.5 TB free' }], '...each file system when it is wide, not the system\'s';
is_deeply [@{ $h->{disks} }{qw(big sub)}], ['All healthy', '3 disks'], 'Disks';
$DISK{sdd} = '';
is_deeply [@{ $widget->('disks', 'health') }{qw(big sub)}], ['3 healthy', '4 disks, 1 not known'], '...not "all" when one says nothing';
%DISK = (vda => '');
is_deeply [@{ $widget->('disks', 'health') }{qw(big sub)}], ['1 disk', 'Their health is not known.'], '...a virtual machine\'s';
%DISK = (sda => 'good', sdz => 'failing', sdb => 'wearing');
$h = $part->('health');
is_deeply [@{ $h->{widgets}{disks} }{qw(big level)}], ['1 failing', 'bad'], 'a failing disk';
is $h->{state}{title}, 'Disk sdz is failing', '...in no file system: said by its own name';
$FS{data}[1] = 'disk_failing';
is_deeply $state->()->{problems}, [], '...in one: said once';

# ---- Connected now
nas();
is $widget->('people')->{big}, 'Nobody', 'nobody is connected';
put("$EasyNAS::Controller::Dashboard::PROC_NET/tcp", <<'TCP');
  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode
   0: 00000000:01BD 00000000:0000 0A 00000000:00000000 00:00000000 00000000     0        0 1
   1: 0500000A:01BD 1400000A:C001 01 00000000:00000000 00:00000000 00000000     0        0 2
   2: 0500000A:01BD 1400000A:C002 01 00000000:00000000 00:00000000 00000000     0        0 3
   3: 0500000A:0016 1400000A:C003 01 00000000:00000000 00:00000000 00000000     0        0 4
   4: 0500000A:05A3 2100000A:C004 01 00000000:00000000 00:00000000 00000000     0        0 5
   5: 0100007F:01BD 0100007F:C005 01 00000000:00000000 00:00000000 00000000     0        0 6
   6: 0500000A:0801 2200000A:C006 06 00000000:00000000 00:00000000 00000000     0        0 7
TCP
is_deeply $widget->('people'), { big => '1 computer', sub => '10.0.0.20 (SSH, Samba)', rows => [{ name => '10.0.0.20', text => 'SSH, Samba' }] },
  'one, once, with what it uses; not who listens, is leaving, is the NAS itself, or only opens these pages';
put("$EasyNAS::Controller::Dashboard::PROC_NET/tcp6", <<'TCP');
  sl  local_address                         remote_address                        st tx_queue
   0: 0000000000000000FFFF00000500000A:01BD 0000000000000000FFFF00001F00000A:C001 01 0
   1: 000080FE00000000FF005452AB000000:0801 000080FE000000000000000001000000:C002 01 0
   2: 00000000000000000000000001000000:01BD 00000000000000000000000001000000:C003 01 0
TCP
is_deeply [map { $_->{name} } @{ $widget->('people')->{rows} }], ['10.0.0.20', '10.0.0.31', 'fe80::1'], 'also over IPv6, as people write addresses';
is $widget->('people')->{sub}, '10.0.0.20 (SSH, Samba), 10.0.0.31 (Samba), ...', '...the first two in the small one';
is EasyNAS::Controller::Dashboard::address('B80D0120000000000000000001000000'), '2001:db8::1', 'an address';

# ---- Messages
is_deeply [@{ $widget->('messages') }{qw(big sub level)}], ['No alerts', 'Nothing new.', ''], 'an empty bell';
@BELL = ({ level => 'message', title => 'The check finished', text => '', time => 1800000000 }, map { { level => 'alert', title => "Alert $_", text => '', time => 1700000000 } } 1 .. 6);
$h = $widget->('messages');
is_deeply [@$h{qw(big sub level)}, scalar @{ $h->{rows} }], ['6 alerts', 'The check finished', 'bad', 5], 'alerts are counted; the newest is shown';

# ---- the add-ons' widgets
{
  package EasyNAS::Controller::Cloudbackup; our $H = sub { { big => 'Up to date' } }; sub new { 1 } sub home_widget { $H->() }
  package EasyNAS::Controller::Download;    sub new { 1 } sub home_widget { die "no aria2\n" }
}
is $widget->('cloudbackup')->{big}, 'Up to date', 'an add-on\'s widget';
is $widget->('download')->{big}, 'Could not be read', 'one that fails: only that one';
like "@LOG", qr/the download widget: no aria2/, '...and the log says why';
$t->get_ok("/?action=status&part=$_")->status_is(404, "\"$_\": no such part") for qw(samba storage ../x), '';
{
  no warnings 'redefine';
  my %a = easynas::get_addons();
  delete $a{cloudbackup};
  local *EasyNAS::Controller::Dashboard::get_addons = sub { %a };
  is $sees->('.widget'), $STANDARD =~ s/cloudbackup //r, 'an add-on removed: its widget goes';
  $t->get_ok('/?action=status&part=cloudbackup')->status_is(404);
}

# ---- Edit Home
my $save = sub { my ($l) = @_; $t->post_ok('/home' => form => { layout => to_json($l) })->status_is(200)->json_is('/ok' => 1) };
$save->({ widgets => [['system', 'wide'], ['storage', 'small'], ['network', 'huge'], ['storage', 'wide'], ['nonsense', 'small'], 'x', [undef]],
          hidden => ['people', 'messages', 'storage', '<b>', {}], favourites => ['jellyfin', 'mariadb', 'samba', 'jellyfin'] });
is_deeply decode_json(slurp("$conf/home.json")), { admin => { widgets => [['system', 'wide'], ['storage', 'small'], ['network', 'small']], hidden => ['people', 'messages'],
  favourites => ['jellyfin', 'mariadb'] } }, 'saved: only what there is, once each';
is sprintf('%04o', (stat "$conf/home.json")[2] & 07777), '0600', '...in a file of its own';
is $sees->('.widget'), 'system storage network antivirus cloudbackup download folders lxc disks cpu memory', 'shown in that order; those in neither list are new: last';
is $t->tx->res->dom->at('#widget-system')->attr('data-size'), 'wide', '...with their size';
$t->element_exists('#widget-people[hidden]', '...the others there to be added again');
is $sees->('.app[data-name]'), 'jellyfin mariadb', 'the favourites in that order, and no others';
$t->element_exists_not('#home-apps[hidden]', '...in a line of their own')->element_exists_not('#home-apps a[href="/addons"]', '...with nothing in it but those');
$t->element_exists_not('#home-apps .badge', 'no app has an update');
put("$conf/jellyfin.update", "12.5\n");
$t->get_ok('/')->text_is('#home-apps [data-name=jellyfin] .badge .sr-only', 'Update available', 'an update for an app: a tag on its icon')->element_exists_not('#home-apps [data-name=mariadb] .badge', '...only on that one');
unlink "$conf/jellyfin.update";
$user = 'bob';
$t->get_ok('/');
is $sees->('.widget'), $STANDARD, 'another administrator: their own';
$save->({ widgets => [['disks', 'small']], hidden => [split ' ', $STANDARD =~ s/ disks//r], favourites => [] });
is $sees->('.widget'), 'disks', '...changed';
$t->post_ok('/home' => form => { reset => 1 })->json_is('/ok' => 1);
is $sees->('.widget'), $STANDARD, '...and back to the standard one';
$user = 'admin';
like $sees->('.widget'), qr/^system storage /, '...the first one\'s as it was';
$t->post_ok('/home' => form => { layout => $_ })->status_is(400, 'not a layout: refused') for '', 'x', '[1]';
like $sees->('.widget'), qr/^system storage /, '...and nothing lost';
put("$conf/home.json", 'broken{');
is $sees->('.widget'), $STANDARD, 'a broken file: the standard Home';
put("$conf/home.json", encode_json({ admin => { widgets => 'x', hidden => { a => 1 }, favourites => [[1]] } }));
is $sees->('.widget'), $STANDARD, '...so with nonsense in it';
put("$conf/home.json", encode_json({ admin => { widgets => [], hidden => [], apps => [qw(files dlna)], noapps => [] } }));
is $sees->('.app[data-name]'), '', 'a row an earlier test build had filled by itself: gone';
$t->post_ok('/home' => form => { layout => to_json({ favourites => [qw(files dlna download iscsi jellyfin mariadb phpmyadmin radius)] }) });
is scalar(split ' ', $sees->('.app[data-name]')), 7, 'no more apps than the row holds';

done_testing;
