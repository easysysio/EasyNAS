#!/usr/bin/perl
# Tests for what the regular check (scrub) shows: the filesystem's health, and
# the File System page's date, Health check tab and how often.
#
# The controller and templates are the real ones, with the real fs_check() and
# fs_info() of easynas.pm in a stub of the rest of it.
#
# Run: prove -v t/filesystem-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }
open(my $fh, '<', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
my $real = do { local $/; <$fh> };
my ($exports) = $real =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
my $subs = '';
for my $n (qw(iso_date fs_check fs_devices fs_note fs_removing fs_blocks fs_nameless fs_info)) { $real =~ /^((?:our (?:\$CHECKS_DIR|\$SYS_BTRFS|\(\$RUN_DIR,)[^\n]*\n)?sub $n\b(?:[^\n]*\}$|.*?^\}))/ms or die "no $n"; $subs .= "$1\n" }
put_file($stub->child('easynas.pm'), <<"EOF2" . $subs . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our (%Q, \@DID, %MOUNTED, \$OK, \$RAID);
my \$mount_dir = '/mnt';
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0] } }
sub get_lang_text  { our %TEXT; do "$root/lang/en-en/lang_english_easynas.pl" if !%TEXT; return %TEXT }
EOF2
$OK = 1; $RAID = 'RAID1';
sub get_mount_dir { '/mnt' }
sub mount_table { (['/dev/sdb', '/mnt/data', 'btrfs', 'rw,relatime,compress=zstd:3,autodefrag']) }
sub health_info { () }
sub mounted { $MOUNTED{$_[0]} ? 'Mounted' : 'UnMounted' }
sub raid_status { $RAID }
sub get_compress_status { 'none' }
sub parse_bytes { my ($n) = ($_[0] // '') =~ /([\d.]+)/; return $n // 0 }
sub root_query { my $q = $Q{join ' ', @_} // ''; return wantarray ? split(/^/, $q) : $q }
sub root_do { push @DID, join ' ', @_; return ($OK, $OK ? '' : 'no') }
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3
$stub->child('layouts')->make_path;
$stub->child('checks')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/filesystem.pm";
$easynas::CHECKS_DIR = "$stub/checks";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/filesystem' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Filesystem::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;

my $u = '11111111-2222-3333-4444-555555555555';
my $show = "Label: 'data'  uuid: $u\n\tTotal devices 2 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdb\n\tdevid    2 size 4.00TiB used 1.00GiB path /dev/sdc\n";
%easynas::MOUNTED = (data => 1);
%easynas::Q = ('btrfs-show' => $show, 'btrfs-show data' => $show, 'btrfs-usage /mnt/data' => "    Device size:\t\t   8.00TiB\n    Used:\t\t\t   2.00GiB\n    Free (estimated):\t\t   4.00TiB\n",
               'device-stats /mnt/data' => "[/dev/sdb].corruption_errs   0\n");
my $health = sub { my %f = easynas::fs_info(); $f{data}[1] };
my $check  = sub { put_file($stub->child('checks', "$u.$_[0]"), $_[1]) };
my $settings = sub { $t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200) };

# ---- not checked yet
is $health->(), 'good', 'not checked yet: no harm to its health';
$t->get_ok('/filesystem')->status_is(200)->text_is('.fs-checked' => 'Not checked yet');
$settings->()->text_is('#check-last' => 'Not checked yet')
  ->element_exists('#check-every option[value=monthly][selected]', 'monthly unless someone says otherwise')
  ->element_exists('#check-now[data-post][href*="action=Scrub"]')
  ->element_exists('select[name=compress] option[value=zstd][selected]', 'the options it is mounted with')
  ->element_exists('input[name=defrag][checked]')->element_exists_not('input[name=ssd][checked]');

# ---- what it found
my $time = time - 86400;
my $date = easynas::iso_date($time);
like $date, qr/^\d{4}-\d\d-\d\d$/, 'the date';
$check->(last => "time=$time\nfixed=0\ndamaged=0\n");
$check->(every => "weekly\n");
is $health->(), 'good', 'nothing found: good';
$t->get_ok('/filesystem')->text_is('.fs-checked' => "Checked $date");
$settings->()->element_exists('#check-last.alert-success')->text_like('#check-last b' => qr/\Q$date\E/)
  ->element_exists('#check-every option[value=weekly][selected]');

$check->(last => "time=$time\nfixed=4\ndamaged=0\n");
is $health->(), 'good', 'all repaired, and the disks\' error counters cleared: good';
$settings->()->element_exists('#check-last.alert-warning', '...said on its page');

$check->(last => "time=$time\nfixed=4\ndamaged=2\nfile=films/<b>a.mkv\nfile=\xc3\xa9t\xc3\xa9\n");
is $health->(), 'damaged', 'not repaired: damaged';
$t->get_ok('/filesystem')->text_is('td .label-danger' => 'Damaged data')
  ->element_exists('a[href="?action=settingsmenu&fs=data#tab-check"]', '...which leads to what it is');
$settings->()->element_exists('#check-last.alert-danger');
is_deeply $t->tx->res->dom->find('#check-files li')->map('text')->to_array, ['films/<b>a.mkv', "\xe9t\xe9"], 'the files, as names only';
$check->(last => "time=$time\nfixed=0\ndamaged=2\n");
$settings->()->content_like(qr/did not name any/, 'no names: says so');

$easynas::Q{'device-stats /mnt/data'} = "[/dev/sdb].corruption_errs   3\n";
is $health->(), 'damaged', 'damaged data counts for more than a disk with errors';
$check->(last => "time=$time\nfixed=3\ndamaged=0\n");
is $health->(), 'disk_errors', '...which still shows when all was repaired';
$easynas::Q{'btrfs-show'} = $show . "\t*** Some devices missing\n";
$check->(last => "time=$time\nfixed=0\ndamaged=2\n");
is $health->(), 'degraded', 'a missing disk counts for more than both';
$easynas::Q{'btrfs-show'} = $show;

%easynas::MOUNTED = ();
is $health->(), 'damaged', 'not mounted: still known';
$settings->()->element_exists_not('#check-now', '...but not checked now');
%easynas::MOUNTED = (data => 1);

# ---- how often, and now
@easynas::DID = ();
$t->post_ok('/filesystem' => form => {action => 'setcheck', fs => 'data', every => 'quarterly'})->element_exists('.alert-success');
$t->post_ok('/filesystem' => form => {action => 'Scrub', fs => 'data'})->element_exists('.alert-success');
is_deeply \@easynas::DID, ['fs check-every data quarterly', 'fs scrub start /mnt/data'], 'what the root helper is asked';
@easynas::DID = ();
for my $bad ([data => 'daily'], [data => "weekly\n"], [data => ''], ['a b', 'weekly']) {
  $t->post_ok('/filesystem' => form => {action => 'setcheck', fs => $bad->[0], every => $bad->[1]})->element_exists('.alert-danger');
}
$easynas::OK = 0;
$t->post_ok('/filesystem' => form => {action => 'setcheck', fs => 'data', every => 'never'})->element_exists('.alert-danger');
is_deeply \@easynas::DID, ['fs check-every data never'], 'refused: goes no further';

is_deeply easynas::fs_check('../../etc/x'), { every => 'monthly', time => 0, fixed => 0, damaged => 0, files => [] }, 'not a uuid: nothing is read';

# ---- deleting one: not while something is kept on it
$easynas::OK = 1;
{ no warnings 'redefine'; *EasyNAS::Controller::Filesystem::detach_containers = sub { 0 } }   # there are containers
my $delete = sub { @easynas::DID = (); $t->post_ok('/filesystem' => form => {action => 'deletefs', fs => 'data', uuid => $u}) };
for my $case (['lxc', qr/Virtualization \(the containers' folder/], ['mariadb', qr/MariaDB \(its databases/], ["download\njellyfin", qr/Download Station .*, Jellyfin /], ['haveged', qr/in use by: haveged\./]) {
  $easynas::Q{'using data'} = "$case->[0]\n";
  $delete->()->element_exists('.alert-danger');
  like $t->tx->res->dom->at('.alert-danger')->all_text, qr/Nothing was changed\..*data.*$case->[1]/s, "in use ($case->[0]): says by what" =~ s/\n/, /r;
  is_deeply \@easynas::DID, [], '...before anything is unmounted';
}
# (the containers' folder goes by itself, once there is no container left)
{
  no warnings 'redefine';
  my ($asked, $empty) = (0, 0);
  local *EasyNAS::Controller::Filesystem::detach_containers = sub { $asked++; push @easynas::DID, 'detach'; delete $easynas::Q{'using data'} if $empty; return $empty };
  $easynas::Q{'using data'} = "lxc\n";
  $delete->()->text_like('.alert-danger' => qr/Virtualization/, 'containers: refused');
  is_deeply \@easynas::DID, ['detach'], '...as its helper says, and nothing else is done';
  $easynas::Q{'using data'} = "lxc\nmariadb\n"; $asked = 0;
  $delete->()->text_like('.alert-danger' => qr/MariaDB/, 'something else as well: refused');
  is $asked, 0, '...the folder is left alone';
  $easynas::Q{'using data'} = "lxc\n"; $easynas::Q{'subvolumes /mnt/data'} = "ID 256 gen 7 top level 5 path films\n";
  $delete->()->element_exists('.alert-danger', 'folders on it: refused');
  is $asked, 0, '...the folder is left alone';
  delete $easynas::Q{'subvolumes /mnt/data'}; $empty = 1;
  $delete->()->element_exists('.alert-success', 'no containers: deleted');
  is_deeply [@easynas::DID[0, 1]], ['detach', 'fs umount data'], '...detached first';
}
delete $easynas::Q{'using data'};
$easynas::Q{'subvolumes /mnt/data'} = "ID 256 gen 7 top level 5 path films\n";
$delete->()->element_exists('.alert-danger');
is_deeply \@easynas::DID, [], 'folders on it: refused';
delete $easynas::Q{'subvolumes /mnt/data'};
$easynas::OK = 0;
$easynas::Q{'holders /mnt/data'} = "smbd(1234)\n";
$delete->();
like $t->tx->res->dom->at('.alert-danger')->all_text, qr/Failed unmounting.*smbd\(1234\)/s, 'open files: whose';
is_deeply \@easynas::DID, ['fs umount data'], '...and it goes no further';
$easynas::OK = 1;
$delete->()->element_exists('.alert-success');
is_deeply [@easynas::DID[0, 1]], ['fs umount data', "fs wipe $u"], 'nothing in the way: unmounted, then wiped';

# ---- a disk is being removed: how far it is, and nothing else meanwhile
{
  my $sys = tempdir;
  local ($easynas::SYS_BTRFS, $easynas::RUN_DIR, $easynas::PROC_DIR) = ("$sys/btrfs", "$sys/run", "$sys/proc");
  $sys->child($_)->make_path for "btrfs/$u", 'run', 'proc/77';
  my $op   = sub { put_file($sys->child("btrfs/$u/exclusive_operation"), "$_[0]\n") };
  my $note = sub { put_file($sys->child("run/easynas-remove-$u"), "$_[0]\n") };
  my $left = sub { my $s = $show =~ s{size 4\.00TiB used 1\.00GiB path /dev/sdc}{size 0 used $_[0] path /dev/sdc}r; @easynas::Q{'btrfs-show', 'btrfs-show data'} = ($s) x 2; return [easynas::fs_removing($u, split /^/, $s)] };
  $op->('none');
  is_deeply $left->('1.00GiB'), [], 'none';
  $op->('device remove');
  is_deeply $left->('1.00GiB'), ['', ''], 'started by hand: only that it is';
  $op->('none'); $note->('77 /dev/sdc 1073741824');
  is_deeply $left->('1.00GiB'), ['/dev/sdc', 0], 'just started';
  is_deeply $left->('256.00MiB'), ['/dev/sdc', 75], 'three quarters moved';
  is_deeply $left->('0'), ['/dev/sdc', 99], 'all moved: not done until btrfs says so';
  is_deeply $left->('2.00GiB'), ['/dev/sdc', 0], 'never below nothing';
  $note->('78 /dev/sdc 1073741824');
  is_deeply $left->('256.00MiB'), [], 'its process is gone: so is it';
  $note->('77 missing 0');
  is_deeply $left->('256.00MiB'), ['missing', ''], 'the one that is gone: how far is not known';

  $note->('77 /dev/sdc 1073741824'); $left->('256.00MiB');
  $t->get_ok('/filesystem')->text_like('td .label-info' => qr/Removing a disk 75%/, 'the list says so')
    ->element_exists('a[href="?action=progress&fs=data"]')->element_exists('a[data-post][href="?action=stopop&fs=data"]', '...and can stop it')
    ->element_exists_not('a[href*="action=unmount"]', '...no unmounting');
  is $t->tx->res->dom->at('[data-refresh]')->attr('data-refresh'), 10, '...and it looks again';
  $t->get_ok('/filesystem?action=progress&fs=data')->text_like('.progress-bar' => qr/75%/, 'its progress')
    ->element_exists('[data-refresh="5"][data-refresh-to="?action=progress&fs=data"]', '...followed')
    ->text_like('#remove-help' => qr/Don't unplug the disk/)->element_exists_not('a[href*="pauseop"]', 'it has no pause');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(302, 'the settings are locked');
  @easynas::DID = ();
  $t->post_ok('/filesystem' => form => {action => $_, fs => 'data', disk => '/dev/sdb'})->text_like('.alert-danger' => qr/Removing a disk 75%/, "no $_ meanwhile") for qw(removehd Balance Scrub);
  is_deeply \@easynas::DID, [], '...nothing done';
  $t->post_ok('/filesystem' => form => {action => 'stopop', fs => 'data'});
  is_deeply \@easynas::DID, ['fs remove-cancel /mnt/data'], 'stopped';
  $easynas::OK = 0; $op->('none'); unlink $sys->child("run/easynas-remove-$u");
  my $three = $show . "\tdevid    3 size 4.00TiB used 1.00GiB path /dev/sdd\n";
  @easynas::Q{'btrfs-show', 'btrfs-show data'} = ($three) x 2;
  $t->post_ok('/filesystem' => form => {action => 'removehd', fs => 'data', disk => '/dev/sdc'})->text_like('.alert-danger' => qr/Could not remove the disk/, 'refused: says why');
  $easynas::OK = 1;

  # too few disks for the level, or too little room: said before it starts
  my $remove = sub {
    my ($raid, $files, $disk, @gb) = @_;
    $easynas::RAID = $raid; @easynas::DID = ();
    my $n = 0;
    my $s = "Label: 'data'  uuid: $u\n\tTotal devices " . @gb . " FS bytes used $files\n" . join '', map { $n++; "\tdevid    $n size $_.00GiB used 1.00GiB path /dev/sd" . chr(97 + $n) . "\n" } @gb;
    @easynas::Q{'btrfs-show', 'btrfs-show data'} = ($s) x 2;
    $t->post_ok('/filesystem' => form => {action => 'removehd', fs => 'data', disk => $disk});
    return ($t->tx->res->dom->at('.alert') // die 'no message')->all_text;
  };
  for (['RAID5', '/dev/sdd', 3, 2, (10) x 3], ['RAID6', '/dev/sdb', 4, 3, (10) x 4], ['RAID10', '/dev/sdb', 4, 3, (10) x 4], ['RAID1', '/dev/sdb', 2, 1, 10, 10]) {
    my ($raid, $disk, $min, $left, @gb) = @$_;
    like $remove->($raid, '1.00GiB', $disk, @gb), qr/Nothing was changed\. $raid needs at least $min disks, and only $left would be left/, "$raid of " . @gb . ' disks: refused';
    is_deeply \@easynas::DID, [], '...before it starts';
  }
  like $remove->('RAID5', '16.00GiB', '/dev/sdb', 10, 10, 10, 5), qr/Nothing was changed\. The files take 16 GB, and the other disks have room for 15 GB/, 'no room for the files: refused';
  is_deeply \@easynas::DID, [], '...before it starts';
  $remove->('RAID5', '16.00GiB', '/dev/sde', 10, 10, 10, 5);
  is_deeply \@easynas::DID, ['fs device-remove /mnt/data /dev/sde'], 'enough disks and room: started';
  $remove->('RAID1', '1.00GiB', '/dev/sdb', 10, 10, 10);
  is_deeply \@easynas::DID, ['fs device-remove /mnt/data /dev/sdb'], '...RAID 1 as well';
  $remove->('JBOD', '1.00GiB', '/dev/sdb', 10, 10);
  is_deeply \@easynas::DID, ['fs device-remove /mnt/data /dev/sdb'], '...and without RAID, to one disk';
  like $remove->('RAID5', '14.50GiB', '/dev/sdb', 10, 10, 10, 5), qr/The files take 14\.5 GB, .*room for 15 GB\. About 1 GB has to stay free/, 'nearly full: refused too';
  $remove->('RAID5', '13.50GiB', '/dev/sdb', 10, 10, 10, 5);
  is_deeply \@easynas::DID, ['fs device-remove /mnt/data /dev/sdb'], '...with a block free: started';

  # another RAID level: the same
  my $level = sub {
    my ($raid, $new, $files, @gb) = @_;
    $remove->($raid, $files, '/dev/sdb', @gb); @easynas::DID = ();
    $t->post_ok('/filesystem' => form => {action => 'changeraid', fs => 'data', raid => $new, force => 'on'});
    return $t->tx->res->dom->at('.alert')->all_text;
  };
  like $level->('RAID5', 'raid1', '12.49GiB', 10, 10, 5), qr/Nothing was changed\. The files take 12\.5 GB, and with RAID1 these disks have room for 12\.5 GB/, 'RAID 5 to 1, no room: refused';
  is_deeply \@easynas::DID, [], '...before it starts';
  $level->('RAID5', 'raid1', '9.00GiB', 10, 10, 5);
  is_deeply \@easynas::DID, ['fs convert /mnt/data raid1'], '...with room: started';
  $level->('RAID1', 'single', '9.00GiB', 10, 10);
  is_deeply \@easynas::DID, ['fs convert /mnt/data single'], '...and to no RAID';
  $level->('RAID1', 'raid1', '9.90GiB', 10, 10);
  is_deeply \@easynas::DID, [], 'the same level: nothing to do';
  $easynas::RAID = 'RAID1';
  @easynas::Q{'btrfs-show', 'btrfs-show data'} = ($show) x 2;
}

# ---- how much fits in files, whatever the sizes of the disks
{
  my $gb = 1024 ** 3;
  my $room = sub { my ($l, @d) = @_; EasyNAS::Controller::Filesystem::in_words(EasyNAS::Controller::Filesystem::room($l, map { $_ * $gb } @d)) };
  for (['RAID5', [(10) x 4], '30 GB'], ['RAID5', [(10) x 4, 5], '35 GB'], ['RAID5', [10, 10, 5], '15 GB'], ['RAID6', [(10) x 4], '20 GB'],
       ['RAID1', [10, 10], '10 GB'], ['RAID1', [10, 5], '5 GB'], ['RAID1', [10, 5, 5], '10 GB'], ['RAID10', [(10) x 4], '20 GB'],
       ['RAID1C3', [10, 10, 10], '10 GB'], ['RAID1C4', [(8) x 4], '8 GB'], ['RAID0', [10, 5], '15 GB'], ['JBOD', [10, 5], '15 GB'], ['DUP', [10], '5 GB'],
       ['JBOD', [2048], '2 TB'], ['RAID1', [10], '0 B'], ['', [10], '0 B'], ['RAID5', [], '0 B']) {
    is $room->($_->[0], @{$_->[1]}), $_->[2], "$_->[0] of (@{$_->[1]}): $_->[2]";
  }
  local $easynas::Q{"btrfs-show $u"} = $show;
  $t->get_ok('/filesystem')->text_like('.fs-room' => qr/\A\s*4 TB\s*\z/, 'the list: what fits in files')->text_is('.fs-room small' => '8 TB of disks', '...and the disks');
  $settings->()->text_like('#fs-room' => qr/about 4 TB\./, 'the Status tab too')->element_exists('#fs-reserved')
    ->text_is('#status-disks th:nth-child(3)' => 'Reserved')->text_is('#tab-disks th:nth-child(5)' => 'Reserved');
  $easynas::Q{"btrfs-show $u"} = $show =~ s/\tdevid    2.*//sr . "\t*** Some devices missing\n";
  $t->get_ok('/filesystem')->text_like('.fs-room' => qr/\A\s*8\.00TiB\s*\z/, 'a disk is missing: only the size btrfs gives')->element_exists_not('.fs-room small');
}

# ---- mounting
{
  no warnings 'redefine';
  my @say;
  local *EasyNAS::Controller::Filesystem::root_do = sub { return $_[1] eq 'mount' ? @say : (1, '') };
  local $easynas::MOUNTED{data} = 0;
  my $says = sub { $t->post_ok('/filesystem' => form => {action => 'mount', fs => 'data'}); my $b = $t->tx->res->dom->at($_[0]); return $b ? $b->all_text : '' };
  @say = (0, "mount: /mnt/data: fsconfig() failed: File exists.\n       dmesg(1) may have more information after failed mount system call.\neasynas-root: /usr/bin/mount failed (32)");
  like $says->('.alert-danger'), qr/Failed Mounting Filesystem: fsconfig\(\) failed: File exists\s*$/, 'a mount that fails: why';
  @say = (0, 'no');
  like $says->('.alert-danger'), qr/Failed Mounting Filesystem\s*$/, '...when mount said it';
  @say = (1, "old copy: /dev/sdc\nold copy: /dev/sdf");
  like $says->('.alert-success'), qr{old copy of one of its disks is still connected: /dev/sdc, /dev/sdf\.}, 'an old copy of a disk: which one';
  @say = (1, '');
  unlike $says->('.alert-success'), qr/old copy/, '...only when there is one';
}

# ---- two of one name, and one without a name
{
  my ($a, $b, $c) = map { "$_-2222-3333-4444-555555555555" } qw(aaaaaaa1 aaaaaaa2 aaaaaaa3);
  mkdir $stub->child('twins'); local $easynas::SYS_BTRFS = $stub->child('twins') . '';
  local $easynas::Q{'btrfs-show'} = join "\n", map { "Label: $_->[0]  uuid: $_->[1]\n\tTotal devices 1 FS bytes used 1.00GiB\n\tdevid    1 size 5.00GiB used 1.00GiB path $_->[2]\n" }
    ["'data'", $a, '/dev/sdb'], ["'data'", $b, '/dev/sdc'], ['none', $c, '/dev/sdd'];
  my %f = easynas::fs_info();
  is_deeply [keys %f], [], 'two of one name, none mounted: neither goes by it';
  $t->get_ok('/filesystem')->element_exists("#nameless-$_ input[name=fs][value=$_]", '...the page asks for a name') for $a, $b, $c;
  $t->text_like("#nameless-$a p", qr/named data too/)->text_like("#nameless-$c p", qr/has no name/)->text_like("#nameless-$b small", qr{/dev/sdc \(5\.00GiB\)});
  mkdir "$easynas::SYS_BTRFS/$b";
  %f = easynas::fs_info();
  is_deeply [map { "$_ $f{$_}[0]" } keys %f], ["data $b"], '...the one that is mounted has the name';
  $t->get_ok('/filesystem')->element_exists_not("#nameless-$b")->element_exists("#nameless-$a");
  rmdir "$easynas::SYS_BTRFS/$b";
  @easynas::DID = ();
  $t->post_ok('/filesystem' => form => {action => 'mount', fs => $a})->text_like('.alert-danger', qr/needs a name/, '...and is not mounted by its uuid');
  is_deeply \@easynas::DID, [], '...nothing done';
  $t->post_ok('/filesystem' => form => {action => 'changename', fs => $a, newfs => 'other'})->element_exists('.alert-success', 'a name for it');
  is_deeply \@easynas::DID, ["fs label $a other"], '...by its uuid';
}

done_testing;
