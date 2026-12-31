#!/usr/bin/perl
# Tests for startup/addon-worker.sh, the add-on install/update queue, against
# fake zypper, flock and systemctl and paths in a temp dir.
#
# Run: prove -v t/addon-worker.t      (core Perl and a POSIX shell only)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $worker = abs_path(dirname(__FILE__) . '/../startup/addon-worker.sh');
my $d = tempdir(CLEANUP => 1);
mkdir "$d/$_" for qw(bin run);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return undef; local $/; my $s = <$fh>; close $fh; $s }

# zypper notes the state it runs in, and ends with what is in rc.<package>.
put("$d/bin/zypper", <<"SH");
#!/bin/sh
case "\$*" in
  *--gpg-auto-import-keys*)
    for p in "\$@"; do case "\$p" in easynas*) break;; esac; done
    { echo "== \$p \${LC_ALL}"; cat $d/run/addonq.cur; echo "queue:"; cat $d/run/addonq; echo "done:"; cat $d/run/addonq.done 2>/dev/null; } >> $d/seen
    echo "output of \$p"
    [ -s $d/locked ] && { sed 1d $d/locked > $d/locked.new; mv $d/locked.new $d/locked; exit 7; }
    exit \$(cat $d/rc.\$p 2>/dev/null || echo 0) ;;
esac
SH
put("$d/bin/root-helper", "#!/bin/sh\necho \"\$*\" >> $d/lists\n[ -e $d/busy ] && { rm $d/busy; exit 7; }\nexit 0\n");
put("$d/bin/sleep", "#!/bin/sh\necho \"\$*\" >> $d/slept\n");
put("$d/bin/flock", "#!/bin/sh\nexit 0\n");
put("$d/bin/systemctl", <<"SH");
#!/bin/sh
echo "\$* \$(cat $d/run/update.status)" >> $d/ctl
[ -e $d/late ] && { rm $d/late; EASYNAS_ADDONQ_DIR=$d/run /bin/sh $worker enqueue install easynas-late; }
exit 0
SH
chmod 0755, glob("$d/bin/*");
$ENV{PATH} = "$d/bin:$ENV{PATH}";
$ENV{EASYNAS_ADDONQ_DIR} = "$d/run";
$ENV{EASYNAS_UPDATE_LOG} = "$d/update.log";
$ENV{EASYNAS_ROOT_HELPER} = "$d/bin/root-helper";
$ENV{EASYNAS_SYSTEMCTL} = "$d/bin/systemctl";
sub run { system('/bin/sh', $worker, @_); return $? >> 8 }

for my $bad ([qw(enqueue remove easynas-a)], [qw(enqueue install bash)], [qw(enqueue install)]) {
  is run(@$bad), 2, "refused: @$bad";
}
ok !-e "$d/run/addonq", '...and nothing queued';

put("$d/update.log", "an older run\n");
is run(qw(enqueue update easynas)), 0, 'queued';
run(qw(enqueue install easynas-a));
run(qw(enqueue update easynas-b));
is slurp("$d/run/update.status"), "updating\n", 'the banner shows';
put("$d/rc.easynas-a", "104\n");
put("$d/rc.easynas-b", "107\n");
is run(), 0, 'drained';
is slurp("$d/seen"), <<"END", 'each op: where its output starts, what is done before it, what waits';
== easynas C.UTF-8
update\teasynas\t13\t0
queue:
install\teasynas-a
update\teasynas-b
done:
== easynas-a C.UTF-8
install\teasynas-a\t31\t1
queue:
update\teasynas-b
done:
easynas\tdone
== easynas-b C.UTF-8
update\teasynas-b\t@{[31 + length("output of easynas-a\n[addon-worker] install easynas-a: zypper ended with 104 (failed)\n")]}\t2
queue:
done:
easynas\tdone
easynas-a\tfailed
END
is slurp("$d/ctl"), "restart easynas.service updating\n", 'one restart, while the pages still see an update running';
ok !-e "$d/run/$_", "$_ gone at the end" for qw(addonq.cur addonq.done update.status);
is slurp("$d/lists"), join('', map { "zypper info $_\nzypper update-list\n" } qw(easynas easynas-a easynas-b)), 'after each, the lists the pages read, by the root helper';
like slurp("$d/update.log"), qr/easynas-b: zypper ended with 107 \(done\)/, 'installed, with a remark: not a failure';

unlink "$d/seen", "$d/ctl";
run(qw(enqueue install easynas-a));
run();
ok !-e "$d/ctl", 'nothing was installed: no restart';

unlink "$d/seen";
run(qw(enqueue install easynas-c));
put("$d/late", '');
run();
like slurp("$d/seen"), qr/== easynas-c .*== easynas-late /s, 'queued during the restart: still installed';
is slurp("$d/ctl"), "restart easynas.service updating\n" x 2, '...and the web interface restarted for it';
ok !-e "$d/run/update.status", '...then it is over';

# ---- another zypper holds the lock: wait for it
unlink "$d/seen", "$d/ctl", "$d/lists"; put("$d/update.log", '');
put("$d/locked", "x\n" x 3);
put("$d/busy", '');
run(qw(enqueue update easynas));
run(qw(enqueue update easynas-c));
run();
is_deeply [slurp("$d/seen") =~ /^== (\S+)/mg], [('easynas') x 4, 'easynas-c'], 'locked: the same one again until it is free, then the next';
is slurp("$d/slept"), "5\n" x 4, '...with a pause before each';
unlike slurp("$d/update.log"), qr/failed/, '...and it is no failure';
is slurp("$d/lists"), join('', map { "$_\n" } 'zypper info easynas', 'zypper info easynas', 'zypper update-list', 'zypper info easynas-c', 'zypper update-list'),
  '...the lists wait for it too';
is slurp("$d/ctl"), "restart easynas.service updating\n", '...one restart';

unlink "$d/seen", "$d/ctl", "$d/slept"; put("$d/update.log", '');
put("$d/locked", "x\n" x 121);
run(qw(enqueue update easynas-c));
run();
is scalar(() = slurp("$d/slept") =~ /^5$/mg), 120, 'locked for more than 10 minutes: it gives up';
like slurp("$d/update.log"), qr/easynas-c: zypper ended with 7 \(failed\)/, '...and that is a failure';

done_testing;
