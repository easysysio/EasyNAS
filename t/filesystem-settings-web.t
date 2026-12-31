#!/usr/bin/perl
# Tests for a filesystem's settings page: that it opens, and what each thing
# on it asks the root helper for. (It did not open in 2.0.0 to 2.0.3.)
#
# The controller and templates are the real ones, with the parts of easynas.pm
# that read the filesystems; the calls to the root helper are caught.
#
# Run: prove -v t/filesystem-settings-web.t      (needs Mojolicious)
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
for my $n (qw(fs_devices fs_info raid_status)) { $real =~ /^((?:our \$SYS_BTRFS[^\n]*\n)?sub $n\b.*?^\})/ms or die "no $n"; $subs .= "$1\n" }
put_file($stub->child('easynas.pm'), <<"EOF2" . $subs . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our (%Q, \@DID, %MOUNTED, \$FSTAB, \$REFUSE);
my \$mount_dir = '/mnt';
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0] } }
sub get_lang_text  { our %TEXT; do "$root/lang/en-en/lang_english_easynas.pl" if !%TEXT; return %TEXT }
EOF2
sub get_mount_dir { $mount_dir }
sub mount_table { map { ["/dev/$_", "/mnt/$_", 'btrfs', $MOUNTED{$_}] } sort keys %MOUNTED }
sub health_info { ('/dev/sdb' => ['disk_good'], '/dev/sdc' => ['disk_bad'], '/dev/sdd' => ['disk_unknown']) }
sub disk_info { (sda => ['sda', 'sat', '32G', 'disk_system'], sdb => ['sdb', 'sat', '4T', 'disk_used'], sde => ['sde', 'sat', '4T', 'disk_free'], sdf => ['sdf', 'sat', '4T', 'disk_free']) }
sub mounted { $MOUNTED{$_[0]} ? 'Mounted' : 'UnMounted' }
sub get_compress_status { 'zstd' }
sub fs_check { {} }
sub iso_date { '' }
sub fs_note { 0 }
sub parse_bytes { my ($n) = ($_[0] // '') =~ /([\d.]+)/; return $n // 0 }
sub root_query { my $q = $Q{join ' ', @_} // ''; return wantarray ? split(/^/, $q) : $q }
sub root_do { push @DID, join ' ', @_; return defined $REFUSE && $DID[-1] =~ $REFUSE ? (0, 'no') : (1, '') }
sub root_read { $FSTAB }
sub root_write { $FSTAB = $_[1]; return 1 }
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/filesystem.pm";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/filesystem' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Filesystem::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;

my $u = '11111111-2222-3333-4444-555555555555';
my $show = "Label: 'data'  uuid: $u\n\tTotal devices 2 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdb\n\tdevid    2 size 4.00TiB used 1.00GiB path /dev/sdc\n";
%easynas::Q = ((map { $_ => $show } 'btrfs-show', 'btrfs-show data', "btrfs-show $u"),
  'btrfs-df /mnt/data' => "Data, RAID1: total=1.00GiB, used=0.50GiB\nSystem, RAID1: total=8.00MiB, used=16.00KiB\nMetadata, RAID1: total=1.00GiB, used=112.00KiB\n",
  'btrfs-usage /mnt/data' => "    Device size:\t\t   8.00TiB\n    Used:\t\t\t   2.00GiB\n    Free (estimated):\t\t   4.00TiB\n");

# ---- it opens, with what is set now
%easynas::MOUNTED = (data => 'rw,noatime,compress=zstd:3,ssd,discard=async,space_cache=v2');
$t->get_ok('/filesystem')->status_is(200)->element_exists('a[href="?action=settingsmenu&fs=data"]');
for my $link ('fs=data', "fs=data&uuid=$u") {
  $t->get_ok("/filesystem?action=settingsmenu&$link")->status_is(200)
    ->element_exists('input[name=newfs][value=data]', 'its name')
    ->element_exists('input[name=raid][value=raid1][checked]', 'its RAID level')
    ->element_exists_not('input[name=raid][value=raid5]', '...and only those two disks can do')
    ->element_exists('select[name=compress] option[value=zstd][selected]', 'its compression')
    ->element_exists('select[name=mount] option[value="read&write"][selected]')
    ->element_exists('input[name=ssd][checked]')->element_exists_not('input[name=defrag][checked]')
    ->element_exists('a[href*="action=removehd"][href*="disk=/dev/sdb"]', 'its disks')
    ->content_like(qr{<td>/dev/sdc</td>\s*<td>4\.00TiB</td>\s*<td>1\.00GiB</td>\s*<td>Bad</td>});
}
$t->get_ok('/filesystem?action=settingsmenu&fs=../etc')->status_is(200)->element_exists('.alert-danger');

# ---- the disks
$t->get_ok('/filesystem?menu=add_hd&action=display&fs=data')->status_is(200)->element_exists('input[name=action][value=addhd]')
  ->element_exists('input[type=checkbox][name=disk][value="sde 4T"]', 'a free disk')->element_exists('input[name=disk][value="sdf 4T"]', '...or two')
  ->element_exists_not('input[value^="sda"]')->element_exists_not('input[name=disk][checked]', 'none chosen beforehand')
  ->text_like('#erase-note' => qr/is erased/, 'says that it is erased')->element_exists('form[data-erase*="Erase %s?"][onsubmit*="confirm("]', '...and asks');
$t->get_ok('/filesystem?action=display&menu=exchange&disk=/dev/sdc&fs=data')->status_is(200)
  ->element_exists('input[name=olddisk][value="/dev/sdc"]')->element_exists('select[name=disk] option[value="sde 4T"]')
  ->element_exists('#erase-note')->element_exists('form[data-erase][onsubmit*="confirm("]', 'replacing asks too');
$t->get_ok('/filesystem?action=createfsmenu')->status_is(200)->element_exists('#erase-note')
  ->element_exists('form[data-erase][onsubmit*="confirm("] input[name=action][value=createfs]', '...and so does a new file system');

my $does = sub {
  my ($form, $want, $name) = @_;
  @easynas::DID = ();
  $t->post_ok('/filesystem' => form => {fs => 'data', %$form})->status_is(200)->element_exists('.alert-success', $name);
  is_deeply \@easynas::DID, $want, '...as asked';
};
$does->({action => 'addhd', disk => 'sde 4T'}, ['fs device-add /mnt/data /dev/sde', 'fs balance start /mnt/data'], 'add a disk: balanced by itself');
$t->content_like(qr/A balance now spreads/)->element_exists_not('#balance-now');
$does->({action => 'addhd', disk => ['sde 4T', 'sdf 4T']}, ['fs device-add /mnt/data /dev/sde', 'fs device-add /mnt/data /dev/sdf', 'fs balance start /mnt/data'],
        'two at once: one balance, after the last');
{
  # What can go wrong: [refused, asked for, done, says, offers a balance]
  for my $w ([qr/device-add/, 'sde 4T', ['fs device-add /mnt/data /dev/sde'], qr/Could not add sde/, 0],
             [qr/sdf/, ['sde 4T', 'sdf 4T'], ['fs device-add /mnt/data /dev/sde', 'fs device-add /mnt/data /dev/sdf'], qr/Could not add sdf.*Added: sde/s, 1],
             [qr/balance/, 'sde 4T', ['fs device-add /mnt/data /dev/sde', 'fs balance start /mnt/data'], qr/was added, but the balance did not start/, 1],
             [undef, [], [], qr/No Disks were selected/, 0], [undef, ['sde 4T', '../x'], [], qr/Invalid disk/, 0]) {
    ($easynas::REFUSE, my ($disks, $done, $says, $offer)) = @$w;
    @easynas::DID = ();
    $t->post_ok('/filesystem' => form => {fs => 'data', action => 'addhd', disk => $disks})->element_exists('.alert-danger')->content_like($says);
    is_deeply \@easynas::DID, $done, '...and no more than that';
    is !!$t->tx->res->dom->at('#balance-now[method=post] input[name=fs][value=data]'), !!$offer, $offer ? '...with a button to balance' : '...no balance to offer';
  }
  undef $easynas::REFUSE;
}
{
  local $easynas::Q{'btrfs-show data'} = $show . "\t*** Some devices missing\n";
  $does->({action => 'addhd', disk => 'sde 4T'}, ['fs device-add /mnt/data /dev/sde'], 'with a disk missing: added, not balanced');
  $t->content_like(qr/another disk is missing/);
}
{ # a disk of a mounted file system, back under another name
  no warnings 'redefine';
  local *EasyNAS::Controller::Filesystem::root_do = sub { return (0, 'easynas-root: /dev/sde still belongs to the file system media, which is mounted; restart the NAS') };
  for my $a ({action => 'addhd', disk => 'sde 4T'}, {action => 'replacehd', olddisk => '/dev/sdc', disk => 'sde 4T'}) {
    $t->post_ok('/filesystem', form => {fs => 'data', %$a})->text_like('.alert-danger' => qr/still belongs to the file system media, .*Restart the NAS/, "$a->{action}: refused, and what to do");
  }
}
$does->({action => 'replacehd', olddisk => '/dev/sdc', disk => 'sde 4T'}, ['fs replace /mnt/data /dev/sdc /dev/sde'], 'replace one');
{
  local $easynas::Q{'btrfs-show data'} = $show . "\tdevid    3 size 4.00TiB used 1.00GiB path /dev/sdd\n";
  $does->({action => 'removehd', disk => '/dev/sdc'}, ['fs device-remove /mnt/data /dev/sdc'], 'remove one');
}
$does->({action => 'repairhd', disk => '/dev/sdc'}, ['fs scrub start /mnt/data'], 'repair one');
$does->({action => 'Balance'}, ['fs balance start /mnt/data'], 'balance');
$t->element_exists_not('#balance-now', '...only after a disk was added');
$does->({action => 'Scrub'}, ['fs scrub start /mnt/data'], 'scrub');

# ---- quotas
our $QUOTAS;
{ no warnings 'redefine'; *EasyNAS::Controller::Filesystem::fs_quotas = sub { $_[0] eq '/mnt/data' ? $QUOTAS : undef } }
$t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200)
  ->element_exists('a[href="#tab-quota"]', 'a Quotas tab')
  ->text_like('#quota-state' => qr/Quotas are off/, '...off')
  ->element_exists('#quota-form input[name=quota][value=on]', '...offering to turn them on')
  ->text_like('#quota-form .help-block' => qr/are not counted/, '...saying what is there is not counted');
$QUOTAS = { 5 => [16384, undef] };
$t->get_ok('/filesystem?action=settingsmenu&fs=data')
  ->text_like('#quota-state' => qr/Quotas are on/, 'on')->element_exists('#quota-form input[name=quota][value=off]');
$does->({action => 'setquota', quota => 'on'}, ['fs quota /mnt/data on'], 'quotas on');
$does->({action => 'setquota', quota => 'off'}, ['fs quota /mnt/data off'], 'quotas off');
@easynas::DID = ();
for my $bad ({quota => 'full'}, {quota => ''}, {fs => 'ROOT', quota => 'on'}, {fs => '../etc', quota => 'on'}) {
  $t->post_ok('/filesystem' => form => {action => 'setquota', fs => 'data', %$bad})->element_exists('.alert-danger');
}
is_deeply \@easynas::DID, [], 'quotas: made up, or the system\'s: nothing';
{
  local $easynas::MOUNTED{data};
  delete $easynas::MOUNTED{data};
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists_not('a[href="#tab-quota"]', 'not mounted: no Quotas tab');
}

# ---- RAID level
$does->({action => 'changeraid', raid => 'raid0', force => 'on'}, ['fs convert /mnt/data raid0'], 'another RAID level');
@easynas::DID = ();
for my $bad ({raid => 'raid0'}, {raid => 'raid1', force => 'on'}, {raid => 'raid5', force => 'on'}, {raid => 'x', force => 'on'}) {
  $t->post_ok('/filesystem' => form => {action => 'changeraid', fs => 'data', %$bad})->element_exists('.alert-danger');
}
is_deeply \@easynas::DID, [], 'not confirmed, the same, too few disks, made up: nothing';

# ---- what btrfs says of a disk that is gone, in its several ways
{
  my $head = "Label: 'data'  uuid: $u\n\tTotal devices 3 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdb\n";
  my $dev = sub { join ' ', map { "$_->{id}:" . ($_->{missing} ? 'gone' : $_->{dev}) } easynas::fs_devices(split /^/, $head . $_[0]) };
  my $three = "\tdevid    3 size 4.00TiB used 1.00GiB path /dev/sdd\n";
  is $dev->("\tdevid    2 size 4.00TiB used 1.00GiB path /dev/sdc\n$three"), '1:/dev/sdb 2:/dev/sdc 3:/dev/sdd', 'all there';
  is $dev->("\tdevid    2 size 0 used 0 path  MISSING\n$three"), '1:/dev/sdb 2:gone 3:/dev/sdd', 'named, without a path';
  is $dev->("\tdevid    2 size 0 used 0 path /dev/sdc MISSING\n$three"), '1:/dev/sdb 2:gone 3:/dev/sdd', '...with the one it had';
  is $dev->("\tdevid    2 size 0 used 0 path <missing disk>\n$three"), '1:/dev/sdb 2:gone 3:/dev/sdd', '...in other words';
  is $dev->("$three\t*** Some devices missing\n"), '1:/dev/sdb 3:/dev/sdd :gone', 'left out: which is not known';
  my $sys = tempdir;
  $sys->child("$u/devinfo/$_")->make_path, put_file($sys->child("$u/devinfo/$_/missing"), $_ == 2 ? "1\n" : "0\n") for 1 .. 3;
  local $easynas::SYS_BTRFS = "$sys";
  is $dev->("$three\t*** Some devices missing\n"), '1:/dev/sdb 2:gone 3:/dev/sdd', '...but to the kernel, when mounted';
}
{
  # Written while a disk was missing: RAID 1 still, not "single".
  local $easynas::Q{'btrfs-df /mnt/data'} = "Data, RAID1: total=1.00GiB, used=0.50GiB\nData, single: total=1.00GiB, used=0.10GiB\n";
  is easynas::raid_status('data'), 'RAID1', 'the level it has, whatever was written without a disk';
  local $easynas::Q{'btrfs-df /mnt/data'} = "Data, single: total=1.00GiB, used=0.50GiB\n";
  is easynas::raid_status('data'), 'JBOD', 'single is JBOD';
}

# ---- btrfs's warnings are no file system, and make no other one degraded
{
  my $other = "Label: 'other'  uuid: 22222222-2222-3333-4444-555555555555\n\tTotal devices 1 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdd\n\n";
  local $easynas::Q{'btrfs-show'} = "warning, device 2 is missing\n${other}warning, device 2 is missing\n"
    . "Label: 'data'  uuid: $u\n\tTotal devices 2 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdb\n\t*** Some devices missing\n\n";
  local %easynas::MOUNTED;
  my %fs = easynas::fs_info();
  is_deeply [map { "$_ $fs{$_}[1]" } sort keys %fs], ['data degraded', 'other good'], 'a warning between the file systems';
}

# ---- going on with one disk less: where the rest is enough, and has the data
{
  my $gone = sub {
    my ($n, $level) = @_;
    my $s = "Label: 'data'  uuid: $u\n\tTotal devices $n FS bytes used 1.00GiB\n";
    $s .= "\tdevid    $_ size 4.00TiB used 1.00GiB path /dev/sd" . chr(97 + $_) . "\n" for 1 .. $n - 1;
    $s .= "\tdevid    $n size 0 used 0 path  MISSING\n";
    local @easynas::Q{'btrfs-show', 'btrfs-show data', "btrfs-show $u"} = ($s) x 3;
    local $easynas::Q{'btrfs-df /mnt/data'} = "Data, $level: total=1.00GiB, used=0.50GiB\n";
    $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists(qq{a[href="?action=display&menu=exchange&disk=$n&fs=data"]}, "$level, $n disks: replace");
    return $t->tx->res->dom->at('a[data-post][href="?action=removehd&fs=data&disk=missing"]') ? 1 : 0;
  };
  is $gone->(3, 'RAID1'), 1, 'RAID 1 with two left';
  is $gone->(2, 'RAID1'), 0, '...with one left: not';
  is $gone->(4, 'RAID10'), 0, 'RAID 10 with three left: not';
  is $gone->(3, 'RAID0'), 0, 'RAID 0 has no second copies: not';
  is $gone->(3, 'single'), 0, '...nor JBOD';
}

# ---- the Status tab, first: health, what it is, and its disks
{
  local %easynas::MOUNTED = (data => 'rw,compress=zstd:3');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200)
    ->element_exists('li.active a[href="#tab-status"]', 'it opens first')->element_exists('#tab-status.active')
    ->text_like('#status-health b' => qr/Health: Good/)
    ->text_is('#status-facts tr:nth-child(1) td' => 'Mounted')->text_is('#status-facts tr:nth-child(2) td' => 'RAID1')
    ->text_is('#status-facts tr:nth-child(3) td' => '2')
    ->element_exists('#status-disks a[href="disk?action=healthmenu&disk=/dev/sdb"]')
    ->text_is('#status-disks tr:nth-child(2) .label-danger' => 'Bad', 'a disk in trouble shows, as on the Disks page')
    ->text_is('#status-facts tr:nth-child(6) td' => '4.00TiB', 'what is free');
  like $t->tx->res->dom->at('#status-facts')->all_text, qr/Optimized/, '...its compression';
  my $s = "Label: 'data'  uuid: $u\n\tTotal devices 2 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdb\n\t*** Some devices missing\n";
  local @easynas::Q{'btrfs-show', 'btrfs-show data', "btrfs-show $u"} = ($s) x 3;
  %easynas::MOUNTED = ();
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->text_like('#status-health b' => qr/Degraded/)
    ->text_is('#status-facts tr:nth-child(1) td' => 'Not mounted')->text_is('#status-facts tr:nth-child(2) th' => 'Drives', 'no RAID level: it is not known')->text_is('#status-disks .label-danger' => 'Missing')
    ->element_exists('#tab-status a[href="?action=mount&degraded=1&fs=data"]', '...and what to do');
}

# ---- RAID 5 and 6: a word of warning, and their metadata in copies
{
  local %easynas::MOUNTED = (data => 'rw,compress=zstd:3');
  my $s = "Label: 'data'  uuid: $u\n\tTotal devices 3 FS bytes used 1.00GiB\n"
        . join('', map { "\tdevid    $_ size 4.00TiB used 1.00GiB path /dev/sd" . chr(97 + $_) . "\n" } 1 .. 3);
  local @easynas::Q{'btrfs-show', 'btrfs-show data', "btrfs-show $u"} = ($s) x 3;
  my $df = sub { "Data, RAID5: total=2.00GiB, used=0.50GiB\nSystem, $_[0]: total=8.00MiB, used=16.00KiB\nMetadata, $_[0]: total=1.00GiB, used=112.00KiB\n" };
  local $easynas::Q{'btrfs-df /mnt/data'} = $df->('RAID5');
  is easynas::raid_status('data'), 'RAID5', 'its level is that of its data';
  is easynas::raid_status('data', 'Metadata'), 'RAID5', '...its metadata asked for';
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200)
    ->element_exists('#status-meta', 'metadata in RAID 5: says so')
    ->element_exists('#status-meta a[data-post][href="?action=changeraid&fs=data&raid=raid5&force=1"]', '...with the button')
    ->text_like('#status-meta a' => qr/Move the metadata to RAID1/);
  $t->text_is('#status-disks tr:nth-child(3) .label' => 'Unknown', 'a disk without SMART: Unknown, as on the Disk page');
  like $t->tx->res->body, qr{value="raid5".*?RAID 5 consists[^<]*<p class="text-warning".*?considered unstable}s, 'RAID 5 warns';
  $does->({action => 'changeraid', raid => 'raid5', force => 'on'}, ['fs convert /mnt/data raid5'], 'its metadata moves');
  like $t->tx->res->body, qr/Moving its metadata to RAID1/, '...and it says so';
  local $easynas::Q{'btrfs-df /mnt/data'} = $df->('RAID1');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists_not('#status-meta', 'in RAID 1: nothing to say');
  @easynas::DID = ();
  $t->post_ok('/filesystem' => form => {action => 'changeraid', fs => 'data', raid => 'raid5', force => 'on'})->element_exists('.alert-danger', '...nor to do');
  is_deeply \@easynas::DID, [], '...nothing done';
  %easynas::MOUNTED = ();
  local $easynas::Q{'btrfs-df /mnt/data'} = $df->('RAID5');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists_not('#status-meta', 'not mounted: not offered');
}

# ---- the options of one that is not mounted: those it has in /etc/fstab
{
  local %easynas::MOUNTED;
  local $easynas::FSTAB = "LABEL=data2 /mnt/data2 btrfs rw,compress=zlib 0 0\nLABEL=data /mnt/data btrfs ro,compress=lzo,autodefrag,nofail 0 0\n";
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists('select[name=compress] option[value=lzo][selected]')
    ->element_exists('select[name=mount] option[value=readonly][selected]')->element_exists('input[name=defrag][checked]')
    ->element_exists_not('input[name=ssd][checked]')->element_exists('input[name=automount][checked]');
  $easynas::FSTAB =~ s/^LABEL=data .*\n//m;
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists('select[name=compress] option[value=none][selected]')
    ->element_exists_not('input[name=automount][checked]', 'not mounted at the start: says so');
}

# ---- mount options
$easynas::FSTAB = "LABEL=ROOT / btrfs defaults 0 0\nLABEL=data /mnt/data btrfs defaults 0 0\nLABEL=data2 /mnt/data2 btrfs defaults 0 0\n";
$does->({action => 'changesettings', compress => 'lzo', mount => 'readonly', defrag => 'on', automount => 'on'},
  ['fs mkdir data', 'fs remount data ro,compress=lzo,autodefrag,nossd,nodiscard,relatime'], 'mount options');
is $easynas::FSTAB, "LABEL=ROOT / btrfs defaults 0 0\nLABEL=data2 /mnt/data2 btrfs defaults 0 0\nLABEL=data /mnt/data btrfs ro,compress=lzo,autodefrag,nofail,x-systemd.before=local-fs.target,x-systemd.device-bound=no 0 0\n", '...and at the next start';

# ---- name
@easynas::DID = ();
$t->post_ok('/filesystem' => form => {action => 'changename', fs => 'data', newfs => 'films'})->element_exists('.alert-danger', 'a new name: not while it is mounted');
is_deeply \@easynas::DID, [];
%easynas::MOUNTED = ();
$t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200, 'it opens when not mounted too')->element_exists('input[name=newfs][value=data]');
$does->({action => 'changename', newfs => 'films'}, ['fs label data films'], 'a new name');
like $easynas::FSTAB, qr{^LABEL=films /mnt/films btrfs ro,compress=lzo,autodefrag,nofail,x-systemd\.before=local-fs\.target,x-systemd\.device-bound=no 0 0$}m, '...in fstab';
like $easynas::FSTAB, qr{^LABEL=data2 /mnt/data2 }m, '...and not another one\'s';

done_testing;
