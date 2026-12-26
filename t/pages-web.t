#!/usr/bin/perl
# Opens every page of the web interface and tries everything on it: each link
# is followed and each form and data-post link is sent, as the page shows them.
# A page that gives an error, an action no page handles, and a request the root
# helper does not know all fail here.
#
# The app, the controllers, the templates, easynas.pm and the root helper are
# the real ones. Their files are under a scratch root, and the programs the
# helper runs are a fake one that answers as btrfs, smartctl, ... do.
#
# Run: prove -v t/pages-web.t      (needs Mojolicious, Number::Bytes::Human,
#                                   XML::LibXML)
# It takes minutes. PAGES_PART=1/4 ... 4/4 are the same in four parts, to run
# at the same time: each starts at its share of the pages.
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojo::URL;
no warnings 'once';

plan skip_all => "needs $_" for grep { !eval "require $_; 1" } qw(Number::Bytes::Human XML::LibXML);

umask 022;       # (the root helper takes no directory others can write in)
my $root = curfile->dirname->dirname->to_abs;
my $tmp  = tempdir;
my $r    = $tmp->child('root');          # the appliance's /
my $bin  = $tmp->child('bin');
sub put { my ($f, $s) = @_; Mojo::File->new($f)->dirname->make_path; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; my $s = <$fh>; close $fh; return $s // '' }

# ---- the appliance: a system disk, a pool of two disks, and a free NVMe,
# virtio and eMMC disk
my $uuid  = '11111111-2222-3333-4444-555555555555';
my $ruuid = '99999999-2222-3333-4444-555555555555';
$bin->make_path;
$r->child($_)->make_path for qw(mnt/data/music proc/self run etc sys/fs/btrfs sys/class/net/eth0);
my %SECTORS = (sda => 62500000, sdb => 7814037168, sdc => 7814037168, nvme0n1 => 1953525168,
               vda => 41943040, mmcblk0 => 61071360, sdz => 0, sr0 => 2097151, loop0 => 8, 'dm-0' => 8, nvme0c0n1 => 8);
for my $d (keys %SECTORS) { put("$r/sys/block/$d/size", "$SECTORS{$d}\n"); $r->child("sys/class/block/$d")->make_path }
$r->child("sys/class/block/$_")->make_path for qw(sda/sda2 sda2);
$r->child("sys/block/sda/sda2")->make_path;
put("$r/sys/fs/btrfs/$uuid/devices/$_/size", "1\n") for qw(sdb sdc);
put("$r/proc/mounts", "/dev/sda2 / btrfs rw 0 0\n/dev/sdb /mnt/data btrfs rw,noatime,compress=zstd:3 0 0\n/dev/sdb $r/mnt/data btrfs rw 0 0\n");
put("$r/proc/swaps", "Filename Type Size Used Priority\n");
put("$r/proc/cpuinfo", "processor : 0\nmodel name : Test CPU\n");
put("$r/proc/meminfo", "MemTotal: 8000000 kB\nMemAvailable: 4000000 kB\nSwapTotal: 1000 kB\nSwapFree: 1000 kB\n");
put("$r/proc/loadavg", "0.10 0.20 0.30 1/100 1\n");
put("$r/proc/stat", "cpu  1 1 1 1 1 1 1\n");
put("$r/etc/fstab", "LABEL=ROOT / btrfs defaults 0 0\nLABEL=data /mnt/data btrfs rw 0 0\n");
put("$r/etc/samba/smb.conf", "[global]\n#### music ####\n[music]\npath = /mnt/data/music\nbrowsable = yes\nguest ok = no\nread only = no\ncomment = music\n");
put("$r/etc/exports", "/mnt/data/music *(rw,sync,no_subtree_check)\n");
put("$r/etc/cron.d/easynas.cron", "0 */6 * * *  root /easynas/startup/check_update.pl\n");
put("$r/etc/easynas/rsyncd/rsyncd.conf", "#### m ####\n[m]\npath = /mnt/data/music\nread only = no\ncomment = m\n");
put("$r/etc/easynas/raddb/clients.conf", "#### ap ####\nclient ap {\nipaddr = 10.0.0.2\nsecret = abc\n}\n");
put("$r/etc/easynas/minidlna", "port=8200\nfriendly_name=EasyNAS\nnotify_interval=900\nmax_connections=10\nmedia_dir=/mnt\n");
put("$r/etc/easynas/tftp", "TFTP_USER=root\nTFTP_DIRECTORY=/mnt/data/music \n");
put("$r/etc/easynas/easynas.lang", "en-en\n");
put("$r/etc/easynas/easynas.conf", "EASYNAS_PORT=1443\n");
put("$r/etc/easynas/notice.agreed", "1 admin\n");   # its box: t/notice-web.t
$r->child('etc/easynas/addons')->make_path;
$r->child('etc/easynas/tgt')->make_path;
$r->child('var/log/easynas')->make_path;
put("$r/var/log/easynas/easynas.log", "a line\n");

# The programs the root helper runs, and the few the pages run.
put("$bin/fake", "#!/usr/bin/env perl\n" . <<"EOF" . <<'EOF2');
my (\$u, \$ru, \$log) = ('$uuid', '$ruuid', '$tmp/calls');
EOF
my ($me) = $0 =~ m{([^/]+)$};
open(my $l, '>>', $log); print $l "$me @ARGV\n"; close $l;
my $a = "$me @ARGV";
my $data = "Label: 'data'  uuid: $u\n\tTotal devices 2 FS bytes used 1.00GiB\n\tdevid    1 size 3.64TiB used 1.00GiB path /dev/sdb\n\tdevid    2 size 3.64TiB used 1.00GiB path /dev/sdc\n\n";
my $rootfs = "Label: 'ROOT'  uuid: $ru\n\tTotal devices 1 FS bytes used 1.00GiB\n\tdevid    1 size 29.00GiB used 1.00GiB path /dev/sda2\n\n";
if (-e "$log.gone") { $data =~ s/^.*devid    2.*\n//m; $data =~ s/\n\n\z/\n\t*** Some devices missing\n\n/ }
if ($a eq 'btrfs filesystem show')      { print -e "$log.gone" ? ("warning, device 2 is missing\n", $rootfs, "warning, device 2 is missing\n", $data) : ($rootfs, $data) }
elsif ($a =~ /^btrfs filesystem show (?:data|\Q$u\E)$/) { print $data }
elsif ($a =~ /^btrfs filesystem show (?:ROOT|\Q$ru\E)$/) { print $rootfs }
elsif ($a =~ /^btrfs filesystem show/)  { exit 1 }
elsif ($a =~ /^btrfs filesystem df/)    { print "Data, RAID1: total=1.00GiB, used=0.50GiB\nMetadata, RAID1: total=1.00GiB, used=112.00KiB\n" }
elsif ($a =~ /^btrfs filesystem usage/) { print "    Device size:\t\t   8.00TiB\n    Used:\t\t\t   2.00GiB\n    Free (estimated):\t\t   4.00TiB\n" }
elsif ($a =~ /^btrfs subvolume list/)   { print "ID 256 gen 10 top level 5 path music\n" }
elsif ($a =~ /^btrfs device stats (\S+)/) { print "[$1].$_   0\n" for qw(write_io_errs read_io_errs flush_io_errs corruption_errs generation_errs) }
elsif ($a =~ /^btrfs balance status/)   { print "No balance found on '/mnt/data'\n" }
elsif ($a =~ /^btrfs scrub status/)     { print "UUID: $u\n\tno stats available\n" }
elsif ($a =~ /^btrfs replace status/)   { print "Never started\n" }
elsif ($a eq 'smartctl --scan')         { print map("/dev/$_ -d scsi # /dev/$_, SCSI device\n", qw(sda sdb sdc)), "/dev/nvme0 -d nvme # /dev/nvme0, NVMe device\n" }
elsif ($a =~ m{^smartctl -i /dev/sd})   { print "Device Model:     WDC WD40EFRX-68N32N0\nUser Capacity:    4,000,787,030,016 bytes [4.00 TB]\n" }
elsif ($a =~ m{^smartctl -i /dev/nvme0n1}) { print "Model Number:                       Samsung SSD 980 1TB\nTotal NVM Capacity:                 1,000,204,886,016 [1.00 TB]\n" }
elsif ($a =~ m{^smartctl -H /dev/(?:sd[ab]|nvme0n1)$}) { print "SMART overall-health self-assessment test result: PASSED\n" }
elsif ($a =~ m{^smartctl -H /dev/sdc})  { print "SMART overall-health self-assessment test result: FAILED!\n"; exit 8 }
elsif ($me eq 'smartctl')               { print "/dev/x: Unable to detect device type\n"; exit 1 }
elsif ($me eq 'du')                     { print "1.5G\t$ARGV[-1]\n" }
elsif ($me eq 'getent')                 { print $ARGV[0] eq 'passwd' ? "root:x:0:0::/root:/bin/bash\nalice:x:1000:100:Alice:/mnt:/bin/bash\neasynas-minidlna:x:63120:63120:Dynamic User:/:/usr/sbin/nologin\n" : "users:x:100:\nstaff:x:1001:\neasynas-minidlna:x:63120:\n" }
elsif ($a =~ /^nmcli device show/)      { print "GENERAL.TYPE: ethernet\nGENERAL.STATE: 100 (connected)\nIP4.ADDRESS[1]: 10.0.0.5/24\nIP4.GATEWAY: 10.0.0.1\nIP4.DNS[1]: 10.0.0.1\n" }
elsif ($a =~ /^nmcli -g GENERAL.CON/)   { print "$u\n" }
elsif ($a =~ /^nmcli -g ipv4.method/)   { print "manual\n" }
elsif ($me eq 'tgtadm')                 { print "Target 1: iqn.2026-07.org.easynas:disk1\n            Backing store path: /mnt/data/music/d1\n" }
elsif ($a eq 'mariadb --batch --skip-column-names -e SHOW DATABASES') { print "shop\n" }
elsif ($a =~ /^ls /)                    { print "eth0\nlo\n" }
elsif ($me eq 'setfacl' && $a =~ /--set (\S+)/) { my $l = $1; if (open(my $f, '>', "$log.acl")) { print $f $l } }
elsif ($me eq 'getfacl')                { my $l = ''; if (open(my $f, '<', "$log.acl")) { local $/; $l = <$f> }
  print "# file: x\n# owner: 0\n# group: 0\n";
  my %k = (u => 'user', g => 'group', o => 'other', m => 'mask');
  print $l ? map({ my ($k, $i, $p) = split /:/; /^d:/ ? () : "$k{$k}:$i:$p\n" } split /,/, $l) : "user::rwx\ngroup::rwx\nother::r-x\n" }
elsif ($me eq 'uname')                  { print "x86_64\n" }
elsif ($me eq 'id')                     { print "users\n" }
exit 0;
EOF2
chmod 0755, "$bin/fake";
symlink("$bin/fake", "$bin/$_") for qw(btrfs mkfs.btrfs wipefs mount umount smartctl du systemd-run firstboot useradd usermod
  userdel groupadd groupdel chpasswd smbpasswd nmcli exportfs mariadb tgt-setup-lun tgt-admin tgtadm pdbedit chattr zypper
  addon-worker check-update fs-check fs-redundancy date hwclock snapper web-port setpriv systemctl hostname getent getfacl setfacl find ls uname id rpm curl power.sh);

# sudo: the real root helper, on the scratch root. Its complaints are kept.
put("$bin/sudo", "#!/usr/bin/env perl\n" . <<"EOF" . <<'EOF2');
my (\$root, \$tmp, \$perl) = ('$root', '$tmp', '/usr/bin/env perl');
EOF
shift @ARGV while @ARGV && $ARGV[0] eq '-n';
my $prog = shift @ARGV;
open(my $l, '>>', "$tmp/asked"); print $l join(' ', ($prog =~ m{([^/]+)$})[0], @ARGV), "\n"; close $l;
exit 0 unless $prog =~ m{/easynas-root$};
open(my $keep, '>&', \*STDERR); open(STDERR, '>', "$tmp/err");
system('/usr/bin/env', 'perl', "$root/startup/easynas-root", @ARGV);
open(STDERR, '>&', $keep);
my $rc = $? >> 8;
if (open(my $e, '<', "$tmp/err")) { my @e = <$e>; close $e; print STDERR @e if @e;
  if (@e) { open(my $o, '>>', "$tmp/said"); print $o "@ARGV: @e"; close $o } }
exit $rc;
EOF2
chmod 0755, "$bin/sudo";
$ENV{EASYNAS_ADDONS_DIR} = "$root/addons";
$ENV{EASYNAS_ROOT_PREFIX} = "$r";
$ENV{EASYNAS_BIN_DIR} = "$bin";
$ENV{EASYNAS_SYSTEMCTL} = "$bin/systemctl";
$ENV{EASYNAS_HOSTNAME_CMD} = "$bin/hostname";

# ---- the app, its absolute paths moved to the scratch root
my $home = $tmp->child('home');
for my $f (Mojo::File->new("$root/lib")->list_tree->each) {
  my $s = slurp($f);
  next if $f !~ /\.pm$/;
  $s =~ s{/usr/bin/sudo}{$bin/sudo}g;
  $s =~ s{/usr/(?:s?bin)/(getent|nmcli|systemctl|mariadb|uname|id|rpm|curl)\b}{$bin/$1}g;
  $s =~ s{`ls /sys}{`$bin/ls /sys}g;
  $s =~ s{(["' ])/easynas/(addons|lang)"}{$1$root/$2"}g;
  $s =~ s{/easynas/lib/EasyNAS}{$home/lib/EasyNAS}g;
  $s =~ s{/easynas/startup/power\.sh}{$bin/power.sh}g;
  $s =~ s{(["'])/etc/easynas(["'])}{$1$r/etc/easynas$2}g;
  $s =~ s{(["' ])/etc/easynas/(admin\.conf|session\.secret|lxc-images|checks)}{$1$r/etc/easynas/$2}g;
  $s =~ s{(["' ])(/proc/|/sys/|/run/|/var/log/)}{$1$r$2}g;
  put($home->child('lib', $f->to_rel("$root/lib")), $s);
}
symlink("$root/$_", "$home/$_") for qw(templates public easy_n_a_s.yml);
$ENV{MOJO_HOME} = "$home";
unshift @INC, "$home/lib", "$home/lib/EasyNAS/Controller";

my @warned;
$SIG{__WARN__} = sub { push @warned, $_[0] };
open(my $stderr, '>&', \*STDERR) or die $!;        # (the helper's refusals are read from "said")
open(STDERR, '>', "$tmp/stderr") or die $!;
my $t = Test::Mojo->new('EasyNAS');
open(STDERR, '>&', $stderr) unless $ENV{PAGES_QUIET};
open(STDERR, '>', "$tmp/stderr");
Test::More->builder->failure_output($stderr);
$t->app->routes->get('/test-sign-in' => sub { my $c = shift; $c->session(is_auth => 1, user => 'admin', role => 'admin'); $c->render(text => 'in') });
$t->get_ok('/test-sign-in')->status_is(200);

# ---- the disks: every kind, by the name of the disk itself
sub calls { my $s = slurp("$tmp/calls"); unlink "$tmp/calls"; return $s }
$t->get_ok('/disk')->status_is(200);
my %row = map { my @c = map { my $x = $_->all_text; $x =~ s/^\s+|\s+$//gr } $_->find('td')->each; ($c[1] => [@c[2 .. 5]]) }
  $t->tx->res->dom->find('tbody tr')->each;
is_deeply \%row, {
  sda     => ['scsi', '[4.00TB]', 'System', 'Good'],
  sdb     => ['scsi', '[4.00TB]', 'Used', 'Good'],
  sdc     => ['scsi', '[4.00TB]', 'Used', 'Bad'],
  nvme0n1 => ['nvme', '[1.00TB]', 'Free', 'Good'],
  vda     => ['virtio', '[21.5GB]', 'Free', 'Unknown'],
  mmcblk0 => ['mmc', '[31.3GB]', 'Free', 'Unknown'],
}, 'the disks, and nothing that is not one (an empty card reader, a DVD drive, a loop device)' or diag explain \%row;
$t->content_like(qr/WDC WD40EFRX-68N32N0/)->content_like(qr/Samsung SSD 980 1TB/, 'the whole model name')
  ->element_exists('a[href="?action=healthmenu&disk=/dev/nvme0n1"]');
# Format is offered where nothing uses the disk.
sub format_buttons { $t->get_ok('/disk')->status_is(200); return join ' ', sort map { $_->attr('href') =~ m{action=format&disk=/dev/(\w+)} } $t->tx->res->dom->find('a.btn[data-post]')->each }
is format_buttons(), 'mmcblk0 nvme0n1 vda', 'Format: not on the system\'s disk nor a mounted pool\'s';
{
  my $mounts = slurp("$r/proc/mounts");
  put("$r/proc/mounts", "/dev/sda2 / btrfs rw 0 0\n/dev/nvme0n1p1 /srv ext4 rw 0 0\n");
  $r->child("sys/block/nvme0n1/nvme0n1p1")->make_path;
  rename "$r/sys/fs/btrfs/$uuid", "$r/sys/fs/away";
  put("$r/sys/class/block/vda/holders/md0", '');
  is format_buttons(), 'mmcblk0 sdb sdc', '...on a pool\'s that is not mounted; not with a partition mounted, or under RAID';
  unlink "$r/sys/class/block/vda/holders/md0";
  rename "$r/sys/fs/away", "$r/sys/fs/btrfs/$uuid";
  $r->child("sys/block/nvme0n1/nvme0n1p1")->remove_tree;
  put("$r/proc/mounts", $mounts);
}
$t->get_ok('/disk?action=healthmenu&disk=/dev/sdb')->status_is(200)->text_is('td' => '0', 'its error counters');
$t->get_ok('/disk?action=healthmenu&disk=/dev/sda2')->status_is(200)->text_is('td' => '0', '...a partition\'s too');
$t->get_ok('/filesystem?action=createfsmenu')->status_is(200);
is_deeply [sort map { $_->attr('value') } $t->tx->res->dom->find('input[name=disks]')->each],
  ['mmcblk0 [31.3GB]', 'nvme0n1 [1.00TB]', 'vda [21.5GB]'], 'the free ones for a new file system';
calls();
$t->post_ok('/filesystem' => form => {action => 'createfs', name => 'fast', raid => 'raid1', disks => ['nvme0n1 [1.00TB]', 'vda [21.5GB]']})
  ->status_is(200)->element_exists('.alert-success');
like calls(), qr{^mkfs\.btrfs -f -L fast -d raid1 -m raid1 /dev/nvme0n1 /dev/vda$}m, '...made on them';
$t->post_ok('/filesystem' => form => {action => 'createfs', name => 'fast2', raid => 'single', disks => ['vda [21.5GB]'], automount => 'on'})
  ->status_is(200);
like calls(), qr{^btrfs quota enable --simple \S+/mnt/fast2$}m, '...and mounted, with quotas from the start';
$t->post_ok('/disk' => form => {action => 'format', disk => '/dev/nvme0n1'})->element_exists('.alert-success');
like calls(), qr{^wipefs --all --force /dev/nvme0n1$}m, 'formatted';

# ---- a mounted file system's options: what is turned off goes off at once
my %set = (action => 'changesettings', fs => 'data', mount => 'read&write', automount => 'on');
$t->post_ok('/filesystem' => form => {%set, compress => 'none'})->status_is(200)->element_exists('.alert-success');
like calls(), qr{^mount -o remount,rw,compress=no,nossd,nodiscard,relatime,noautodefrag \S+/mnt/data$}m, 'all off';
like slurp("$r/etc/fstab"), qr{^LABEL=data /mnt/data btrfs rw,nofail,x-systemd\.before=local-fs\.target,x-systemd\.device-bound=no 0 0$}m, '...and not set at the next start';
$t->post_ok('/filesystem' => form => {%set, compress => 'zstd', ssd => 'on', defrag => 'on'})->element_exists('.alert-success');
like calls(), qr{^mount -o remount,rw,compress=zstd,ssd,discard,noatime,autodefrag \S+/mnt/data$}m, 'all on';
like slurp("$r/etc/fstab"), qr{^LABEL=data /mnt/data btrfs rw,compress=zstd,ssd,discard,noatime,autodefrag,nofail,x-systemd\.before=local-fs\.target,x-systemd\.device-bound=no 0 0$}m, '...at the next start too';
my $fstab = slurp("$r/etc/fstab");
$t->post_ok('/filesystem' => form => {%set, fs => 'ROOT', compress => 'none'})->status_is(200)->element_exists('.alert-danger');
is slurp("$r/etc/fstab"), $fstab, 'the system\'s own: nothing written';
unlike calls(), qr/^mount/m, '...nor mounted';

# ---- what the disks say of themselves (startup/smart-check.pl)
{
  my $sm = $r->child('run/easynas-smart'); $sm->make_path;
  my $kv = sub { join '', map { "$_\n" } @_ };
  put("$sm/sda", $kv->('smart=1', 'state=good', 'passed=1', 'time=1800000000'));
  put("$sm/sdb", $kv->('smart=1', 'state=wearing', 'passed=1', 'reallocated=8', 'pending=2', 'uncorrectable=0', 'model=WDC WD40EFRX',
                       'serial=WD-B', 'test=Short offline: Completed without error', 'test_passed=1', 'testing=', 'test_started=1800000000', 'time=1800000000'));
  put("$sm/sdc", $kv->('smart=1', 'state=good', 'passed=1', 'time=1800000000'));
  $t->get_ok('/disk')->status_is(200)->element_exists('i.fa-hard-drive[style="color:orange"]', 'a wearing disk')
    ->element_count_is('i.fa-hard-drive[style="color:red"]', 0, '...read from what was saved, not asked again');
  $t->get_ok('/disk?action=healthmenu&disk=/dev/sdb')->status_is(200)->element_exists('#smart-state.alert-warning')
    ->text_like('#smart-test' => qr/Short offline: Completed without error/)->element_exists('#smart tr.warning', 'its counts');
  like $t->tx->res->dom->at('#smart')->all_text, qr/Sectors moved away\s*8/, '...that it moved 8';
  $t->get_ok('/filesystem')->text_is('tr.warning .label-warning' => 'Disk wearing', 'its file system says so');
  put("$sm/sdc", $kv->('smart=1', 'state=failing', 'passed=0', 'time=1800000000'));
  $t->get_ok('/filesystem')->text_is('tr.danger .label-danger' => 'Disk failing', 'a failing one: before anything else');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists('#status-health.alert-danger')
    ->text_is('#status-disks tr:nth-child(2) .label-danger' => 'Bad');
  my $h = $t->get_ok('/?action=status&part=health')->status_is(200)->tx->res->json;
  is $h->{state}{level}, 'bad', '...and Home says so first';
  ok +(grep { $_->{title} eq 'data: a disk is failing' } @{ $h->{state}{problems} }, $h->{state}), '...by name';
  is $h->{widgets}{disks}{big}, '1 failing', '...with the Disks widget';
  put("$sm/vda", $kv->('smart=0', 'state=unknown', 'time=1800000000'));
  $t->get_ok('/disk?action=healthmenu&disk=/dev/vda')->status_is(200)->text_like('#smart p' => qr/no SMART/, 'a virtual disk');
  $t->get_ok('/disk?action=healthmenu&disk=/dev/nvme0n1')->status_is(200)->text_like('#smart p' => qr/Not read yet/, 'not read yet');
  $sm->remove_tree;
}

# ---- a disk of a pool that is gone
{
  my ($mounts, $fstab) = map { slurp("$r/$_") } qw(proc/mounts etc/fstab);
  my $sdc = "$r/sys/fs/btrfs/$uuid/devices/sdc";
  put("$tmp/calls.gone", '');
  put("$r/proc/mounts", "/dev/sda2 / btrfs rw 0 0\n");
  $r->child('etc/easynas/checks')->make_path;
  # The NAS started without the pool: the page says so, and offers to mount it.
  $t->get_ok('/filesystem')->status_is(200)->text_is('#missing-data b' => 'data:')->element_count_is('[id^=missing-]', 1, "btrfs's warnings are no file system")
    ->text_is('td .label-danger' => 'Degraded')->element_exists_not('a[href="?action=mount&fs=data"]', 'no plain mount, which can\'t work');
  like $t->tx->res->dom->at('#missing-data a[data-post][href="?action=mount&degraded=1&fs=data"]')->attr('onclick') // '', qr/confirm\('Mount it without/, '...asks first';
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200)
    ->element_exists('#disk-missing a[data-post][href="?action=mount&degraded=1&fs=data"]', 'the Disks tab offers it too')
    ->element_exists_not('a[href*="menu=exchange"][href*="disk=2"]', 'not mounted: nothing to replace it in');
  calls();
  $t->post_ok('/filesystem' => form => {action => 'changesettings', fs => 'data', compress => 'none', mount => 'read&write', automount => 'on'})
    ->element_exists('.alert-danger');
  is slurp("$r/etc/fstab"), $fstab, 'its options stay: it cannot be mounted with others now';
  unlike calls(), qr/^mount/m, '...nor is it tried';
  # (The helper looks whether it is mounted before and after.)
  $t->post_ok('/filesystem' => form => {action => 'mount', fs => 'data', degraded => 1})->status_is(200)->element_exists('.alert-success');
  like calls(), qr{^mount -t btrfs -o rw,compress=zstd,ssd,discard,noatime,autodefrag,degraded LABEL=data \S+/mnt/data$}m, 'mounted without it, with its options';
  ok -e "$r/etc/easynas/checks/$uuid.degraded", '...and noted';

  put("$r/proc/mounts", $mounts);
  put("$r/sys/fs/btrfs/$uuid/devinfo/$_->[0]/missing", "$_->[1]\n") for [1, 0], [2, 1];
  $t->get_ok('/filesystem')->element_exists('#missing-data a[href="?action=settingsmenu&fs=data#tab-disks"]', 'mounted: leads to replacing it')
    ->element_exists_not('#restore-data');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->status_is(200)
    ->element_exists_not('#disk-missing a', 'mounted: not again')
    ->element_exists('tr.danger a[href="?action=display&menu=exchange&disk=2&fs=data"]', 'the missing one can be replaced')
    ->element_exists_not('a[href*="disk=missing"]', '...not left out: RAID 1 needs two');
  $t->get_ok('/filesystem?action=display&menu=exchange&disk=2&fs=data')->status_is(200)->text_is('.form-control-static' => 'The missing disk (no. 2)')
    ->element_exists('input[name=olddisk][value="2"]');
  calls();
  $t->post_ok('/filesystem' => form => {action => 'replacehd', fs => 'data', olddisk => 2, disk => 'vda [21.5GB]'})->element_exists('.alert-success');
  like calls(), qr{^systemd-run .* -- \S+/fs-redundancy replace 2 /dev/vda \S+/mnt/data$}m, 'replaced';
  for my $no ({action => 'Balance'}, {action => 'changeraid', raid => 'raid0', force => 'on'}, {action => 'removehd', disk => '/dev/sdb'}, {action => 'restore'}) {
    calls();
    $t->post_ok('/filesystem' => form => {fs => 'data', %$no})->element_exists('.alert-danger');
    unlike calls(), qr/^systemd-run/m, "not while a disk is missing: $no->{action}";
  }

  # It is back.
  unlink "$tmp/calls.gone";
  put("$r/sys/fs/btrfs/$uuid/devinfo/2/missing", "0\n");
  $t->get_ok('/filesystem')->element_exists_not('#missing-data')->element_exists('#restore-data a[data-post][href="?action=restore&fs=data"]')
    ->text_is('tr.warning .label-warning' => 'Copies missing', 'its health says so, in yellow');
  $t->get_ok('/filesystem?action=settingsmenu&fs=data')->element_exists('#status-health.alert-warning')
    ->element_exists('#status-restore[data-post][href="?action=restore&fs=data"]', '...and its Status tab offers it');
  my $h = $t->get_ok('/?action=status&part=health')->status_is(200)->tx->res->json->{state};
  ok +(grep { ($_->{title} // '') eq 'data: some files have one copy only' && $_->{level} eq 'warn' } @{ $h->{problems} }, $h), '...and Home';
  # At work on it already, between two steps of btrfs: not offered.
  put("$r/run/easynas-redundancy-$uuid", "4711\n");
  $r->child('proc/4711')->make_path;
  $t->get_ok('/filesystem')->element_exists_not('#restore-data', 'it is being done')->element_exists('a[href="?action=progress&fs=data"]')
    ->element_exists_not('a[href="?action=stopop&fs=data"]');
  $t->get_ok('/filesystem?action=progress&fs=data')->status_is(200)->element_exists_not('a[href="?action=stopop&fs=data"]');
  $t->post_ok('/filesystem' => form => {action => 'restore', fs => 'data'})->element_exists('.alert-danger');
  $r->child('proc/4711')->remove_tree;
  $t->get_ok('/filesystem')->element_exists('#restore-data', 'it ended without doing it: offered again');
  unlink "$r/run/easynas-redundancy-$uuid";
  calls();
  $t->post_ok('/filesystem' => form => {action => 'restore', fs => 'data'})->element_exists('.alert-success');
  like calls(), qr{^systemd-run .* -- \S+/fs-redundancy restore \S+/mnt/data$}m, 'its copies restored';
  unlink "$r/etc/easynas/checks/$uuid.degraded";
  $t->get_ok('/filesystem')->element_exists_not('#restore-data')->element_exists_not('#missing-data')
    ->element_exists_not('tr.warning')->content_unlike(qr/Copies missing/, 'restored: no longer');
}

# ---- a cloud backup that failed shows on Home
{
  my $cs = $tmp->child('cloudstate')->make_path;
  local $EasyNAS::Controller::Dashboard::CLOUD_STATE = "$cs";
  put("$cs/job1.status", "result=ok\nstart=1\n");
  my $said = sub { my $s = $t->get_ok('/?action=status&part=health')->status_is(200)->tx->res->json->{state}; grep { ($_->{url} // '') eq '/cloudbackup' && $_->{title} eq 'A cloud backup failed' } @{ $s->{problems} }, $s };
  ok !$said->(), 'cloud backups that went well: nothing on Home';
  put("$cs/job2.status", "result=failed\nstart=1\nerror=x\n");
  put("$cs/job3.log", "result=failed\n");
  is scalar(() = $said->()), 1, 'one that failed: Home says so, with the way there';
}

# ---- Home's Network widget: the connections that carry traffic
{
  my $n = $tmp->child('net')->make_path;
  local $EasyNAS::Controller::Dashboard::NET = "$n";
  my $nic = sub {
    my ($if, %o) = @_;
    put("$n/$if/operstate", ($o{state} // 'up') . "\n");
    put("$n/$if/statistics/rx_bytes", ($o{rx} // 100) . "\n");
    put("$n/$if/statistics/tx_bytes", ($o{tx} // 200) . "\n");
    put("$n/$if/speed", ($o{speed} // -1) . "\n");
    put("$n/$if/device", "\n") if $o{real};
    $n->child("$if/bonding")->make_path if $o{bond};
    put("$n/$if/master", "\n") if $o{port};
  };
  $nic->('lo', real => 1);
  $nic->('eth0', real => 1, rx => 1000, tx => 2000, speed => 1000);
  $nic->('eth1', real => 1, state => 'down');
  $nic->('eth2', real => 1, port => 1);                   # in bond0
  $nic->('bond0', bond => 1, rx => 5, tx => 6);
  $nic->('veth1a2b', rx => 9);                             # a container's cable
  $nic->('br0', rx => 7, tx => 8, state => 'unknown');     # a bridge with a real port
  $n->child('br0/brif')->make_path; put("$n/br0/brif/eth3", "\n"); $nic->('eth3', real => 1, port => 1);
  $nic->('lxcbr0', rx => 3);                               # a bridge of containers only
  $n->child('lxcbr0/brif')->make_path; put("$n/lxcbr0/brif/veth1a2b", "\n");
  my $j = $t->get_ok('/?action=stats')->status_is(200)->tx->res->json;
  is_deeply $j->{net}, { eth0 => {rx => 1000, tx => 2000, speed => 1000}, bond0 => {rx => 5, tx => 6, speed => 0},
                         br0 => {rx => 7, tx => 8, speed => 0} },
    'stats: the connections that are up and carry traffic; not lo, a port in a bond or bridge, a container\'s cable or bridge, or one that is down';
  like $j->{time}, qr/^\d+(\.\d+)?$/, '...and the time, to work out the speeds';
  ok $j->{cpu} && $j->{memory}, '...with CPU and memory as before';
  $t->get_ok('/')->status_is(200)->element_exists('#widget-network', 'Home has the Network widget');
}

# ---- every page the menu and the router know
my %addons = do { package Pages; easynas->import; get_addons() };
my %src;                                              # program => its controller
for my $a (values %addons) {
  my $f = "$root/lib/EasyNAS/Controller/$a->{program}.pm";
  next unless $a->{program} && -e $f;
  $src{$a->{program}} = slurp($f);
}
$src{dashboard} //= slurp("$root/lib/EasyNAS/Controller/dashboard.pm");
for my $a (values %addons) {
  ok $src{$a->{program}}, "the $a->{name} page exists" if $a->{enable} ne 'false' && $a->{program} ne '';
}

# What is typed in a field that comes empty.
my %TYPED = (name => 'new1', newfs => 'new1', group => 'team', desc => 'x', password1 => 'a-Pass1', password2 => 'a-Pass1',
  current => 'old', target => 'iqn.2026-07.org.easynas:new1', size => 1, acl => '', client => 'ap2', ip => '10.0.0.9',
  secret => 'abc', dbname => 'db1', user_name => 'new1', fs_name => 'new1', vol_name => 'new1', share_name => 'new1');
my (%seen, @todo, %other);       # %other: the pages another part starts at
my %skip = map { $_ => 1 } qw(logout);
sub want { my ($how, $url, $form, $from) = @_;
  return if $how eq 'GET' && $other{$url};
  my $key = join ' ', $how, $url, map { "$_=" . (ref $form->{$_} ? "@{$form->{$_}}" : $form->{$_}) } sort keys %$form;
  push @todo, [$how, $url, $form, $from] unless $seen{$key}++;
}
my ($part, $parts) = ($ENV{PAGES_PART} // '') =~ m{^(\d+)/(\d+)$} ? ($1, $2) : (1, 1);
{
  my $i = 0;
  for my $url ('/', map { "/$_" } sort grep { $_ ne 'dashboard' } keys %src) {
    if ($i++ % $parts == $part - 1) { want('GET', $url, {}, 'start') } else { $other{$url} = 1 }
  }
}

# Everything on a page: its links, its data-post links and its forms.
sub collect { my ($at, $dom) = @_;
  my $base = Mojo::URL->new($at)->query('');
  for my $e ($dom->find('a[href]')->each) {
    my $href = $e->attr('href');
    next if $href =~ /^(?:#|javascript:|mailto:|https?:)/;
    my $u = Mojo::URL->new($href)->to_abs(Mojo::URL->new("http://x$base"));
    my ($page) = $u->path->to_string =~ m{^/([^/]*)$} or next;
    next if $skip{$page};
    my %q = %{$u->query->to_hash};
    if (exists $e->attr->{'data-post'}) { want('POST', "/$page", \%q, $at) }
    else { want('GET', "/$page" . (%q ? '?' . $u->query : ''), {}, $at) }
  }
  for my $f ($dom->find('form')->each) {
    my $u = Mojo::URL->new($f->attr('action') // '')->to_abs(Mojo::URL->new("http://x$base"));
    my $page = $u->path->to_string;
    next if $skip{substr $page, 1};
    my %in;
    for my $i ($f->find('input, select, textarea')->each) {
      my $n = $i->attr('name') // next;
      my $type = $i->tag eq 'input' ? lc($i->attr('type') // 'text') : $i->tag;
      next if exists $i->attr->{disabled} || $type =~ /^(?:submit|button|file|image|reset)$/;
      next if $type =~ /^(?:radio|checkbox)$/ && !exists $i->attr->{checked};
      my $v;
      if ($type eq 'select')      { my $o = $i->at('option[selected]') // $i->at('option') // next; $v = $o->attr('value') // $o->all_text }
      elsif ($type eq 'textarea') { $v = $i->all_text }
      else                        { $v = $i->attr('value') // ($type eq 'checkbox' ? 'on' : '') }
      $v = $TYPED{$n} if $v eq '' && defined $TYPED{$n};
      $in{$n} = $v;
    }
    # The form once more with every box ticked.
    my %all = %in;
    $all{$_->attr('name')} = $_->attr('value') // 'on' for $f->find('input[type=checkbox][name]')->each;
    my @submit = grep { defined $_->attr('name') } $f->find('input[type=submit], button[name]')->each;
    want('POST', $page, {%in, $_->attr('name') => $_->attr('value') // ''}, $at) for @submit;
    unless (@submit) { want('POST', $page, \%in, $at); want('POST', $page, \%all, $at) }
  }
}

# Some pages' lists, so a test appliance that shows nothing is noticed.
my %SHOWS = ('/' => qr/widget-storage/, '/filesystem' => qr/fs=data/, '/folders' => qr/vol=music/, '/samba' => qr/share=music/,
  '/nfs' => qr/vol=music/, '/rsyncd' => qr/share=m\b/, '/radius' => qr/client=ap/, '/iscsi' => qr/iqn\.2026/,
  '/users' => qr/alice/, '/groups' => qr/staff/, '/network' => qr/eth0/, '/disk' => qr/sdb/);
# A service's own account is no person: systemd's for the DLNA add-on's run
# (DynamicUser, uid 63120) was on the Users page (2.1.99).
for my $page ('/users', '/groups', '/folders?action=newmenu') {
  $t->get_ok($page)->status_is(200);
  unlike $t->tx->res->body, qr/easynas-minidlna/, "$page: not systemd's account for a service";
}
# DLNA and TFTP say so when they can't read what they are to show.
{
  my $acl = "$tmp/calls.acl";
  my $had = -e $acl ? do { open(my $f, '<', $acl); local $/; <$f> } : undef;
  put($acl, 'u::rwx,g::---,o::---,m::rwx,u:1000:rwx');
  $t->get_ok('/dlna')->text_like('#dlna-unreadable b', qr{data/music}, 'DLNA: a folder only alice can open');
  $t->get_ok('/tftp')->element_exists('#tftp-unreadable', 'TFTP: likewise');
  put($acl, 'u::rwx,g::---,o::r-x');
  $t->get_ok('/dlna')->element_exists_not('#dlna-unreadable', '...one anyone can: nothing to say');
  $t->get_ok('/tftp')->element_exists_not('#tftp-unreadable');
  my $users = getgrnam('users');
  if (defined $users) {
    put($acl, "u::rwx,g::---,o::---,m::rwx,g:$users:r-x");
    $t->get_ok('/dlna')->element_exists_not('#dlna-unreadable', '...one all the users can: likewise');
    $t->get_ok('/tftp')->element_exists_not('#tftp-unreadable');
  }
  defined $had ? put($acl, $had) : unlink $acl;
}
my $n = 0;
while (my $w = shift @todo) {
  my ($how, $url, $form, $from) = @$w;
  last if ++$n > 1500;
  my $u = Mojo::URL->new($url);
  my ($page) = $u->path->to_string =~ m{^/(.*)$};
  $page = 'dashboard' if $page eq '';
  my $action = $how eq 'POST' ? $form->{action} : $u->query->param('action');
  my $what = "$how $url" . ($how eq 'POST' ? ' ' . join('&', map { "$_=$form->{$_}" } sort keys %$form) : '') . " (on $from)";
  # What it asks for is something that page does.
  ok(($src{$page} // '') ne '' || $page eq 'language', "there is a page for $what") or next;
  like($src{$page}, qr/["'(|]\Q$action\E["')|]/, "the page knows the action of $what") if defined $action && $action ne '' && $page ne 'language';
  @warned = ();
  unlink "$tmp/said";
  my $tx = $how eq 'POST' ? $t->ua->post($url => form => $form) : $t->ua->get($url);
  my $code = $tx->res->code // 0;
  ok $code == 200 || $code == 302, "$code: $what" or diag substr(join(' ', $tx->res->dom->all_text // ''), 0, 600);
  unlike slurp("$tmp/said"), qr/usage:|unknown |is not a file EasyNAS|not one EasyNAS (?:sets|manages)/, 'the root helper knows what it was asked';
  diag "$what: $_" for $ENV{PAGES_WARN} ? @warned : ();
  next unless ($tx->res->headers->content_type // '') =~ /html/ && $code == 200;
  like $tx->res->body, $SHOWS{$url}, '...with what there is' if $how eq 'GET' && $SHOWS{$url};
  unlike $tx->res->body, qr/confirm\((?:''|"")\)/, '...and asks its questions in words' if $tx->res->body =~ /confirm\(/;
  collect($url, $tx->res->dom);
}
cmp_ok $n, '>', 60 / $parts, "tried $n things";

done_testing;
