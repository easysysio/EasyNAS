#!/usr/bin/perl
# Tests for startup/jellyfin-helper.sh, which sets up and runs the Jellyfin
# container as root: what it accepts (it comes through sudo), where it keeps
# things, and what the container is given. Against fake podman, systemctl and
# systemd-run commands and paths in a temp dir.
#
# Run: prove -v t/jellyfin-helper.t      (core Perl, a POSIX shell, GNU stat)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

`stat -c %u / 2>&1`;
plan skip_all => 'needs GNU stat' unless $? == 0;

my $script = abs_path(dirname(__FILE__) . '/../startup/jellyfin-helper.sh');
my $d = abs_path(tempdir(CLEANUP => 1));
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }
mkdir "$d/$_" or die "$_: $!" for qw(bin mnt etc dri mnt/pool mnt/open mnt/pool2 mnt/away);
for my $v (qw(pool/apps pool/apps2 pool/films pool/music pool/shared open/vol)) { mkdir "$d/mnt/$v"; chmod 0755, "$d/mnt/$v" }
chmod 0755, "$d/mnt", map { "$d/mnt/$_" } qw(pool pool2 away);
chmod 0777, "$d/mnt/open", "$d/mnt/pool/shared";
symlink "$d/mnt/pool/films", "$d/mnt/pool/link";

# Every fake logs "<tool> <args>" to calls.
my ($uid, $gid) = ($<, (split ' ', $()[0]);
put("$d/bin/$_", "#!/bin/sh\necho \"$_ \$*\" >> $d/calls\n[ -e $d/fail-$_ ] && exit 1\nexit 0\n") for qw(systemd-run chown);
put("$d/bin/mountpoint", "#!/bin/sh\ncase \"\$2\" in */away) exit 1 ;; esac\n");
put("$d/bin/btrfs", "#!/bin/sh\n[ \"\$1 \$2\" = 'qgroup show' ] && { cat $d/qgroup 2>/dev/null; exit; }\necho \"btrfs \$*\" >> $d/calls\n[ ! -e $d/fail-btrfs ] && mkdir \"\$3\"\n");
put("$d/bin/systemctl", <<"SH");
#!/bin/sh
echo "systemctl \$*" >> $d/calls
case "\$*" in
  *is-active*-job*) [ -e $d/job ] ;;
  *is-active*) [ -e $d/active ] && { cat $d/active; echo; } ;;
  stop*) [ ! -e $d/fail-stop ] ;;
  start*) [ ! -e $d/fail-start ] ;;
  *) [ ! -e $d/fail-systemctl ] ;;
esac
SH
put("$d/bin/podman", <<"SH");
#!/bin/sh
echo "podman \$*" >> $d/calls
echo "TMPDIR=\$TMPDIR" >> $d/calls
case "\$*" in
  *" pull "*) [ ! -e $d/fail-pull ] || { cat $d/fail-pull >&2; exit 125; }; [ ! -e $d/newer ] || echo new > $d/image ;;
  *image.version*) echo 12.4 ;;
  *"{{.Id}}"*) cat $d/image ;;
esac
exit 0
SH
# What it takes and what is free (bytes), and the size limit of a folder.
put("$d/bin/du", "#!/bin/sh\necho \"600 config\"; echo \"400 containers\"\n");
put("$d/bin/df", "#!/bin/sh\necho Avail; cat $d/df 2>/dev/null || echo 5000\n");
put("$d/bin/sync", "#!/bin/sh\n[ ! -e $d/fail-sync ]\n");
put("$d/bin/umount", "#!/bin/sh\necho \"umount \$*\" >> $d/calls\n[ -e $d/fail-umount ] || : > $d/mountinfo\n");
put("$d/mountinfo", '');
# The registry's description of the newest image.
put("$d/bin/skopeo", "#!/bin/sh\necho \"skopeo \$*\" >> $d/calls\n[ ! -e $d/fail-skopeo ] && cat $d/there\n");
put("$d/bin/timeout", "#!/bin/sh\nshift\nexec \"\$@\"\n");
put("$d/bin/id", "#!/bin/sh\ncase \"\$*\" in '-u easynas-jellyfin') echo $uid ;; '-g easynas-jellyfin') echo $gid ;; *) PATH=/usr/bin:/bin exec id \"\$@\" ;; esac\n");
chmod 0755, glob("$d/bin/*");
put("$d/image", "old\n");

$ENV{EASYNAS_TEST_PATH}      = "$d/bin:$ENV{PATH}";
$ENV{EASYNAS_MNT}            = "$d/mnt";
$ENV{EASYNAS_JELLYFIN_CONF}  = "$d/etc/jellyfin.conf";
$ENV{EASYNAS_JELLYFIN_STATE} = "$d/run";
$ENV{EASYNAS_JELLYFIN_LOG}   = "$d/log";
$ENV{EASYNAS_DRI}            = "$d/dri";
$ENV{EASYNAS_MOUNTINFO}      = "$d/mountinfo";
$ENV{EASYNAS_SPARE}          = 100;
my $conf = "$d/etc/jellyfin.conf";

sub run {
  unlink "$d/calls";
  my $pid = open(my $o, '-|') // die "fork: $!";
  if (!$pid) { open STDERR, '>&', \*STDOUT; exec '/bin/sh', $script, @_ }
  my $out = do { local $/; <$o> } // '';
  close $o;
  return ($? >> 8, slurp("$d/calls") // '', $out);
}
sub status { my (undef, undef, $o) = run('status'); return $o }
my ($rc, $calls, $out);

# ---- nothing yet
is status(), "volume=\nversion=\nupdate=unknown\nstate=idle\n", 'status: nothing set up';
($rc) = run('run');    is $rc, 1, 'run: refused without a volume';
($rc) = run('update'); is $rc, 1, 'update: refused without a volume';
($rc, $calls) = run('stop');   is "$rc$calls", '0', 'stop: nothing to do';
($rc, $calls) = run('remove'); is "$rc$calls", '0', 'remove: nothing to do';

# ---- refused: shape (nothing runs, nothing is saved)
for my $bad ('', '/etc', 'pool', 'pool/', '/pool/apps', '../etc', 'pool/..', 'pool/.', 'pool/../pool', 'pool/ap ps', "pool/apps\nx",
             "x\npool/apps", 'pool/apps/x', 'pool/$(id)', 'pool/apps;id', '-n', 'pool/-v', 'pool/apps:/etc') {
  (my $show = $bad) =~ s/\n/\\n/g;
  for my $cmd ('job-install', 'media') {
    ($rc, $calls) = run($cmd, $bad);
    ok $rc == 2 && $calls eq '', "$cmd refuses '$show'" or diag "$rc $calls";
  }
}
for my $bad ('', '/etc', 'pool/', 'pool/apps/x', 'pool/..', '/pool', '..', '.', '../etc', "pool\nx", "x\npool", 'po ol', '$(id)', 'pool;id', '-n', 'pool:x') {
  (my $show = $bad) =~ s/\n/\\n/g;
  ($rc, $calls) = run('install', $bad);
  ok $rc == 2 && $calls eq '', "install refuses '$show'" or diag "$rc $calls";
}
($rc) = run('install');                  is $rc, 2, 'install: needs a filesystem';
($rc) = run('install', 'pool', 'pool2'); is $rc, 2, '...just one';
($rc) = run('nosuch');                              is $rc, 2, 'an unknown command';
ok !-e $conf, 'nothing was saved';

# ---- refused: no filesystem, or not root's alone
for my $fs ('none', 'away', 'open') {
  ($rc, $calls) = run('install', $fs);
  is $rc, 1, "install: $fs refused";
  unlike $calls, qr/btrfs|systemd-run/, '...nothing made';
}
put("$d/fail-btrfs", '');
($rc, $calls) = run('install', 'pool');
is $rc, 1, 'a volume that cannot be made';
unlike $calls, qr/systemd-run/, '...nothing downloaded';
unlink "$d/fail-btrfs";

# ---- the volume it makes
($rc, $calls) = run('install', 'pool');
is $rc, 0, 'install: on a filesystem';
like $calls, qr{^btrfs subvolume create \Q$d\E/mnt/pool/jellyfin$}m, 'a volume is made there';
is sprintf('%o', (stat "$d/mnt/pool/jellyfin")[2] & 07777), '755', '...that no one else can write in';
like $calls, qr{^systemd-run .* job-install pool/jellyfin$}m, '...and Jellyfin goes there';
($rc, $calls) = run('install', 'pool');
unlike $calls, qr/btrfs/, 'a second time: the same one';
like $calls, qr{job-install pool/jellyfin$}m, '...is used';
chmod 0777, "$d/mnt/pool/jellyfin";
($rc, $calls) = run('install', 'pool');
like $calls, qr{job-install pool/jellyfin-2$}m, 'one of that name that others can write in is left alone';
rmdir "$d/mnt/pool/$_" for qw(jellyfin jellyfin-2);
symlink "$d/mnt/pool/films", "$d/mnt/pool/jellyfin";
($rc, $calls) = run('install', 'pool');
like $calls, qr{job-install pool/jellyfin-2$}m, '...and a link';
unlink "$d/mnt/pool/jellyfin"; rmdir "$d/mnt/pool/jellyfin-2";
unlink "$d/run/state";

# ---- the media volumes
($rc) = run('media', 'pool/music', 'pool/films', 'pool/shared', 'pool/music');
is $rc, 0, 'media';
is slurp($conf), "# EasyNAS Jellyfin: written by jellyfin-helper.sh\nmedia=pool/films\nmedia=pool/music\nmedia=pool/shared\n", '...saved, each once';
for my $v ('pool/link', 'open/vol', 'pool/none') {
  ($rc) = run('media', $v);
  is $rc, 1, "media: $v refused (a link, or where others could put one)";
}
like slurp($conf), qr/^media=pool\/films$/m, '...the list stays';

# ---- the first install: queued, then done. (On a volume with another name,
# as the first version of this could have it.)
($rc, $calls) = run('install', 'pool');
like $calls, qr{^systemd-run --collect --quiet --unit=easynas-jellyfin-job\.service \Q$script\E job-install pool/jellyfin$}m, 'in its own unit';
put("$d/job", '');
like status(), qr/^state=downloading$/m, 'downloading meanwhile';
($rc) = run('install', 'pool'); is $rc, 1, 'a second one is refused';
($rc) = run('media', 'pool/films');  is $rc, 1, '...and a change of the media (the job writes the settings too)';
unlink "$d/job";
like status(), qr/^state=failed$/m, 'a job cut short shows as failed';

($rc, $calls) = run('job-install', 'pool/apps');
is $rc, 0, 'the job';
my $home = "$d/mnt/pool/apps/jellyfin";
is sprintf('%o', (stat $home)[2] & 07777), '755', 'its directory in the volume';
is sprintf('%o', (stat "$home/$_")[2] & 07777), '700', "...$_" for qw(config cache containers tmp);
my $pod = qr{podman --root \Q$home\E/containers --runroot \Q$d\E/run/podman --tmpdir \Q$d\E/run/libpod --storage-driver overlay};
like $calls, qr{^$pod pull --quiet docker\.io/jellyfin/jellyfin:12$}m, 'the image goes to the volume';
like $calls, qr{^TMPDIR=\Q$home\E/tmp$}m, '...and is unpacked there';
unlike $calls, qr{^TMPDIR=$}m, '...always';
like $calls, qr/^systemctl enable easynas-jellyfin\.service\nsystemctl restart easynas-jellyfin\.service$/m, 'and Jellyfin is turned on';
is status(), "volume=pool/apps\nversion=12.4\nmedia=pool/films\nmedia=pool/music\nmedia=pool/shared\nupdate=none\nstate=idle\n", 'status: all of it';

# ---- what the container is given
chmod 0750, "$d/mnt/pool/music";
($rc, $calls) = run('run');
is $rc, 0, 'run';
my ($line) = $calls =~ /^($pod run .*)$/m;
ok $line, 'podman run, from the same storage' or diag $calls;
$line //= '';
like $line, qr/ docker\.io\/jellyfin\/jellyfin:12$/, '...the image, with no command of ours';
like $line, qr/ --user $uid:$gid /, 'as its own account';
like $line, qr/ --cap-drop all /, 'with no capabilities';
like $line, qr/ --security-opt no-new-privileges /, '...and no way to get any';
like $line, qr/ --pull never /, 'never downloading at boot';
like $line, qr/ --sdnotify conmon /, 'systemd is told when it is up';
is_deeply [sort $line =~ / --volume (\S+)/g],
  [sort "$home/config:/config", "$home/cache:/cache", map { "$d/mnt/$_:/media/$_:ro" } qw(pool/films pool/music pool/shared)],
  'its own two directories, and the media read-only';
unlike $line, qr/ --(?:privileged|device|cap-add|pid|ipc)\b/, 'nothing more';
my $g = (stat "$d/mnt/pool/films")[5];
like $line, qr/ --group-add $g /, 'with the rights of the volumes\' group' if $g;

# A folder of root's group with an access list: with the rights of "users" when
# the list lets all of them in.
{
  my ($stat) = grep { -x } map { "$_/stat" } split /:/, $ENV{PATH};
  put("$d/bin/stat", "#!/bin/sh\ncase \"\$*\" in '-c %g $d/mnt/pool/'*) echo 0 ;; *) exec $stat \"\$@\" ;; esac\n");
  put("$d/bin/getent", "#!/bin/sh\n[ \"\$*\" = 'group users' ] && echo users:x:4321:\n");
  put("$d/bin/getfacl", "#!/bin/sh\nfor f; do :; done\necho group::---\ncase \"\$f\" in */films) echo group:4321:r-x ;; */music) echo group:43210:r-x; echo user:4321:rwx ;; esac\n");
  chmod 0755, map { "$d/bin/$_" } qw(stat getent getfacl);
  ($rc, $calls) = run('run');
  is $rc, 0, 'run, with access lists';
  is_deeply [$calls =~ / --group-add (\S+)/g], [4321], 'the group of all users, once: for the one that lets them in';
  put("$d/bin/getfacl", "#!/bin/sh\nexit 1\n");
  ($rc, $calls) = run('run');
  is $rc, 0, 'a list that cannot be read: started all the same';
  unlike $calls, qr/ --group-add /, '...with no group more';
  unlink map { "$d/bin/$_" } qw(stat getent getfacl);
}

put("$d/dri/renderD128", '');
($rc, $calls) = run('run');
like $calls, qr{ --device \Q$d\E/dri --group-add \d+ }, 'a graphics chip is passed on';
unlink "$d/dri/renderD128";

rename "$d/mnt/pool/music", "$d/music";
($rc, $calls) = run('run');
is $rc, 0, 'a media volume that is missing does not stop it';
unlike $calls, qr{pool/music}, '...it is left out';
rename "$d/music", "$d/mnt/pool/music";

# The settings file can hold anything: it is checked again.
my $saved = slurp($conf);
put($conf, "volume=pool/apps\nversion=12.4\nmedia=../etc\nmedia=/etc\nmedia=pool/films:/x\nmedia=pool/link\nmedia=pool/films\n");
($rc, $calls) = run('run');
is_deeply [$calls =~ m{ --volume (\S+:/media/\S+)}g], ["$d/mnt/pool/films:/media/pool/films:ro"], 'only real volumes are taken from the file';
put($conf, "volume=../../etc\n");
($rc, $calls) = run('run');
is $rc, 1, '...and no other place to keep it';
put($conf, $saved);
chmod 0777, "$d/mnt/pool/apps";
($rc, $calls) = run('run');
ok $rc == 3 && $calls !~ /podman/, 'run: not from a volume others can change';
chmod 0755, "$d/mnt/pool/apps";

# ---- stopping
($rc, $calls) = run('stop');
like $calls, qr{^$pod rm --force --time 60 --ignore easynas-jellyfin$}m, 'stop';

# ---- media while it runs
put("$d/active", '');
($rc, $calls) = run('media', 'pool/films');
like $calls, qr/^systemctl --no-block restart easynas-jellyfin\.service$/m, 'new media: restarted';
($rc) = run('media');
is $rc, 0, 'no media at all';
unlike slurp($conf), qr/^media=/m, '...saved';
like slurp($conf), qr/^volume=pool\/apps\nversion=12\.4$/m, '...the rest kept';
run('media', 'pool/films');

# ---- updates
($rc, $calls) = run('update');
like $calls, qr/^systemd-run .* job-update$/m, 'update: in its own unit';
($rc, $calls) = run('job-update');
is $rc, 0, 'the update job';
unlike $calls, qr/restart/, 'the same image: nothing restarted';
put("$d/newer", '');
($rc, $calls) = run('job-update');
like $calls, qr/^systemctl try-restart easynas-jellyfin\.service\npodman .* image prune --force$/m, 'a new one: restarted, then the old image goes';
put("$d/fail-pull", '');
($rc, $calls) = run('job-update');
is $rc, 1, 'a download that fails';
unlike $calls, qr/restart|prune/, '...changes nothing';
is status(), "volume=pool/apps\nversion=12.4\nmedia=pool/films\nupdate=none\nstate=failed\n", '...and is said';
unlink "$d/fail-pull";

# ---- is there a newer one? Asked without downloading.
use Digest::SHA qw(sha256_hex);
sub newer { return status() =~ /^update=(.*)$/m ? $1 : undef }
my $there = '{"config":{"Labels":{"org.opencontainers.image.title":"Jellyfin","org.opencontainers.image.version":"12.5"}}}';
my $tag = "$d/etc/jellyfin.update";
run('job-update');
is newer(), 'none', 'just updated: none';
unlink $tag;
is newer(), 'unknown', 'never asked: not known';
put("$d/there", $there);
unlink "$d/newer";
put("$d/image", sha256_hex($there) . "\n");
($rc, $calls) = run('check');
is $rc, 0, 'check';
like $calls, qr{^skopeo inspect --no-creds --config --raw docker://docker\.io/jellyfin/jellyfin:12$}m, '...asks the registry';
unlike $calls, qr/ pull |systemd-run|systemctl .*start/, '...downloads and restarts nothing';
is newer(), 'none', 'the same image: none';
ok -e $tag && !-s $tag, '...an empty file, which means no tag on the icon';
put("$d/image", "old\n");
is((run('check'))[0], 0, 'another image');
is newer(), '12.5', '...its version';
is slurp($tag), "12.5\n", '...for the icon too';
is +(stat $tag)[2] & 0777, 0644, '...which the web interface can read';
put("$d/fail-skopeo", '');
is((run('check'))[0], 1, 'no answer from the registry');
is newer(), '12.5', '...what was known stays';
unlink "$d/fail-skopeo";
put("$d/there", '');
is((run('check'))[0], 1, 'an empty answer');
is newer(), '12.5', '...is no answer';
put("$d/there", '{"config":{}}');
run('check');
is newer(), '12', 'no version in it: the major one';
put("$d/there", '{"org.opencontainers.image.version":"12.5<b>"}');
run('check');
is newer(), '12', 'only a version is taken from it';
put($tag, "<b>12.5\n");
is newer(), 'unknown', '...and from the file';
put($tag, "12.5\n");
put("$d/job", '');
($rc, $calls) = run('check');
ok $rc == 1 && $calls !~ /skopeo/, 'not during a download';
unlink "$d/job";
is_deeply [glob "$d/run/check.*"], [], 'nothing is left behind';
run('media', 'pool/films');
is newer(), '12.5', 'other settings do not change it';
put("$d/fail-pull", '');
run('job-update');
is newer(), '12.5', 'an update that fails: still there';
unlink "$d/fail-pull";
run('job-update');
is newer(), 'none', 'updated: gone';

# ---- again on the same filesystem, then another one
rmdir "$d/mnt/pool/jellyfin";
($rc, $calls) = run('install', 'pool');
like $calls, qr{^btrfs subvolume create \Q$d\E/mnt/pool/jellyfin$}m, 'on a volume picked, then the same filesystem: one of its own';
like $calls, qr{job-install pool/jellyfin$}m, '...where it moves';
rmdir "$d/mnt/pool/jellyfin";
($rc, $calls) = run('install', 'pool/apps');
like $calls, qr{job-install pool/apps$}m, 'the volume it has: there again';
unlike $calls, qr/btrfs/, '...no other made';
like slurp("$d/run/state"), qr/^downloading$/, '...a download, not a move';
($rc, $calls) = run('install', 'pool/apps2');
is $rc, 0, 'another volume';
like $calls, qr{job-install pool/apps2$}m, '...moves there';
like slurp("$d/run/state"), qr/^moving$/, '...and says so';
put("$d/df", "1569\n");
is((run('install', 'pool/apps2'))[0], 5, '...when its library, the image twice and some more fit');
put("$d/df", "1570\n");
is((run('install', 'pool/apps2'))[0], 0, '...just');
unlink "$d/df";
for my $w (['pool/shared', 3, 'others can write in'], ['pool/none', 1, 'that is not there'], ['pool/link', 3, 'that is a link'], ['away/x', 1, 'whose filesystem is not mounted']) {
  ($rc, $calls) = run('install', $w->[0]);
  is $rc, $w->[1], "a volume $w->[2]: refused";
  unlike $calls, qr/systemd-run|btrfs subvolume/, '...nothing run';
}
{ # its own, already
  my $was = slurp($conf);
  put($conf, "volume=pool/jellyfin-2\nversion=12.4\n");
  mkdir "$d/mnt/pool/jellyfin-2"; chmod 0755, "$d/mnt/pool/jellyfin-2";
  ($rc, $calls) = run('install', 'pool');
  like $calls, qr{job-install pool/jellyfin-2$}m, 'on its own volume, then the same filesystem: that one';
  rmdir "$d/mnt/pool/jellyfin-2"; rmdir "$d/mnt/pool/jellyfin";
  put($conf, $was);
}
chmod 0777, "$d/mnt/pool/apps";
($rc, $calls) = run('install', 'pool/apps');
is $rc, 3, 'the volume it has, but others can write in it: the page explains';
unlike $calls, qr/systemd-run|btrfs/, '...nothing run';
chmod 0755, "$d/mnt/pool/apps";
put("$home/config/library.db", "the library\n");
for my $on (qw(active activating deactivating)) {
  put("$d/active", $on);
  ($rc, $calls) = run('install', 'pool2');
  is $rc, 6, "another filesystem, while it is $on: 6";
  unlike $calls, qr/btrfs|systemd-run|systemctl stop/, '...nothing made or run';
}
put("$d/active", 'active');
($rc, $calls) = run('job-install', 'pool/apps2');
is $rc, 1, '...nor by the job itself';
unlike $calls, qr/podman|systemctl (?:stop|start)/, '...which leaves it alone';
unlink "$d/active", "$d/run/state"; system('rm', '-rf', "$d/mnt/pool/apps2/jellyfin");
put("$d/df", "1569\n");
($rc, $calls) = run('install', 'pool2');
is $rc, 5, 'another filesystem, where it does not fit: 5';
unlike $calls, qr/btrfs|systemd-run|systemctl stop/, '...nothing made or run';
unlink "$d/df";
put("$d/qgroup", "0/300 4000 4000 5000 none\n");
is((run('install', 'pool2'))[0], 5, '...nor when the size limit of the folder leaves too little');
unlink "$d/qgroup"; rmdir "$d/mnt/pool2/jellyfin"; unlink "$d/run/state";
($rc, $calls) = run('install', 'pool2');
like $calls, qr/^btrfs .*^systemd-run .* job-install pool2\/jellyfin$/ms, 'another filesystem: a volume there';
put("$d/job", ''); like status(), qr/^state=moving$/m, '...moving'; unlink "$d/job";
# a move that fails at any step: it stays where it was
my $there = "$d/mnt/pool/apps2/jellyfin";
mkdir $_ for $there, "$there/config"; chmod 0755, $there; put("$there/config/library.db", "from before\n");
my $was = slurp($conf);
for my $w (['pull', 'the download fails'], ['chown', 'the copy fails'], ['sync', 'the copy is not safely on the disk'], ['start', 'it does not start there']) {
  put("$d/fail-$w->[0]", '');
  ($rc, $calls) = run('job-install', 'pool/apps2');
  unlink "$d/fail-$w->[0]";
  is $rc, 1, "moving: $w->[1]";
  is slurp($conf), $was, '...the settings are as they were';
  is slurp("$home/config/library.db"), "the library\n", '...so is the library';
  is slurp("$there/config/library.db"), "from before\n", '...and the older one on the other volume';
  is_deeply [glob("$there/config.*")], [], '...with nothing left beside it';
  unlike $calls, qr/^systemctl (?:enable|start easynas-jellyfin\.service\n(?!systemctl stop))/m, '...and it is off, as before';
  like status(), qr/^state=failed$/m, '...and is said';
  is_deeply [glob("$there/*")], ["$there/config"], '...the image there is gone again';
}
{
  system('rm', '-rf', $there);
  for my $said ('Error: writing blob: write /mnt/x/2: no space left on device', 'cp: error writing: Disk quota exceeded') {
    put("$d/fail-pull", "$said\n");
    ($rc) = run('job-install', 'pool/apps2');
    is $rc, 1, 'moving: out of space';
    like status(), qr/^state=full$/m, '...which is said';
    like slurp("$d/log"), qr/\Q$said\E/, '...and is in the log';
    ok !-e $there, '...and nothing stays there';
  }
  unlink "$d/fail-pull";
  put("$d/bin/cp", "#!/bin/sh\necho 'cp: error writing: No space left on device' >&2; exit 1\n"); chmod 0755, "$d/bin/cp";
  ($rc) = run('job-install', 'pool/apps2');
  unlink "$d/bin/cp";
  like status(), qr/^state=full$/m, '...while the library is copied';
  is slurp($conf), $was, '...it stays where it was';
  ok !-e $there, '...and nothing stays there';
  mkdir $_ for $there, "$there/config"; chmod 0755, $there; put("$there/config/library.db", "from before\n");
}
{
  my $chown = slurp("$d/bin/chown");
  put("$d/bin/chown", "#!/bin/sh\nprintf active > $d/active\n");
  ($rc, $calls) = run('job-install', 'pool/apps2');
  is $rc, 1, 'moving: turned on while the library is copied';
  is slurp($conf), $was, '...it stays where it was';
  unlike $calls, qr/systemctl (?:stop|start)|image rm/, '...and running';
  put("$d/bin/chown", $chown); unlink "$d/active";
}
system('rm', '-rf', $there);
put("$d/mountinfo", "1 2 0:3 / $home/containers/overlay rw - btrfs /dev/sda rw\n");
mkdir "$home/config.20260101-000000";
($rc, $calls) = run('job-install', 'pool/apps2');
is $rc, 0, 'the move';
is slurp("$d/mnt/pool/apps2/jellyfin/config/library.db"), "the library\n", 'the library is there';
like $calls, qr{^umount \Q$home\E/containers/overlay$}m, 'what Podman left mounted is unmounted';
is_deeply [glob("$home/*")], ["$home/config.20260101-000000"], '...and nothing stays behind, but for an older library set aside';
rmdir "$home/config.20260101-000000";
like $calls, qr/^systemctl start easynas-jellyfin\.service\nsystemctl stop easynas-jellyfin\.service$/m, 'seen to start there, and off again';
is status(), "volume=pool/apps2\nversion=12.4\nmedia=pool/films\nupdate=none\nstate=idle\n", 'and it is kept there now';
put("$d/mnt/pool/apps2/jellyfin/config/library.db", "more films\n");
unlink "$d/active";
mkdir $_ for $home, "$home/config"; chmod 0755, $home; put("$home/config/library.db", "the library\n");
put("$d/mountinfo", "1 2 0:3 / $there/config/x rw - btrfs /dev/sda rw\n");
($rc, $calls) = run('job-install', 'pool/apps');
is slurp("$there/config/library.db"), "more films\n", 'something else mounted in the old one: it stays';
put("$d/mountinfo", '');
is slurp("$home/config/library.db"), "more films\n", 'moved back: with the library as it is now';
my @aside = glob "$home/config.*";
is slurp("$aside[0]/library.db"), "the library\n", '...the older one is set aside';
unlike $calls, qr/systemctl enable/, '...and it stays off';

# ---- that the last one failed is said until it is used again
for my $w (['failed', ''], ['full', ''], ['moving', 'moving'], ['downloading', 'downloading']) {
  put("$d/run/state", "$w->[0]\n");
  ($rc, $calls) = run('clear');
  is $rc . (slurp("$d/run/state") // '') =~ s/\n//r, "0$w->[1]", "clear: $w->[0]" . ($w->[1] ? ' stays' : ' is forgotten');
}
put("$d/run/state", "failed\n"); put("$d/df", "10\n");
($rc) = run('install', 'pool/apps2');
is $rc, 5, 'a move that is refused';
like status(), qr/^state=idle$/m, '...the one before it is not said any more';
unlink "$d/df", "$d/run/state";

# ---- a link where its directory goes
symlink '/etc', "$d/mnt/pool/films/jellyfin";
($rc, $calls) = run('job-install', 'pool/films');
is $rc, 1, 'a link in the volume: refused';
unlike $calls, qr/podman|chown|systemctl stop/, '...nothing run';
like status(), qr{^volume=pool/apps$}m, '...and it stays where it was';

# ---- removing the package
($rc, $calls) = run('remove');
like $calls, qr{^$pod image rm --all --force$}m, 'remove: the image goes';
ok -e "$home/config/library.db", '...the library stays';
like status(), qr{^volume=pool/apps\nversion=\n}m, '...and where it is';

done_testing;
