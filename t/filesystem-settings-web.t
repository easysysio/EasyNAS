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
for my $n (qw(fs_info raid_status)) { $real =~ /^(sub $n\b.*?^\})/ms or die "no $n"; $subs .= "$1\n" }
put_file($stub->child('easynas.pm'), <<"EOF2" . $subs . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our (%Q, \@DID, %MOUNTED, \$FSTAB);
my \$mount_dir = '/mnt';
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0] } }
sub get_lang_text  { our %TEXT; do "$root/lang/en-en/lang_english_easynas.pl" if !%TEXT; return %TEXT }
EOF2
sub get_mount_dir { $mount_dir }
sub mount_table { map { ["/dev/$_", "/mnt/$_", 'btrfs', $MOUNTED{$_}] } sort keys %MOUNTED }
sub health_info { ('/dev/sdb' => ['disk_good'], '/dev/sdc' => ['disk_bad']) }
sub disk_info { (sda => ['sda', 'sat', '32G', 'disk_system'], sdb => ['sdb', 'sat', '4T', 'disk_used'], sde => ['sde', 'sat', '4T', 'disk_free']) }
sub mounted { $MOUNTED{$_[0]} ? 'Mounted' : 'UnMounted' }
sub get_compress_status { 'zstd' }
sub fs_check { {} }
sub iso_date { '' }
sub parse_bytes { my ($n) = ($_[0] // '') =~ /([\d.]+)/; return $n // 0 }
sub root_query { my $q = $Q{join ' ', @_} // ''; return wantarray ? split(/^/, $q) : $q }
sub root_do { push @DID, join ' ', @_; return (1, '') }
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
    ->content_like(qr{<td>/dev/sdc</td>\s*<td>4\.00TiB</td>\s*<td>1\.00GiB</td>\s*<td>Failed</td>});
}
$t->get_ok('/filesystem?action=settingsmenu&fs=../etc')->status_is(200)->element_exists('.alert-danger');

# ---- the disks
$t->get_ok('/filesystem?menu=add_hd&action=display&fs=data')->status_is(200)->element_exists('input[name=action][value=addhd]')
  ->element_exists('select[name=disk] option[value="sde 4T"]', 'a free disk')->element_exists_not('option[value^="sda"]');
$t->get_ok('/filesystem?action=display&menu=exchange&disk=/dev/sdc&fs=data')->status_is(200)
  ->element_exists('input[name=olddisk][value="/dev/sdc"]');

my $does = sub {
  my ($form, $want, $name) = @_;
  @easynas::DID = ();
  $t->post_ok('/filesystem' => form => {fs => 'data', %$form})->status_is(200)->element_exists('.alert-success', $name);
  is_deeply \@easynas::DID, $want, '...as asked';
};
$does->({action => 'addhd', disk => 'sde 4T'}, ['fs device-add /mnt/data /dev/sde'], 'add a disk');
$does->({action => 'replacehd', olddisk => '/dev/sdc', disk => 'sde 4T'}, ['fs replace /mnt/data /dev/sdc /dev/sde'], 'replace one');
$does->({action => 'removehd', disk => '/dev/sdc'}, ['fs device-remove /mnt/data /dev/sdc'], 'remove one');
$does->({action => 'repairhd', disk => '/dev/sdc'}, ['fs scrub start /mnt/data'], 'repair one');
$does->({action => 'Balance'}, ['fs balance start /mnt/data'], 'balance');
$does->({action => 'Scrub'}, ['fs scrub start /mnt/data'], 'scrub');

# ---- RAID level
$does->({action => 'changeraid', raid => 'raid0', force => 'on'}, ['fs convert /mnt/data raid0'], 'another RAID level');
@easynas::DID = ();
for my $bad ({raid => 'raid0'}, {raid => 'raid1', force => 'on'}, {raid => 'raid5', force => 'on'}, {raid => 'x', force => 'on'}) {
  $t->post_ok('/filesystem' => form => {action => 'changeraid', fs => 'data', %$bad})->element_exists('.alert-danger');
}
is_deeply \@easynas::DID, [], 'not confirmed, the same, too few disks, made up: nothing';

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
