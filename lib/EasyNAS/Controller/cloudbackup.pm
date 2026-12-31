package EasyNAS::Controller::Cloudbackup;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;
use IPC::Open3 qw(open3);
use Symbol qw(gensym);
use POSIX qw(strftime mktime);

# Cloud Backup: volumes to Google Drive, Box or Dropbox, one way, with older
# versions kept and encryption if asked for (docs/cloud-backup-design.md).
# Everything that needs root -- the accounts and their tokens, the backups,
# rclone -- is in startup/cloudbackup-helper.sh. The page never sees a token
# or a password once it has handed it over.

my $msg;
my $result;
my $addon = get_addon_info("cloudbackup");
my %TEXT=get_lang_text($addon->{'name'});

my $VOL_RE = qr{^[A-Za-z0-9_][A-Za-z0-9_-]*/[A-Za-z0-9_][A-Za-z0-9_.-]*\z};
my $ACCT_RE = qr{^(?:drive|box|dropbox)(?:[1-9]|1[0-9]|20)\z};
my $JOB_RE = qr{^job[1-9][0-9]{0,2}\z};
my $STAMP_RE = qr{^\d{4}-\d\d-\d\d_\d{6}\z};
my %PROVIDER = (drive => 'Google Drive', box => 'Box', dropbox => 'Dropbox');

##### helper #####
# (exit code, standard output, standard error) of the helper, with $in on its
# standard input: what must not be an argument (passwords, the pasted
# address), since anyone on the NAS can see a program's arguments. The tests
# put their own in its place.
our $RUN = sub {
 my ($in, @args) = @_;
 my ($w, $r, $err) = (undef, undef, gensym);
 my $pid = eval { open3($w, $r, $err, '/usr/bin/sudo', '/easynas/startup/cloudbackup-helper.sh', @args) };
 return (1, '', 'could not run the helper') unless $pid;
 print $w $in if defined $in;
 close $w;
 my $out = do { local $/; <$r> } // '';
 my $e = do { local $/; <$err> } // '';
 waitpid($pid, 0);
 return ($? >> 8, $out, $e);
};
sub helper { return $RUN->(@_) }

##### status #####
sub status {
 my (%s) = (accounts => [], jobs => [], auth => undef);
 my (undef, $out) = helper(undef, 'status');
 my %job;
 for (split /\n/, $out) {
  my ($k, $v) = /^(account|job|run|restore|progress|auth)=(.*)$/ or next;
  my @f = split /\t/, $v, -1;
  if ($k eq 'account' && $f[0] =~ $ACCT_RE) {
   push @{$s{accounts}}, { id => $f[0], provider => $f[1], added => $f[2], ownkey => $f[3], name => acct_name($f[0]) };
  }
  elsif ($k eq 'job' && $f[0] =~ $JOB_RE) {
   my %j; @j{qw(id account volume encrypt schedule day hour keep bwlimit created)} = @f;
   $j{account_name} = acct_name($j{account});
   $job{$f[0]} = \%j; push @{$s{jobs}}, \%j;
  }
  elsif (($k eq 'run' || $k eq 'restore') && $job{$f[0]}) {
   $job{$f[0]}{$k} = { result => $f[1], start => $f[2], end => $f[3], what => $f[4], error => $f[5] };
  }
  elsif ($k eq 'progress' && $job{$f[0]}) { $job{$f[0]}{progress} = $f[1]; }
  elsif ($k eq 'auth') { $s{auth} = { state => $f[0], provider => $f[1], url => $f[2] }; }
 }
 for my $j (@{$s{jobs}}) { $j->{next} = next_run($j); }
 return %s;
}

# "Google Drive", "Google Drive (2)"
sub acct_name {
 my ($id) = @_;
 my ($p, $n) = ($id // '') =~ /^([a-z]+)(\d+)$/ or return $id // '';
 return ($PROVIDER{$p} // $p) . ($n > 1 ? " ($n)" : '');
}

# When the job runs next, by its schedule (epoch), or undef.
sub next_run {
 my ($j) = @_;
 return undef if $j->{schedule} !~ /^(?:daily|weekly)$/;
 my $now = time;
 my @t = localtime $now;
 for my $i (0 .. 8) {
  my $at = mktime(0, 0, $j->{hour}, $t[3] + $i, $t[4], $t[5], 0, 0, -1);
  next if $at <= $now;
  next if $j->{schedule} eq 'weekly' && (localtime $at)[6] != $j->{day};
  return $at;
 }
 return undef;
}

sub when_text { my ($t) = @_; return ($t // '') =~ /^\d+$/ && $t ? strftime('%Y-%m-%d %H:%M', localtime $t) : ''; }

# The helper's own words, after the page's: it says what was wrong.
sub failed {
 my ($key, $err) = @_;
 $result = "fail";
 $err = ($err // '') =~ s/\s+/ /gr =~ s/^ | $//gr;
 $msg = $TEXT{$key} . ($err ne '' ? " ($err)" : '');
 return 0;
}

##### home_widget #####
# What Home shows of it (docs/home-design.md).
# "today 02:00", or the date when it is not about now.
sub near_text {
 my ($t) = @_;
 my $day = strftime('%Y-%m-%d', localtime $t);
 my @now = localtime;
 for my $d (['home_cloud_yesterday', -1], ['home_cloud_today', 0], ['home_cloud_tomorrow', 1]) {
  return sprintf($TEXT{$d->[0]}, strftime('%H:%M', localtime $t))
    if $day eq strftime('%Y-%m-%d', localtime mktime(0, 0, 12, $now[3] + $d->[1], $now[4], $now[5], 0, 0, -1));
 }
 return $day;
}
sub home_widget {
 my %s = status();
 my @jobs = @{$s{jobs}};
 return { big => $TEXT{home_cloud_none} // 'Not set up', sub => $TEXT{home_cloud_none_sub} // '' } unless @jobs;
 my (@rows, $running, $failed, $last, $next);
 for my $j (@jobs) {
  my $r = $j->{run} // {};
  my $res = $r->{result} // '';
  my $end = ($r->{end} // '') =~ /^(\d+)$/ ? $1 : 0;
  $running++ if $res =~ /^(?:waiting|running)$/;
  $failed++  if $res =~ /^(?:failed|interrupted)$/;
  $last = $end if $res eq 'ok' && $end > ($last // 0);
  $next = $j->{next} if $j->{next} && (!$next || $j->{next} < $next);
  push @rows, { name => $j->{volume},
                text => $res =~ /^(?:waiting|running)$/ ? $TEXT{home_cloud_running}
                      : $res =~ /^(?:failed|interrupted)$/ ? $TEXT{home_cloud_failed}
                      : $end ? near_text($end) : $TEXT{home_cloud_never},
                level => $res =~ /^(?:failed|interrupted)$/ ? 'warn' : '' };
 }
 my @sub = (($last ? sprintf($TEXT{home_cloud_last}, near_text($last)) : ()), ($next ? sprintf($TEXT{home_cloud_next}, near_text($next)) : ()));
 return { big => $running ? $TEXT{home_cloud_running} : $failed ? $TEXT{home_cloud_failed} : $last ? $TEXT{home_cloud_ok} : $TEXT{home_cloud_never},
          sub => join(' ', @sub), level => $failed ? 'warn' : '', rows => \@rows };
}

##### view #####
sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
        return;
  }
  my $action = $self->param('action') // "";
  $msg = ""; $result = "";
  my $view = 'main';
  # Every view's variables, so the template compiles the same each time.
  my %extra = (job => undef, versions => [], log => '', which => '');

  if    ($action eq 'connect')     { connect_acct($self); }
  elsif ($action eq 'finish')      { finish($self); }
  elsif ($action eq 'cancelauth')  { helper(undef, 'auth-cancel'); }
  elsif ($action eq 'delaccount')  { del_account($self); }
  elsif ($action eq 'testaccount') { test_account($self); }
  elsif ($action eq 'addjob')      { add_job($self); }
  elsif ($action eq 'setjob')      { set_job($self); }
  elsif ($action eq 'deljob')      { job_cmd($self, 'job-del', 'cloud_deleted', 'cloud_delete_failed'); }
  elsif ($action eq 'run')         { job_cmd($self, 'run', 'cloud_started', 'cloud_run_failed'); }
  elsif ($action eq 'stop')        { job_cmd($self, 'stop', 'cloud_stopped', 'cloud_stop_failed'); }
  elsif ($action eq 'restore')     { restore($self); }

  my %s = status();
  my %job = map { $_->{id} => $_ } @{$s{jobs}};
  my $jid = $self->param('job') // '';
  if ($action =~ /^(?:editmenu|restoremenu|logmenu)$/ && $jid =~ $JOB_RE && $job{$jid}) {
   $view = $action =~ s/menu$//r;
   $extra{job} = $job{$jid};
   if ($view eq 'restore') {
    my ($rc, $out, $err) = helper(undef, 'versions', $jid);
    $extra{versions} = [grep { /$STAMP_RE/ } split /\n/, $out];
    failed('cloud_versions_failed', $err) if $rc != 0;
   }
   if ($view eq 'log') {
    my $which = ($self->param('which') // '') eq 'restore' ? 'restore' : '';
    my (undef, $out) = helper(undef, 'log', $jid, $which ne '' ? $which : ());
    $extra{log} = $out; $extra{which} = $which;
   }
  }

  my %vol = vol_info();
  my @volumes = sort grep { /$VOL_RE/ && !m{^(?:ROOT|BOOT)/} } keys %vol;
  # (Looked at without making a run or restore where there is none.)
  my $busy = grep { my $j = $_; grep { $j->{$_} && ($j->{$_}{result} // '') =~ /^(?:waiting|running)$/ } qw(run restore) } @{$s{jobs}};

  $self->stash(addon => $addon,
               TEXT => \%TEXT,
               view => $view,
               accounts => $s{accounts},
               jobs => $s{jobs},
               auth => $s{auth},
               volumes => \@volumes,
               busy => $busy ? 1 : 0,
               providers => \%PROVIDER,
               when => \&when_text,
               %extra,
               result => $result,
               msg => $msg);
  $self->render(template => 'easynas/cloudbackup');
}

##### connect_acct #####
# Start a sign-in. With "own", the admin's own app key (Advanced).
sub connect_acct($self) {
 my $p = $self->param('provider') // '';
 return failed('cloud_bad_provider') unless $PROVIDER{$p};
 my ($rc, $out, $err);
 if ($self->param('own')) {
  my $id = $self->param('client_id') // ''; my $secret = $self->param('client_secret') // '';
  s/^\s+|\s+$//g for $id, $secret;
  return failed('cloud_bad_key') unless $id =~ /^[A-Za-z0-9._-]{8,200}\z/ && $secret =~ /^[A-Za-z0-9._-]{8,200}\z/;
  ($rc, $out, $err) = helper("$id\n$secret\n", 'auth-start', $p, 'own');
 } else {
  ($rc, $out, $err) = helper(undef, 'auth-start', $p);
 }
 return failed('cloud_auth_failed', $err) if $rc != 0;
 write_log($addon->{name}, "INFO", "sign-in to $PROVIDER{$p} started");
 return 1;
}

##### finish #####
# The address the browser ended at, which carries the provider's answer.
sub finish($self) {
 my $back = $self->param('back') // '';
 $back =~ s/^\s+|\s+$//g;
 return failed('cloud_auth_wrong') if $back eq '' || $back =~ /[\r\n]/ || length($back) > 4000;
 my ($rc, $out, $err) = helper("$back\n", 'auth-finish');
 return failed('cloud_auth_wrong', $err) if $rc == 3;
 return failed('cloud_auth_failed', $err) if $rc != 0;
 my ($id) = $out =~ /^account=(\S+)$/m;
 write_log($addon->{name}, "INFO", "cloud account ".($id // '?')." connected");
 $result = "success"; $msg = sprintf($TEXT{'cloud_connected'}, acct_name($id));
 return 1;
}

sub del_account($self) {
 my $a = $self->param('account') // '';
 return failed('cloud_bad_account') unless $a =~ $ACCT_RE;
 my ($rc, undef, $err) = helper(undef, 'account-del', $a);
 return failed('cloud_account_in_use') if $rc == 4;
 return failed('cloud_account_del_failed', $err) if $rc != 0;
 write_log($addon->{name}, "INFO", "cloud account $a removed");
 $result = "success"; $msg = $TEXT{'cloud_account_deleted'};
}

sub test_account($self) {
 my $a = $self->param('account') // '';
 return failed('cloud_bad_account') unless $a =~ $ACCT_RE;
 my ($rc, $out, $err) = helper(undef, 'account-test', $a);
 return failed('cloud_account_test_failed', $err) if $rc != 0;
 my %h = $out =~ /^(total|used|free)=(\d+)$/mg;
 my $size = sub { my $b = shift; return '?' unless defined $b; my @u = qw(B KB MB GB TB PB); my $i = 0; while ($b >= 1000 && $i < $#u) { $b /= 1000; $i++ } return sprintf($i ? '%.1f %s' : '%d %s', $b, $u[$i]) };
 $result = "success";
 $msg = sprintf($TEXT{'cloud_account_ok'}, acct_name($a), $size->($h{used}), $size->($h{total}), $size->($h{free}));
}

# The schedule fields, checked: (schedule, day, hour, keep, bwlimit) or ().
sub schedule_params($self) {
 my %p = map { $_ => ($self->param($_) // '') } qw(schedule day hour keep bwlimit);
 $p{$_} =~ s/^\s+|\s+$//g for keys %p;
 $p{day} = 0 if $p{schedule} ne 'weekly' && $p{day} eq '';
 $p{bwlimit} = 0 if $p{bwlimit} eq '';
 return () unless $p{schedule} =~ /^(?:daily|weekly|manual)$/ && $p{day} =~ /^[0-6]$/ && $p{hour} =~ /^(?:[0-9]|1[0-9]|2[0-3])$/
   && $p{keep} =~ /^\d{1,4}$/ && $p{keep} <= 3650 && $p{bwlimit} =~ /^\d{1,5}$/ && $p{bwlimit} <= 10000;
 return ($p{schedule}, $p{day} + 0, $p{hour} + 0, $p{keep} + 0, $p{bwlimit} + 0);
}

sub add_job($self) {
 my $a = $self->param('account') // ''; my $v = $self->param('volume') // '';
 return failed('cloud_bad_account') unless $a =~ $ACCT_RE;
 return failed('cloud_bad_volume') unless $v =~ $VOL_RE && $v !~ m{^(?:ROOT|BOOT)/};
 my @s = schedule_params($self) or return failed('cloud_bad_schedule');
 my $enc = $self->param('encrypt') ? 1 : 0;
 my $pw = '';
 if ($enc) {
  $pw = $self->param('password') // '';
  return failed('cloud_password_rules') if length($pw) < 8 || length($pw) > 128 || $pw =~ /[\r\n]/;
  return failed('cloud_password_mismatch') if $pw ne ($self->param('password2') // '');
 }
 # (Not encoded: the same password must go on giving the same key as before
 # 2.4.4, or what is in the cloud could not be read again.)
 my ($rc, $out, $err) = helper($enc ? "$pw\n" : undef, 'job-add', $a, $v, $enc, @s);
 return failed('cloud_job_exists') if $rc == 5;
 return failed('cloud_job_add_failed', $err) if $rc != 0;
 my ($id) = $out =~ /^job=(\S+)$/m;
 write_log($addon->{name}, "INFO", "cloud backup ".($id // '?')." added: $v to $a".($enc ? ", encrypted" : ""));
 $result = "success"; $msg = $TEXT{$out =~ /^found=1$/m ? 'cloud_job_found' : $enc ? 'cloud_job_added_enc' : 'cloud_job_added'};
}

sub set_job($self) {
 my $j = $self->param('job') // '';
 return failed('cloud_bad_job') unless $j =~ $JOB_RE;
 my @s = schedule_params($self) or return failed('cloud_bad_schedule');
 my ($rc, undef, $err) = helper(undef, 'job-set', $j, @s);
 return failed('cloud_job_set_failed', $err) if $rc != 0;
 write_log($addon->{name}, "INFO", "cloud backup $j changed");
 $result = "success"; $msg = $TEXT{'cloud_job_saved'};
}

sub job_cmd($self, $cmd, $ok, $bad) {
 my $j = $self->param('job') // '';
 return failed('cloud_bad_job') unless $j =~ $JOB_RE;
 my ($rc, undef, $err) = helper(undef, $cmd, $j);
 return failed($bad, $err) if $rc != 0;
 write_log($addon->{name}, "INFO", "cloud backup $j: $cmd");
 $result = "success"; $msg = $TEXT{$ok};
}

sub restore($self) {
 my $j = $self->param('job') // ''; my $from = $self->param('from') // '';
 return failed('cloud_bad_job') unless $j =~ $JOB_RE;
 return failed('cloud_bad_version') unless $from eq 'current' || $from =~ $STAMP_RE;
 my ($rc, $out, $err) = helper(undef, 'restore', $j, $from);
 return failed('cloud_restore_failed', $err) if $rc != 0;
 my ($to) = $out =~ /^to=(\S+)$/m;
 write_log($addon->{name}, "INFO", "cloud backup $j: restore of $from into ".($to // '?'));
 $result = "success"; $msg = sprintf($TEXT{'cloud_restore_started'}, $to // '');
}

1;
