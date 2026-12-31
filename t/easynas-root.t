#!/usr/bin/perl
# Tests for startup/easynas-root, the root helper the web interface reaches
# through sudo: it only controls the units EasyNAS manages, with the actions
# it knows, and refuses everything else. systemctl is a fake that records
# what it was asked.
#
# Run: prove -v t/easynas-root.t      (core Perl only)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;

my $helper = "$FindBin::Bin/../startup/easynas-root";
my $d = tempdir(CLEANUP => 1);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; my $s = <$fh>; close $fh; $s }

mkdir "$d/addons";
put("$d/addons/samba.easynas", "<addon>\n <name>samba</name>\n <service>smb.service</service>\n</addon>\n");
put("$d/addons/network.easynas", "<addon>\n <service>NetworkManager</service>\n</addon>\n");
put("$d/addons/empty.easynas", "<addon>\n <service></service>\n</addon>\n");
put("$d/addons/notes.txt", "<service>evil.service</service>\n");
put("$d/systemctl", "#!/bin/sh\necho \"\$*\" >> $d/calls\n[ -e $d/fail ] && exit 3\nexit 0\n");
chmod 0755, "$d/systemctl";
$ENV{EASYNAS_ADDONS_DIR} = "$d/addons";
$ENV{EASYNAS_SYSTEMCTL}  = "$d/systemctl";

# stdin is empty, as from sudo with nothing piped in.
sub run {
  unlink "$d/calls";
  open(my $in, '<&', \*STDIN) or die $!; open(STDIN, '<', '/dev/null') or die $!;
  system($^X, $helper, @_);
  my $rc = $? >> 8;
  open(STDIN, '<&', $in) or die $!;
  return ($rc, slurp("$d/calls"));
}

my ($rc, $calls) = run(qw(service start smb.service));
is $rc, 0, 'an add-on\'s service starts';
is $calls, "start smb.service\n", '...through systemctl';
($rc, $calls) = run(qw(service enable smb));
is $calls, "enable smb.service\n", '"smb" is smb.service';
($rc, $calls) = run(qw(service restart NetworkManager));
is $calls, "restart NetworkManager.service\n", 'declared without the suffix';
($rc, $calls) = run(qw(service stop nmb.service));
is $calls, "stop nmb.service\n", 'a unit the core manages';
($rc, $calls) = run(qw(service restart-later easynas.service));
is $calls, "--no-block restart easynas.service\n", 'restart-later: queued, returns at once';

put("$d/fail", '');
($rc) = run(qw(service start smb.service));
is $rc, 3, 'systemctl failing: its status';
unlink "$d/fail";

for my $bad (['service', 'start', 'sshd.service'], ['service', 'start', 'evil.service'],
             ['service', 'start', '.service'], ['service', 'start', 'smb.service;reboot'],
             ['service', 'start', '-H'], ['service', 'mask', 'smb.service'],
             ['service', 'start'], ['service', 'start', 'smb.service', 'nmb.service'],
             ['service'], ['tee', '/etc/shadow'], []) {
  ($rc, $calls) = run(@$bad);
  is $rc, 2, "refused: @$bad";
  is $calls, '', '...nothing run';
}

# ===================== file =====================
# The managed files under a scratch root (EASYNAS_ROOT_PREFIX).
my $r = "$d/root";
mkdir $_ for $r, map { "$r$_" } qw(/etc /etc/samba /etc/easynas /etc/easynas/rsyncd /etc/easynas/raddb /run /mnt /mnt/data /mnt/data/vol /outside);
$ENV{EASYNAS_ROOT_PREFIX} = $r;

# run the helper with $in on stdin; (exit status, stderr)
sub feed {
  my ($in, @args) = @_;
  open(my $p, '|-', "$^X $helper @args 2>$d/err") or die $!;
  print $p $in;
  close $p;
  return ($? >> 8, slurp("$d/err"));
}
sub ls_tmp { opendir(my $dh, $_[0]) or return (); return grep { /easynas-root\.\d+$/ } readdir $dh }

my $smb = "$r/etc/samba/smb.conf";
put($smb, "[global]\n   workgroup = WORKGROUP\n   log level = 1\n");
chmod 0640, $smb;
my $share = "#### music ####\n[music]\npath = /mnt/data/vol\nbrowsable = yes\nguest ok = no\nread only = no\n"
          . "force group = daemon\nvalid users = \@daemon\nwrite list = \@daemon\nvfs object = recycle\n"
          . "recycle:repository = recycle\nrecycle:touch = Yes\nrecycle:keeptree = Yes\nrecycle:exclude_dir = recycle\ncomment = music\n";
my ($err);
($rc, $err) = feed($share, qw(file append /etc/samba/smb.conf));
is $rc, 0, 'smb.conf: a share section as samba.pm writes it' or diag $err;
is slurp($smb), "[global]\n   workgroup = WORKGROUP\n   log level = 1\n$share", '...appended after what was there';
is sprintf('%o', (stat $smb)[2] & 07777), '640', '...the file keeps its mode';
is_deeply [ls_tmp("$r/etc/samba")], [], '...no temporary file left';
my $pv = "#### docs ####\n[docs]\npath = /mnt/data/docs\nbrowsable = yes\nguest ok = no\nread only = no\n"
       . "vfs objects = shadow_copy2 recycle\nshadow:snapdir = /mnt/data/.easynas-snapshots/docs\nshadow:mountpoint = /mnt/data/docs\n"
       . "dfree command = /easynas/startup/samba-dfree\nrecycle:repository = recycle\ncomment = docs\n";
($rc, $err) = feed($pv, qw(file append /etc/samba/smb.conf));
is $rc, 0, '...and one with Previous Versions and its size' or diag $err;
($rc, $err) = feed("#### macs ####\n[macs]\npath = /mnt/data/macs\nvfs objects = catia fruit streams_xattr shadow_copy2\n"
                 . "fruit:time machine = yes\ncomment = macs\n", qw(file append /etc/samba/smb.conf));
is $rc, 0, '...and a Time Machine share' or diag $err;
# A plain share put back from the marker of a volume shared before 2.3.0 does
# not say who may connect: the NAS's users only, not the whole domain.
like slurp($smb), qr/^\[docs\]\n(?:(?!####).*\n)*valid users = \@users\ncomment = docs\n/m, 'a plain share that does not say who may connect is for the NAS\'s users';
like slurp($smb), qr/^\[macs\]\n(?:(?!####).*\n)*valid users = \@users\ncomment = macs\n/m, '...each of them';
is scalar(() = slurp($smb) =~ /^valid users = \@daemon$/mg), 1, '...a share with a group of its own keeps it';
($rc, $err) = feed("#### open ####\n[open]\npath = /mnt/data/open\nguest ok = yes\nforce user = nobody\ncomment = open\n", qw(file append /etc/samba/smb.conf));
is $rc, 0, '...and a guest share' or diag $err;
like slurp($smb), qr/^guest ok = yes\nforce user = nobody\ncomment = open\n\z/m, '...stays open to guests';

($rc, $calls) = run(qw(file read /etc/samba/smb.conf));
is $rc, 0, 'file read';
my $before = slurp($smb);
($rc, $err) = feed("[global]\n   workgroup = WORKGROUP\n   log level = 1\n", qw(file write /etc/samba/smb.conf));
is $rc, 0, 'a write that drops a share' or diag $err;
is slurp($smb), "[global]\n   workgroup = WORKGROUP\n   log level = 1\n", '...the lines already there may stay';

for my $bad ("root preexec = /bin/sh -c id", "[x]\npath = /etc", "force user = root", "force group = root",
             "valid users = root", "[global]", "[homes]", "include = /tmp/x.conf", "path = /mnt/../etc",
             "add user script = /bin/sh", "log file = /etc/cron.d/x", "vfs objects = recycle full_audit",
             "vfs objects = shadow_copy2 full_audit", "shadow:snapdir = /etc", "shadow:snapdir = /mnt/data/vol",
             "shadow:snapdir = /mnt/data/.easynas-snapshots/../../etc", "shadow:mountpoint = /", "shadow:format = %S",
             "dfree command = /bin/sh", "dfree command = /easynas/startup/samba-dfree; id",
             "vfs objects = fruit", "vfs objects = catia fruit streams_xattr full_audit", "fruit:time machine = maybe",
             "fruit:time machine max size = 1T", "fruit:model = x",
             "comment = a\x00b") {
  my $was = slurp($smb);
  ($rc, $err) = feed("$bad\n", qw(file append /etc/samba/smb.conf));
  is $rc, 2, "smb.conf refuses: $bad";
  is slurp($smb), $was, '...and stays as it was';
}
put($smb, $before);
($rc, $err) = feed("$before\n[global]\n", qw(file write /etc/samba/smb.conf));
is $rc, 2, 'a line that is there once may not be added again';

my $ex = "$r/etc/exports";
($rc, $err) = feed("/mnt/data/vol *(rw,sync,no_subtree_check)\n", qw(file append /etc/exports));
is $rc, 0, 'exports: a share as nfs.pm writes it' or diag $err;
is slurp($ex), "/mnt/data/vol *(rw,sync,no_subtree_check)\n", '...the file is made';
is sprintf('%o', (stat $ex)[2] & 07777), '644', '...0644';
for my $bad ("/mnt/data/vol *(rw,sync,no_subtree_check,no_root_squash)", "/ *(rw,sync,no_subtree_check)",
             "/mnt *(rw,sync,no_subtree_check)", "/mnt/data/vol 10.0.0.1(rw,sync,no_subtree_check)",
             "/etc *(ro,sync,no_subtree_check)") {
  ($rc) = feed("$bad\n", qw(file append /etc/exports));
  is $rc, 2, "exports refuses: $bad";
}

($rc, $err) = feed("#### bk ####\n[bk]\npath = /mnt/data/vol\nread only = yes\ncomment = bk\n",
                   qw(file append /etc/easynas/rsyncd/rsyncd.conf));
is $rc, 0, 'rsyncd.conf: a module as rsyncd.pm writes it' or diag $err;
($rc, $err) = feed("#### pw ####\n[pw]\npath = /mnt/data/vol\nread only = no\nauth users = pw\nsecrets file = /etc/easynas/rsyncd/rsyncd.secrets\ncomment = pw\n",
                   qw(file append /etc/easynas/rsyncd/rsyncd.conf));
is $rc, 0, '...one with a password' or diag $err;
SKIP: { my @p; while (my @u = getpwent) { @p = @u if $u[2] >= 1000 && $u[2] <= 60000 && $u[0] =~ /^[A-Za-z_][A-Za-z0-9_.-]{0,31}$/ && $u[0] ne 'easynas' } endpwent;
  skip 'no NAS-range account here', 1 unless @p;
  is +(feed("uid = $p[0]\ngid = *\n", qw(file append /etc/easynas/rsyncd/rsyncd.conf)))[0], 0, '...and a NAS user\'s access'; }
{
  my $f = "$r/etc/easynas/rsyncd/rsyncd.secrets";
  unlink $f;
  is +(feed("pass w0rd:#\n", qw(rsyncd password pw)))[0], 0, 'the password of a share';
  is +(feed("other\n", qw(rsyncd password pw2)))[0], 0;
  is slurp($f), "pw:pass w0rd:#\npw2:other\n", '...kept as rsync reads it';
  is sprintf('%o', (stat $f)[2] & 07777), '600', '...for root alone';
  chmod 0644, $f;
  is +(feed("new\n", qw(rsyncd password pw)))[0], 0;
  is slurp($f), "pw2:other\npw:new\n", 'another one in its place';
  is sprintf('%o', (stat $f)[2] & 07777), '600', '...private again';
  is +(feed('', qw(rsyncd no-password pw)))[0], 0;
  is slurp($f), "pw2:other\n", 'taken away, that one only';
  is +(feed("x\n", @$_))[0], 2, "refused: @$_" for [qw(rsyncd password a:b)], [qw(rsyncd password)], [qw(rsyncd read pw)], [qw(rsyncd password pw pw2)];
  is +(feed("\n", qw(rsyncd password pw)))[0], 2, 'refused: an empty password';
  unlink $f;
}
for my $bad ("uid = daemon", "uid = 0", "uid = nosuchuser", "gid = root", "auth users = *", "auth users = a b", "secrets file = /etc/shadow",
             "pre-xfer exec = /bin/sh", "uid = root", "path = /", "[global]", "post-xfer exec = /x") {
  ($rc) = feed("$bad\n", qw(file append /etc/easynas/rsyncd/rsyncd.conf));
  is $rc, 2, "rsyncd.conf refuses: $bad";
}

($rc, $err) = feed("#### sw ####\nclient sw {\nipaddr = 10.0.0.9\nsecret = s3cr!t\n}\n",
                   qw(file append /etc/easynas/raddb/clients.conf));
is $rc, 0, 'clients.conf: a client as radius.pm writes it' or diag $err;
for my $bad ("secret = `id`", "\$INCLUDE /etc/shadow", "secret = \${x}", "shortname = x", "client a {\nsecret = \"x\"") {
  ($rc) = feed("$bad\n", qw(file append /etc/easynas/raddb/clients.conf));
  is $rc, 2, "clients.conf refuses: $bad";
}

put("$r/etc/easynas/minidlna", "media_dir=/mnt\nport=8200\nuser=minidlna\n");
($rc, $err) = feed("media_dir=/mnt/data/vol\nport=8201\nuser=minidlna\nfriendly_name=EasyNAS\n", qw(file write /etc/easynas/minidlna));
is $rc, 0, 'minidlna: the settings dlna.pm changes; the user line already there may stay' or diag $err;
for my $bad ("user=root", "db_dir=/etc", "media_dir=/etc") {
  ($rc) = feed("$bad\n", qw(file append /etc/easynas/minidlna));
  is $rc, 2, "minidlna refuses: $bad";
}

($rc, $err) = feed("############ EasyNAS TFTP Config File ###########\nTFTP_USER=nobody\nTFTP_OPTIONS=\nTFTP_DIRECTORY=/mnt/data/vol \n",
                   qw(file write /etc/easynas/tftp));
is $rc, 0, 'tftp: as tftp.pm writes it' or diag $err;
for my $bad ("TFTP_OPTIONS=-c", "TFTP_USER=nosuchuser42", "TFTP_DIRECTORY=/", "TFTP_ADDRESS=0.0.0.0:69") {
  ($rc) = feed("$bad\n", qw(file append /etc/easynas/tftp));
  is $rc, 2, "tftp refuses: $bad";
}

# Whose files and directories (older releases gave /etc/easynas to easynas)
{
  my $tf = "$r/etc/easynas/tftp";
  my $good = "TFTP_USER=nobody\nTFTP_OPTIONS=\nTFTP_DIRECTORY=/mnt/data/vol \n";
  put($tf, "TFTP_OPTIONS=-c\n");            # a line the helper wouldn't write
  ($rc) = feed("TFTP_OPTIONS=-c\n", qw(file write /etc/easynas/tftp));
  is $rc, 0, 'lines already in a file only root can change may stay';
  chmod 0664, $tf;
  ($rc) = feed("TFTP_OPTIONS=-c\n", qw(file write /etc/easynas/tftp));
  is $rc, 2, '...not in a file others could have changed';
  ($rc, $err) = feed($good, qw(file write /etc/easynas/tftp));
  is $rc, 0, '...which can be rewritten with lines that pass' or diag $err;
  is sprintf('%o', (stat $tf)[2] & 07777), '644', '...and is then writable only by root';

  chmod 0775, "$r/etc/easynas";
  ($rc) = feed($good, qw(file write /etc/easynas/tftp));
  is $rc, 2, 'a directory on the way others can write to is refused';
  ($rc) = run(qw(file read /etc/easynas/tftp));
  is $rc, 2, '...for a read too';
  chmod 01775, "$r/etc/easynas";
  ($rc, $err) = feed($good, qw(file write /etc/easynas/tftp));
  is $rc, 0, '...unless it is sticky (/etc/easynas: root:easynas 1775)' or diag $err;
  chmod 0755, "$r/etc/easynas";

  rename "$r/etc/easynas/raddb", "$r/outside/raddb";
  symlink "$r/outside/raddb", "$r/etc/easynas/raddb";
  my $was = -e "$r/outside/raddb/clients.conf" ? slurp("$r/outside/raddb/clients.conf") : undef;
  ($rc) = feed("client a {\n", qw(file append /etc/easynas/raddb/clients.conf));
  is $rc, 2, 'a directory on the way that is a link is refused';
  is((-e "$r/outside/raddb/clients.conf" ? slurp("$r/outside/raddb/clients.conf") : undef), $was,
     '...nothing written through it');
  unlink "$r/etc/easynas/raddb"; rename "$r/outside/raddb", "$r/etc/easynas/raddb";
}

put("$r/outside/x", "secret\n");
symlink("$r/outside/x", "$r/etc/exports.lnk");
unlink $ex; symlink("$r/outside/x", $ex);
($rc) = run(qw(file read /etc/exports));
is $rc, 2, 'a link is refused (read)';
($rc) = feed("/mnt/data/vol *(rw,sync,no_subtree_check)\n", qw(file append /etc/exports));
is $rc, 2, '...and written through';
is slurp("$r/outside/x"), "secret\n", '...its target untouched';
unlink $ex;

($rc, $calls) = run(qw(file read /etc/exports));
is $rc, 0, 'a file not there yet reads as empty';
for my $bad (['file', 'read', '/etc/shadow'], ['file', 'write', '/etc/sudoers'], ['file', 'read', '/etc/samba/../shadow'],
             ['file', 'chmod', '/etc/exports'], ['file', 'read'], ['file', 'read', '/etc/exports', 'x']) {
  ($rc) = feed('', @$bad);
  is $rc, 2, "refused: @$bad";
}

# ===================== share-marker =====================
SKIP: {
  skip 'share markers open the directory through /proc/self/fd (Linux)', 12 unless -d '/proc/self/fd';
  ($rc, $err) = feed("#### music ####\n", qw(share-marker write /mnt/data/vol smb));
  is $rc, 0, 'a share marker is written' or diag $err;
  is slurp("$r/mnt/data/vol/.easynas/smb.share"), "#### music ####\n", '...inside the volume';
  is `$^X $helper share-marker read /mnt/data/vol smb`, "#### music ####\n", '...read back';
  is `$^X $helper share-marker read /mnt/data/vol nfs`, '', '...none of another kind';
  symlink("$r/etc/exports", "$r/mnt/data/vol/.easynas/rsyncd.share");
  is `$^X $helper share-marker read /mnt/data/vol rsyncd`, '', '...and never through a link';
  unlink "$r/mnt/data/vol/.easynas/rsyncd.share";
  ($rc) = feed('', qw(share-marker remove /mnt/data/vol smb));
  ok !-e "$r/mnt/data/vol/.easynas/smb.share", '...and removed';
  ($rc) = feed('', qw(share-marker remove /mnt/data/vol nfs));
  is $rc, 0, 'removing one that is not there is fine';

  # a user of the volume swaps .easynas for a link elsewhere
  rmdir "$r/mnt/data/vol/.easynas";
  symlink("$r/outside", "$r/mnt/data/vol/.easynas");
  ($rc) = feed("x\n", qw(share-marker write /mnt/data/vol smb));
  is $rc, 2, '.easynas as a link: refused';
  ok !-e "$r/outside/smb.share", '...nothing written where it points';
  unlink "$r/mnt/data/vol/.easynas";
  for my $bad (['/mnt/data/../etc', 'smb'], ['/etc/x/y', 'smb'], ['/mnt/data/vol', 'cron']) {
    ($rc) = feed("x\n", 'share-marker', 'write', @$bad);
    is $rc, 2, "refused: share-marker write @$bad";
  }
}

# ===================== hostname =====================
put("$d/hostname", "#!/bin/sh\necho \"\$*\" >> $d/calls\n");
chmod 0755, "$d/hostname";
$ENV{EASYNAS_HOSTNAME_CMD} = "$d/hostname";
($rc, $calls) = run(qw(hostname nas-1.example));
is $rc, 0, 'hostname';
is $calls, "nas-1.example\n", '...set on the running system';
is slurp("$r/etc/hostname"), "nas-1.example\n", '...in /etc/hostname';
like slurp("$r/etc/hosts"), qr/^127\.0\.0\.1  localhost nas-1\.example$/m, '...and /etc/hosts';
for my $bad ('nas;reboot', '-n', 'a..b', 'x' x 64, 'nas name', '') {
  ($rc, $calls) = run('hostname', $bad);
  is $rc, 2, "refused host name: '$bad'";
  is $calls, '', '...nothing run';
}
# ===================== storage =====================
# Fake programs: each records "<name> <args>"; btrfs `filesystem show <x>`
# prints $d/show/<x> (or $d/show/ALL), and fails when there is none.
mkdir "$d/bin"; mkdir "$d/show";
for my $p (qw(mkfs.btrfs wipefs mount umount smartctl du systemd-run fs-check)) {
  put("$d/bin/$p", "#!/bin/sh\necho \"$p \$*\" >> $d/calls\n");
  chmod 0755, "$d/bin/$p";
}
put("$d/bin/btrfs", <<"SH");
#!/bin/sh
echo "btrfs \$*" >> $d/calls
if [ "\$1 \$2" = "filesystem show" ]; then
  f="$d/show/\${3:-ALL}"
  [ -f "\$f" ] && cat "\$f" && exit 0
  exit 1
fi
[ "\$1 \$2" = "device usage" ] && { cat "$d/usage" 2>/dev/null; exit 0; }
# (the quotas: $d/qgroups, or quotas are off)
if [ "\$1 \$2" = "qgroup show" ]; then
  [ -f "$d/qgroups" ] && cat "$d/qgroups" && exit 0
  echo "ERROR: can't list qgroups: quotas not enabled" >&2
  exit 1
fi
# (snapshots of volumes are made and deleted as directories)
case "\$1 \$2 \$*" in
  "subvolume snapshot "*/.easynas-snapshots/*) [ -e "$d/fail-snapshot" ] && exit 1; for a; do :; done; mkdir "\$a" ;;
  "subvolume delete "*/.easynas-snapshots/*) rmdir "\$3" ;;
  "subvolume delete "*/.easynas-rollback-*) rm -rf "\$3" ;;
esac
# (iSCSI's own volume is made as a directory)
if [ "\$1 \$2" = "subvolume create" ]; then
  [ -e "$d/fail-btrfs" ] && exit 1
  case "\$3" in */iscsi|*/iscsi-[2-5]) mkdir "\$3" ;; esac
fi
exit 0
SH
chmod 0755, "$d/bin/btrfs";
$ENV{EASYNAS_BIN_DIR} = "$d/bin";

my $act = '11111111-2222-3333-4444-555555555555';
my $old = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
mkdir $_ for map { "$r$_" } qw(/sys /sys/class /sys/class/block /sys/fs /sys/fs/btrfs /proc /mnt/old);
mkdir "$r/sys/class/block/$_" for qw(sda sda/sda1 sda1 sdb sdc sdd sdd/holders sdd/holders/md0 sde sdf);
mkdir $_ for "$r/sys/fs/btrfs/$act", "$r/sys/fs/btrfs/$act/devices", "$r/sys/fs/btrfs/$act/devices/sde";
put("$r/proc/mounts", "/dev/sda1 / btrfs rw 0 0\n/dev/sdc $r/mnt/data btrfs rw 0 0\nproc /proc proc rw 0 0\n");
put("$r/proc/swaps", "Filename Type Size Used Priority\n");
put("$d/show/pool2", "Label: 'pool2'  uuid: 99999999-2222-3333-4444-555555555555\n");
put("$d/show/$old", "Label: 'old'  uuid: $old\n\tTotal devices 2 FS bytes used 1G\n"
                  . "\tdevid    1 size 1.00GiB used 0 path /dev/sdb\n\tdevid    2 size 1.00GiB used 0 path /dev/sdf\n");
put("$d/show/old", slurp("$d/show/$old"));
put("$d/show/$act", "Label: 'busy'  uuid: $act\n\tdevid    1 size 1G used 0 path /dev/sde\n");
my $root_uuid = 'cccccccc-2222-3333-4444-555555555555';
put("$d/show/$root_uuid", "Label: 'ROOT'  uuid: $root_uuid\n\tdevid    1 size 1G used 0 path /dev/sdb\n");

($rc, $calls) = run(qw(fs mkfs pool raid1 /dev/sdb /dev/sdf));
is $rc, 0, 'mkfs on two free disks';
like $calls, qr{^wipefs --all --force /dev/sdb\nwipefs --all --force /dev/sdf\nmkfs\.btrfs -f -L pool -d raid1 -m raid1 /dev/sdb /dev/sdf$}m, '...wiped first, and as the page asked';
mkdir "$r/sys/class/block/sdg";
($rc, $calls) = run(qw(fs mkfs pool raid5 /dev/sdb /dev/sdf /dev/sdg));
like $calls, qr{^mkfs\.btrfs -f -L pool -d raid5 -m raid1 /dev/sdb /dev/sdf /dev/sdg$}m, '...RAID 5 with its metadata in RAID 1';
($rc, $calls) = run(qw(fs mkfs pool raid6 /dev/sdb /dev/sdf /dev/sdg));
is $rc, 2, '...RAID 6 needs four';
rmdir "$r/sys/class/block/sdg";
for my $bad ([qw(pool single /dev/sda)], [qw(pool single /dev/sdc)], [qw(pool single /dev/sdd)],
             [qw(pool single /dev/sde)], [qw(pool raid1 /dev/sdb)], [qw(ROOT single /dev/sdb)],
             [qw(pool raid7 /dev/sdb)], ['po;ol', 'single', '/dev/sdb'], [qw(pool raid1 /dev/sdb /dev/sdb)],
             [qw(pool single /dev/nosuch)], [qw(pool single /dev/sdb;reboot)], [qw(pool2 single /dev/sdb)],
             [qw(pool single)]) {
  ($rc, $calls) = run('fs', 'mkfs', @$bad);
  is $rc, 2, "mkfs refused: @$bad";
  unlike $calls, qr/^(?:mkfs|wipefs)/m, '...no mkfs, nothing wiped';
}

mkdir $_ for "$r/etc/easynas", "$r/etc/easynas/checks";
put("$r/etc/easynas/checks/$_", '') for "$old.every", "$old.last", "$act.last";
($rc, $calls) = run('fs', 'wipe', $old);
is $rc, 0, 'wipe a file system that is not mounted';
like $calls, qr{^wipefs -f -o 0x10040 /dev/sdb\nwipefs -f -o 0x10040 /dev/sdf$}m, '...every member';
is_deeply [map { s{.*/}{}r } glob("$r/etc/easynas/checks/*")], ["$act.last"], '...and its checks are forgotten, not another one\'s';
for my $bad ($act, $root_uuid, 'nosuchuuid', '99999999-0000-0000-0000-000000000000') {
  ($rc, $calls) = run('fs', 'wipe', $bad);
  is $rc, 2, "wipe refused: $bad";
  unlike $calls, qr/^wipefs/m, '...nothing wiped';
}

($rc, $calls) = run(qw(fs label old new));
is $rc, 0, 'rename a file system';
like $calls, qr{^btrfs filesystem label /dev/sdb new$}m, '...its label';
ok -d "$r/mnt/new" && !-e "$r/mnt/old", '...and its directory';
{
  # Its name where it is written down, and only its.
  my %conf = (
    'fstab' => ["LABEL=old /mnt/old btrfs rw 0 0\nLABEL=old2 /mnt/old2 btrfs rw 0 0\n/mnt/old/media/lxc /var/lib/lxc none bind,x-systemd.requires-mounts-for=/mnt/old,nofail 0 0 # easynas-lxc-storage\n",
                "LABEL=new /mnt/new btrfs rw 0 0\nLABEL=old2 /mnt/old2 btrfs rw 0 0\n/mnt/new/media/lxc /var/lib/lxc none bind,x-systemd.requires-mounts-for=/mnt/new,nofail 0 0 # easynas-lxc-storage\n"],
    'samba/smb.conf' => ["[old]\n path = /mnt/old/old\n[b]\n path = /mnt/old2/old\n[c]\n path = /srv/mnt/old/x\n", "[old]\n path = /mnt/new/old\n[b]\n path = /mnt/old2/old\n[c]\n path = /srv/mnt/old/x\n"],
    'exports' => ["/mnt/old/docs *(rw)\n", "/mnt/new/docs *(rw)\n"],
    'easynas/minidlna' => ["media_dir=V,/mnt/old\n", "media_dir=V,/mnt/new\n"],
    'easynas/jellyfin.conf' => ["volume=old/jellyfin\nmedia=old/films\nmedia=older/films\n", "volume=new/jellyfin\nmedia=new/films\nmedia=older/films\n"],
    'easynas/cloudbackup/jobs/job1.conf' => ["volume=old/docs\npath=EasyNAS/nas/old/docs\n", "volume=new/docs\npath=EasyNAS/nas/old/docs\n"],
    'easynas/antivirus/settings' => ["all=0\nfolders=x/old,old/docs,old2/a,old/b\n", "all=0\nfolders=x/old,new/docs,old2/a,new/b\n"],
    'easynas/download.conf' => ["volume=old/dl\n", "volume=old/dl\n"],
  );
  my %was;
  for my $f (sort keys %conf) {
    my $p = "$r/etc";
    for (split m{/}, $f =~ s{/?[^/]*$}{}r) { $p .= "/$_"; mkdir $p unless -d $p }
    $was{$f} = slurp("$r/etc/$f"); put("$r/etc/$f", $conf{$f}[0]);
  }
  mkdir "$r/etc/easynas/snapshots"; mkdir "$r/etc/easynas/snapshots/$_" for qw(old old2);
  put("$d/bin/download-helper", "#!/bin/sh\necho \"download-helper \$*\" >> $d/calls\n"); chmod 0755, "$d/bin/download-helper";
  mkdir "$r/mnt/old"; rmdir "$r/mnt/new";
  ($rc, $calls) = run(qw(fs label old new));
  is $rc, 0, 'rename one that shares, schedules and add-ons use';
  is slurp("$r/etc/$_"), $conf{$_}[1], "...its name in $_" for sort keys %conf;
  ok -d "$r/etc/easynas/snapshots/new" && -d "$r/etc/easynas/snapshots/old2" && !-e "$r/etc/easynas/snapshots/old", '...and the schedules of its snapshots';
  like $calls, qr/^download-helper renamed old new$/m, "...Download Station's by its own helper";
  for my $f (keys %was) { defined $was{$f} ? put("$r/etc/$f", $was{$f}) : unlink "$r/etc/$f" }
  rmdir "$r/etc/easynas/snapshots/$_" for qw(new old2); rmdir "$r/etc/easynas/snapshots";

  # Two of one name.
  my ($t1, $t2) = map { "$_-2222-3333-4444-555555555555" } qw(aaaaaaa1 aaaaaaa2);
  my %one = map { $_->[0] => "Label: 'twin'  uuid: $_->[0]\n\tdevid    1 size 1G used 0 path $_->[1]\n" } [$t1, '/dev/sdb'], [$t2, '/dev/sdf'];
  put("$d/show/$_", $one{$_}) for $t1, $t2;
  put("$d/show/twin", $one{$t1} . "\n" . $one{$t2});
  mkdir "$r/mnt/twin";
  for my $c ([qw(fs label twin free)], [qw(fs mount twin)], [qw(fs mount-label twin rw)], [qw(fs mkfs twin single /dev/sdb)]) {
    ($rc, $calls) = run(@$c);
    is $rc, 2, "refused, two have the name: @$c";
    unlike $calls, qr/^(?:mount|mkfs|wipefs)|filesystem label/m, '...nothing done';
  }
  ($rc, $calls) = run('fs', 'label', $t2, 'free');
  is $rc, 0, 'one of the two renamed by its uuid';
  like $calls, qr{^btrfs filesystem label /dev/sdf free$}m, '...that one';
  ok -d "$r/mnt/twin" && !-e "$r/mnt/free", '...and the directory stays with the name';
  is((run('fs', 'label', $t2, 'new'))[0], 2, '...not to a name whose directory is there');
  is((run('fs', 'label', $act, 'free'))[0], 2, '...not one that is mounted');
  put("$d/show/twin", $one{$t1});
  ($rc) = run('fs', 'label', $t1, 'free');
  ok $rc == 0 && -d "$r/mnt/free" && !-e "$r/mnt/twin", 'the only one of its name, by its uuid: as by its name';
  rmdir "$r/mnt/free"; unlink "$d/show/$_" for $t1, $t2, 'twin';
}
($rc) = run(qw(fs label busy x));
is $rc, 2, 'rename refused: no file system "busy" by that name';
($rc) = run(qw(fs label old ROOT));
is $rc, 2, 'rename refused: to ROOT';

($rc, $calls) = run(qw(fs mount data));
like $calls, qr{^mount \Q$r\E/mnt/data\n}m, 'mount: by its fstab line';
unlike $calls, qr/ start /, '...nothing to start: it all runs';
{
  # The NAS started without it: what is on it is started now.
  my $was = slurp("$d/systemctl");
  put("$d/systemctl", <<"SH");
#!/bin/sh
echo "\$*" >> $d/calls
case "\$*" in
  "is-enabled --quiet mariadb.service"|"is-enabled --quiet nfs-server.service"|"is-enabled --quiet lxc.service"|"is-active --quiet lxc.service") exit 0 ;;
  is-*) exit 1 ;;
esac
SH
  ($rc, $calls) = run(qw(fs mount data));
  is $rc, 0, 'mounted later';
  is join('', grep { !/^is-|^btrfs filesystem show/ } split /^/, $calls), "mount $r/mnt/data\n--no-block start mariadb.service nfs-server.service\n",
    '...starts what is switched on and does not run';
  put("$d/systemctl", $was);
  my $m = slurp("$d/bin/mount");
  put("$d/bin/mount", "#!/bin/sh\nexit 32\n");
  ($rc, $calls) = run(qw(fs mount data));
  is $rc, 1, 'a mount that fails';
  unlike $calls, qr/ start /, '...starts nothing';
  put("$d/bin/mount", $m);
}
($rc, $calls) = run(qw(fs mount-label data rw,compress=zstd,noatime));
is $calls, "btrfs filesystem show data\nmount -t btrfs -o rw,compress=zstd,noatime LABEL=data $r/mnt/data\n", 'mount by label, with options';
($rc, $calls) = run(qw(fs remount data ro));
is $calls, "mount -o remount,ro $r/mnt/data\n", 'remount';
($rc, $calls) = run(qw(fs umount data));
is $calls, "umount $r/mnt/data\n", 'umount';
($rc, $calls) = run(qw(fs remount data rw,compress=no,nossd,nodiscard,relatime,noautodefrag));
is $calls, "mount -o remount,rw,compress=no,nossd,nodiscard,relatime,noautodefrag $r/mnt/data\n", '...turning options off';
for my $bad ([qw(mount-label data rw,nossd)], [qw(mount-label data rw,suid)], [qw(mount-label data rw,exec)], [qw(remount data ro,dev)],
             [qw(umount ROOT)], [qw(mount ../etc)], [qw(mount nosuch)], [qw(mount-label data)], [qw(mount --bind)]) {
  ($rc, $calls) = run('fs', @$bad);
  is $rc, 2, "refused: fs @$bad";
  is $calls, '', '...nothing run';
}
($rc) = run(qw(fs mkdir fresh));
ok $rc == 0 && -d "$r/mnt/fresh", 'mkdir /mnt/<name>';
($rc) = run(qw(fs rmdir fresh));
ok $rc == 0 && !-e "$r/mnt/fresh", 'rmdir it';
($rc) = run(qw(fs rmdir data));
is $rc, 2, 'rmdir refused: mounted';

($rc, $calls) = run(qw(fs balance start /mnt/data));
is $rc, 0, 'balance start';
like $calls, qr{^systemd-run --collect --quiet -p Type=forking .*-p StandardOutput=append:\Q$r\E/var/log/easynas/balance\.log -p StandardError=append:\S+ -- \Q$d\E/bin/fs-redundancy balance start \Q$r\E/mnt/data$}m,
     '...in its own unit, logging to balance.log';
($rc, $calls) = run(qw(fs balance pause /mnt/data));
is $calls, "btrfs balance pause $r/mnt/data\n", 'balance pause';
($rc, $calls) = run(qw(fs convert /mnt/data raid1));
like $calls, qr{-- \S+/fs-redundancy balance convert \Q$r\E/mnt/data --force -dconvert=raid1,soft -mconvert=raid1,soft$}m, 'convert';
($rc, $calls) = run(qw(fs convert /mnt/data raid5));
like $calls, qr{ -dconvert=raid5,soft -mconvert=raid1,soft$}m, '...RAID 5 keeps its metadata in RAID 1';
($rc, $calls) = run(qw(fs convert /mnt/data raid6));
like $calls, qr{ -dconvert=raid6,soft -mconvert=raid1c3,soft$}m, '...RAID 6 in RAID 1C3';
($rc, $calls) = run(qw(fs scrub start /mnt/data));
like $calls, qr{-- \S+/fs-check run \Q$r\E/mnt/data$}m, 'scrub: fs-check.pl runs it, and notes what it found';
($rc, $calls) = run(qw(fs scrub cancel /mnt/data));
is $calls, "btrfs scrub cancel $r/mnt/data\n", 'stop it';
($rc, $calls) = run(qw(fs check-every old weekly));
is $calls, "btrfs filesystem show old\nfs-check every $old weekly\n", 'how often, by uuid';
for my $bad ([qw(old daily)], ['old', "weekly\n"], [qw(nosuch weekly)], [qw(/mnt/old weekly)], [qw(-x weekly)]) {
  ($rc, $calls) = run('fs', 'check-every', @$bad);
  is $rc, 2, "refused: check-every @$bad";
  unlike $calls, qr/^fs-check/m, '...nothing run';
}
# How big btrfs takes the disks of /mnt/data to be (the sum of each one's
# parts; one that is gone has a size of 0), and how big the new one is.
put("$d/usage", <<"EOF");
/dev/sdc, ID: 1
   Device size:          4000000000
   Device slack:                  0
   Data,RAID1:           1000000000
   Metadata,RAID1:        500000000
   Unallocated:          2500000000

missing, ID: 2
   Device size:                   0
   Device slack:                  0
   Data,RAID1:           1000000000
   Unallocated:          3000000000

EOF
put("$r/sys/class/block/sdf/size", 4000000000 / 512 . "\n");
($rc, $calls) = run(qw(fs replace /mnt/data /dev/sdc /dev/sdf));
like $calls, qr{\nwipefs --all --force /dev/sdf\nsystemd-run .*-p Type=forking .*-- \S+/fs-redundancy replace /dev/sdc /dev/sdf \Q$r\E/mnt/data$}m, 'replace a disk: the new one is wiped first, the old one is not';
put("$r/sys/class/block/sdf/size", 4000000000 / 512 - 1 . "\n");
for my $gone (qw(/dev/sdc 2)) {
  ($rc, $calls) = run('fs', 'replace', '/mnt/data', $gone, '/dev/sdf');
  is $rc, 2, "replace $gone: the new disk is too small: refused";
  unlike $calls, qr/wipefs|systemd-run/, '...before it is wiped';
}
unlink "$d/usage";
($rc, $calls) = run(qw(fs replace /mnt/data /dev/sdc /dev/sdf));
is $rc, 0, '...its size is not known: btrfs decides';
unlike $calls, qr/wipefs/, '...and it is not wiped';
unlink "$r/sys/class/block/sdf/size";
($rc, $calls) = run(qw(fs replace /mnt/data 2 /dev/sdf));
like $calls, qr{/fs-redundancy replace 2 /dev/sdf \Q$r\E/mnt/data$}m, '...one that is gone, by its number';
for my $bad (['0', '/dev/sdf'], ['-1', '/dev/sdf'], ['missing', '/dev/sdf'], ['2', '/dev/sde'], ["2\n", '/dev/sdf']) {
  ($rc, $calls) = run('fs', 'replace', '/mnt/data', @$bad);
  is $rc, 2, 'replace refused: ' . join(' ', @$bad) =~ s/\n/\\n/r;
  is $calls, '', '...nothing run';
}
($rc, $calls) = run(qw(fs restore /mnt/data));
like $calls, qr{/fs-redundancy restore \Q$r\E/mnt/data$}m, 'a disk that is back gets its copies';
($rc, $calls) = run(qw(fs device-remove /mnt/data missing));
like $calls, qr{-p Type=forking .*-- \S+/fs-redundancy remove missing \Q$r\E/mnt/data$}m, 'remove the one that is missing';
($rc, $calls) = run(qw(fs device-remove /mnt/data /dev/sdc));
like $calls, qr{-- \S+/fs-redundancy remove /dev/sdc \Q$r\E/mnt/data$}m, '...or another';
($rc, $calls) = run(qw(fs remove-cancel /mnt/data));
is $calls, "btrfs device remove cancel $r/mnt/data\n", '...or stop that';

# Mounting without a missing disk
mkdir "$r/mnt/pool3";
my $p3 = '33333333-2222-3333-4444-555555555555';
put("$d/show/pool3", "Label: 'pool3'  uuid: $p3\n\tTotal devices 2 FS bytes used 1G\n\tdevid    1 size 1.00GiB used 0 path /dev/sdb\n\t*** Some devices missing\n");
($rc, $calls) = run(qw(fs mount-degraded pool3 rw,compress=zstd));
is $rc, 0, 'mount without the missing disk';
like $calls, qr{^mount -t btrfs -o rw,compress=zstd,degraded LABEL=pool3 \Q$r\E/mnt/pool3$}m, '...with its options';
ok -e "$r/etc/easynas/checks/$p3.degraded", '...and noted';
for my $bad ([qw(data rw)], [qw(ROOT rw)], [qw(nosuch rw)], [qw(pool3 rw,degraded)], [qw(pool3)]) {
  ($rc, $calls) = run('fs', 'mount-degraded', @$bad);
  is $rc, 2, "mount without a disk refused: @$bad";
  unlike $calls, qr/^mount/m, '...not mounted';
}
($rc, $calls) = run(qw(fs device-add /mnt/data /dev/sdf));
is $calls, "btrfs filesystem show $r/mnt/data\nwipefs --all --force /dev/sdf\nbtrfs device add -f /dev/sdf $r/mnt/data\n", 'add a disk: what it was before is wiped off first';
# something else works on the file system: btrfs would refuse, after the wipe
mkdir "$d/show/$r"; make_path("$d/show/$r/mnt");
put("$d/show/$r/mnt/data", "Label: 'data'  uuid: $act\n");
for my $w (['balance', 0, 0], ['device replace', 0, 0], ['balance paused', 1, 0], ['none', 1, 1]) {
  put("$r/sys/fs/btrfs/$act/exclusive_operation", "$w->[0]\n");
  ($rc, $calls) = run(qw(fs device-add /mnt/data /dev/sdf));
  is $rc, $w->[1] ? 0 : 2, "add a disk while it is at: $w->[0]";
  $w->[1] ? like($calls, qr/^wipefs/m) : unlike($calls, qr/wipefs|device add/, '...refused, nothing wiped');
  ($rc, $calls) = run(qw(fs replace /mnt/data 2 /dev/sdf));
  is $rc, $w->[2] ? 0 : 2, '...and replace one';
}
unlink "$d/show/$r/mnt/data", "$r/sys/fs/btrfs/$act/exclusive_operation";

# A disk of the mounted file system that dropped out and is back as sdf: the
# kernel lists it nowhere, only its own mark tells.
make_path("$r/dev", "$r/sys/fs/btrfs/$act/devinfo/2");
sub mark {
  my ($dev, $uuid, $id) = @_;
  my $s = "\0" x 4096;
  substr($s, 0x20, 16) = pack('H32', $uuid =~ tr/-//dr); substr($s, 0x40, 8) = '_BHRfS_M'; substr($s, 0xc9, 8) = pack('Q<', $id);
  put("$r/dev/$dev", "\0" x 65536 . $s);
}
my $busy = slurp("$d/show/$act");
my @erase = ([qw(disk wipe /dev/sdf)], [qw(fs device-add /mnt/data /dev/sdf)], [qw(fs replace /mnt/data 1 /dev/sdf)], [qw(fs mkfs pool single /dev/sdf)]);
for my $w (["\tdevid    2 size 0 used 0 path /dev/sdq MISSING\n", 'its old name is gone'],
           ["\tdevid    2 size 1G used 0 path /dev/sdb\n", 'its old name is another disk now']) {
  mark('sdf', $act, 2);
  put("$d/show/$act", $busy . $w->[0]);
  for my $c (@erase) {
    ($rc, $calls) = run(@$c);
    is $rc, 2, "$w->[1]: refused: @$c";
    unlike $calls, qr/wipefs|mkfs|device add|systemd-run/, '...nothing wiped';
  }
}
($rc, my $said) = feed('', qw(disk wipe /dev/sdf));
like $said, qr/^easynas-root: \/dev\/sdf still belongs to the file system busy, which is mounted; restart the NAS/m, '...and why';
mkdir "$r/sys/class/block/sdf/sdf1"; rename "$r/dev/sdf", "$r/dev/sdf1";
is((run(qw(disk wipe /dev/sdf)))[0], 2, '...also when it is on its partition');
rename "$r/dev/sdf1", "$r/dev/sdf"; rmdir "$r/sys/class/block/sdf/sdf1";
mark('sdb', $act, 2);
is((run(qw(disk wipe /dev/sdf)))[0], 0, 'another disk has its place in the file system: an old mark only');
unlink "$r/dev/sdb";
mark('sdf', $act, 7);
is((run(qw(disk wipe /dev/sdf)))[0], 0, 'it was taken out of the file system: likewise');
mark('sdf', $old, 2);
is((run(qw(disk wipe /dev/sdf)))[0], 0, 'its file system is not mounted: likewise');
unlink "$r/dev/sdf"; put("$d/show/$act", $busy);
{ # A disk that was replaced is connected again: an old copy of the new one.
  my $two = '77777777-2222-3333-4444-555555555555';
  my $fstab = -e "$r/etc/fstab" ? slurp("$r/etc/fstab") : undef;
  mkdir "$r/mnt/two";
  put("$d/show/two", "Label: 'two'  uuid: $two\n\tTotal devices 2 FS bytes used 1G\n\tdevid    1 size 1G used 0 path /dev/sdb\n\tdevid    2 size 1G used 0 path /dev/sde\n");
  put("$r/etc/fstab", "#LABEL=two /mnt/two btrfs ro 0 0\nLABEL=two /mnt/two btrfs rw,noatime,compress=zstd,nofail,x-systemd.before=local-fs.target 0 0\n");
  mark('sdb', $two, 1); mark('sde', $two, 2);
  ($rc, $calls) = run(qw(fs mount two));
  like $calls, qr{^mount \Q$r\E/mnt/two$}m, 'no old copy: by its fstab line';
  ($rc, $calls) = run(qw(fs mount-start two));
  is $rc, 0, '...when the NAS starts';
  unlike $calls, qr/^mount/m, '...that is left to the system';
  mark('sdf', $two, 2);
  ($rc, my $said) = out_of(qw(fs mount two));
  is $rc, 0, 'an old copy of a disk is connected: mounted';
  is_deeply [$said =~ /^old copy: (.*)$/mg], ['/dev/sdf'], '...and which disk it is on is said';
  ($rc, $said, $calls) = out_of(qw(fs mount-start two));
  is $rc, 0, 'when the NAS starts';
  like $calls, qr{^mount -t btrfs -o rw,noatime,compress=zstd /dev/sdb \Q$r\E/mnt/two$}m, '...the same';
  is $said, "old copy: /dev/sdf\n", '...and which disk it is';
  make_path("$r/sys/fs/btrfs/$two");
  ($rc, $said, $calls) = out_of(qw(fs mount-start two));
  unlike $calls, qr/^mount/m, '...not when it is mounted already';
  is "$rc$said", '0', '...which is fine';
  rmdir "$r/sys/fs/btrfs/$two";
  ($rc, $calls) = run(qw(fs mount two));
  like $calls, qr{^mount -t btrfs -o rw,noatime,compress=zstd /dev/sdb \Q$r\E/mnt/two$}m, '...through a disk in use, with its options';
  unlike $calls, qr/wipefs/, '...nothing is erased';
  put("$r/etc/fstab", '');
  ($rc, $calls) = run(qw(fs mount two));
  like $calls, qr{^mount -t btrfs -o defaults /dev/sdb }m, '...without a line for it: the usual options';
  make_path("$r/sys/class/block/sdf/holders/dm-0");
  ($rc, $calls) = run(qw(fs mount two));
  like $calls, qr{^mount \Q$r\E/mnt/two$}m, 'a disk under another device is no old copy';
  rmdir "$r/sys/class/block/sdf/holders/dm-0"; rmdir "$r/sys/class/block/sdf/holders";
  mark('sdf', $two, 3);
  ($rc, $calls) = run(qw(fs mount two));
  like $calls, qr{^mount \Q$r\E/mnt/two$}m, 'nor one whose number no other disk has';
  mark('sdf', $old, 2);
  ($rc, $calls) = run(qw(fs mount two));
  like $calls, qr{^mount \Q$r\E/mnt/two$}m, 'nor one of another file system';
  unlink map { "$r/dev/$_" } qw(sdb sde sdf);
  unlink "$d/show/two"; rmdir "$r/mnt/two";
  defined $fstab ? put("$r/etc/fstab", $fstab) : unlink "$r/etc/fstab";
}
($rc, $calls) = run(qw(fs stats-reset /dev/sdc));
is $calls, "btrfs device stats -z /dev/sdc\n", 'reset a disk\'s error counters';
($rc, $calls) = run(qw(fs quota /mnt/data on));
is $calls, "btrfs quota enable --simple $r/mnt/data\n", 'quotas on: simple ones';
($rc, $calls) = run(qw(fs quota /mnt/data off));
is $calls, "btrfs quota disable $r/mnt/data\n", 'quotas off';
for my $bad ([qw(balance start /etc)], [qw(balance start /mnt/data/vol)], [qw(balance defrag /mnt/data)],
             [qw(convert /mnt/data raid9)], [qw(replace /mnt/data /dev/sdc /dev/sda)],
             [qw(device-add /mnt/data /dev/sdc)], [qw(device-remove /mnt/data sdc)], [qw(device-remove /mnt/data cancel)], [qw(remove-cancel /etc)], [qw(scrub start)],
             [qw(quota /mnt/data full)], [qw(quota /etc on)], [qw(quota / on)], [qw(quota /mnt/data)]) {
  ($rc, $calls) = run('fs', @$bad);
  is $rc, 2, "refused: fs @$bad";
  is $calls, '', '...nothing run';
}

($rc, $calls) = run(qw(disk wipe /dev/sdb));
is $calls, "wipefs --all --force /dev/sdb\n", 'wipe a free disk';
mkdir "$r/sys/class/block/$_" for qw(nvme1n1 nvme1n1/nvme1n1p1 nvme1n1/nvme1n1p2 nvme1n1/queue);
($rc, $calls) = run(qw(disk wipe /dev/nvme1n1));
is $calls, join('', map { "wipefs --all --force /dev/$_\n" } qw(nvme1n1p1 nvme1n1p2 nvme1n1)), '...and what its partitions hold';
for my $bad (qw(/dev/sda /dev/sdc /dev/sde /dev/sdd sdb)) {
  ($rc, $calls) = run('disk', 'wipe', $bad);
  is $rc, 2, "wipe refused: $bad (in use, or not a disk)";
}

# volumes
my ($me, $mygroup) = (scalar getpwuid($<), scalar getgrgid((split ' ', $()[0]));
($rc, $calls) = run(qw(vol create data music));
is $calls, "btrfs subvolume create $r/mnt/data/music\n", 'create a volume';
($rc, $calls) = run(qw(vol snapshot data vol snap1));
ok $rc == 2 && $calls eq '', 'vol snapshot: no more (snap take, snap copy)';
($rc, $calls) = run(qw(vol delete data vol));
is $calls, "btrfs subvolume delete $r/mnt/data/vol\n", 'delete';
($rc, $calls) = run(qw(vol limit data vol 10737418240));
is $calls, "btrfs qgroup limit 10737418240 $r/mnt/data/vol\n", 'a size limit, in bytes';
($rc, $calls) = run(qw(vol limit data vol none));
is $calls, "btrfs qgroup limit none $r/mnt/data/vol\n", '...and none';
($rc) = run('vol', 'owner', 'data', 'vol', $me, $mygroup, '750');
is $rc, 0, 'owner and mode';
is sprintf('%o', (stat "$r/mnt/data/vol")[2] & 07777), '750', '...set';
symlink("$r/outside", "$r/mnt/data/lnk");
for my $bad ([qw(create data vol)], [qw(create data ../x)], [qw(create data .snapshots)], [qw(create data @)],
             [qw(delete data lnk)], [qw(snapshot data vol vol)], [qw(create ../etc x)],
             ['owner', 'data', 'lnk', $me, $mygroup, '755'], ['owner', 'data', 'vol', $me, $mygroup, '4755'],
             ['owner', 'data', 'vol', 'nosuchuser42', $mygroup, '755'], [qw(create data)],
             [qw(limit data vol 10G)], [qw(limit data vol 0)], [qw(limit data vol -1)], [qw(limit data lnk none)],
             [qw(limit data vol)], ['limit', 'data', 'vol', '1' x 19]) {
  ($rc, $calls) = run('vol', @$bad);
  is $rc, 2, "refused: vol @$bad";
  is $calls, '', '...nothing run';
}

# ===================== scheduled snapshots =====================
{
  use Time::Local qw(timegm);
  use POSIX qw(strftime);
  local $ENV{TZ} = 'UTC';
  my $at = sub { strftime('@GMT-%Y.%m.%d-%H.%M.%S', gmtime timegm(0, 0, $_[1], $_[0], 11, 2026)) };   # (day of December, hour)
  my ($sd, $conf) = ("$r/mnt/data/.easynas-snapshots/docs", "$r/etc/easynas/snapshots/data/docs");
  mkdir "$r/mnt/data/docs";
  chmod 0755, "$r/mnt/data", "$r/mnt/data/docs";
  ($rc) = run(qw(snap set data docs 24 7 4));
  is $rc, 0, 'snap set: a schedule';
  is slurp($conf), "hourly=24\ndaily=7\nweekly=4\n", '...saved';
  is sprintf('%o', (stat "$r/etc/easynas/snapshots/data")[2] & 07777), '755', '...where only root writes';
  for my $bad ([qw(set data docs 169 0 0)], [qw(set data docs 0 367 0)], [qw(set data docs 0 0 261)], [qw(set data docs x 0 0)],
               [qw(set data docs -1 0 0)], [qw(set data docs 01 0 0)], [qw(set data nosuch 1 0 0)], [qw(set ROOT docs 1 0 0)],
               [qw(set data .easynas-snapshots 1 0 0)], [qw(set data ../x 1 0 0)], [qw(set data docs 1 0)],
               [qw(delete data docs ../../etc)], [qw(delete data docs @GMT-2026.12.16-10.00.00)], [qw(copy data docs x y)], [qw(due now)]) {
    ($rc, $calls) = run('snap', @$bad);
    is $rc, 2, "refused: snap @$bad";
    is $calls, '', '...nothing run';
  }

  # the first one, and no second in the same hour
  $ENV{EASYNAS_NOW} = timegm(0, 0, 10, 16, 11, 2026);
  ($rc, $calls) = run(qw(snap due));
  is $rc, 0, 'snap due';
  my $first = $at->(16, 10);
  is $calls, "btrfs subvolume snapshot -r $r/mnt/data/docs $sd/$first\n", '...a read-only snapshot, named as Samba shows them';
  is sprintf('%o', (stat $sd)[2] & 07777), '755', '...outside the volume, where only root writes';
  $ENV{EASYNAS_NOW} += 1800;
  ($rc, $calls) = run(qw(snap due));
  is $calls, '', '...and none more in the same hour';

  # which are kept: 2 hourly, 2 daily
  mkdir "$sd/$_" for map { $at->(@$_) } [14, 23], [15, 9], [15, 20], [16, 8], [16, 9];
  mkdir "$sd/not-a-snapshot";
  ($rc) = run(qw(snap set data docs 2 2 0));
  ($rc, $calls) = run(qw(snap due));
  is $rc, 0, 'snap due, with older ones';
  opendir(my $dh, $sd); my @left = sort grep { !/^\./ } readdir $dh; closedir $dh;
  is_deeply \@left, [sort(map({ $at->(@$_) } [15, 20], [16, 9], [16, 10])), 'not-a-snapshot'],
    '...the newest of the last 2 hours and 2 days are kept, the rest deleted (and what is no snapshot left alone)';
  like $calls, qr{^btrfs subvolume delete \Q$sd/${\ $at->(14, 23)}\E$}m, '...with btrfs';
  rmdir "$sd/not-a-snapshot";

  # a file system that is not mounted: next time
  mkdir "$r/etc/easynas/snapshots/away"; chmod 0755, "$r/etc/easynas/snapshots/away";
  put("$r/etc/easynas/snapshots/away/vol", "hourly=1\n");
  $ENV{EASYNAS_NOW} += 3600;
  ($rc, $calls) = run(qw(snap due));
  is $rc, 0, 'a file system that is not mounted: no error';
  unlike $calls, qr{away}, '...and nothing done there';
  like $calls, qr{snapshot -r \Q$r/mnt/data/docs\E }, '...the others go on';

  # the snapshot folder swapped for a link: nothing done in it
  rename $sd, "$sd.real";
  mkdir "$r/elsewhere"; symlink "$r/elsewhere", $sd;
  $ENV{EASYNAS_NOW} += 3600;
  ($rc, $calls) = run(qw(snap due));
  is $rc, 1, 'the snapshot folder a link: refused';
  is $calls, '', '...nothing made or deleted through it';
  ($rc, $calls) = run('snap', 'delete', 'data', 'docs', $at->(16, 9));
  is $rc, 2, '...nor deleted by hand';
  unlink $sd; rename "$sd.real", $sd;
  chmod 0777, "$r/mnt/data";
  ($rc, $calls) = run(qw(snap due));
  ok $rc == 1 && $calls eq '', 'a file system others can write in: nothing done';
  chmod 0755, "$r/mnt/data";

  # by hand: delete one, copy one to a new volume
  # (by now 11:00 came: kept are 16 Dec 11:00 and 10:00, and 15 Dec 20:00)
  ($rc, $calls) = run('snap', 'copy', 'data', 'docs', $at->(16, 10), 'docs-old');
  is $calls, "btrfs subvolume snapshot $sd/${\ $at->(16, 10)} $r/mnt/data/docs-old\n", 'snap copy: a new, writable volume';
  ($rc, $calls) = run('snap', 'copy', 'data', 'docs', $at->(16, 10), 'docs');
  is $rc, 2, '...never over one that is there';
  ($rc, $calls) = run('snap', 'delete', 'data', 'docs', $at->(15, 20));
  is $calls, "btrfs subvolume delete $sd/${\ $at->(15, 20)}\n", 'snap delete';
  ($rc) = run(qw(snap set data docs 0 0 0));
  ok !-e $conf, 'snap set 0 0 0: no schedule';
  ($rc) = run(qw(snap set data docs 1 0 0));

  # taken by hand: kept until deleted by hand, and not counted by the schedule
  my $stamp = sub { strftime('@GMT-%Y.%m.%d-%H.%M.%S', gmtime $ENV{EASYNAS_NOW}) };
  $ENV{EASYNAS_NOW} = timegm(0, 0, 12, 16, 11, 2026);
  ($rc) = run(qw(snap due));                      # (12:00, from the schedule)
  $ENV{EASYNAS_NOW} += 1234;
  my $hand = $stamp->();
  ($rc, $calls) = run(qw(snap take data docs));
  is $rc, 0, 'snap take';
  is $calls, "btrfs subvolume snapshot -r $r/mnt/data/docs $sd/$hand\n", '...a read-only snapshot now, named as the others';
  is slurp("$sd/.manual"), "$hand\n", '...listed as taken by hand';
  is sprintf('%o', (stat "$sd/.manual")[2] & 07777), '644', '...in a list the Volumes page can read';
  ($rc, $calls) = run(qw(snap take data docs));
  is $rc, 2, '...not two in the same second';
  $ENV{EASYNAS_NOW} += 3600;                      # (13:20: 13:00 had none)
  ($rc, $calls) = run(qw(snap due));
  like $calls, qr{^btrfs subvolume snapshot -r }m, 'the schedule does not count it: the hour still gets its own';
  like $calls, qr{^btrfs subvolume delete \Q$sd/${\ $at->(16, 12)}\E$}m, '...and keeps 1 hourly, as before';
  unlike $calls, qr{\Q$hand\E}, '...but never deletes the one taken by hand';
  ok -d "$sd/$hand", '...which is still there';
  my $second = do { $ENV{EASYNAS_NOW} += 60; $stamp->() };
  ($rc) = run(qw(snap take data docs));
  is slurp("$sd/.manual"), "$hand\n$second\n", 'a second one by hand: both listed';
  ($rc, $calls) = run('snap', 'delete', 'data', 'docs', $hand);
  is $calls, "btrfs subvolume delete $sd/$hand\n", 'one taken by hand: deleted by hand';
  is slurp("$sd/.manual"), "$second\n", '...and off the list';
  for my $bad ([qw(take data)], [qw(take data nosuch)], [qw(take ROOT docs)], [qw(take data ../x)], [qw(take data docs x)]) {
    ($rc, $calls) = run('snap', @$bad);
    is $rc, 2, "refused: snap @$bad";
    is $calls, '', '...nothing run';
  }
  put("$r/proc/mounts", "/dev/sda1 / btrfs rw 0 0\n");
  ($rc, $calls) = run(qw(snap take data docs));
  ok $rc == 2 && $calls eq '', 'a file system that is not mounted: none taken';
  put("$r/proc/mounts", "/dev/sda1 / btrfs rw 0 0\n/dev/sdc $r/mnt/data btrfs rw 0 0\nproc /proc proc rw 0 0\n");

  # rolled back to a snapshot: what it holds now kept first, by hand
  put("$r/mnt/data/docs/new.txt", "written after\n");
  $ENV{EASYNAS_NOW} += 60;
  my $before = $stamp->();
  mkdir "$r/proc/556"; put("$r/proc/556/comm", "smbd\n"); symlink("$r/mnt/data/docs", "$r/proc/556/cwd");
  mkdir "$r/proc/558"; put("$r/proc/558/comm", "smbd[192.168.7.\n"); symlink("$r/mnt/data/docs/new.txt", "$r/proc/558/cwd");
  put("$d/qgroups", "0/256          4096         4096      1073741824           none   docs\n");
  ($rc, $calls) = run('snap', 'rollback', 'data', 'docs', $second);
  is $rc, 0, 'snap rollback (Samba in it: the page restarts it after)';
  is $calls, "btrfs subvolume snapshot -r $r/mnt/data/docs $sd/$before\n"
           . "btrfs qgroup show --raw -r -e $r/mnt/data\n"
           . "btrfs subvolume snapshot $sd/$second $r/mnt/data/docs\n"
           . "btrfs qgroup limit 1073741824 $r/mnt/data/docs\n"
           . "btrfs subvolume delete $r/mnt/data/.easynas-rollback-docs\n",
     '...now kept, the snapshot made the volume, its size limit set again, the old one deleted';
  is slurp("$sd/.manual"), "$second\n$before\n", '...what it held listed as taken by hand';
  ok -d "$r/mnt/data/docs" && !-e "$r/mnt/data/docs/new.txt", '...the volume as it was then';
  ok !-e "$r/mnt/data/.easynas-rollback-docs", '...nothing left over';
  unlink "$d/qgroups";
  # who may open it: as now, not as in the snapshot
  {
    my $lock = "$r/mnt/data/docs";
    chmod 0750, $lock;
    $ENV{EASYNAS_NOW} += 60;
    ($rc) = run('snap', 'rollback', 'data', 'docs', $second);
    is $rc, 0, 'rolled back again, closed to others since that snapshot';
    is sprintf('%o', (stat $lock)[2] & 07777), '750', '...it stays closed';
    # (setfacl fails while there is $d/fail-setfacl)
    put("$d/bin/$_", "#!/bin/sh\necho \"$_ \$*\" >> $d/calls\n[ ! -e $d/fail-$_ ]\n") for qw(setfacl find systemd-run);
    put("$d/bin/getfacl", "#!/bin/sh\nprintf '# owner: 0\\n# group: 0\\nuser::rwx\\nuser:1005:r-x\\ngroup::---\\ngroup:100:rwx\\nmask::rwx\\nother::---\\n'\n");
    chmod 0755, map { "$d/bin/$_" } qw(setfacl getfacl find systemd-run);
    my $list = qr{^setfacl --set u::rwx,g::---,o::---,m::rwx,u:1005:r-x,g:100:rwx,d:u::rwx,\S+ -- /proc/self/fd/\d+$}m;
    $ENV{EASYNAS_NOW} += 60;
    ($rc, $calls) = run('snap', 'rollback', 'data', 'docs', $second);
    is $rc, 0, 'one with an access list';
    like $calls, qr{snapshot \Q$sd/$second $lock\E\n(?:.*\n)*?setfacl --set u::rwx}, '...it is set on what the snapshot became';
    like $calls, $list, '...as it was just before: who, by number, and what they may do';
    ($rc, $calls) = run('snap', 'copy', 'data', 'docs', $second, 'docs-copy');
    is $rc, 0, 'a copy of a snapshot';
    like $calls, $list, '...is opened by who may open the volume now';
    rmdir "$r/mnt/data/docs-copy";
    put("$d/fail-setfacl", '');
    $ENV{EASYNAS_NOW} += 60;
    put("$lock/now.txt", 'x');
    ($rc, $calls) = run('snap', 'rollback', 'data', 'docs', $second);
    is $rc, 1, 'the list can\'t be set: no rollback';
    ok -e "$lock/now.txt" && !-e "$r/mnt/data/.easynas-rollback-docs", '...the volume is as it was';
    ($rc, $calls) = run('snap', 'copy', 'data', 'docs', $second, 'docs-copy');
    is $rc, 1, '...nor a copy';
    like $calls, qr{^btrfs subvolume delete \Q$r/mnt/data/docs-copy\E$}m, '...the one made is deleted again';
    rmdir "$r/mnt/data/docs-copy";
    unlink "$d/fail-setfacl", "$lock/now.txt", map { "$d/bin/$_" } qw(setfacl getfacl find);
    put("$d/bin/systemd-run", "#!/bin/sh\necho \"systemd-run \$*\" >> $d/calls\n");
  }
  my $listed = slurp("$sd/.manual");
  # in use: refused, nothing done
  mkdir "$r/proc/557"; put("$r/proc/557/comm", "mariadbd\n"); symlink("$r/mnt/data/docs/db", "$r/proc/557/cwd");
  ($rc, $err) = feed('', 'snap', 'rollback', 'data', 'docs', $second);
  is $rc, 2, 'a program with files in it: refused';
  like $err, qr{data/docs is in use by mariadbd\(557\)}, '...naming it';
  ok !-e "$r/mnt/data/.easynas-rollback-docs" && slurp("$sd/.manual") eq $listed, '...and nothing done';
  unlink "$r/proc/557/cwd", "$r/proc/557/comm"; rmdir "$r/proc/557";
  mkdir "$r/proc/self";
  put("$r/proc/self/mountinfo", "36 25 0:30 / $r/mnt/data rw,relatime - btrfs /dev/sdc rw\n"
                              . "40 25 0:30 /docs $r/var/lib/mysql rw,relatime - btrfs /dev/sdc rw\n"
                              . "41 25 0:31 /docs $r/mnt/other rw,relatime - btrfs /dev/sdd rw\n");
  ($rc, $err) = feed('', 'snap', 'rollback', 'data', 'docs', $second);
  is $rc, 2, 'mounted elsewhere (a bind mount): refused';
  like $err, qr{data/docs is in use: mounted at /var/lib/mysql\n}, '...naming where (another file system\'s docs is not it)';
  # mounted in a container (its own mount namespace): refused, naming it
  put("$r/proc/self/mountinfo", "36 25 0:30 / $r/mnt/data rw,relatime - btrfs /dev/sdc rw\n");
  mkdir "$r/proc/self/ns"; symlink('mnt:[1]', "$r/proc/self/ns/mnt");
  for my $p ([600, 'mnt:[2]', 'jellyfin', "50 40 0:30 /docs /media/docs ro,relatime - btrfs /dev/sdc rw\n"
                                        . "51 40 0:30 /other /media/other ro,relatime - btrfs /dev/sdc rw\n"],
             [601, 'mnt:[2]', 'jellyfin', "50 40 0:30 /docs /media/docs ro,relatime - btrfs /dev/sdc rw\n"],
             [602, 'mnt:[1]', 'bash',     "40 25 0:30 /docs $r/elsewhere rw,relatime - btrfs /dev/sdc rw\n"]) {
    my ($pid, $ns, $comm, $mi) = @$p;
    mkdir "$r/proc/$pid"; mkdir "$r/proc/$pid/ns";
    symlink($ns, "$r/proc/$pid/ns/mnt"); put("$r/proc/$pid/comm", "$comm\n"); put("$r/proc/$pid/mountinfo", $mi);
  }
  ($rc, $err) = feed('', 'snap', 'rollback', 'data', 'docs', $second);
  is $rc, 2, 'mounted in a container: refused';
  like $err, qr{data/docs is in use: mounted at /media/docs in jellyfin\(600\)\n}, '...naming it once (not the NAS\'s own mounts again)';
  ok !-e "$r/mnt/data/.easynas-rollback-docs" && slurp("$sd/.manual") eq $listed, '...and nothing done';
  for my $pid (600, 601, 602) {
    unlink "$r/proc/$pid/ns/mnt", "$r/proc/$pid/comm", "$r/proc/$pid/mountinfo"; rmdir "$r/proc/$pid/ns"; rmdir "$r/proc/$pid";
  }
  unlink "$r/proc/self/ns/mnt"; rmdir "$r/proc/self/ns";
  unlink "$r/proc/self/mountinfo"; rmdir "$r/proc/self";
  unlink "$r/proc/556/cwd", "$r/proc/556/comm"; rmdir "$r/proc/556";
  unlink "$r/proc/558/cwd", "$r/proc/558/comm"; rmdir "$r/proc/558";
  for my $bad ([qw(data docs nosuch)], [qw(data docs @GMT-2026.12.16-08.00.00)], [qw(data nosuch), $second], [qw(ROOT docs), $second], [qw(data docs)]) {
    ($rc, $calls) = run('snap', 'rollback', @$bad);
    is $rc, 2, "refused: snap rollback @$bad";
    is $calls, '', '...nothing run';
  }

  # deleting the volume deletes its snapshots and schedule
  # ...but not of one an app keeps its files in, or that is mounted elsewhere
  my $was = -e "$r/etc/fstab" ? slurp("$r/etc/fstab") : undef;
  put("$r/etc/fstab", "/mnt/data/docs/lxc /var/lib/lxc none bind 0 0 # easynas-lxc-storage\n");
  ($rc, $calls) = run(qw(vol delete data docs));
  is "$rc$calls", '2', 'vol delete: refused while an app keeps its files there, nothing deleted';
  ($rc, my $why) = feed('', qw(vol delete data docs));
  like $why, qr{data/docs is used by lxc$}m, '...saying which';
  defined $was ? put("$r/etc/fstab", $was) : unlink "$r/etc/fstab";
  mkdir "$r/proc/self";
  put("$r/proc/self/mountinfo", "30 1 0:40 / $r/mnt/data rw - btrfs /dev/sdc rw\n31 1 0:40 /docs $r/srv/x rw - btrfs /dev/sdc rw\n");
  ($rc, $calls) = run(qw(vol delete data docs));
  is "$rc$calls", '2', '...or it is mounted elsewhere';
  unlink "$r/proc/self/mountinfo"; rmdir "$r/proc/self";
  ok -e $sd && -e $conf, '...its snapshots and schedule are there still';
  ($rc, $calls) = run(qw(vol delete data docs));
  is $rc, 0, 'vol delete';
  like $calls, qr{\Abtrfs subvolume delete \Q$r/mnt/data/docs\E\n(?:btrfs subvolume delete \Q$sd\E/\@GMT-[^\n]+\n)+\z}, '...the volume, then its snapshots';
  ok !-e $sd && !-e $conf, '...and its schedule';
  delete $ENV{EASYNAS_NOW};
  unlink "$r/etc/easynas/snapshots/away/vol";
  rmdir "$r/mnt/data/docs";
}

# queries
($rc, $calls) = run(qw(query btrfs-show));
is $calls, "btrfs filesystem show\n", 'query btrfs-show';
($rc, $calls) = run(qw(query status replace /mnt/data));
is $calls, "btrfs replace status -1 $r/mnt/data\n", 'query status';
($rc, $calls) = run(qw(query du data vol));
is $calls, "du -h -s -- $r/mnt/data/vol\n", 'query du';
($rc, $calls) = run(qw(query qgroups /mnt/data));
is $calls, "btrfs qgroup show --raw -r -e $r/mnt/data\n", 'query qgroups';

# sizes: each limited volume's "<limit> <bytes it holds>", for samba-dfree
{
  my $sz = "$r/run/easynas/sizes";
  ($rc, $calls) = run(qw(sizes));
  is $rc, 0, 'sizes, quotas off: fine';
  is $calls, "btrfs qgroup show --raw -r -e $r/mnt/data\n", '...the mounted file system asked';
  ok !-e "$sz/data", '...nothing written';
  put("$d/qgroups", "Qgroupid    Referenced    Exclusive  Max referenced  Max exclusive   Path\n"
                  . "--------    ----------    ---------  --------------  -------------   ----\n"
                  . "0/5                  0            0            none           none   <toplevel>\n"
                  . "0/256          524288       524288      1073741824           none   vol\n"
                  . "0/257            4096         4096            none           none   docs\n"
                  . "0/258          524288       524288      1073741824           none   .easynas-snapshots/vol/\@GMT-2026.12.17-10.00.00\n");
  put("$sz/data/old", "1 1\n") if mkdir "$sz/data";
  ($rc) = run(qw(sizes));
  is $rc, 0, 'sizes, quotas on';
  is slurp("$sz/data/vol"), "1073741824 524288\n", '...the limited volume: limit, then what it holds';
  is sprintf('%o', (stat "$sz/data/vol")[2] & 07777), '644', '...readable by all (Samba runs samba-dfree as the user)';
  ok !-e "$sz/data/docs", '...a volume with no limit: none';
  ok !-e "$sz/data/old", '...a volume no longer limited: gone';
  is_deeply [sort grep { !/^\./ } do { opendir(my $h, "$sz/data"); readdir $h }], ['vol'], '...snapshots and the top left out';
  put("$d/qgroups", "0/256          524288       524288            none           none   vol\n");
  ($rc) = run(qw(sizes));
  ok !-e "$sz/data", 'its limit removed: the file, and the file system\'s folder, go';
  put("$d/qgroups", "0/256          524288       524288      1073741824           none   vol\n");
  run(qw(sizes));
  my $m = slurp("$r/proc/mounts");
  put("$r/proc/mounts", "/dev/sda1 / btrfs rw 0 0\n");
  ($rc) = run(qw(sizes));
  ok !-e "$sz/data", 'a file system no longer mounted: its folder goes';
  put("$r/proc/mounts", $m);
  unlink "$d/qgroups";
  ($rc, $calls) = run(qw(sizes now));
  is $rc, 2, 'sizes takes nothing';
  is $calls, '', '...nothing run';
}
($rc, $calls) = run(qw(query smart-health /dev/sda));
is $calls, "smartctl -H /dev/sda\n", 'query smart-health';
mkdir $_ for "$r/proc/1234", "$r/proc/1234/fd", "$r/proc/99", "$r/proc/99/fd";
put("$r/proc/1234/comm", "smbd\n");
symlink("$r/mnt/data/vol/song.mp3", "$r/proc/1234/fd/3");
symlink("/", "$r/proc/1234/cwd");
symlink("$r/mnt/data2", "$r/proc/99/cwd");
open(my $q, '-|', $^X, $helper, qw(query holders /mnt/data)) or die;
my $held = do { local $/; <$q> };
close $q;
is $held, "smbd(1234)\n", 'query holders: what keeps a mount busy (not /mnt/data2)';
# using: what keeps a file system in use besides its own mount
{
  my $u = 'cccccccc-1111-2222-3333-444444444444';
  put("$d/show/tank", "Label: 'tank'  uuid: $u\n\tTotal devices 2 FS bytes used 1.00GiB\n\tdevid    1 size 4.00TiB used 1.00GiB path /dev/sdx\n\tdevid    2 size 4.00TiB used 1.00GiB path /dev/sdy\n");
  my $fstab = slurp("$r/etc/fstab");
  my $sys  = "20 1 0:20 /@ / rw,relatime shared:1 - btrfs /dev/sda3 rw\n";
  my $own  = "30 20 0:30 / /mnt/tank rw,relatime shared:9 - btrfs /dev/sdy rw,space_cache=v2\n";
  my $line = sub { my ($root, $at) = @_; "31 20 0:31 $root $at rw,relatime - btrfs /dev/sdx rw\n" };
  mkdir "$r/proc/$_" for 1, 501 .. 505;
  my $using = sub {
    my (%p) = @_;
    for my $pid (1, 501 .. 505) {
      my $x = $p{$pid} // [$p{1}[0]];
      put("$r/proc/$pid/mountinfo", $x->[0]); put("$r/proc/$pid/comm", ($x->[1] // 'systemd') . "\n"); put("$r/proc/$pid/cgroup", '0::' . ($x->[2] // '/') . "\n");
    }
    open(my $q, '-|', $^X, $helper, qw(query using tank)) or die;
    my @l = <$q>; close $q; chomp @l; return "@l";
  };
  is $using->(1 => [$sys . $own]), '', 'using: only mounted where it belongs: nothing';
  is $using->(1 => [$sys . $own], 501 => ["$sys$own" =~ s/ shared:\d+/ master:1/gr, 'haveged', '/system.slice/haveged.service']), '', '...also in the view a service has of its own';
  is $using->(1 => [$sys . $line->('/media/lxc', '/var/lib/lxc')]), 'lxc', 'unmounted, with the containers\' folder left: lxc, once';
  is $using->(1 => [$sys . $own . $line->('/db/mariadb', '/var/lib/mysql')]), 'mariadb', 'the databases, while it is still mounted';
  is $using->(1 => [$sys . $own], 502 => [$sys . $line->('/dl', '/mnt/tank/dl'), 'aria2c', '/system.slice/easynas-download.service'],
              503 => [$sys . $line->('/jf/jellyfin/config', '/config'), 'jellyfin', '/system.slice/easynas-jellyfin.service/libpod-1'],
              504 => [$line->('/media/lxc/web/rootfs', '/'), 'init', '/lxc.payload.web']), 'download jellyfin lxc', 'views of their own: Download Station, Jellyfin, a container';
  is $using->(1 => [$sys], 505 => [$sys . $own, "od<d\x01"]), 'od?d?', 'unmounted, but a program still sees it: its name, made harmless';
  is $using->(1 => [$sys . $own . $line->('/x', '/srv/x')]), '/srv/x', 'mounted by hand somewhere else: where';
  is $using->(1 => [$sys . $own . "32 20 0:32 / /srv/other rw - btrfs /dev/sdz rw\n33 20 0:33 / /srv/ext rw - ext4 /dev/sdx rw\n"]), '', 'another file system\'s: not counted';
  put("$r/etc/fstab", "$fstab/mnt/tank/c/lxc /var/lib/lxc none bind 0 0 # easynas-lxc-storage\n/mnt/tank2/c/mariadb /var/lib/mysql none bind 0 0 # easynas-mariadb-storage\n");
  is $using->(1 => [$sys . $own]), 'lxc', 'kept on it though not shown now: from fstab (not another file system\'s)';
  is $using->(1 => [$sys]), '', '...a dead file system\'s line is not in the way';
  put("$r/etc/fstab", $fstab);
  system('rm', '-r', map { "$r/proc/$_" } 1, 501 .. 505);
  unlink "$d/show/tank";
}
for my $bad ([qw(using ROOT)], [qw(using a/b)], [qw(using)], [qw(btrfs-df /etc)], ['smart-info', '/dev/sda;id'], [qw(du data ../..)], [qw(holders /)],
             [qw(status defrag /mnt/data)], [qw(btrfs-show --all-devices)], [qw(nosuch)], [qw(qgroups /etc)], [qw(qgroups)]) {
  ($rc, $calls) = run('query', @$bad);
  is $rc, 2, "refused: query @$bad";
  is $calls, '', '...nothing run';
}

# fstab and easynas.cron, through `file`
put("$r/etc/fstab", "UUID=$root_uuid / btrfs defaults 0 0\n");
($rc, $err) = feed("LABEL=data /mnt/data btrfs rw,compress=zstd 0 0\n", qw(file append /etc/fstab));
is $rc, 0, 'fstab: a pool as older releases wrote it' or diag $err;
($rc, $err) = feed("LABEL=d2 /mnt/d2 btrfs rw,nofail,x-systemd.before=local-fs.target,x-systemd.device-bound=no 0 0\n", qw(file append /etc/fstab));
is $rc, 0, 'fstab: a pool as the filesystem page writes it' or diag $err;
for my $bad ("LABEL=data /mnt/other btrfs rw 0 0", "/dev/sdb /mnt/x btrfs rw 0 0", "LABEL=x /mnt/x btrfs rw,suid 0 0",
             "LABEL=x /etc btrfs rw 0 0", "LABEL=x /mnt/x ext4 rw 0 0", "LABEL=x /mnt/x btrfs rw 0 1",
             "tmpfs /tmp tmpfs rw 0 0", "LABEL=x /mnt/x btrfs rw,x-systemd.before=evil.service 0 0",
             "LABEL=x /mnt/x btrfs rw,x-systemd.automount 0 0") {
  ($rc) = feed("$bad\n", qw(file append /etc/fstab));
  is $rc, 2, "fstab refuses: $bad";
}
mkdir "$r/etc/cron.d";
put("$r/etc/cron.d/easynas.cron", "0 */6 * * *  root /easynas/startup/check_update.pl\n0 1 * * * root /x /mnt/data/vol \n");
($rc) = feed("0 */6 * * *  root /easynas/startup/check_update.pl\n", qw(file write /etc/cron.d/easynas.cron));
is $rc, 0, 'easynas.cron: a job taken out';
($rc) = feed("* * * * * root /bin/sh -c id\n", qw(file append /etc/cron.d/easynas.cron));
is $rc, 2, '...none added';

# ===================== accounts, network, NFS, MariaDB, iSCSI =====================
# Fake programs record "<name> <args>", then what came on their stdin.
for my $p (qw(useradd usermod userdel groupadd groupdel chpasswd smbpasswd nmcli exportfs mariadb
              tgt-setup-lun tgtadm chattr)) {
  put("$d/bin/$p", "#!/bin/sh\necho \"$p \$*\" >> $d/calls\ncat >> $d/calls\n[ -e $d/fail-$p ] && exit 4\nexit 0\n");
  chmod 0755, "$d/bin/$p";
}
put("$d/bin/pdbedit", "#!/bin/sh\necho \"pdbedit \$*\" >> $d/calls\n[ -e $d/smb-known ]\n");
put("$d/bin/tgt-admin", "#!/bin/sh\necho \"tgt-admin \$*\" >> $d/calls\n[ \"\$1\" = --dump ] && echo '<target iqn.x:t>'\nexit 0\n");
chmod 0755, "$d/bin/pdbedit", "$d/bin/tgt-admin";
sub feed_calls { unlink "$d/calls"; my ($rc) = feed(@_); return ($rc, slurp("$d/calls")) }

# A real NAS-range account and group to work on, when this system has one.
my ($nas_user, $nas_uid);
setpwent();
while (my @pw = getpwent()) {
  if ($pw[2] >= 1000 && $pw[2] <= 60000 && $pw[0] =~ /^[A-Za-z_][A-Za-z0-9_.-]{0,31}$/ && $pw[0] ne 'easynas') { ($nas_user, $nas_uid) = @pw[0, 2]; last }
}
endpwent();
my $nas_group;
setgrent();
while (my @gr = getgrent()) { if ($gr[2] >= 1000 && $gr[2] <= 60000 && $gr[0] =~ /^[A-Za-z_][A-Za-z0-9_.-]{0,31}$/ && $gr[0] ne 'easynas') { $nas_group = $gr[0]; last } }
endgrent();
my $free = 'enastest' . $$;
$free = substr($free, 0, 32);

($rc, $calls) = run('user', 'add', $free, 'Carol IT', '');
is $rc, 0, 'user add';
is $calls, "useradd -g users -d /mnt -c Carol IT -- $free\n", '...in users, home /mnt, no extra groups';
SKIP: {
  skip 'no NAS-range group here', 2 unless $nas_group;
  ($rc, $calls) = run('user', 'add', $free, '', $nas_group);
  is $rc, 0, 'user add, in a NAS group';
  is $calls, "useradd -g users -d /mnt -c  -G $nas_group -- $free\n", '...with -G';
}
# Groups go by name: a new account gets nothing a domain user of its name had.
{
  my $had = -e "$r/etc/group" ? slurp("$r/etc/group") : undef;
  put("$d/bin/gpasswd", "#!/bin/sh\necho \"gpasswd \$*\" >> $d/calls\n"); chmod 0755, "$d/bin/gpasswd";
  put("$r/etc/group", "root:x:0:\nusers:x:100:other,$free\nstaff:x:1005:other\neasynas-admins:x:480:$free,other\n");
  ($rc, $calls) = run('user', 'add', $free, '', '');
  is $calls, "gpasswd -d $free users\ngpasswd -d $free easynas-admins\nuseradd -g users -d /mnt -c  -- $free\n", 'user add: a name left in the administrators\' group goes out of it first';
  defined $had ? put("$r/etc/group", $had) : unlink "$r/etc/group";
  unlink "$d/bin/gpasswd";
}
# A deleted account's number is on access lists still: no new one gets it.
my $last = "$r/var/lib/easynas/last-ids";
{
  my $had = -e "$r/etc/passwd" ? slurp("$r/etc/passwd") : undef;
  mkdir $_ for map { "$r$_" } qw(/var /var/lib /var/lib/easynas);
  put($last, "group 1003\nuser 1005\n");
  put("$r/etc/passwd", "root:x:0:0::/root:/bin/bash\nold:x:1006:100::/mnt:/bin/bash\nfar:x:59999:100::/mnt:/bin/bash\n");
  ($rc, $calls) = run('user', 'add', $free, 'Carol IT', '');
  is $calls, "useradd -u 1007 -g users -d /mnt -c Carol IT -- $free\n", 'user add: the first free number above the highest one deleted';
  ($rc, $calls) = run('group', 'add', $free);
  is $calls, "groupadd -g 1004 -- $free\n", 'group add: likewise';
  put($last, "user 60000\n");
  ($rc, $calls) = run('user', 'add', $free, '', '');
  ok $rc == 2 && $calls eq '', '...none left: refused, not one used before';
  unlink $last;
  defined $had ? put("$r/etc/passwd", $had) : unlink "$r/etc/passwd";
}
my $root_group = getgrgid(0);
for my $bad ([$free, 'x:y', ''], [$free, "a\nb", ''], [$free, 'x' x 129, ''], [$free, '', $root_group],
             [$free, '', 'nosuchgroup'], [$free, '', ',x'], ['root', '', ''], ['-o', '', ''], ['a b', '', ''],
             [$free, ''], [$free, '', '', 'extra']) {
  ($rc, $calls) = run('user', 'add', @$bad);
  is $rc, 2, "user add refused: @$bad";
  is $calls, '', '...nothing run';
}
for my $u ('root', 'nobody', $free, 'daemon') {
  ($rc, $calls) = run('user', 'delete', $u);
  is $rc, 2, "user delete refused: $u (not a NAS account)";
  is $calls, '', '...nothing run';
  ($rc, $calls) = feed_calls("pw\n", 'user', 'password', $u);
  is $rc, 2, "user password refused: $u";
}
SKIP: {
  skip 'no NAS-range account here', 13 unless $nas_user;
  ($rc, $calls) = run('user', 'describe', $nas_user, "Jos\xc3\xa9 P");
  is $rc, 0, 'user describe';
  is $calls, "usermod -c Jos\xc3\xa9 P -- $nas_user\n", '...the description alone';
  ($rc, $calls) = run('user', 'describe', $nas_user, "a:0:0");
  is $rc, 2, '...not one that would be more fields of /etc/passwd';
  is $calls, '', '...nothing run';
  ($rc, $calls) = run('user', 'set', $nas_user, 'Alice', '');
  is $rc, 0, 'user set';
  is $calls, "usermod -g users -G  -d /mnt -c Alice -- $nas_user\n", '...an empty -G clears the extra groups';
  ($rc, $calls) = run('user', 'delete', $nas_user);
  is $calls, "pdbedit -L -u $nas_user\nuserdel -f $nas_user\n", 'user delete: not in Samba, so no smbpasswd -x';
  is slurp($last), "user $nas_uid\n", '...its number is kept, never to be given out again';
  put("$d/smb-known", '');
  ($rc, $calls) = run('user', 'delete', $nas_user);
  is $calls, "pdbedit -L -u $nas_user\nsmbpasswd -x $nas_user\nuserdel -f $nas_user\n", '...and out of Samba when it is there';
  unlink "$d/smb-known", $last;
  ($rc, $calls) = feed_calls("s3cr:et\n", 'user', 'password', $nas_user);
  is $rc, 0, 'user password';
  is $calls, "chpasswd \n$nas_user:s3cr:et\nsmbpasswd -s -a $nas_user\ns3cr:et\ns3cr:et\n", '...on stdin, to chpasswd and Samba';
  put("$d/fail-smbpasswd", '');
  ($rc) = feed_calls("pw\n", 'user', 'password', $nas_user);
  is $rc, 3, '...Samba failing: 3';
  unlink "$d/fail-smbpasswd";
  ($rc, $calls) = feed_calls("a\nb\n", 'user', 'password', $nas_user);
  ok $rc == 0 && $calls =~ /^$nas_user:a$/m && $calls !~ /^b$/m, 'only the first line is the password';
  ($rc, $calls) = feed_calls("\n", 'user', 'password', $nas_user);
  is $rc, 2, 'an empty password: refused';
}

($rc, $calls) = run('group', 'add', $free);
is $calls, "groupadd -- $free\n", 'group add';
for my $bad (['add', $root_group], [qw(add -g)], [qw(delete users)], [qw(delete easynas-admins)], ['delete', $root_group],
             [qw(delete nosuchgroup)], [qw(add-admins x)], ['add', $free, 'extra'], [qw(rename a)]) {
  ($rc, $calls) = run('group', @$bad);
  is $rc, 2, "group refused: @$bad";
  is $calls, '', '...nothing run';
}
SKIP: {
  skip 'no NAS-range group here', 1 unless $nas_group;
  ($rc, $calls) = run('group', 'delete', $nas_group);
  is $calls, "groupdel -- $nas_group\n", 'group delete';
  is slurp($last), 'group ' . getgrnam($nas_group) . "\n", '...its number is kept too';
  unlink $last;
}
($rc, $calls) = run('group', 'add-admins');
is $calls, (getgrnam('easynas-admins') ? '' : "groupadd --system easynas-admins\n"), 'group add-admins, when missing';

# auth: against a scratch shadow file.
SKIP: {
  my $hash = crypt('right pw', '$6$abcdefgh$');
  skip 'no NAS-range account, or no SHA-512 crypt, here', 6 unless $nas_user && defined $hash && $hash =~ /^\$6\$/;
  put("$r/etc/shadow", "root:\$6\$x\$y:1::::::\n$nas_user:$hash:19000:0:99999:7:::\n");
  ($rc) = feed_calls("right pw\n", 'auth', $nas_user);
  is $rc, 0, 'auth: the right password';
  ($rc) = feed_calls("wrong\n", 'auth', $nas_user);
  is $rc, 1, 'auth: a wrong one';
  ($rc) = feed_calls("right pw", 'auth', $nas_user);
  is $rc, 0, '...no newline needed';
  put("$r/etc/shadow", "$nas_user:!$hash:19000:0:99999:7:::\n");
  ($rc) = feed_calls("right pw\n", 'auth', $nas_user);
  is $rc, 1, 'auth: a locked account';
  put("$r/etc/shadow", "$nas_user::19000:0:99999:7:::\n");
  ($rc) = feed_calls("\n", 'auth', $nas_user);
  is $rc, 2, 'auth: an empty password is refused';
  ($rc) = feed_calls("x\n", 'auth', $nas_user);
  is $rc, 1, 'auth: an account with no password never signs in';
}
for my $u ('root', 'nobody', 'nosuchuser', '-x') {
  ($rc) = feed_calls("x\n", 'auth', $u);
  is $rc, 2, "auth refused: $u";
}

# net: an interface that exists, not lo.
# NetworkManager's connections have names of its own: the fake knows each
# interface's by $d/nm-up-<if> (the active one's UUID) and the saved ones by
# $d/nm-saved ("<uuid> <interface>" lines); questions (-g) are not recorded.
my ($U0, $U1, $U2, $U3, $U4) = map { "0000000$_-aaaa-bbbb-cccc-00000000000$_" } 0 .. 4;
put("$d/bin/nmcli", <<"SH");
#!/bin/sh
case "\$*" in
  "-g GENERAL.CON-UUID device show "*) cat "$d/nm-up-\$5" 2>/dev/null; exit 0 ;;
  "-g UUID con show") cut -d' ' -f1 $d/nm-saved 2>/dev/null; exit 0 ;;
  "-g connection.interface-name con show uuid "*) grep "^\$6 " $d/nm-saved | cut -d' ' -f2; exit 0 ;;
  "-g connection.type con show uuid "*) case "\$(grep "^\$6 " $d/nm-saved | cut -d' ' -f2)" in wl*) echo 802-11-wireless ;; *) echo 802-3-ethernet ;; esac; exit 0 ;;
  *"device wifi list"*) echo "nmcli \$*" >> $d/calls; case "\$*" in *"--rescan yes") [ -e $d/no-rescan ] && exit 1 ;; esac; cat $d/nm-wifi; exit 0 ;;
esac
echo "nmcli \$*" >> $d/calls
case "\$*" in
  "con add "*) echo "$U2 \$6" >> $d/nm-saved ;;
  "con load "*) cp "\$3" $d/nm-loaded; ls -l "\$3" | cut -c1-10 > $d/nm-mode ;;
  *"con up uuid $U3") if [ -e $d/nm-says ]; then cat $d/nm-says >&2; exit 4; fi ;;
esac
[ -e $d/fail-nmcli ] && exit 4
exit 0
SH
chmod 0755, "$d/bin/nmcli";
put("$d/nm-up-eth0", "$U0\n");
mkdir $_ for map { "$r$_" } qw(/sys/class/net /sys/class/net/eth0 /sys/class/net/eth0/device /sys/class/net/lo /sys/class/net/lxcbr0 /sys/class/net/eth5);
($rc, $calls) = run(qw(net eth0 auto));
is $rc, 0, 'net auto';
is $calls, "nmcli con mod uuid $U0 ipv4.method auto ipv4.gateway  ipv4.addresses  ipv4.dns \nnmcli con up uuid $U0\n", '...DHCP, then up';
($rc, $calls) = run(qw(net eth0 manual 192.168.1.10 24 192.168.1.1 1.1.1.1 -));
is $calls, "nmcli con mod uuid $U0 ipv4.method manual ipv4.addresses 192.168.1.10/24 ipv4.gateway 192.168.1.1 ipv4.dns 1.1.1.1\nnmcli con up uuid $U0\n",
  'net manual';
($rc, $calls) = run(qw(net eth0 manual 10.0.0.2 8 - - -));
like $calls, qr{^nmcli con mod uuid $U0 ipv4.method manual ipv4.addresses 10.0.0.2/8 ipv4.gateway  ipv4.dns $}m, '...no gateway, no DNS';
put("$d/nm-saved", "$U1 eth7\n");
($rc, $calls) = run(qw(net eth5 auto));
is $rc, 0, 'an interface with no connection';
like $calls, qr/^nmcli con add type ethernet ifname eth5 con-name eth5\nnmcli con mod uuid $U2 ipv4\.method auto .*\nnmcli con up uuid $U2$/m, '...gets one, not another interface\'s';
($rc, $calls) = run(qw(net eth5 auto));
unlike $calls, qr/con add/, '...and is found when it is saved but not up';
rmdir "$r/sys/class/net/eth5";
for my $bad ([qw(lo auto)], [qw(lxcbr0 auto)], [qw(eth9 auto)], [qw(../eth0 auto)], [qw(eth0 auto x)], [qw(eth0 dhcp)],
             [qw(eth0 manual 300.1.1.1 24 - - -)], [qw(eth0 manual 10.0.0.1 33 - - -)], [qw(eth0 manual 10.0.0.1 0 - - -)],
             [qw(eth0 manual 10.0.0.1 24 x - -)], ['eth0', 'manual', '10.0.0.1', '24', '-', '1.1.1.1,2.2.2.2', '-'],
             [qw(eth0 manual 10.0.0.1 24 -)], ['eth0', 'manual', '10.0.0.1', '24', '-', '-', '+ipv4.routes']) {
  ($rc, $calls) = run('net', @$bad);
  is $rc, 2, "net refused: @$bad";
  is $calls, '', '...nothing run';
}

# wifi: only a wireless card.
my $wl = "$r/sys/class/net/wlan0";
make_path("$wl/device", "$wl/phy80211", "$r/etc/NetworkManager/system-connections", "$r/proc/sys/kernel/random", "$r/run");
put("$r/proc/sys/kernel/random/uuid", "$U3\n");
my $conn = "$r/etc/NetworkManager/system-connections/easynas-wifi-$U3.nmconnection";
put("$d/nm-saved", "$U1 eth7\n");
($rc, $calls) = run(qw(net wlan0 auto));
is $rc, 1, 'an address on a wireless card with no network: not done';
is $calls, '', '...and no cable connection is made for it';

my %H = map { $_ => unpack('H*', $_) } 'Home', 'Cafe', 'Office', 'Old', 'Mesh', 'New', 'a:b', "K\xc3\xbcche";
put("$d/nm-wifi", join '', map { "$_\n" }
  " :$H{Cafe}:40:2437 MHz:", " :$H{Office}:90:5180 MHz:WPA2 802.1X", "*:\U$H{Home}\E:62:5180 MHz:WPA2", " :$H{Home}:80:2412 MHz:WPA2",
  " :$H{Old}:30:2412 MHz:WEP", " :$H{Mesh}:70:5955 MHz:WPA3", " :$H{Mesh}:50:2412 MHz:WPA2 WPA3", " :$H{New}:55:5180 MHz:WPA3",
  " ::99:2412 MHz:WPA2", " :0000:98:2412 MHz:WPA2", " :$H{'a:b'}:20:2412 MHz:OWE", " :$H{\"K\xc3\xbcche\"}:10:2412 MHz:OWE-TM");
my ($list_rc, $list) = do { my $o = `$^X $helper wifi list wlan0 2>/dev/null </dev/null`; ($? >> 8, $o) };
is $list_rc, 0, 'wifi list';
is $list, join('', map { join("\t", @$_) . "\n" }
  ['*', 80, 'wpa', $H{Home}, '2.4'], ['-', 90, 'eap', $H{Office}, 5], ['-', 70, 'wpa', $H{Mesh}, 6], ['-', 55, 'sae', $H{New}, 5],
  ['-', 40, 'open', $H{Cafe}, '2.4'], ['-', 30, 'wep', $H{Old}, '2.4'], ['-', 20, 'owe', $H{'a:b'}, '2.4'], ['-', 10, 'open', $H{"K\xc3\xbcche"}, '2.4']),
  '...the one in use first, one line for a name, no hidden ones';
put("$d/no-rescan", '');
like scalar(`$^X $helper wifi list wlan0 2>/dev/null </dev/null`), qr/$H{Home}/, '...what is known, when a new search is refused';
unlink "$d/no-rescan";

put("$d/nm-saved", "$U1 eth7\n$U4 wlan0\n");
put("$d/nm-up-wlan0", "$U4\n");
($rc, $calls) = feed_calls("pass \\ word\n", 'wifi', 'connect', 'wlan0', $H{Home}, 'wpa');
is $rc, 0, 'wifi connect';
unlike $calls, qr/pass|word/, '...the password is in no command';
like $calls, qr/^nmcli con load \Q$conn\E\nnmcli --wait 60 con up uuid $U3\nnmcli con delete uuid $U4$/m, '...the new network, then the old one goes';
unlike $calls, qr/delete uuid $U1/, '...never a cable\'s';
is slurp("$d/nm-mode"), "-rw-------\n", '...only root reads its file';
my $kept = slurp("$d/nm-loaded");
like $kept, qr/^ssid=72;111;109;101;$/m, '...its name, in numbers';
like $kept, qr/^key-mgmt=wpa-psk\npsk=pass\\s\\\\\\sword$/m, '...the password, as a key file writes it';
like $kept, qr/^interface-name=wlan0$/m, '...on this card';
unlike $kept, qr/hidden/, '...not a hidden one';
unlink $conn;

for ([3, 'Error: Connection activation failed: Secrets were required, but not provided', 'a wrong password'],
     [4, 'Error: Connection activation failed: The Wi-Fi network could not be found', 'a network out of reach'],
     [1, 'Error: Timeout expired (60 seconds)', 'no answer']) {
  my ($want, $says, $what) = @$_;
  put("$d/nm-says", "$says\n");
  ($rc, $calls) = feed_calls("password1\n", qw(wifi connect wlan0), $H{Home}, 'wpa');
  is $rc, $want, "wifi connect: $what";
  like $calls, qr/con delete uuid $U3\nnmcli --wait 30 con up uuid $U4$/m, '...the new one goes, the old one comes back';
  unlike $calls, qr/delete uuid $U4/, '...and is kept';
  ok !-e $conn, '...with its password';
}
unlink "$d/nm-says";

($rc) = run('wifi', 'connect', 'wlan0', $H{Cafe}, 'open', 'hidden');
is $rc, 0, 'an open network, hidden';
like slurp("$d/nm-loaded"), qr/^hidden=true$/m, '...said so';
unlike slurp("$d/nm-loaded"), qr/security|psk/, '...with no password';
unlink $conn;
($rc) = feed_calls("short\n", qw(wifi connect wlan0), $H{New}, 'sae');
is $rc, 0, 'WPA3 takes a short password';
like slurp("$d/nm-loaded"), qr/^key-mgmt=sae\npsk=short$/m, '...as WPA3';
unlink $conn;
for my $p ('short', 'x' x 64, "pass\tword1", "p\xc3\xa4ssword", '') {
  ($rc, $calls) = feed_calls("$p\n", qw(wifi connect wlan0), $H{Home}, 'wpa');
  is $rc, 2, 'not a Wi-Fi password: refused';
  ok $calls eq '' && !-e $conn, '...nothing run or written';
}
for my $bad (['list'], [qw(list eth0)], [qw(list wlan9)], [qw(list ../wlan0)], [qw(list wlan0 x)], [qw(forget eth0)], [qw(scan wlan0)],
             [qw(connect wlan0 zz open)], [qw(connect wlan0 4 open)], ['connect', 'wlan0', '', 'open'], ['connect', 'wlan0', '41' x 33, 'open'],
             [qw(connect wlan0 41 wep)], [qw(connect wlan0 41)], [qw(connect wlan0 41 open now)], [qw(connect eth0 41 open)]) {
  ($rc, $calls) = run('wifi', @$bad);
  is $rc, 2, "wifi refused: @$bad";
  is $calls, '', '...nothing run';
}
($rc, $calls) = run(qw(wifi forget wlan0));
is $rc, 0, 'wifi forget';
is $calls, "nmcli con delete uuid $U4\n", '...this card\'s networks, not a cable\'s';
put("$d/nm-saved", "$U1 eth7\n$U4 wlan0\n");

($rc, $calls) = run(qw(nfs reexport));
is $calls, "exportfs -ra\n", 'nfs reexport';
($rc) = run(qw(nfs reexport -v));
is $rc, 2, '...nothing else';

($rc, $calls) = run(qw(mysql databases));
is $calls, "mariadb --batch --skip-column-names -e SHOW DATABASES\n", 'mysql databases';
($rc, $calls) = run(qw(query databases));
is $calls, "mariadb --batch --skip-column-names -e SHOW DATABASES\n", 'query databases: the same list, as a query';
($rc) = run(qw(query databases mysql));
is $rc, 2, '...which takes nothing';
($rc, $calls) = run(qw(mysql create shop_1));
is $calls, "mariadb --batch --skip-column-names\nCREATE DATABASE IF NOT EXISTS `shop_1`;\n", 'mysql create';
($rc, $calls) = run(qw(mysql drop shop_1));
is $calls, "mariadb --batch --skip-column-names\nDROP DATABASE IF EXISTS `shop_1`;\n", 'mysql drop';
for my $bad ([qw(drop mysql)], [qw(drop information_schema)], ['create', 'a`b'], ['create', 'a;b'], ['create', ''],
             [qw(create a b)], [qw(shell x)], [qw(databases x)]) {
  ($rc, $calls) = run('mysql', @$bad);
  is $rc, 2, "mysql refused: @$bad";
  is $calls, '', '...nothing run';
}
($rc, $calls) = feed_calls("it's a \\ pw\n", qw(mysql root-password));
is $rc, 0, 'mysql root-password';
like $calls, qr{^ALTER USER 'root'\@'localhost' IDENTIFIED VIA unix_socket OR mysql_native_password USING PASSWORD\('it\\'s a \\\\ pw'\);\nFLUSH PRIVILEGES;$}m,
  '...quotes and backslashes escaped';
($rc, $calls) = feed_calls("a\tb\n", qw(mysql root-password));
is $rc, 2, '...control characters refused';

# iscsi: the backing file in a volume, made by the helper.
mkdir $_ for "$r/mnt/data", "$r/mnt/data/vol";
chmod 0755, "$r/mnt/data", "$r/mnt/data/vol";   # root's alone, whatever the umask
mkdir "$r/etc/easynas"; mkdir "$r/etc/easynas/tgt";
($rc, $calls) = run(qw(iscsi create data vol disk1 2M iqn.2026-01.nas:disk1 192.168.1.0/24));
is $rc, 0, 'iscsi create';
is -s "$r/mnt/data/vol/disk1", 2 << 20, '...a 2M backing file';
is((stat "$r/mnt/data/vol/disk1")[2] & 07777, 0600, '...0600');
like $calls, qr{^tgt-setup-lun -n iqn.2026-01.nas:disk1 -d $r/mnt/data/vol/disk1 192.168.1.0/24$}m, '...the LUN';
is slurp("$r/etc/easynas/tgt/targets.conf"), "<target iqn.x:t>\n", '...and the targets saved';
($rc) = run(qw(iscsi create data vol disk1 2M iqn.2026-01.nas:disk1));
is $rc, 1, 'iscsi create: an existing file is not reused';
symlink "$r/etc/easynas/tgt/targets.conf", "$r/mnt/data/vol/link";
($rc) = run(qw(iscsi create data vol link 1M iqn.x:l));
ok $rc == 1 && slurp("$r/etc/easynas/tgt/targets.conf") eq "<target iqn.x:t>\n", '...nor a link: nothing written through it';
put("$d/fail-tgt-setup-lun", '');
($rc) = run(qw(iscsi create data vol disk2 1M iqn.x:d2));
ok $rc == 1 && !-e "$r/mnt/data/vol/disk2", 'tgt-setup-lun failing: the file is removed';
unlink "$d/fail-tgt-setup-lun";
($rc, $calls) = run(qw(iscsi create-nocow data vol disk3 1M iqn.x:d3));
is $rc, 0, 'iscsi create-nocow';
like $calls, qr{^chattr \+C \Q$r\E/mnt/data/vol/disk3\n(?:.*\n)*tgt-setup-lun -n iqn.x:d3 }m, '...no copy-on-write, set before the LUN';
is -s "$r/mnt/data/vol/disk3", 1 << 20, '...and the file is its size';
($rc, $calls) = run(qw(iscsi create data vol disk4 1M iqn.x:d4));
unlike $calls, qr/^chattr/m, '...only when asked';
put("$d/fail-chattr", '');
($rc, $calls) = run(qw(iscsi create-nocow data vol disk5 1M iqn.x:d5));
ok $rc == 1 && !-e "$r/mnt/data/vol/disk5", 'no copy-on-write failing: no file';
unlike $calls, qr/^tgt-setup-lun/m, '...and no LUN';
unlink "$d/fail-chattr";
for my $bad ([qw(create data nosuch d 1M iqn.x:a)], [qw(create ROOT vol d 1M iqn.x:a)], [qw(create data vol ../d 1M iqn.x:a)],
             [qw(create data vol -d 1M iqn.x:a)], [qw(create data vol d 0M iqn.x:a)], [qw(create data vol d 1T iqn.x:a)],
             [qw(create data vol d 1M -x)], [qw(create data vol d 1M iqn.x:a ALL)], [qw(create data vol d 1M)],
             [qw(delete 1;2)], [qw(delete)], [qw(delete tid=1)]) {
  ($rc, $calls) = run('iscsi', @$bad);
  is $rc, 2, "iscsi refused: @$bad";
  is $calls, '', '...nothing run';
}
($rc, $calls) = run(qw(iscsi delete 3));
is $calls, "tgtadm --lld iscsi --op delete --force --mode target --tid 3\ntgt-admin --dump\n", 'iscsi delete, even in use, then the targets saved';
($rc, $calls) = run(qw(query iscsi-targets));
is $calls, "tgtadm --lld iscsi --op show --mode target\n", 'query iscsi-targets';

# ===================== zypper and the add-on queue =====================
# A fake zypper: records its arguments, prints "<out ...>", shows $d/lr for
# `lr -E`, and exits with the number in $d/zst when there is one.
put("$d/bin/zypper", "#!/bin/sh\necho \"zypper \$*\" >> $d/calls\ncase \"\$*\" in\n *' lr -E'*) cat $d/lr 2>/dev/null ;;\n *) echo \"<out \$*>\" ;;\nesac\n[ -e $d/zst ] && exit \$(cat $d/zst)\nexit 0\n");
for my $p (qw(addon-worker check-update)) {
  put("$d/bin/$p", "#!/bin/sh\necho \"$p \$*\" >> $d/calls\nexit 0\n");
}
chmod 0755, "$d/bin/zypper", "$d/bin/addon-worker", "$d/bin/check-update";
sub out_of { unlink "$d/calls"; open(my $p, '-|', $^X, $helper, @_) or die $!; local $/; my $o = <$p>; close $p; return ($? >> 8, $o, slurp("$d/calls")) }
my $Z = 'zypper --non-interactive';
put("$d/lr", "# | Alias | Name | Enabled\n--+--------+------+--------\n1 | EasyNAS | EasyNAS | Yes\n");
mkdir "$r/etc/easynas/addons";

($rc, $calls) = run(qw(zypper repos));
is $calls, "$Z --quiet --xmlout repos\n", 'zypper repos';
my ($o);
($rc, $o) = out_of(qw(zypper active-repo));
is $o, "EasyNAS\n", 'active-repo: the stable repo when the testing one is not enabled';
put("$d/lr", "1 | EasyNAS | EasyNAS | No\n2 | EasyNAS_Beta | EasyNAS_Beta | Yes\n");
($rc, $o) = out_of(qw(zypper active-repo));
is $o, "EasyNAS_Beta\n", '...the testing one when it is';
($rc, $calls) = run(qw(zypper refresh));
like $calls, qr/^$Z --quiet --gpg-auto-import-keys refresh EasyNAS_Beta$/m, 'refresh: the active channel by default';
($rc, $calls) = run(qw(zypper refresh EasyNAS));
like $calls, qr/^$Z --quiet --gpg-auto-import-keys refresh EasyNAS$/m, '...or the one named';
($rc, $calls) = run(qw(zypper addrepo EasyNAS_Beta));
is $calls, "$Z --quiet addrepo --refresh https://repo.easysys.io/easynas/testing/RPMS/ EasyNAS_Beta\n", 'addrepo: the helper has the address';
($rc, $calls) = run(qw(zypper addrepo EasyNAS));
like $calls, qr{ https://repo\.easysys\.io/easynas/stable/RPMS/ EasyNAS$}, '...the stable one too';
($rc, $calls) = run(qw(zypper removerepo EasyNAS_Beta));
is $calls, "$Z --quiet removerepo EasyNAS_Beta\n", 'removerepo';
# restore-repo: the stable channel, only where neither is configured.
{
  my $fake = slurp("$d/bin/zypper");
  my $with = sub {
    my ($xml, $st) = (@_, 0);
    put("$d/repos.xml", $xml);
    put("$d/bin/zypper", "#!/bin/sh\necho \"zypper \$*\" >> $d/calls\ncase \"\$*\" in *' repos') cat $d/repos.xml; exit $st ;; esac\nexit 0\n");
    chmod 0755, "$d/bin/zypper";
    ($rc, $calls) = run(qw(zypper restore-repo));
    return $calls;
  };
  my $list = "$Z --quiet --xmlout repos\n";
  my $add  = "$Z --quiet addrepo --refresh https://repo.easysys.io/easynas/stable/RPMS/ EasyNAS\n";
  my $os   = '<repo alias="Tumbleweed" enabled="1"><url>https://download.opensuse.org/tumbleweed/repo/oss</url></repo>';
  is $with->($os), $list . $add, 'restore-repo: neither channel there, stable is added';
  is $with->('', 6), $list . $add, '...or no repositories at all';
  is $with->("$os<repo alias=\"EasyNAS\" enabled=\"1\">"), $list, '...stable there: left alone';
  is $with->("$os<repo alias=\"EasyNAS_Beta\" enabled=\"1\">"), $list, '...testing too';
  is $with->("$os<repo alias=\"EasyNAS\" enabled=\"0\">"), $list, '...and one that is disabled';
  is $with->("$os<repo alias=\"mine\"><url>https://repo.easysys.io/easynas/testing/RPMS</url>"), $list, '...or under another name';
  is $with->($os, 7), $list, 'zypper failed: nothing is added';
  is $rc, 7, '...with its status';
  put("$d/bin/zypper", $fake);
  chmod 0755, "$d/bin/zypper";
}
($rc, $calls) = run(qw(zypper remove easynas-nfs));
is $calls, "$Z remove easynas-nfs\n", 'remove an add-on';
for my $bad ([qw(addrepo https://evil.example/rpms)], [qw(addrepo evil)], [qw(addrepo EasyNAS http://evil.example/)],
             [qw(removerepo openSUSE-Tumbleweed-Oss)], [qw(removerepo -a)], [qw(refresh -x)], [qw(refresh evil)],
             [qw(remove easynas)], [qw(remove bash)], [qw(remove -y)], ['remove', 'easynas-x y'], ['remove', 'easynas-nfs;reboot'],
             ['remove', 'easynas-' . ('a' x 65)], [qw(remove easynas-nfs easynas-ftp)], [qw(install easynas-nfs)],
             [qw(dup)], [qw(info bash)], [qw(info ../../etc/passwd)], [qw(repos x)], [qw(restore-repo EasyNAS_Beta)], [qw(addrepo)], []) {
  ($rc, $calls) = run('zypper', @$bad);
  is $rc, 2, "zypper refused: @$bad";
  is $calls, '', '...nothing run';
}

# The lists the pages read, written by the helper.
my $cat = "$r/etc/easynas/addons";
($rc, $calls) = run(qw(zypper update-list));
is $rc, 0, 'update-list';
like $calls, qr/--xmlout lu -a --repo EasyNAS_Beta$/m, '...for the active channel';
is slurp("$cat/easynas.updates"), "<out --non-interactive --quiet --xmlout lu -a --repo EasyNAS_Beta>\n", '...written to the catalog';
($rc) = run(qw(zypper addon-list));
is slurp("$cat/easynas.addons"), "<out --non-interactive --quiet --xmlout search easynas>\n", 'addon-list';
($rc) = run(qw(zypper info easynas-nfs));
is slurp("$cat/easynas-nfs.addon"), "<out --non-interactive --xmlout info easynas-nfs>\n", 'info <add-on>';
($rc) = run(qw(zypper info easynas));
ok -f "$cat/easynas.addon", '...and the core';
put("$d/zst", "7\n");
put("$cat/easynas.updates", "old\n");
($rc) = run(qw(zypper update-list));
is $rc, 7, 'zypper locked: its status';
is slurp("$cat/easynas.updates"), "old\n", '...and the list is left as it was';
put("$d/zst", "104\n");
($rc) = run(qw(zypper info easynas-nfs));
is $rc, 0, 'zypper: "nothing found" (104) still has an answer to keep';
unlink "$d/zst";
my @tmp = grep { /easynas-root\.\d+$/ } do { opendir(my $dh, $cat); readdir $dh };
is scalar @tmp, 0, 'no temporary file left in the catalog';
symlink "$r/etc/hostname", "$cat/easynas-link.addon";
($rc) = run(qw(zypper info easynas-link));
is $rc, 2, 'a link where a list goes is refused';

($rc, $calls) = run(qw(addons enqueue install easynas-nfs));
is $calls, "addon-worker enqueue install easynas-nfs\n", 'addons enqueue';
($rc, $calls) = run(qw(addons enqueue update easynas));
is $calls, "addon-worker enqueue update easynas\n", '...the core too';
($rc, $calls) = run(qw(addons start));
is $calls, "systemd-run --collect --quiet $d/bin/addon-worker\n", 'addons start: in its own unit';
($rc, $calls) = run(qw(addons check));
is $calls, "systemd-run --collect --quiet $d/bin/check-update\n", 'addons check';
for my $bad ([qw(enqueue remove easynas-nfs)], [qw(enqueue install bash)], [qw(enqueue install)], [qw(enqueue install easynas-x;y)],
             [qw(enqueue install -rf)], [qw(enqueue)], [qw(start now)], [qw(check x)], [qw(run)], []) {
  ($rc, $calls) = run('addons', @$bad);
  is $rc, 2, "addons refused: @$bad";
  is $calls, '', '...nothing run';
}

# ===================== Settings: clock, snapshots, port =====================
for my $p (qw(date hwclock snapper web-port)) {
  put("$d/bin/$p", "#!/bin/sh\necho \"$p \$*\" >> $d/calls\n[ -e $d/fail-$p ] && exit 4\n[ \"$p \$*\" = 'snapper -c root get-config' ] && echo 'NUMBER_LIMIT | 10'\nexit 0\n");
  chmod 0755, "$d/bin/$p";
}
($rc, $calls) = run(qw(system date 2026-11-29 18:05));
is $rc, 0, 'system date';
is $calls, "date -s 2026-11-29 18:05:00\nhwclock --systohc\n", '...then the hardware clock';
($rc, $calls) = run(qw(system date 2024-02-29 00:00));
is $calls, "date -s 2024-02-29 00:00:00\nhwclock --systohc\n", 'a leap day';
put("$d/fail-date", '');
($rc, $calls) = run(qw(system date 2026-11-29 18:05));
is $rc, 1, 'date failing: the helper fails';
is $calls, "date -s 2026-11-29 18:05:00\n", '...and the hardware clock is left alone';
unlink "$d/fail-date";
put("$d/fail-hwclock", '');
($rc) = run(qw(system date 2026-11-29 18:05));
is $rc, 0, 'a machine with no hardware clock: still set';
unlink "$d/fail-hwclock";
for my $bad ([qw(date 2026-02-30 10:00)], [qw(date 2025-02-29 10:00)], [qw(date 2026-13-01 10:00)], [qw(date 2026-00-10 10:00)],
             [qw(date 2026-11-29 24:00)], [qw(date 2026-11-29 10:60)], [qw(date 1999-01-01 10:00)], [qw(date 2101-01-01 10:00)],
             [qw(date 2026-11-29)], ['date', '2026-11-29', '10:00:00'], ['date', '2026-11-29 10:00', '+1 day'], ['date', '@0', '10:00'],
             ['date', "2026-11-29\n", '10:00'], [qw(date next monday)], [qw(timezone UTC)], [qw(snapshots 0)], [qw(snapshots 101)],
             [qw(snapshots -1)], [qw(snapshots 5;reboot)], [qw(snapshots)], [qw(snapshots 1 2)], [qw(web-port now)], []) {
  ($rc, $calls) = run('system', @$bad);
  is $rc, 2, "system refused: @$bad";
  is $calls, '', '...nothing run';
}
for my $arg ("smb.service\n", "5\n", "nas\n", "data\r") {
  for my $cmd (['service', 'start'], ['system', 'snapshots'], ['hostname'], ['fs', 'mount'], ['zypper', 'refresh']) {
    ($rc, $calls) = run(@$cmd, $arg);
    is $rc, 2, "refused: @$cmd with a line break in the argument";
  }
}
($rc, $calls) = run(qw(system snapshots 7));
is $calls, "snapper -c root set-config NUMBER_LIMIT=7 NUMBER_CLEANUP=yes\n", 'system snapshots';
($rc, $calls) = run(qw(system snapshots 010));
like $calls, qr/NUMBER_LIMIT=10 /, '...a number, not an octal';
($rc, $calls) = run(qw(system web-port));
is $calls, "systemd-run --collect --quiet $d/bin/web-port --apply\n", 'system web-port: in its own unit';
($rc, $o) = out_of(qw(query snapper-config));
like $o, qr/NUMBER_LIMIT \| 10/, 'query snapper-config';
unlink "$d/bin/snapper";
($rc, $o, $calls) = out_of(qw(query snapper-config));
is $rc, 1, 'no snapper: no answer';
is $o, '', '...and nothing printed';
($rc) = run(qw(system snapshots 5));
is $rc, 1, 'no snapper: snapshots does nothing';

# ===================== the file manager =====================
# Fake setpriv, perl and files-helper record what they were given (and stdin).
put("$d/bin/setpriv", "#!/bin/sh\necho \"setpriv \$*\" >> $d/calls\nwhile [ \"\$1\" != -- ]; do shift; done; shift\nexec \"\$@\"\n");
put("$d/bin/perl", "#!/bin/sh\necho \"perl \$*\" >> $d/calls\ncat >> $d/calls\nexit 0\n");
chmod 0755, "$d/bin/setpriv", "$d/bin/perl";
my $root_mnt = "$r/mnt";
($rc, $calls) = run(qw(files 0 list /pool/data));
is $rc, 0, 'files, for the administrator';
is $calls, "perl $d/bin/files-helper $root_mnt list /pool/data\n", '...files-helper on the volumes, no setpriv: root';
($rc, $calls) = run('files', '0', 'rename', '/pool/data/a b', "new\nname");
like $calls, qr{^perl \S+ \Q$root_mnt\E rename /pool/data/a b new\nname$}m, 'names are passed as they are: a file name can hold anything';
($rc, $calls) = feed_calls("chunk of a file\n", qw(files 0 put /pool/data f 0 15 0));
like $calls, qr/chunk of a file/, 'stdin goes through (an upload)';
for my $op (qw(list stat read zipcheck zip mkdir mkdirs rename delete move copy put)) {
  ($rc) = run('files', 0, $op, '/x');
  is $rc, 0, "op $op is allowed";
}
for my $bad ([qw(0 exec /x)], [qw(0 sh -c id)], [qw(0 --help)], [qw(0)], [], [qw(0 LIST /x)], ['0', '../../bin/sh'], ['0', '']) {
  ($rc, $calls) = run('files', @$bad);
  is $rc, 2, "files refused: @$bad";
  is $calls, '', '...nothing run';
}
for my $uid (qw(1 99 999 60001 63120 65000 65534 4294967296 -1 abc 1e3), '', ' 0', '00000x') {
  ($rc, $calls) = run('files', $uid, 'list', '/x');
  is $rc, 2, "files refused for uid '$uid'";
  is $calls, '', '...nothing run';
}
SKIP: {
  skip 'no NAS-range account here', 6 unless $nas_user && defined $nas_uid;
  my $gid = (getpwuid($nas_uid))[3];
  # Its groups come from the local group file only (never winbind's)
  put("$r/etc/group", "root:x:0:\nusers:x:100:\nstaff:x:1003:x$nas_user,$nas_user\nsales:x:1004:x$nas_user\nwheel:x:10:$nas_user\nbad:x:zz:$nas_user\n");
  ($rc, $calls) = run('files', $nas_uid, 'list', '/pool/data');
  is $rc, 0, 'files, for a NAS account';
  my %seen; my $want = join ',', grep { !$seen{$_}++ } $gid, 1003, 10;
  # (the fake setpriv runs what follows `--`, and the fake perl logs its own line)
  is $calls, "setpriv --reuid $nas_uid --regid $gid --groups $want -- $d/bin/perl $d/bin/files-helper $root_mnt list /pool/data\n"
           . "perl $d/bin/files-helper $root_mnt list /pool/data\n",
     '...dropped to its uid, gid and its groups in the local group file, then files-helper';
  unlink "$r/etc/group";
  ($rc, $calls) = run('files', $nas_uid, 'list', '/pool/data');
  like $calls, qr/^setpriv --reuid $nas_uid --regid $gid --groups $gid --/, 'no group file: its primary group only';
  ($rc, $calls) = run('files', "0$nas_uid", 'list', '/x');
  like $calls, qr/--reuid $nas_uid /, 'a uid with leading zeros is the same account';
  ($rc, $calls) = run('files', $nas_uid + 1000000 > 60000 ? 60000 : $nas_uid + 1, 'list', '/x');
  ok $rc == 2 || $calls =~ /setpriv/, 'another uid: a real NAS account or refused';
  my $other = (getpwnam('root'))[2];
  ($rc, $calls) = run('files', 1, 'list', '/x');
  is $rc, 2, 'a system uid is refused';
}

# ===================== Samba: openSUSE's stock shares go, plain shares are the NAS users' =====================
{
  my $stock = <<'SMB';
# smb.conf is the main Samba configuration file.
[global]
	workgroup = WORKGROUP
	passdb backend = tdbsam
	map to guest = Bad User
	include = /etc/samba/easynas-directory.conf
[homes]
	comment = Home Directories
	valid users = %S, %D%w%S
	browseable = No
	read only = No
[profiles]
	comment = Network Profiles Service
	path = %H
	read only = No
[users]
	comment = All users
	path = /home
	read only = No
[groups]
	comment = All groups
	path = /home/groups
[printers]
	comment = All Printers
	path = /var/tmp
	printable = Yes
[print$]
	comment = Printer Drivers
	path = /var/lib/samba/drivers
	write list = @ntadmin root
#### Media ####
[Media]
path = /mnt/pool/Media
guest ok = no
comment = Media
#### open ####
[open]
path = /mnt/pool/open
guest ok = yes
force user = nobody
comment = open
#### users ####
[users]
path = /mnt/pool/users
valid users = @staff
comment = users
SMB
  my $had = -e $smb ? slurp($smb) : undef;
  put($smb, $stock);
  ($rc, $calls) = run(qw(samba upgrade));
  is $rc, 0, 'samba upgrade';
  my $now = slurp("$r/etc/samba/smb.conf");
  unlike $now, qr/^\s*\[(homes|profiles|groups|printers|print\$)\]/m, '...openSUSE\'s shares are gone';
  unlike $now, qr{/home|/var/tmp|drivers}, '...with their lines';
  like $now, qr/\[global\]\n\tworkgroup = WORKGROUP\n\tpassdb backend = tdbsam\n\tmap to guest = Bad User\n\tinclude = \S+\n#### Media ####/,
     '...[global] stays as it was';
  like $now, qr/^#### Media ####\n\[Media\]\npath = \/mnt\/pool\/Media\nguest ok = no\nvalid users = \@users\ncomment = Media\n/m,
     '...an EasyNAS plain share stays, for the NAS\'s users only';
  like $now, qr/^#### open ####\n\[open\]\npath = \/mnt\/pool\/open\nguest ok = yes\nforce user = nobody\ncomment = open\n/m,
     '...a guest share as it was';
  like $now, qr/^#### users ####\n\[users\]\npath = \/mnt\/pool\/users\nvalid users = \@staff\ncomment = users\n\z/m,
     '...even one named like a stock share, and its own group kept';
  ($rc) = run(qw(samba upgrade));
  is slurp("$r/etc/samba/smb.conf"), $now, 'again: nothing more to do';
  for my $bad ([qw(samba)], [qw(samba upgrade now)], [qw(samba drop-defaults)], [qw(samba restart)]) {
    ($rc) = run(@$bad);
    is $rc, 2, "refused: @$bad";
  }
  unlink "$r/etc/samba/smb.conf";
  ($rc) = run(qw(samba upgrade));
  is $rc, 0, 'no smb.conf (Samba not installed): nothing to do';
  ok !-e "$r/etc/samba/smb.conf", '...none made';
  put($smb, $had) if defined $had;
}

# ===================== the console menu: power, update, reinstall =====================
($rc, $calls) = run(qw(service stop easynas.socket));
is $calls, "stop easynas.socket\n", 'the console stops the web interface\'s socket...';
($rc, $calls) = run(qw(service restart network.service));
is $calls, "restart network.service\n", '...and restarts the network';

($rc, $calls) = run(qw(power reboot));
is $rc, 0, 'power reboot';
is $calls, "stop NetworkManager.service\nstop smb.service\nreboot\n", '...each add-on\'s service stops first, then the machine goes';
($rc, $calls) = run(qw(power shutdown));
is $calls, "stop NetworkManager.service\nstop smb.service\npoweroff\n", 'power shutdown: poweroff';
put("$d/fail", '');
($rc, $calls) = run(qw(power reboot));
is $rc, 3, 'a service that will not stop does not stop the reboot (and systemctl\'s status is the answer)';
like $calls, qr/^reboot$/m, '...it still goes down';
unlink "$d/fail";
for my $bad ([], [qw(halt)], [qw(reboot now)], [qw(-h)], [qw(poweroff)], ['reboot;id'], ["reboot\n"]) {
  ($rc, $calls) = run('power', @$bad);
  is $rc, 2, "power refused: @$bad";
  is $calls, '', '...nothing run';
}

($rc, $calls) = run(qw(zypper update-easynas));
is $calls, "zypper update easynas*\n", 'update-easynas: zypper\'s own prompt (no --non-interactive)';
($rc, $calls) = run(qw(zypper reinstall easynas easynas-nfs easynas-fs-files));
is $calls, "$Z install --force easynas easynas-nfs easynas-fs-files\n", 'reinstall';
for my $bad ([qw(reinstall)], [qw(reinstall bash)], [qw(reinstall easynas bash)], [qw(reinstall -y)], ['reinstall', 'easynas;id'],
             ['reinstall', ('easynas-a') x 301], [qw(update-easynas now)]) {
  ($rc, $calls) = run('zypper', @$bad);
  is $rc, 2, "zypper refused: " . substr("@$bad", 0, 40);
  is $calls, '', '...nothing run';
}

# ===================== iSCSI: a volume only root can change =====================
# tgtd (root) opens a backing file by path each time: a link swapped in by
# someone who can write in the volume would serve any file or disk.
mkdir "$r/mnt/shared"; chmod 0755, "$r/mnt/shared";
mkdir "$r/mnt/shared/vol"; chmod 0777, "$r/mnt/shared/vol";
mkdir "$r/mnt/grp"; chmod 0775, "$r/mnt/grp"; mkdir "$r/mnt/grp/vol"; chmod 0755, "$r/mnt/grp/vol";
mkdir "$r/mnt/okfs"; chmod 0755, "$r/mnt/okfs"; mkdir "$r/mnt/okfs/vol"; chmod 0755, "$r/mnt/okfs/vol";
for my $bad (['shared', 'vol', 'the volume'], ['okfs', 'vol', 'sticky is not enough', 01777], ['grp', 'vol', 'the filesystem']) {
  my ($fsn, $v, $what, $mode) = @$bad;
  chmod $mode, "$r/mnt/okfs/vol" if $mode;
  ($rc, $calls) = run('iscsi', 'create', $fsn, $v, 'lun', '1M', 'iqn.x:u');
  is $rc, 2, "iscsi create refused: $what is writable by others";
  ok !-e "$r/mnt/$fsn/$v/lun", '...no backing file made';
  unlike $calls, qr/^tgt-setup-lun/m, '...no LUN';
  chmod 0755, "$r/mnt/okfs/vol";
}
($rc, $calls) = run(qw(iscsi create okfs vol lun 1M iqn.x:ok));
is $rc, 0, 'iscsi create: a volume that is root\'s alone';

# ...or "-": iSCSI's own volume on the filesystem, made if it isn't there
# (data is mounted, in proc/mounts)
($rc, $calls) = run(qw(iscsi create data - lun 1M iqn.x:own));
is $rc, 0, 'iscsi create on a filesystem: its own volume';
like $calls, qr{^btrfs subvolume create \Q$r\E/mnt/data/iscsi$}m, '...data/iscsi made';
is((stat "$r/mnt/data/iscsi")[2] & 07777, 0755, '...root\'s, 0755');
ok -f "$r/mnt/data/iscsi/lun", '...the disk file on it';
like $calls, qr{^tgt-setup-lun -n iqn.x:own -d \Q$r\E/mnt/data/iscsi/lun$}m, '...and the LUN';
($rc, $calls) = run(qw(iscsi create data - lun2 1M iqn.x:own2));
is $rc, 0, 'again';
unlike $calls, qr/^btrfs /m, '...the same volume, not a new one';
ok -f "$r/mnt/data/iscsi/lun2", '...the file on it';
# a volume "iscsi" that others can write in is someone else's: iscsi-2
chmod 0777, "$r/mnt/data/iscsi";
($rc, $calls) = run(qw(iscsi create data - lun3 1M iqn.x:own3));
is $rc, 0, 'its volume taken by someone else';
like $calls, qr{^btrfs subvolume create \Q$r\E/mnt/data/iscsi-2$}m, '...iscsi-2 made';
ok -f "$r/mnt/data/iscsi-2/lun3" && !-e "$r/mnt/data/iscsi/lun3", '...the file there, not in the other';
chmod 0755, "$r/mnt/data/iscsi";
# refused before anything is made
my $mounts = slurp("$r/proc/mounts");
mkdir "$r/mnt/three"; chmod 0755, "$r/mnt/three";
put("$r/proc/mounts", $mounts . "/dev/sdx $r/mnt/grp btrfs rw 0 0\n/dev/sdy $r/mnt/three btrfs rw 0 0\n");
for my $bad ([qw(okfs - x 1M iqn.x:a), 'not mounted', qr/the file system okfs is not mounted/],
             [qw(grp - x 1M iqn.x:a), 'others can write in it', qr/the file system grp must belong to root/],
             [qw(data - ../x 1M iqn.x:a), 'a bad file name', qr/not a file name/],
             [qw(data - x 0M iqn.x:a), 'a bad size', qr/bad size/],
             [qw(ROOT - x 1M iqn.x:a), 'the system disk', qr/./]) {
  my ($why, $err) = splice @$bad, 5;
  open(my $keep, '>&', \*STDERR) or die $!; open(STDERR, '>', "$d/err") or die $!;
  ($rc, $calls) = run('iscsi', 'create', @$bad);
  open(STDERR, '>&', $keep) or die $!;
  is $rc, 2, "iscsi create on a filesystem refused: $why";
  like slurp("$d/err"), $err, '...and says so (the page reads it)';
  unlike $calls, qr/^(?:btrfs|tgt-setup-lun) /m, '...nothing made';
}
# the page reads which volume others can write in
chmod 0777, "$r/mnt/okfs/vol";
open(my $keep, '>&', \*STDERR) or die $!; open(STDERR, '>', "$d/err") or die $!;
($rc) = run(qw(iscsi create okfs vol y 1M iqn.x:y));
open(STDERR, '>&', $keep) or die $!;
chmod 0755, "$r/mnt/okfs/vol";
like slurp("$d/err"), qr{the volume okfs/vol must belong to root}, 'a volume others can write in: named';
put("$d/fail-btrfs", '');
($rc, $calls) = run(qw(iscsi create three - x 1M iqn.x:a));
unlink "$d/fail-btrfs";
is $rc, 1, 'a volume that cannot be made: fails';
unlike $calls, qr/^tgt-setup-lun /m, '...no LUN';
put("$r/proc/mounts", $mounts);

# check: what the tgtd unit runs before it starts the daemon
my $targets = "$r/etc/easynas/tgt/targets.conf";
sub targets { put($targets, "default-driver iscsi\n\n" . join('', map { "<target iqn.x:t$_->[0]>\n    backing-store $_->[1]\n</target>\n\n" } @_)) }
targets([1, '/mnt/okfs/vol/lun'], [2, '/dev/sdz'], [3, '/mnt/okfs/vol/not-made-yet']);
($rc, $calls) = run(qw(iscsi check));
is $rc, 0, 'iscsi check: files in a safe volume (and a disk elsewhere, and one not made yet)';
put("$targets", '');
unlink $targets;
($rc) = run(qw(iscsi check));
is $rc, 0, '...nothing saved yet: nothing to check';
symlink "$r/etc/hostname", "$r/mnt/okfs/vol/swapped";
targets([4, '/mnt/okfs/vol/swapped']);
($rc) = run(qw(iscsi check));
is $rc, 1, 'iscsi check: a backing file that is a link stops tgtd';
chmod 0777, "$r/mnt/okfs/vol";
targets([1, '/mnt/okfs/vol/lun']);
($rc) = run(qw(iscsi check));
is $rc, 1, '...and so does one in a volume others can write in (made before this was checked)';
chmod 0755, "$r/mnt/okfs/vol";
targets([5, '/mnt/okfs/vol/../../etc/x']);
($rc) = run(qw(iscsi check));
is $rc, 1, '...and a ".." in the path';
targets([6, '/mnt/okfs/vol/lun'], [7, '/mnt/okfs/vol/sub/deep']);
mkdir "$r/mnt/okfs/vol/sub"; chmod 0755, "$r/mnt/okfs/vol/sub";
($rc) = run(qw(iscsi check));
is $rc, 0, 'a deeper path in safe directories is fine';
chmod 0777, "$r/mnt/okfs/vol/sub";
($rc) = run(qw(iscsi check));
is $rc, 1, '...every directory on the way counts';
chmod 0755, "$r/mnt/okfs/vol/sub";
($rc) = run(qw(iscsi check extra));
is $rc, 2, 'iscsi check: no arguments';
unlink $targets, "$r/mnt/okfs/vol/swapped";

# ===================== the root account's password (the console shell) =====================
# The caller's cgroup says whether it is the web interface (easynas.service).
my $cg = "$d/cgroup";
$ENV{EASYNAS_CGROUP_FILE} = $cg;
sub cgroup { put($cg, "0::$_[0]\n") }
my $rootpw_hash = crypt('old password', '$6$abcdefgh$');
$rootpw_hash = crypt('old password', 'ab') unless $rootpw_hash =~ /^\$6\$/;   # no SHA-512 crypt here: the older kind does as well
sub shadow_root { put("$r/etc/shadow", "daemon:*:19000::::::\nroot:$_[0]:19000:0:99999:7:::\n") }

cgroup('/user.slice/user-1000.slice/session-3.scope');
shadow_root('*');
($rc, $o) = out_of(qw(root-password status));
is $o, "locked\n", 'status: locked while root\'s password is *';
shadow_root('!');
($rc, $o) = out_of(qw(root-password status));
is $o, "locked\n", '...or !';
shadow_root($rootpw_hash);
($rc, $o) = out_of(qw(root-password status));
is $o, "set\n", '...set when it has a hash';

shadow_root('*');
($rc, $calls) = feed_calls("a new password\n", qw(root-password set));
is $rc, 0, 'set, while locked: from the console';
like $calls, qr/^root:a new password$/m, '...root\'s password goes to chpasswd on stdin';
for my $bad ("short\n", ('x' x 129) . "\n", "tab\there-ok\n", "\n", '') {
  ($rc, $calls) = feed_calls($bad, qw(root-password set));
  is $rc, 2, 'refused: a password that is ' . (length($bad) > 100 ? 'too long' : $bad eq '' ? 'missing' : 'too short or has a control character');
  is $calls, '', '...chpasswd not run';
}

shadow_root($rootpw_hash);
($rc, $calls) = feed_calls("new password 1\n", qw(root-password set));
is $rc, 2, 'once set, only a new password (no current one): refused';
is $calls, '', '...chpasswd not run';
($rc, $calls) = feed_calls("wrong password\nnew password 1\n", qw(root-password set));
is $rc, 3, 'a wrong current password: 3';
is $calls, '', '...chpasswd not run';
($rc, $calls) = feed_calls("old password\nnew password 1\n", qw(root-password set));
is $rc, 0, 'the current password, and a new one';
like $calls, qr/^root:new password 1$/m, '...changed';
($rc, $calls) = feed_calls("old password\nshort\n", qw(root-password set));
is $rc, 2, 'the new password has to be long enough here too';

# Not from the web interface, nor from anything it started
for my $web ('/system.slice/easynas.service', '/system.slice/easynas.service/child', '/system.slice/easynas.service ') {
  cgroup($web);
  shadow_root('*');
  ($rc, $calls) = feed_calls("a new password\n", qw(root-password set));
  is $rc, 2, "refused for the web interface ($web)";
  is $calls, '', '...chpasswd not run';
  shadow_root($rootpw_hash);
  ($rc, $calls) = feed_calls("old password\nnew password 1\n", qw(root-password set));
  is $rc, 2, '...even with the current password';
}
for my $other ('/system.slice/easynas-lxc-create-x.service', '/system.slice/not-easynas.service', '/user.slice/user-1000.slice/session-3.scope', '/') {
  cgroup($other);
  shadow_root('*');
  ($rc) = feed_calls("a new password\n", qw(root-password set));
  is $rc, 0, "allowed from $other";
}
unlink $cg;
($rc) = feed_calls("a new password\n", qw(root-password set));
is $rc, 0, 'no cgroup information (no systemd): not taken for the web interface';
for my $bad ([], [qw(unlock)], [qw(set extra)], [qw(status extra)]) {
  ($rc) = feed_calls("a new password\n", 'root-password', @$bad);
  is $rc, 2, "refused: root-password @$bad";
}
unlink "$r/etc/shadow";

# ===================== reset factory =====================
# firstboot makes the files again; the fake records that it ran and what was gone by then.
put("$d/bin/firstboot", "#!/bin/sh\necho \"firstboot\" >> $d/calls\nfor f in admin.conf easynas.cert easynas.conf; do [ -e $r/etc/easynas/\$f ] && echo \"still-there \$f\" >> $d/calls; done\n[ -e $d/fail-firstboot ] && exit 4\nexit 0\n");
chmod 0755, "$d/bin/firstboot";
sub seed_conf { mkdir "$r/etc/easynas"; put("$r/etc/easynas/$_", "x\n") for qw(admin.conf wizard.done notice.agreed easynas.lang easynas.conf easynas.cert easynas.key session.secret notify.conf home.json background twofactor.json easynas.other nas.id stats.off);
  mkdir $_ for "$r/var", "$r/var/lib", "$r/var/lib/easynas", "$r/var/lib/easynas/notices";
  put("$r/var/lib/easynas/notices/1800000000-a.notice", "time=1\n"); put("$r/var/lib/easynas/notify.state", "updates=1\n") }
sub left_in_conf { opendir(my $dh, "$r/etc/easynas") or return ''; join ' ', sort grep { !/^\./ } readdir $dh }
mkdir $_ for "$r/sys/class/net/eth1", "$r/sys/class/net/eth1/device";
put("$d/nm-up-eth1", "$U1\n");
put("$d/nm-up-lxcbr0", "$U2\n");
unlink "$d/lr";
cgroup('/user.slice/user-1000.slice/session-3.scope');

put("$d/addons/tftp.easynas", "<addon>\n <service>easynas-tftp.service</service>\n</addon>\n");
mkdir $_ for map { "$r$_" } qw(/etc/cron.d /etc/raddb /etc/easynas/raddb /etc/easynas/tgt /etc/easynas/rsyncd /mnt/data/vol/.easynas /mnt/data/plain /elsewhere /elsewhere/.easynas);
put("$r/etc/passwd", "root:x:0:0::/root:/bin/bash\neasynas:x:1000:1000::/easynas:/x\nalice:x:1001:100::/mnt:/bin/bash\nbob:x:1002:100::/mnt:/bin/bash\nnobody:x:65534:65534::/:/x\ndaemon:x:2:2::/:/x\n");
put("$r/etc/group", "root:x:0:\nusers:x:100:\neasynas:x:1000:\nstaff:x:1003:alice\nnogroup:x:65534:\n");
sub seed_shares {
  put("$r/etc/samba/smb.conf", "[global]\nworkgroup = WORKGROUP\n#### one ####\n[one]\npath = /mnt/data/vol\ncomment = one\n#### two ####\n[two]\npath = /mnt/data/vol\ncomment = two\n[mine]\npath = /srv\n");
  put("$r/etc/exports", "# exports\n/mnt/data/vol *(rw,sync,no_subtree_check)\n/srv/other *(ro)\n");
  put("$r/etc/easynas/rsyncd/rsyncd.conf", "use chroot = yes\n[backup]\npath = /mnt/data/vol\n");
  put("$r/etc/easynas/rsyncd/rsyncd.secrets", "u:p\n");
  put("$r/etc/easynas/raddb/clients.conf", "client ap {\n}\n");
  put("$r/etc/raddb/clients.conf", "# shipped\n");
  put("$r/etc/easynas/minidlna", "media_dir=/mnt/data\n");
  put("$r/etc/easynas/tgt/targets.conf", "<target x>\n</target>\n");
  put("$r/etc/easynas/tftp", "TFTP_DIRECTORY=/mnt/data\n");
  put("$r/etc/cron.d/easynas.cron", "0 1 * * * root x\n");
  put("$r/mnt/data/vol/.easynas/$_.share", "x\n") for qw(smb nfs rsyncd);
  put("$r/elsewhere/.easynas/smb.share", "x\n");
}
symlink "$r/elsewhere", "$r/mnt/data/link";

seed_conf();
seed_shares();
put("$d/bin/download", "#!/bin/sh\necho \"download \$*\" >> $d/calls\nexit 0\n");
chmod 0755, "$d/bin/download";
($rc, $calls) = run(qw(reset factory));
is $rc, 0, 'reset factory: from the console';
like $calls, qr/^download reset$/m, '...Download Station forgets its settings and list';
like slurp("$r/var/lib/easynas/last-ids"), qr/^user 1002$/m, '...the accounts\' numbers are not given out again: the folders\' lists stay';
unlink "$r/var/lib/easynas/last-ids";
unlike left_in_conf(), qr/\b(?:admin\.conf|wizard\.done|notice\.agreed|easynas\.lang|easynas\.conf|easynas\.cert|easynas\.key|session\.secret|notify\.conf|tftp)\b/, '...the web interface\'s own files are gone';
ok !-e "$r/var/lib/easynas/notices/1800000000-a.notice", '...the bell\'s alerts and messages';
ok !-e "$r/var/lib/easynas/notify.state", '...and what notify.pl last saw';
ok -d "$r/var/lib/easynas/notices", '...its directory kept';
like left_in_conf(), qr/\beasynas\.other\b/, '...others stay';
like left_in_conf(), qr/\bnas\.id\b/, '...and the NAS keeps its ID';
like left_in_conf(), qr/\bstats\.off\b/, '...and statistics stay off';
like $calls, qr/^firstboot$/m, '...first-boot setup makes them again';
unlike $calls, qr/still-there/, '...after they were removed';
like $calls, qr/^disable --now smb\.service$/m, '...add-on services are turned off';
like $calls, qr/^disable --now nmb\.service$/m, '...with Samba\'s browsing';
like $calls, qr/^disable --now easynas-tftp\.socket$/m, '...and TFTP\'s socket';
unlike $calls, qr/disable --now NetworkManager/, '...never the network';
is slurp("$r/etc/samba/smb.conf"), "[global]\nworkgroup = WORKGROUP\n[mine]\npath = /srv\n", '...EasyNAS\'s Samba shares go, the rest stays';
is slurp("$r/etc/exports"), "# exports\n/srv/other *(ro)\n", '...its NFS exports';
is slurp("$r/etc/easynas/rsyncd/rsyncd.conf"), "use chroot = yes\n", '...rsync modules';
is slurp("$r/etc/easynas/rsyncd/rsyncd.secrets"), '', '...rsync secrets';
is slurp("$r/etc/easynas/raddb/clients.conf"), "# shipped\n", '...RADIUS clients';
is slurp("$r/etc/easynas/tgt/targets.conf"), "# EasyNAS iSCSI targets: written by the iSCSI page (tgt-admin --dump).\n", '...iSCSI targets';
like slurp("$r/etc/easynas/minidlna"), qr/^port=8200\nfriendly_name=EasyNAS\n/m, '...DLNA settings';
ok !-e "$r/etc/cron.d/easynas.cron", '...scheduled jobs';
SKIP: {
  skip 'share markers open the directory through /proc/self/fd (Linux)', 1 unless -d '/proc/self/fd';
  ok !(grep { -e "$r/mnt/data/vol/.easynas/$_.share" } qw(smb nfs rsyncd)), '...the share markers';
}
ok -e "$r/elsewhere/.easynas/smb.share", '...not through a link';
like $calls, qr/^userdel -f -- alice$/m, '...the NAS users are deleted';
like $calls, qr/^userdel -f -- bob$/m, '...all of them';
unlike $calls, qr/^userdel .* (?:root|easynas|nobody|daemon)$/m, '...not the system\'s';
like $calls, qr/^groupdel -- staff$/m, '...the NAS groups';
unlike $calls, qr/^groupdel -- (?:root|users|easynas|nogroup)$/m, '...not the system\'s';
like $calls, qr/^nmcli con mod uuid $U0 ipv4\.method auto ipv4\.gateway  ipv4\.addresses  ipv4\.dns $/m, '...DHCP on eth0';
like $calls, qr/^nmcli con up uuid $U0$/m, '...and up';
like $calls, qr/^nmcli con mod uuid $U1 ipv4\.method auto/m, '...every interface';
unlike $calls, qr/nmcli .*(?:\blo\b|$U2)/, '...but not lo or the containers\' bridge';
like $calls, qr/^nmcli con delete uuid $U4$/m, '...and the Wi-Fi network is forgotten';
unlike $calls, qr/con (?:mod|up) uuid $U4/, '...not set to DHCP';
unlike $calls, qr/(?:addrepo|removerepo)/, '...the stable channel stays as it is';
like $calls, qr/--no-block restart easynas\.service/, '...the web interface restarts, queued';

# the factory texts are the ones an install writes
{
  my $spec = slurp("$FindBin::Bin/../easynas.spec");
  my ($dlna) = $spec =~ /cat > \/etc\/easynas\/minidlna << 'DLCONF'\n(.*?)DLCONF\n/s;
  is slurp("$r/etc/easynas/minidlna"), $dlna, 'DLNA: as the add-on\'s %post writes it';
  like $spec, qr/echo "# EasyNAS iSCSI targets: written by the iSCSI page \(tgt-admin --dump\)\."/, 'iSCSI too';
}

# On the testing channel: stable is added first, then testing goes
put("$d/lr", "1 | EasyNAS_Beta | EasyNAS_Beta | Yes\n");
seed_conf();
make_path("$r/etc/easynas/addons"); put("$r/etc/easynas/addons/easynas.updates", "testing's\n");
($rc, $calls) = run(qw(reset factory));
is $rc, 0, 'on the testing channel';
ok !-e "$r/etc/easynas/addons/easynas.updates", '...its updates are no longer listed';
like $calls, qr{^$Z --quiet removerepo EasyNAS\n$Z --quiet addrepo --refresh https://repo\.easysys\.io/easynas/stable/RPMS/ EasyNAS\n$Z --quiet removerepo EasyNAS_Beta$}m,
     '...the stable repo is added, then the testing one removed';
unlink "$d/lr";

# A step failing does not stop the others, and is reported
put("$d/fail-firstboot", '');
seed_conf();
($rc, $calls) = run(qw(reset factory));
is $rc, 1, 'a step that failed: 1';
like $calls, qr/restart easynas\.service/, '...the others still ran';
unlink "$d/fail-firstboot";
put("$d/lr", "1 | EasyNAS_Beta | EasyNAS_Beta | Yes\n");
put("$d/zst", "5");
seed_conf();
($rc, $calls) = run(qw(reset factory));
is $rc, 1, 'the stable repo could not be added: 1';
unlike $calls, qr/removerepo EasyNAS_Beta/, '...the testing one is kept';
unlink "$d/zst", "$d/lr";

# ===================== the clock: NTP (chrony) =====================
my $pool = "$r/etc/chrony.d/pool.conf";
put("$d/bin/chronyc", "#!/bin/sh\necho \"chronyc \$*\" >> $d/calls\ncat $d/tracking 2>/dev/null\n");
chmod 0755, "$d/bin/chronyc";
($rc, $calls) = run(qw(system ntp on time.example.com 192.168.7.11 2.opensuse.pool.ntp.org));
is $rc, 0, 'ntp on with three servers';
is slurp($pool), "# EasyNAS: the time servers chosen on the Settings page\nserver time.example.com iburst\nserver 192.168.7.11 iburst\npool 2.opensuse.pool.ntp.org iburst\n",
   '...in /etc/chrony.d/pool.conf, in place of openSUSE\'s (a pool as a pool)';
like $calls, qr/^enable chronyd\.service\nrestart chronyd\.service$/m, '...chrony enabled and restarted';
($rc) = run(qw(system ntp on));
is $rc, 0, 'ntp on, no servers';
ok !-e $pool, '...back to openSUSE\'s pool';
($rc, $calls) = run(qw(system ntp off));
is $calls, "disable --now chronyd.service\n", 'ntp off: chrony stopped';
for my $bad ([qw(system ntp on -x)], [qw(system ntp on time;reboot)], [qw(system ntp on a b c d)],
             [qw(system ntp on), 'two words'], [qw(system ntp off now)], [qw(system ntp bogus)]) {
  ($rc, $calls) = run(@$bad);
  is $rc, 2, "refused: @$bad";
  is $calls, '', '...nothing run';
}
put("$d/tracking", "Reference ID    : C3BD8CFA (195.189.140.250)\nStratum         : 3\nLeap status     : Normal\n");
($rc, my $nout) = out_of(qw(system ntp status));
is $nout, "on=yes\nservers=default\nsynced=yes\nsource=195.189.140.250\n", 'ntp status: on, in sync, its source';
put("$d/tracking", "Reference ID    : 7F7F0101 ()\nLeap status     : Not synchronised\n");
($rc, $nout) = out_of(qw(system ntp status));
like $nout, qr/^synced=no$/m, 'ntp status: not in sync';
put("$d/fail", '');
($rc, $nout) = out_of(qw(system ntp status));
is $nout, "on=no\nservers=default\n", 'ntp status: chrony off';
unlink "$d/fail", "$d/tracking";

# ===================== directory (Active Directory) =====================
put("$d/bin/net", <<"SH");
#!/bin/sh
echo "net \$*" >> $d/calls
case "\$1 \$2" in
  "ads lookup") [ -f $d/ad-lookup ] && cat $d/ad-lookup && exit 0; exit 1 ;;
  "ads info")   [ -f $d/ad-info ] && cat $d/ad-info; exit 0 ;;
  "ads join"|"ads leave")
    [ -e $d/fail-net ] && exit 1
    [ "\$PASSWD" = "Dom-P4ss!" ] || exit 1
    echo "net got the password" >> $d/calls ;;
esac
exit 0
SH
put("$d/bin/wbinfo", "#!/bin/sh\n[ -e $d/fail-wbinfo ] && exit 1\nexit 0\n");
chmod 0755, "$d/bin/net", "$d/bin/wbinfo";
mkdir $_ for "$r/etc/NetworkManager", "$r/usr", "$r/usr/etc";
put("$r/usr/etc/nsswitch.conf", "passwd:  compat systemd\ngroup:   compat [SUCCESS=merge] systemd\nhosts:   files dns\n");
unlink "$r/etc/nsswitch.conf";
put("$r/etc/hostname", "easynas\n");
my $smb_before = "[global]\n\tworkgroup = WORKGROUP\n\tsecurity = user\n\n[media]\n\tpath = /mnt/data/vol\n";
put("$r/etc/samba/smb.conf", $smb_before);
put("$d/ad-lookup", "Forest: lab.test\nDomain: lab.test\nDomain Controller: testdc.lab.test\nPre-Win2k Domain: LAB\n");
put("$d/ad-info", "LDAP server: 192.168.7.11\nServer time: Sat, 19 Dec 2026 16:11:00 UTC\nServer time offset: 2\nLast machine account password change: Thu, 01 Jan 1970 00:00:00 UTC\n");
my $dirconf = "$r/etc/samba/easynas-directory.conf";
my $nm = "$r/etc/NetworkManager/conf.d/90-easynas-directory.conf";


my $out;
($rc, $out, $calls) = out_of(qw(directory check 192.168.7.11 lab.test));
is $rc, 0, 'directory check: all fine';
like $out, qr/^domain=LAB$/m, '...the domain\'s short name';
like $out, qr/^realm=LAB\.TEST$/m, '...the realm, upper case';
like $calls, qr/^net ads lookup -S 192\.168\.7\.11$/m, '...asked the controller';
($rc, $out, $calls) = out_of(qw(directory check 192.168.7.11 other.test));
is $rc, 1, 'check: another domain at that address';
like $out, qr/^problem=.*LAB\.TEST, not OTHER\.TEST/m, '...says so';
put("$d/ad-info", "KDC server: 192.168.7.11\nServer time offset: -400\n");
($rc, $out, $calls) = out_of(qw(directory check 192.168.7.11 lab.test));
like $out, qr/^problem=the clock is -400 seconds off/m, 'check: the clock too far off';
put("$d/ad-info", "Server time offset: 2\nLast machine account password change: Thu, 01 Jan 1970 00:00:00 UTC\n");
put("$r/etc/hostname", "a-very-long-hostname\n");
($rc, $out, $calls) = out_of(qw(directory check 192.168.7.11 lab.test));
like $out, qr/^problem=the host name "a-very-long-hostname" is longer than 15/m, 'check: a host name over 15 characters';
put("$r/etc/hostname", "easynas\n");
unlink "$d/ad-lookup";
($rc, $out, $calls) = out_of(qw(directory check 192.168.7.11 lab.test));
like $out, qr/^problem=no domain controller answers at 192\.168\.7\.11$/m, 'check: nothing answers';
put("$d/ad-lookup", "Forest: lab.test\nDomain: lab.test\nDomain Controller: testdc.lab.test\nPre-Win2k Domain: LAB\n");

for my $bad ([qw(directory check 192.168.7.300 lab.test)], [qw(directory check 192.168.7.11 -lab.test)],
             [qw(directory check 192.168.7.11 lab)], [qw(directory check 192.168.7.11)],
             [qw(directory join 192.168.7.11 lab.test admin%pw)], [qw(directory join 192.168.7.11 lab.test -U)],
             [qw(directory leave)], [qw(directory status now)], [qw(directory bogus)]) {
  ($rc, $calls) = run(@$bad);
  is $rc, 2, "refused: @$bad";
  is $calls, '', '...nothing run';
}

# a failed join leaves nothing behind
unlink "$d/calls";
($rc, my $err) = feed("wrong\n", qw(directory join 192.168.7.11 lab.test Administrator));
is $rc, 1, 'join with a wrong password fails';
like $err, qr/the join failed/, '...says so';
is slurp("$r/etc/samba/smb.conf"), $smb_before, '...smb.conf as it was';
ok !-e $dirconf, '...no settings file';
ok !-e $nm, '...no DNS setting';

unlink "$d/calls";
($rc, $err) = feed("Dom-P4ss!\n", qw(directory join 192.168.7.11 lab.test Administrator));
$calls = slurp("$d/calls");
is $rc, 0, 'join' or diag $err;
like $calls, qr/^net ads join -U Administrator$/m, '...net ads join as the admin';
like $calls, qr/^net got the password$/m, '...the password in its environment';
unlike $calls, qr/P4ss/, '...never as an argument';
my $conf = slurp($dirconf);
like $conf, qr/^security = ads$/m, '...a domain member';
like $conf, qr/^realm = LAB\.TEST$/m, '...of LAB.TEST';
like $conf, qr/^idmap config LAB : backend = rid$/m, '...ids from the RID';
like $conf, qr/^idmap config LAB : range = 1000000-999999999$/m, '...from 1000000';
like $conf, qr/^winbind enum users = no$/m, '...domain accounts are not listed';
like $conf, qr/^# dc = 192\.168\.7\.11$/m, '...the controller noted';
is slurp("$r/etc/samba/smb.conf"),
   "[global]\n\tworkgroup = WORKGROUP\n\tsecurity = user\n\tinclude = /etc/samba/easynas-directory.conf\n\n[media]\n\tpath = /mnt/data/vol\n",
   '...included at the end of [global]; the share untouched';
like slurp($nm), qr/^servers=192\.168\.7\.11$/m, '...DNS through the controller';
like slurp($nm), qr/^searches=lab\.test$/m, '...searching the domain';
like slurp("$r/etc/nsswitch.conf"), qr/^passwd:  compat systemd winbind$/m, '...winbind after the local accounts';
like slurp("$r/etc/nsswitch.conf"), qr/^group:   compat \[SUCCESS=merge\] systemd winbind$/m, '...and groups';
like slurp("$r/etc/nsswitch.conf"), qr/^hosts:   files dns$/m, '...hosts untouched';
like $calls, qr/^enable winbind\.service$/m, '...winbind enabled';
like $calls, qr/^restart winbind\.service smb\.service$/m, '...and started with Samba';
like slurp($pool), qr/^server 192\.168\.7\.11 iburst$/m, '...the clock follows the controller';
like $calls, qr/^restart chronyd\.service$/m, '...chrony restarted';

($rc, $err) = feed("Dom-P4ss!\n", qw(directory join 192.168.7.11 lab.test Administrator));
is $rc, 2, 'a second join is refused';

($rc, $out, $calls) = out_of(qw(directory status));
like $out, qr/^joined=yes\nrealm=LAB\.TEST\ndomain=LAB\ncontroller=192\.168\.7\.11\ntrust=ok\ncontroller_answers=yes$/m, 'status: joined, trusted';
put("$d/fail-wbinfo", '');
($rc, $out, $calls) = out_of(qw(directory status));
like $out, qr/^trust=failed$/m, 'status: the trust broken';
unlink "$d/fail-wbinfo";

# The domain accounts EasyNAS uses: added on the Users and Groups pages.
# (A plain name is found locally first, then in the domain -- "use default
# domain" -- so getent-passwd holds both; LAB\\name asks the domain alone,
# getent-passwd-lab, and gets the plain name back, as winbind does.)
put("$d/bin/getent", <<"SH");
#!/bin/sh
f=$d/getent-\$1; k=\$2
case "\$k" in LAB\\\\*) f=$d/getent-\$1-lab; k=\${k#LAB\\\\} ;; esac
[ -f "\$f" ] || exit 2
k="\$k" awk -F: '\$1==ENVIRON["k"] || \$3==ENVIRON["k"] { print; found=1; exit } END { exit !found }' "\$f"
SH
put("$d/bin/gpasswd", "#!/bin/sh\necho \"gpasswd \$*\" >> $d/calls\n");
put("$d/bin/ntlm_auth", <<"SH");
#!/bin/sh
read -r line
echo "ntlm_auth \$*" >> $d/calls
echo "ntlm_auth got: \$line" >> $d/calls
[ "\$line" = "alice P%40ss%20w0rd%25" ] && echo OK || echo ERR
SH
chmod 0755, map { "$d/bin/$_" } qw(getent gpasswd ntlm_auth);
put("$d/getent-passwd", "alice:*:1011448:1000513:Alice Lab:/mnt:/bin/bash\nbob:*:1011449:1000513::/mnt:/bin/bash\nlocalguy:x:1001:100::/mnt:/bin/bash\n");
put("$d/getent-group", "staff:x:1011447:alice\ndomain_users:x:1000513:\neasynas-admins:x:480:carol\n");
# The domain also has a localguy and a localgrp, the names of a local user and group
put("$d/getent-passwd-lab", "alice:*:1011448:1000513:Alice Lab:/mnt:/bin/bash\nbob:*:1011449:1000513::/mnt:/bin/bash\nlocalguy:*:1011460:1000513::/mnt:/bin/bash\n");
put("$d/getent-group-lab", "staff:x:1011447:alice\nlocalgrp:x:1011461:\n");
put("$r/etc/passwd", "root:x:0:0::/root:/bin/bash\neasynas:x:1000:1000::/easynas:/x\nlocalguy:x:1001:100::/mnt:/bin/bash\nquiet:x:1002:100::/mnt:/bin/bash\n");
put("$r/etc/group", "root:x:0:\nusers:x:100:\nlocalgrp:x:1005:\n");
my $accts = "$r/etc/samba/easynas-directory-accounts";

($rc, $out) = out_of(qw(directory add user alice));
is $rc, 0, 'add a domain user';
is $out, "id=1011448\nname=alice\n", '...its id and name';
{ my $c = slurp("$d/calls");
  like $c, qr/^gpasswd -a alice users$/m, '...and one of the NAS\'s users (the plain shares)';
  like $c, qr/^try-reload-or-restart smb\.service$/m, '...Samba told which domain users to turn away (localguy, below)'; }
unlink "$d/calls";
like slurp($accts), qr/^user 1011448 alice$/m, '...listed by id and name';
is +(stat $accts)[2] & 07777, 0644, '...readable by the web interface';
my $names = "$r/etc/samba/easynas-directory-users";
is slurp($names), "alice\n", '...and its name in the list SSH lets in';
is +(stat $names)[2] & 07777, 0644, '...root\'s, not writable by others (pam_listfile asks that)';
($rc) = run(qw(directory add user alice));
is $rc, 4, '...a second time: added already';

# ---- vol access: who may open a volume (real ACLs: t/volume-access.t)
{
  my $v = "$r/mnt/data/acl";
  mkdir $v; chmod 0750, $v;
  put("$d/bin/$_", "#!/bin/sh\necho \"$_ \$*\" >> $d/calls\n") for qw(setfacl find systemd-run);
  put("$d/bin/getfacl", "#!/bin/sh\ncat $d/acl\n");
  chmod 0755, map { "$d/bin/$_" } qw(setfacl getfacl find systemd-run);
  ($rc, $calls) = run(qw(vol access data acl user:alice:rw));
  is $rc, 0, 'an access list, with an added domain user';
  my $want = 'u::rwx,g::---,o::---,m::rwx,u:1011448:rwx';
  my $dirs = join ',', $want, map { "d:$_" } split /,/, $want;
  like $calls, qr{\Asetfacl --set \Q$dirs\E -- /proc/self/fd/\d+\nstop easynas-access-data:acl\.service\n\z},
    '...by number, inherited, nobody else; an earlier run is stopped; nothing in it, nothing more to do';
  put("$v/file", 'x'); mkdir "$v/.easynas";
  ($rc, $calls) = run(qw(vol access data acl user:alice:ro));
  my ($unit) = $calls =~ /^(systemd-run .*)$/m;
  like $unit, qr{--unit=easynas-access-data:acl\.service -p ProtectSystem=strict -p ReadWritePaths=\Q$v\E -p PrivateDevices=yes -p NoNewPrivileges=yes },
    'what is in it: a unit that can write nowhere but in the volume';
  like $unit, qr{ -- $d/bin/find \Q$v\E -mindepth 1 -path \Q$v\E/\.easynas -prune -o -type d }, '...EasyNAS\'s own directory left alone';
  my $sh = qr{-exec $d/bin/sh -c $d/bin/chown -h -- $> "\$\@" && exec $d/bin/setfacl -P --set "\$0" -- "\$\@"};
  like $unit, qr{-type f -perm /111 $sh \S*u:1011448:r-x \{\} \+ -o -type f $sh u::rw-,\S*,m::rw-,u:1011448:r-- \{\} \+$},
    '...a file is run only when it was a program; read only: each is root\'s first, or who made it could still write in it';
  like $unit, qr{CapabilityBoundingSet=CAP_CHOWN CAP_FOWNER }, '...which it may do';
  ($rc, $calls) = run(qw(vol access data acl user:alice:rw));
  like $calls, qr{-type f -perm /111 -exec $d/bin/setfacl -P --set \S*u:1011448:rwx -- \{\} \+ -o -type f -exec $d/bin/setfacl -P --set u::rw-,\S*,m::rw-,u:1011448:rw- -- \{\} \+$}m,
    '...nobody read only: the files stay whose they are';
  unlink "$v/file";
  # an app's files: their owners and permissions are not touched
  {
    my %had = map { my $f = "$r$_"; ($f => -e $f ? slurp($f) : undef) } qw(/etc/fstab /etc/easynas/jellyfin.conf /etc/easynas/tgt/targets.conf);
    mkdir "$r/etc/easynas/tgt";
    put("$d/acl", "# owner: 0\n# group: 0\nuser::rwx\ngroup::r-x\nother::r-x\n");
    for (['lxc', '/etc/fstab', "/mnt/data/acl/lxc /var/lib/lxc none bind,nofail 0 0 # easynas-lxc-storage\n"],
         ['mariadb', '/etc/fstab', "/mnt/data/acl/mariadb /var/lib/mysql none bind,nofail 0 0 # easynas-mariadb-storage\n"],
         ['jellyfin', '/etc/easynas/jellyfin.conf', "volume=data/acl\n"],
         ['iscsi', '/etc/easynas/tgt/targets.conf', "<target iqn.x:t>\n\tbacking-store /mnt/data/acl/disk1\n</target>\n"]) {
      my ($app, $f, $text) = @$_;
      put("$r$f", $text);
      ($rc, $calls) = run(qw(vol access data acl user:alice:rw));
      is $rc, 2, "a folder $app keeps its files in: refused";
      is $calls, '', '...nothing changed';
      ($rc, $out) = out_of(qw(vol access data acl));
      is $out, "mode\nothers ro\napp $app\n", '...and it is said whose it is';
      (my $other = $text) =~ s{data/acl}{data/acl2};
      put("$r$f", $other);
      ($rc) = run(qw(vol access data acl user:alice:rw));
      is $rc, 0, '...not another of nearly that name';
      unlink "$r$f";
    }
    defined $had{$_} and put($_, $had{$_}) for keys %had;
  }
  for my $bad (['user:alice:no'], ['user:bob:rw'], ['user:root:rw'], ['user:easynas:rw'], ['group:staffx:rw'], ['group:root:rw'], ['group:wheel:ro'], ['group:easynas-admins:rw'],
               ['user:alice:rwx'], ['user:1011448:rw'], ['alice:rw'], ['other::rw'], ['user:alice:rw,o::rwx'], ["user:alice:rw\n"], ['user:alice:rw', 'user:alice:ro'], ['']) {
    ($rc, $calls) = run(qw(vol access data acl), @$bad);
    is $rc, 2, "refused: vol access @$bad";
    unlike $calls, qr/setfacl|systemd-run/, '...nothing changed';
  }
  # a domain user the domain can't name now stays on the list they are on
  put("$d/acl", "# owner: 0\n# group: 0\nuser::rwx\nuser:1011999:r-x\nuser:1005:rwx\ngroup::---\nmask::rwx\nother::---\n");
  ($rc, $calls) = run(qw(vol access data acl user:alice:rw user:1011999:ro));
  is $rc, 0, 'an account on the list, by its number: kept';
  like $calls, qr/^setfacl --set \S*,u:1011448:rwx,u:1011999:r-x,d:u/m, '...with the others';
  for my $bad ('user:1011998:rw', 'user:1005:rw', 'group:1011999:rw', 'user:0:rw') {
    ($rc, $calls) = run(qw(vol access data acl user:alice:rw), $bad);
    is $rc, 2, "refused: $bad (not on it, or no domain user)";
    unlike $calls, qr/setfacl/, '...nothing changed';
  }
  ($rc, $calls) = run(qw(vol access data lnk user:alice:rw));
  is $rc, 2, 'a link is no volume';
  mkdir "$r/mnt/ROOT"; mkdir "$r/mnt/ROOT/x";
  ($rc, $calls) = run(qw(vol access ROOT x user:alice:rw));
  is $rc, 2, 'nor is anything of the system\'s'; rmdir "$r/mnt/ROOT/x"; rmdir "$r/mnt/ROOT";
  SKIP: {
    skip 'no NAS-range account and group here', 2 unless $nas_user && $nas_group;
    ($rc, $calls) = run(qw(vol access data acl), "user:$nas_user:no", "group:$nas_group:ro");
    is $rc, 0, 'a NAS user kept out, a NAS group read-only' or diag slurp("$d/err");
    my $gid = getgrnam($nas_group);
    like $calls, qr/^setfacl --set \S*,m::rwx,u:$nas_uid:---,g:$gid:r-x,d:u::rwx/m, '...as given';
  }
  # What it has, read back.
  my $sees = sub { put("$d/acl", $_[0]); return out_of(qw(vol access data acl)) };
  ($rc, $out) = $sees->("# file: x\n# owner: 0\n# group: 0\nuser::rwx\nuser:1011448:rwx\nuser:1011999:r-x\ngroup::---\nmask::rwx\nother::---\ndefault:user::rwx\ndefault:user:1011448:rwx\n");
  is $out, "list\nuser alice rw\nuser 1011999 ro\n", 'a list: names, a number for an account that is gone';
  ($rc, $out) = $sees->("# owner: 0\n# group: 0\nuser::rwx\nuser:1011448:rwx\ngroup::---\nmask::r-x\nother::---\n");
  is $out, "list\nuser alice ro\n", '...what the mask allows';
  ($rc, $out) = $sees->("# owner: 1011448\n# group: 0\nuser::rwx\ngroup::rwx\nother::r-x\n");
  is $out, "mode\nuser alice rw\nothers ro\n", 'an owner and a mode, as the Volumes page sets them';
  rmdir "$v/.easynas"; rmdir $v; unlink "$d/bin/getfacl", "$d/bin/setfacl", "$d/bin/find";
}
($rc) = run(qw(directory add user nosuch));
is $rc, 3, 'a user the domain has not: not found';
($rc, $out, $calls) = out_of(qw(directory add user localguy));
is $rc, 5, 'a domain user named like a local account: refused (the local one is found first)';
($rc, $err) = feed('', qw(directory add user localguy));
like $err, qr/a local user is named localguy/, '...saying so';
# (the domain takes "LocalGuy" for localguy, and answers with that)
put("$d/getent-passwd", slurp("$d/getent-passwd") . "LocalGuy:*:1011460:1000513::/mnt:/bin/bash\n");
{ my $g = slurp("$d/bin/getent");
  put("$d/bin/getent", $g =~ s{^(k=\\?"\$k.*)$}{[ "\$k" = LocalGuy ] && { echo "localguy:*:1011460:1000513::/mnt:/bin/bash"; exit 0; }\n$1}mr); chmod 0755, "$d/bin/getent";
  unlink "$d/calls";
  ($rc) = run(qw(directory add user LocalGuy));
  is $rc, 5, '...also written another way';
  unlike slurp($accts), qr/1011460/, '...it is not added';
  put("$d/bin/getent", $g); chmod 0755, "$d/bin/getent"; }
for my $g (qw(localgrp staff)) {
  ($rc, $calls) = run('directory', 'add', 'group', $g);
  is $rc, 2, "domain groups are not used: add group $g refused";
  is $calls, '', '...nothing run';
}
($rc, $out) = out_of(qw(directory status));
like $out, qr/^clash_users=localguy$/m, 'status: the local users the domain has a namesake of';
unlike $out, qr/clash_groups|localgrp/, '...users only: domain groups are not used';
unlike $out, qr/quiet/, '...not the others';
like slurp($dirconf), qr/^invalid users = LAB\\localguy$/m,
     'Samba turns the domain\'s localguy away (it would be in the local one\'s groups); the local one still connects';
($rc, $out, $calls) = out_of(qw(directory status));
is scalar(() = slurp($dirconf) =~ /^invalid users/mg), 1, '...once, however often the clashes are looked at';
unlike $calls // '', qr/smb\.service/, '...and Samba left alone when nothing changed';
{
  my $keep = slurp("$r/etc/passwd");
  (my $gone = $keep) =~ s/^localguy:.*\n//m;
  put("$r/etc/passwd", $gone);
  put("$d/fail-wbinfo", '');
  run(qw(directory status));
  like slurp($dirconf), qr/^invalid users = LAB\\localguy$/m, 'winbind not answering: the list kept as it was';
  unlink "$d/fail-wbinfo";
  run(qw(directory status));
  unlike slurp($dirconf), qr/^invalid users/m, 'the local localguy gone: its domain namesake let in again';
  put("$r/etc/passwd", $keep);
  run(qw(directory apply));
  like slurp($dirconf), qr/^invalid users = LAB\\localguy$/m, '...and turned away again, at boot too';
}
{ my $keep = slurp($accts);
  put($accts, $keep . "group 1011447 staff\n");
  run(qw(directory add user bob));
  unlike slurp($accts), qr/^group /m, 'a domain group listed by EasyNAS 2.2.99: dropped at the next change';
  run(qw(directory remove user 1011449));
  put($accts, $keep); }
for my $bad ([qw(directory add user)], [qw(directory add admin alice)], [qw(directory add user -x)],
             ['directory', 'add', 'user', 'a b'], [qw(directory add user a:b)], [qw(directory remove user alice)],
             [qw(directory remove user 1000)], [qw(directory admin 1011448)], [qw(directory admin 1011448 yes)],
             [qw(directory admin alice on)]) {
  ($rc, $calls) = run(@$bad);
  is $rc, 2, "refused: @$bad";
  is $calls, '', '...nothing run';
}

# The Administrator flag: by name, in the local administrators' group
($rc, $calls) = run(qw(directory admin 1011448 on));
is $rc, 0, 'admin on';
is $calls, "gpasswd -a alice easynas-admins\n", '...a member by name';
put("$d/getent-group", "staff:x:1011447:alice\neasynas-admins:x:480:carol,alice\n");
($rc, $calls) = run(qw(directory admin 1011448 on));
is $calls, '', '...a member already: nothing to do';
($rc, $calls) = run(qw(directory admin 1011448 off));
is $calls, "gpasswd -d alice easynas-admins\n", 'admin off';
($rc, $calls) = run(qw(directory admin 1011449 on));
is $rc, 2, 'a domain user not added: refused';
is $calls, '', '...nothing run';

# Web sign-in: the domain controller checks the password
($rc, $err) = feed("P\@ss w0rd%\n", qw(auth alice));
is $rc, 0, 'auth: an added domain user, the right password';
$calls = slurp("$d/calls");
like $calls, qr/^ntlm_auth --helper-protocol=squid-2\.5-basic$/m, '...through ntlm_auth';
like $calls, qr/^ntlm_auth got: alice P%40ss%20w0rd%25$/m, '...name and password on stdin, %-encoded';
unlink "$d/calls";
($rc) = feed("wrong\n", qw(auth alice));
is $rc, 1, '...the wrong password: refused';
unlink "$d/calls";
($rc) = feed("P\@ss w0rd%\n", qw(auth bob));
is $rc, 2, 'auth: a domain user not added is no NAS user';
unlike slurp("$d/calls"), qr/ntlm_auth/, '...the domain not asked';

# The file manager, as an added domain user
($rc, $calls) = run(qw(files 1011448 list /pool/data));
is $rc, 0, 'files, for an added domain user';
like $calls, qr/^setpriv --reuid 1011448 --regid 1000513 --groups 1000513(?:,\d+)* -- /m, '...as its uid and primary group, with its NAS groups only';
($rc, $calls) = run(qw(files 1011449 list /x));
is $rc, 2, '...a domain user not added: refused';
is $calls, '', '...nothing run';

# Local NAS groups: a domain user in them by name (its domain groups are the domain's)
put("$r/etc/group", "root:x:0:\nusers:x:100:\neasynas:x:1000:\nstaff:x:1003:carol\nsales:x:1004:alice,carol\neasynas-admins:x:480:\nwheel:x:10:\nbig:x:61000:\n");
($rc, $calls) = run(qw(directory groups 1011448 staff,users));
is $rc, 0, 'groups: a domain user in local groups';
is $calls, "gpasswd -d alice sales\ngpasswd -a alice staff\ngpasswd -a alice users\n", '...in those named, out of the others';
put("$r/etc/group", "root:x:0:\nusers:x:100:alice\neasynas:x:1000:\nstaff:x:1003:carol,alice\nsales:x:1004:carol\neasynas-admins:x:480:\nwheel:x:10:\n");
($rc, $calls) = run(qw(directory groups 1011448 staff,users));
is $calls, '', '...as they are: nothing to do';
($rc, $calls) = run(qw(directory groups 1011448 -));
is $calls, "gpasswd -d alice staff\ngpasswd -d alice users\n", '...none: out of every local group';
for my $bad (['1011448', 'wheel'], ['1011448', 'easynas-admins'], ['1011448', 'easynas'], ['1011448', 'big'],
             ['1011448', 'nosuch'], ['1011448', 'staff;id'], ['1011448', 'staff,'], ['1011448', ''], ['1011449', 'staff'], ['alice', 'staff']) {
  ($rc, $calls) = run('directory', 'groups', @$bad);
  is $rc, 2, "groups refused: @$bad";
  is $calls, '', '...nothing run';
}
put("$r/etc/group", "root:x:0:\nusers:x:100:\nstaff:x:1003:carol\nsales:x:1004:alice\neasynas-admins:x:480:\n");

# Removed: off EasyNAS, no longer an administrator, out of the local groups
($rc, $calls) = run(qw(directory remove user 1011448));
is $rc, 0, 'remove a domain user';
is $calls, "gpasswd -d alice easynas-admins\ngpasswd -d alice sales\n", '...out of the administrators and the local groups';
unlike slurp($accts), qr/^user /m, '...no longer listed';
is slurp($names), '', '...nor let in over SSH';
($rc) = run(qw(directory remove user 1011448));
is $rc, 2, '...a second time: refused';
($rc) = run(qw(files 1011448 list /x));
is $rc, 2, '...and it can no longer use the file manager';
($rc) = run(qw(directory add user alice));     # back, for leave below
put("$r/etc/group", "root:x:0:\nusers:x:100:\nstaff:x:1003:carol\nsales:x:1004:alice\neasynas-admins:x:480:\n");

# apply puts back what an update dropped
put("$r/etc/samba/smb.conf", $smb_before);
put("$r/etc/nsswitch.conf", "passwd:  compat systemd\ngroup:   compat systemd\n");
unlink $nm;
($rc, $out, $calls) = out_of(qw(directory apply));
is $rc, 0, 'apply';
like $out, qr/^put back: smb\.conf nsswitch\.conf DNS winbind at start$/m, '...all of it';
like $calls, qr/^enable winbind\.service\nrestart winbind\.service\ntry-restart smb\.service$/m, '...winbind on, Samba only if it runs';
make_path("$r/etc/systemd/system/multi-user.target.wants"); symlink '/usr/lib/systemd/system/winbind.service', "$r/etc/systemd/system/multi-user.target.wants/winbind.service";
like slurp("$r/etc/samba/smb.conf"), qr/^\tinclude = \/etc\/samba\/easynas-directory\.conf$/m, '...the include';
like slurp("$r/etc/nsswitch.conf"), qr/^group:   compat systemd winbind$/m, '...winbind';
ok -e $nm, '...the DNS setting';
($rc, $out, $calls) = out_of(qw(directory apply));
is $out, '', 'apply again: nothing to do';
is $calls, '', '...nothing restarted';

# leave
put("$d/fail-net", '');
($rc, $err) = feed("Dom-P4ss!\n", qw(directory leave Administrator));
is $rc, 1, 'leave: the domain refuses';
ok -e $dirconf, '...nothing changed';
unlink "$d/fail-net";
unlink "$d/calls";
($rc, $err) = feed("Dom-P4ss!\n", qw(directory leave Administrator));
$calls = slurp("$d/calls");
is $rc, 0, 'leave' or diag $err;
like $calls, qr/^net ads leave -U Administrator$/m, '...net ads leave';
like $calls, qr/^gpasswd -d alice easynas-admins$/m, '...the domain\'s users are no longer administrators';
like $calls, qr/^gpasswd -d alice sales$/m, '...nor in local groups';
ok !-e $accts, '...the added domain accounts are gone';
ok !-e $names, '...and the list SSH lets in';
ok !-e $dirconf, '...settings gone';
ok !-e $nm, '...DNS back to the network\'s';
unlike slurp("$r/etc/samba/smb.conf"), qr/include/, '...no include';
unlike slurp("$r/etc/nsswitch.conf"), qr/winbind/, '...no winbind';
like $calls, qr/^disable --now winbind\.service$/m, '...winbind stopped';
ok !-e $pool, '...the clock back to openSUSE\'s pool';
($rc, $out, $calls) = out_of(qw(directory status));
is $out, "joined=no\n", 'status: not joined';
($rc) = run(qw(directory leave -));
is $rc, 2, 'leave when not joined: refused';
($rc) = run(qw(directory add user alice));
is $rc, 2, 'add when not joined: refused';

# leave - : the controller is gone
($rc, $err) = feed("Dom-P4ss!\n", qw(directory join 192.168.7.11 lab.test Administrator));
unlink "$d/calls";
($rc, $calls) = run(qw(directory leave -));
is $rc, 0, 'leave - (no domain to ask)';
unlike $calls, qr/^net /m, '...the domain not asked';
ok !-e $dirconf, '...settings gone';

# The factory reset leaves the domain too: on this NAS (the console has no
# domain administrator to ask)
($rc, $err) = feed("Dom-P4ss!\n", qw(directory join 192.168.7.11 lab.test Administrator));
is $rc, 0, 'joined again';
run(qw(directory add user alice));
unlink "$d/calls";
seed_conf();
seed_shares();
($rc, $out, $calls) = do { open(my $in, '<&', \*STDIN); open(STDIN, '<', '/dev/null'); my @o = out_of(qw(reset factory)); open(STDIN, '<&', $in); @o };
like $out, qr/^Left the domain LAB\.TEST on this NAS\. Its computer account is still in the domain/m, 'factory reset: the domain left, saying so';
unlike $calls, qr/^net /m, '...the domain not asked';
ok !-e $dirconf, '...its settings gone';
ok !-e $accts, '...its accounts no longer listed';
ok !-e $names, '...nor let in by SSH';
unlike slurp("$r/etc/samba/smb.conf"), qr/include/, '...Samba no longer reads them';
unlike slurp("$r/etc/nsswitch.conf"), qr/winbind/, '...no winbind';
like $calls, qr/^disable --now winbind\.service$/m, '...winbind stopped';
ok !-e $nm, '...DNS back to the network\'s';
($rc, $out) = out_of(qw(directory status));
is $out, "joined=no\n", '...not joined';
($rc, $out) = do { open(my $in, '<&', \*STDIN); open(STDIN, '<', '/dev/null'); my @o = out_of(qw(reset factory)); open(STDIN, '<&', $in); @o };
unlike $out, qr/domain/, 'a reset when not joined says nothing about a domain';

# Only from the console
for my $web ('/system.slice/easynas.service', '/system.slice/easynas.service/child') {
  cgroup($web);
  seed_conf();
  seed_shares();
  ($rc, $calls) = run(qw(reset factory));
  is $rc, 2, "refused for the web interface ($web)";
  is $calls, '', '...nothing was run';
  like left_in_conf(), qr/\badmin\.conf\b/, '...nothing was removed';
  like slurp("$r/etc/samba/smb.conf"), qr/^\[one\]$/m, '...the shares stay';
}
cgroup('/user.slice/user-1000.slice/session-3.scope');
for my $bad ([], ['all'], ['settings'], [qw(factory now)], ['factory;id']) {
  ($rc, $calls) = run('reset', @$bad);
  is $rc, 2, "refused: reset @$bad";
}

done_testing;
