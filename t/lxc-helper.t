#!/usr/bin/perl
# Tests for startup/lxc-helper.sh, the root side of the LXC add-on, against
# fake lxc-*, ip, systemctl and mount commands and paths in a temp dir.
#
# Run: prove -v t/lxc-helper.t      (core Perl and a POSIX shell only)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $helper = abs_path(dirname(__FILE__) . '/../startup/lxc-helper.sh');
my $d = tempdir(CLEANUP => 1);
mkdir "$d/$_" for qw(bin lxc state aa mnt mnt/pool mnt/pool/data);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }

# Every fake logs "<tool> <args>" to calls; lxc-create copies the -f config it
# was given and makes the container, unless told to fail.
for my $tool (qw(systemctl lxc-destroy lxc-ls lxc-stop lxc-attach umount mount mountpoint systemd-run ss sleep)) {
  put("$d/bin/$tool", "#!/bin/sh\necho \"$tool \$*\" >> $d/calls\n" .
      ($tool eq 'mountpoint' ? "[ -e $d/mounted ]\n" : $tool eq 'lxc-ls' ? "cat $d/lxc-ls 2>/dev/null\n" : $tool eq 'ss' ? "echo LISTEN\n" : "[ -e $d/fail-$tool ] && { echo \"$tool: it went wrong\" >&2; exit 1; }\nexit 0\n"));
}
put("$d/bin/ip", "#!/bin/sh\necho \"ip \$*\" >> $d/calls\n" .
    "case \"\$*\" in *'route show default'*) echo 'default via 192.168.1.1 dev enp3s0 proto dhcp';; esac\n" .
    "[ -e $d/bridge ] || case \"\$*\" in 'link show lxcbr0') exit 1;; esac\nexit 0\n");
put("$d/bin/lxc-create", <<"SH");
#!/bin/sh
echo "lxc-create \$*" >> $d/calls
[ -e $d/fail-create ] && exit 1
while [ \$# -gt 0 ]; do case "\$1" in -n) n=\$2; shift 2;; -f) /bin/cp "\$2" $d/created.conf; shift 2;; --) break;; *) shift;; esac; done
mkdir -p $d/lxc/\$n && echo "lxc.uts.name = \$n" > $d/lxc/\$n/config
SH
put("$d/bin/apparmor_parser", <<"SH");
#!/bin/sh
echo "apparmor_parser \$*" >> $d/calls
[ -e $d/fail-aa ] && exit 1
echo 'lxc-container-default-cgns (enforce)' >> $d/aa/profiles
SH
put("$d/bin/lxc-start", <<"SH");
#!/bin/sh
echo "lxc-start \$*" >> $d/calls
[ -e $d/fail-start ] && exit 1
exit 0
SH
put("$d/bin/lxc-info", "#!/bin/sh\n[ -s $d/running ] && { cat $d/running; exit; }\n[ -e $d/running ] && echo RUNNING || echo STOPPED\n");
# What the data takes and what is free (bytes), and the size limit of a folder.
put("$d/bin/du", "#!/bin/sh\ncat $d/du 2>/dev/null || echo \"1000 x\"\n");
put("$d/bin/df", "#!/bin/sh\necho Avail; cat $d/df 2>/dev/null || echo 5000\n");
put("$d/bin/sync", "#!/bin/sh\n[ ! -e $d/fail-sync ]\n");
put("$d/bin/btrfs", "#!/bin/sh\n[ \"\$1 \$2\" = 'qgroup show' ] && cat $d/qgroup 2>/dev/null\n");
put("$d/bin/cp", "#!/bin/sh\necho \"cp \$*\" >> $d/calls\nexit 0\n");
chmod 0755, glob("$d/bin/*");
# The script is written for GNU sed (the appliance's); on a Mac use gsed.
if ($^O eq 'darwin') {
  chomp(my $gsed = `command -v gsed 2>/dev/null`);
  plan skip_all => 'needs GNU sed (brew install gnu-sed)' unless $gsed;
  symlink $gsed, "$d/bin/sed";
}

$ENV{PATH} = "$d/bin:$ENV{PATH}";
$ENV{EASYNAS_LXCPATH} = "$d/lxc";
$ENV{EASYNAS_LXC_STATE} = "$d/state";
$ENV{EASYNAS_LXC_LOG} = "$d/lxc.log";
$ENV{EASYNAS_FSTAB} = "$d/fstab";
$ENV{EASYNAS_MNT} = "$d/mnt";
chmod 0755, "$d/mnt", "$d/mnt/pool", "$d/mnt/pool/data";
$ENV{EASYNAS_LXC_DROPIN} = "$d/dropin/easynas-storage.conf";
$ENV{EASYNAS_LXC_NETCONF} = "$d/lxc-net";
$ENV{EASYNAS_AA_SYS} = "$d/aa";
$ENV{EASYNAS_AA_PROFILES} = "$d/lxc-containers";
put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n");

sub run { unlink "$d/calls"; system('/bin/sh', $helper, @_); my $rc = $? >> 8; return ($rc, slurp("$d/calls") // '') }

# ---- the bridge
my ($rc, $calls) = run('net');
is $rc, 1, 'net: fails when lxcbr0 never appears';
put("$d/bridge", '');
($rc, $calls) = run('net');
is $rc, 0, 'net: ok once it is up';
is slurp("$d/lxc-net"), qq{USE_LXC_BRIDGE="true"\n}, 'bridge switched on';
like $calls, qr/systemctl enable lxc-net\.service lxc\.service/, 'bridge and autostart enabled';
like $calls, qr/apparmor_parser -r \Q$d\E\/lxc-containers\n(?:.*\n)*systemctl start lxc\.service/, 'profiles loaded, then lxc.service started';
($rc) = run('net');
is slurp("$d/lxc-net"), qq{USE_LXC_BRIDGE="true"\n}, 'written once';

# ---- create: only onto a volume
($rc, $calls) = run(qw(create web debian trixie arm64 nat 1));
is $rc, 1, 'create: refused before containers have a volume';
unlike $calls, qr/lxc-create/, '...nothing downloaded onto the system disk';
is slurp("$d/state/web"), "failed\n", '...and the page is told';
run(qw(delete web));
put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n$d/mnt/pool/data/lxc $d/lxc none bind 0 0 # easynas-lxc-storage\n");
mkdir "$d/mnt/pool/data/lxc"; chmod 0755, "$d/mnt/pool/data/lxc";
($rc, $calls) = run(qw(create web debian trixie arm64 nat 1));
is $rc, 1, 'create: refused while the volume is not mounted';
like $calls, qr/mount \Q$d\E\/lxc/, '...after trying to mount it';
unlike $calls, qr/lxc-create/;
run(qw(delete web));
put("$d/mounted", '');

# The containers' volume must be root's alone: whoever could change
# <volume>/lxc would choose what root starts.
for my $unsafe (["$d/mnt/pool/data", 0777, 'the volume'], ["$d/mnt/pool/data", 0775, 'the volume, group-writable'],
                ["$d/mnt/pool/data/lxc", 0777, 'the lxc directory'], ["$d/mnt/pool", 0777, 'the filesystem']) {
  my ($dir, $mode, $what) = @$unsafe;
  chmod $mode, $dir;
  ($rc, $calls) = run(qw(create web debian trixie arm64 nat 1));
  is $rc, 3, "create: refused when $what is writable by others";
  like slurp("$d/lxc.log"), qr/the one that isn't: \Q$dir\E \(/, '...the log names the directory';
  unlike $calls, qr/lxc-create/, '...nothing downloaded';
  chmod 0755, $dir;
}
rename "$d/mnt/pool/data/lxc", "$d/mnt/pool/data/lxc.real";
symlink "$d/mnt/pool/data/lxc.real", "$d/mnt/pool/data/lxc";
($rc, $calls) = run(qw(create web debian trixie arm64 nat 1));
is $rc, 3, 'create: refused when lxc is a link';
unlink "$d/mnt/pool/data/lxc";
rename "$d/mnt/pool/data/lxc.real", "$d/mnt/pool/data/lxc";
run(qw(delete web));

($rc, $calls) = run(qw(create web debian trixie arm64 nat 1));
is $rc, 0, 'create: ok';
like $calls, qr/lxc-create -n web -f \S+ -t download -- -d debian -r trixie -a arm64/, 'downloads the image';
is slurp("$d/created.conf"),
   "lxc.net.0.type = veth\nlxc.net.0.link = lxcbr0\nlxc.net.0.flags = up\nlxc.net.0.hwaddr = 10:66:6a:xx:xx:xx\nlxc.start.auto = 1\n",
   'private network: on lxcbr0, autostart';
ok !-e "$d/state/web", 'no state left behind';

($rc) = run(qw(create lan1 alpine 3.23 arm64 lan 0));
is slurp("$d/created.conf"),
   "lxc.net.0.type = macvlan\nlxc.net.0.macvlan.mode = bridge\nlxc.net.0.link = enp3s0\nlxc.net.0.flags = up\nlxc.net.0.hwaddr = 10:66:6a:xx:xx:xx\nlxc.start.auto = 0\n",
   'LAN: macvlan on the default route\'s interface';

($rc, $calls) = run(qw(create web debian trixie arm64 nat 0));
is $rc, 1, 'an existing name is refused';
unlike $calls, qr/lxc-create/;

put("$d/fail-create", '');
($rc, $calls) = run(qw(create oops debian trixie arm64 nat 0));
is $rc, 1, 'a failed download fails';
is slurp("$d/state/oops"), "failed\n", '...and says so to the page';
like $calls, qr/lxc-destroy -n oops/, '...and cleans up';
unlink "$d/fail-create";

for my $bad (['../x', qw(debian trixie arm64 nat 0)], ['-rf', qw(debian trixie arm64 nat 0)],
             ['ok', 'deb;ian', qw(trixie arm64 nat 0)], ['ok', '-t', qw(trixie arm64 nat 0)], ['ok', qw(debian -x arm64 nat 0)],
             ['ok', '', qw(trixie arm64 nat 0)], ['ok', qw(debian trixie i386 nat 0)],
             ['ok', qw(debian trixie arm64 wifi 0)], ['ok', qw(debian trixie arm64 nat yes)]) {
  ($rc, $calls) = run('create', @$bad);
  is $rc, 1, "create refuses @$bad";
  unlike $calls, qr/lxc-create/;
}

# ---- delete, autostart
($rc, $calls) = run(qw(delete oops));
is $rc, 0, 'delete: a failed one (state file only)';
ok !-e "$d/state/oops", '...is dismissed';
unlike $calls, qr/lxc-destroy/, '...without lxc-destroy';
($rc, $calls) = run(qw(delete lan1));
like $calls, qr/lxc-destroy -n lan1 -f/, 'delete: destroys';

put("$d/lxc/web/config", "lxc.uts.name = web\nlxc.start.auto = 1\n");
($rc) = run(qw(autostart web 0));
is slurp("$d/lxc/web/config"), "lxc.uts.name = web\nlxc.start.auto = 0\n", 'autostart off';
($rc) = run(qw(autostart web 1));
is slurp("$d/lxc/web/config"), "lxc.uts.name = web\nlxc.start.auto = 1\n", 'autostart on, one line';
($rc) = run(qw(autostart nosuch 1));
is $rc, 1, 'autostart: no such container';

# ---- storage
put("$d/lxc-ls", "web\n");
put("$d/running", '');
# The containers move to another volume (the old one's lxc directory is gone here, so they are copied from the system disk).
mkdir "$d/mnt/pool/data2"; chmod 0755, "$d/mnt/pool/data2";
rmdir "$d/mnt/pool/data/lxc";
($rc, $calls) = run('storage', "$d/mnt/pool/data2");
is $rc, 6, 'storage: refused while a container runs';
for my $state (qw(FROZEN STARTING STOPPING)) {
  put("$d/running", "$state\n");
  ($rc, $calls) = run('storage', "$d/mnt/pool/data2");
  is $rc, 6, "...or is $state";
}
unlike $calls, qr/^(?:cp|umount|mount) /m, '...nothing copied';
unlink "$d/running";
put("$d/df", "1049\n"); put("$d/du", "1000 x\n");
($rc, $calls) = run('storage', "$d/mnt/pool/data2");
is $rc, 5, 'storage: refused when they do not fit, with a bit to spare';
unlike $calls, qr/^(?:cp|umount|mount|systemctl) /m, '...nothing copied';
ok !-e "$d/mnt/pool/data2/lxc", '...nor made';
like slurp("$d/lxc.log"), qr/need 1050 bytes, and pool\/data2 has room for 1049/, '...the log has the numbers';
unlink "$d/df", "$d/du";
put("$d/qgroup", "qgroupid rfer excl max_rfer max_excl\n-------- ---- ---- -------- --------\n0/300 4000 4000 5000 none\n");
is((run('storage', "$d/mnt/pool/data2"))[0], 5, '...nor when the size limit of the folder leaves too little');
put("$d/qgroup", "0/300 4000 4000 none none\n");
($rc, $calls) = run('storage', "$d/mnt/pool/data2");
is $rc, 0, 'storage: to a volume';
like $calls, qr{cp -a \Q$d\E/lxc/\. \Q$d\E/mnt/pool/data2/lxc\.new/}, 'containers copied over';
like slurp("$d/fstab"), qr{^\Q$d\E/mnt/pool/data2/lxc \Q$d\E/lxc none bind,x-systemd\.requires-mounts-for=\Q$d\E/mnt/pool,nofail,x-systemd\.before=local-fs\.target 0 0 # easynas-lxc-storage$}m,
     'bind line, after the volume';
is slurp("$d/dropin/easynas-storage.conf"), "[Unit]\nRequiresMountsFor=$d/lxc\n", 'lxc.service waits for it';
like $calls, qr/mount \Q$d\E\/lxc/, 'mounted';
is scalar(() = slurp("$d/fstab") =~ /easynas-lxc-storage/g), 1, 'one bind line: the old one replaced';
like slurp("$d/fstab"), qr{^/dev/sda1 /mnt/pool}m, 'other lines kept';
# back to a volume they were on before: the copy there is older
{
  my ($was, $drop) = (slurp("$d/fstab"), slurp("$d/dropin/easynas-storage.conf"));
  my $cp = slurp("$d/bin/cp");
  put("$d/bin/cp", "#!/bin/sh\necho \"cp \$*\" >> $d/calls\n[ -e $d/fail-cp ] && exit 1\nexec /bin/cp -R \"\$2\" \"\$3\"\n");
  my ($a, $b) = ("$d/mnt/pool/first", "$d/mnt/pool/second");
  for my $v ($a, $b) { mkdir $_ for $v, "$v/lxc", "$v/lxc/web"; chmod 0755, $v, "$v/lxc" }
  put("$a/lxc/web/config", "old\n"); put("$b/lxc/web/config", "new\n");
  put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n$b/lxc $d/lxc none bind 0 0 # easynas-lxc-storage\n");
  my $on_b = slurp("$d/fstab");
  put("$d/fail-cp", '');
  ($rc, $calls) = run('storage', $a);
  is $rc, 1, 'storage: the copy fails';
  is slurp("$d/fstab"), $on_b, '...the bind line is as it was';
  unlike $calls, qr/^(?:umount|mount|systemctl) /m, '...they are still shown where they were';
  is slurp("$a/lxc/web/config"), "old\n", '...and the older copy is there';
  ok !-e "$a/lxc.new", '...no half of one';
  unlink "$d/fail-cp";
  for my $w (['sync', 'they are not safely on the disk'], ['umount', 'they are in use'], ['mount', 'the new place can\'t be shown']) {
    put("$d/fail-$w->[0]", '');
    ($rc) = run('storage', $a);
    unlink "$d/fail-$w->[0]";
    is $rc, 1, "storage: $w->[1]";
    is slurp("$d/fstab"), $on_b, '...the bind line is as it was';
    is slurp("$b/lxc/web/config"), "new\n", '...the containers are where they were';
    is slurp("$a/lxc/web/config"), "old\n", '...the older copy is where it was';
    is_deeply [glob("$a/lxc.*")], [], '...and nothing is left beside it';
  }
  put("$d/df", "10\n");      # (one filesystem: the copies share their space)
  ($rc) = run('storage', $a);
  unlink "$d/df";
  is $rc, 0, 'storage: back to the first volume';
  is slurp("$a/lxc/web/config"), "new\n", '...the containers as they are now';
  my @aside = glob("$a/lxc.2*");
  is scalar(@aside), 1, '...the older ones beside them';
  is slurp("$aside[0]/web/config"), "old\n", '...as they were';
  ok !-e "$b/lxc", '...and moved: the old place is empty';
  ok -d $b, '...the volume itself stays';
  mkdir $_ for "$b/lxc", "$b/lxc/web"; chmod 0755, "$b/lxc"; put("$b/lxc/web/config", "new\n");
  # a NAS that was installed again: none in use, those on the volume are the ones
  put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n");
  ($rc, $calls) = run('storage', $b);
  is "$rc " . slurp("$b/lxc/web/config"), "0 new\n", 'storage: the ones found there, when none are in use';
  unlike $calls, qr/^cp /m, '...nothing copied over them';
  put("$d/bin/cp", $cp); put("$d/fstab", $was); put("$d/dropin/easynas-storage.conf", $drop);
}
# a failed mount: back to the volume they were on
{
  my $was = slurp("$d/fstab");
  mkdir "$d/mnt/pool/data3"; chmod 0755, "$d/mnt/pool/data3";
  put("$d/fail-mount", '');
  ($rc, $calls) = run('storage', "$d/mnt/pool/data3");
  unlink "$d/fail-mount";
  is $rc, 1, 'storage: a failed bind mount fails';
  like slurp("$d/lxc.log"), qr{bind mount of \Q$d\E/mnt/pool/data3/lxc on \Q$d\E/lxc failed: mount: it went wrong}, '...and says why';
  is slurp("$d/fstab"), $was, '...the old bind line put back';
  is slurp("$d/dropin/easynas-storage.conf"), "[Unit]\nRequiresMountsFor=$d/lxc\n", '...and lxc.service still waits for it';
  is scalar(() = $calls =~ /^mount \Q$d\E\/lxc$/mg), 2, '...and the old volume mounted again';
  # LXC's directory not there yet: it is made
  local $ENV{EASYNAS_LXCPATH} = "$d/never";
  put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n");
  ($rc, $calls) = run('storage', "$d/mnt/pool/data3");
  is $rc, 0, 'storage: no LXC directory yet';
  ok -d "$d/never", '...it is made';
  like $calls, qr{^mount \Q$d\E/never$}m, '...and the volume shown there';
  put("$d/fstab", $was);
}
# the file system they are on now isn't mounted: nothing to copy from
{
  my ($was, $drop) = (slurp("$d/fstab"), slurp("$d/dropin/easynas-storage.conf"));
  unlink "$d/mounted";
  mkdir "$d/mnt/pool/data4"; chmod 0755, "$d/mnt/pool/data4";
  ($rc, $calls) = run('storage', "$d/mnt/pool/data4");
  is $rc, 4, 'storage: refused while the file system they are on is not mounted';
  unlike $calls, qr/^(?:cp|mount|umount|systemctl) /m, '...nothing changed';
  like $calls, qr{^mountpoint -q \Q$d\E/mnt/pool$}m, '...it is that file system that is looked at';
  ok !-e "$d/mnt/pool/data4/lxc", '...nothing made on the new one';
  is slurp("$d/fstab"), $was, '...the bind line stays';
  put("$d/mounted", '');

  # detach: only while there are none
  mkdir "$d/lxc/web"; put("$d/lxc/web/config", "x\n");
  ($rc, $calls) = run('detach');
  is $rc, 1, 'detach: refused while there is a container';
  is slurp("$d/fstab"), $was, '...the bind line stays';
  unlike $calls, qr/^umount /m;
  local $ENV{EASYNAS_LXCPATH} = "$d/lxc-none";
  mkdir "$d/lxc-none";
  put("$d/fstab", "/dev/sda1 /mnt/pool btrfs defaults 0 0\n$d/mnt/pool/data4/lxc $d/lxc-none none bind 0 0 # easynas-lxc-storage\n");
  mkdir "$d/mnt/pool/data4/lxc";
  put("$d/state/new", "creating\n");
  is((run('detach'))[0], 1, 'detach: refused while one is being created');
  unlink "$d/state/new";
  put("$d/fail-umount", '');
  is((run('detach'))[0], 1, 'detach: it cannot be unmounted');
  unlink "$d/fail-umount";
  like slurp("$d/fstab"), qr/easynas-lxc-storage/, '...the bind line stays';
  is((run('detach', 'x'))[0], 1, 'detach takes nothing');
  ($rc, $calls) = run('detach');
  is $rc, 0, 'detach: none left';
  like $calls, qr{^umount \Q$d\E/lxc-none$}m, '...unmounted';
  is slurp("$d/fstab"), "/dev/sda1 /mnt/pool btrfs defaults 0 0\n", '...only its line gone';
  ok !-e "$d/dropin/easynas-storage.conf", '...and the drop-in';
  ok !-e "$d/mnt/pool/data4/lxc", '...and the empty directory';
  ok -d "$d/mnt/pool/data4", '...not the volume';
  ($rc, $calls) = run('detach');
  is "$rc$calls", '0', 'detach: again: nothing to do';
  put("$d/fstab", $was); put("$d/dropin/easynas-storage.conf", $drop);
  system('rm', '-r', "$d/lxc/web") if -d "$d/lxc/web";
  mkdir "$d/lxc/web"; put("$d/lxc/web/config", "x\n");
}
($rc, $calls) = run('storage', 'internal');
is $rc, 1, 'storage: no going back to the system disk';
like slurp("$d/fstab"), qr/easynas-lxc-storage/, '...the bind line stays';
for my $bad ('/etc', "$d/mnt/../etc", 'relative', "$d/mnt/pool", "$d/mnt/pool/data/lxc", "$d/mnt/pool/..", "$d/mnt/pool/.",
             "$d/mnt/pool/data extra", "$d/mnt/pool/da ta", "$d/mnt/nosuch/vol", "$d/mnt/pool/nosuch") {
  ($rc) = run('storage', $bad);
  is $rc, 1, "storage refuses $bad";
}
# ...a volume others can write in, or a link, or an lxc directory that is not root's
my $before = slurp("$d/fstab");
mkdir "$d/mnt/pool/shared"; chmod 0777, "$d/mnt/pool/shared";
mkdir "$d/mnt/pool/group"; chmod 0775, "$d/mnt/pool/group";
symlink "$d/mnt/pool/data", "$d/mnt/pool/link";
mkdir "$d/mnt/pool/odd"; chmod 0755, "$d/mnt/pool/odd";
mkdir "$d/mnt/pool/odd/lxc"; chmod 0777, "$d/mnt/pool/odd/lxc";
mkdir "$d/mnt/pool/odd2"; chmod 0755, "$d/mnt/pool/odd2";
symlink "$d/etc-elsewhere", "$d/mnt/pool/odd2/lxc";
for my $bad (qw(shared group link odd odd2)) {
  ($rc, $calls) = run('storage', "$d/mnt/pool/$bad");
  is $rc, ($bad =~ /^odd/ ? 1 : 3), "storage refuses a volume: $bad";
  unlike $calls, qr/^(?:cp|mount|umount) /m, '...nothing copied or mounted';
}
is slurp("$d/fstab"), $before, '...and the bind line is as it was';
ok !-e "$d/etc-elsewhere", '...nothing made through the link';
chmod 0777, "$d/mnt/pool/data2";
($rc) = run(qw(start web));
is $rc, 3, 'start: refused once the volume is writable by others';
($rc, $calls) = run(qw(create-bg fresh debian trixie arm64 nat 0));
is $rc, 3, 'create-bg: refused at once too, not only in its unit';
unlike $calls, qr/systemd-run/, '...and no unit started';
chmod 0755, "$d/mnt/pool/data2";

# ---- attach (the web terminal)
($rc, $calls) = run(qw(attach web));
is $rc, 1, 'attach: refused when not running';
unlike $calls, qr/lxc-attach/;
put("$d/running", '');
($rc, $calls) = run(qw(attach web));
is $rc, 0, 'attach: ok';
like $calls, qr/^lxc-attach -n web$/m, 'a shell in the container (exec, so it gets the terminal)';
($rc, $calls) = run(qw(attach ../x));
is $rc, 1, 'attach: a bad name is refused';
unlike $calls, qr/lxc-attach/;

# ---- AppArmor and start
unlink "$d/aa/profiles", "$d/running";
put("$d/lxc/web/config", "lxc.uts.name = web\nlxc.net.0.type = macvlan\nlxc.net.0.link = enp3s0\n");
put("$d/fail-aa", '');
($rc, $calls) = run(qw(start web));
is $rc, 1, 'start: refused when the profile cannot be loaded';
unlike $calls, qr/lxc-start/, '...before lxc-start';
($rc) = run('apparmor');
is $rc, 1, 'apparmor: reports the failure';
unlink "$d/fail-aa";
($rc, $calls) = run('apparmor');
is $rc, 0, 'apparmor: loads the profiles';
like $calls, qr/apparmor_parser -r/;
($rc, $calls) = run('apparmor');
is $calls, '', 'apparmor: already loaded, nothing to do';
rename "$d/aa", "$d/aa-off";
($rc, $calls) = run('apparmor');
is $rc, 0, 'apparmor: a kernel without it needs nothing';
is $calls, '';
rename "$d/aa-off", "$d/aa";

unlink "$d/bridge";
($rc, $calls) = run(qw(start web));
is $rc, 0, 'start: a LAN container needs no bridge';
like $calls, qr/lxc-start -n web -d -o \Q$d\E\/lxc\.log -l ERROR/, 'errors go to lxc.log';
unlike $calls, qr/lxc-net/, '...and the bridge is left alone';
put("$d/lxc/web/config", "lxc.net.0.type = veth\nlxc.net.0.link = lxcbr0\n");
($rc, $calls) = run(qw(start web));
is $rc, 1, 'start: a private container needs the bridge up';
unlike $calls, qr/lxc-start/;
put("$d/bridge", '');
put("$d/fail-start", '');
($rc) = run(qw(start web));
is $rc, 1, 'start: a failed lxc-start is reported';
like slurp("$d/lxc.log"), qr/starting web failed/, '...and logged';
unlink "$d/fail-start";
($rc) = run(qw(start nosuch));
is $rc, 1, 'start: no such container';
($rc) = run('start', '../x');
is $rc, 1, 'start: bad name';

($rc) = run('bogus');
is $rc, 2, 'unknown command';

# ---- list, stop, create-bg (what lxc.pm used to run as root itself)
sub out_of { unlink "$d/calls"; open(my $p, '-|', '/bin/sh', $helper, @_) or die $!; local $/; my $o = <$p>; close $p; return ($? >> 8, $o, slurp("$d/calls") // '') }
put("$d/lxc-ls", "NAME STATE AUTOSTART IPV4\nweb RUNNING 1 10.0.3.2\n");
my $out;
($rc, $out, $calls) = out_of('list');
is $rc, 0, 'list';
is $out, "NAME STATE AUTOSTART IPV4\nweb RUNNING 1 10.0.3.2\n", '...what lxc-ls prints';
like $calls, qr/^lxc-ls -f -F name,state,autostart,ipv4$/m, '...with the columns the page reads';

($rc, $calls) = run(qw(stop web));
is $rc, 0, 'stop';
is $calls, "lxc-stop -n web\n", '...the container';
for my $bad ('../x', '-rf', 'a b', '', 'a;b') {
  ($rc, $calls) = run('stop', $bad);
  is $rc, 1, "stop refuses '$bad'";
  is $calls, '', '...nothing run';
}
($rc, $calls) = run('stop');
is $rc, 1, 'stop: a name is needed';

($rc, $calls) = run(qw(create-bg box debian trixie arm64 nat 1));
is $rc, 0, 'create-bg';
is $calls =~ s/^mountpoint .*\n//r, "systemd-run --collect --quiet --unit=easynas-lxc-create-box $helper create box debian trixie arm64 nat 1\n",
   '...runs create in its own unit, by the same script';
for my $bad ([qw(web debian trixie arm64 nat 1)], ['../x', qw(debian trixie arm64 nat 1)], ['box', 'deb;ian', qw(trixie arm64 nat 1)],
             [qw(box debian -x arm64 nat 1)], [qw(box debian trixie i386 nat 1)], [qw(box debian trixie arm64 wifi 1)],
             [qw(box debian trixie arm64 nat 2)], [qw(box debian trixie arm64 nat)], [qw(box debian trixie arm64 nat 1 extra)], ['--unit=x']) {
  ($rc, $calls) = run('create-bg', @$bad);
  is $rc, 1, "create-bg refuses @$bad";
  is $calls, '', '...nothing run';
}

done_testing;
