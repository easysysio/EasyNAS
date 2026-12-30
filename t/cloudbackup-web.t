#!/usr/bin/perl
# Tests for the Cloud Backup page: what it shows in each state, what it asks
# startup/cloudbackup-helper.sh for, and that passwords and the pasted address
# reach the helper on its standard input, never as arguments.
#
# The controller and template are the real ones, against a stub of the easynas
# helper module; the helper is replaced through $Cloudbackup::RUN.
#
# Run: prove -v t/cloudbackup-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }

open(my $real, '<', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
my ($exports) = do { local $/; <$real> } =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
close $real;
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our (%VOL, \@LOG);
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0] } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do "$root/lang/en-en/lang_english_\$_.pl" for qw(easynas cloudbackup) } return %TEXT }
sub vol_info       { %VOL }
sub write_log      { push \@LOG, "\@_"; return 1 }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/cloudbackup.pm";

# The helper: what it was asked (input, arguments), and what it answers.
our (@ASKED, %ANSWER, $STATUS);
$STATUS = '';
$EasyNAS::Controller::Cloudbackup::RUN = sub {
  my ($in, @args) = @_;
  push @ASKED, [$in, @args];
  return (0, $STATUS, '') if $args[0] eq 'status';
  return @{ $ANSWER{$args[0]} // [0, '', ''] };
};
sub asked { my @a = grep { $_->[1] ne 'status' } @ASKED; @ASKED = (); return \@a }
# What an element shows, with what is in it.
sub all_like { my ($t, $sel, $re, $name) = @_; my $e = $t->tx->res->dom->at($sel); like $e ? $e->all_text : '', $re, $name // $sel; return $t }

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/cloudbackup' => sub ($c) { $c->session(is_auth => 1) unless $c->param('out'); EasyNAS::Controller::Cloudbackup::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;

$t->get_ok('/cloudbackup?out=1')->status_is(302);
is_deeply \@ASKED, [], 'not signed in: nothing is run';

# ---- nothing yet
$t->get_ok('/cloudbackup')->status_is(200)->element_exists('#cloud-no-accounts')
  ->element_exists('#cloud-connect button[name=provider][value=drive]', 'connect Google Drive')
  ->element_exists('#cloud-connect button[name=provider][value=box]')->element_exists('#cloud-connect button[name=provider][value=dropbox]')
  ->element_exists('#cloud-connect-own input[name=client_secret][type=password]', 'an own key, under Advanced')
  ->element_exists('#cloud-no-jobs')->element_exists_not('#cloud-add', 'no account: no backup to add');
@ASKED = ();

# ---- signing in
$t->get_ok('/cloudbackup')
  ->element_exists('#cloud-connect button.cloud-provider[value=drive][aria-label="Connect Google Drive"] i.fa-google-drive', 'connect: Google Drive\'s logo')
  ->element_exists('#cloud-connect button.cloud-provider[value=dropbox] i.fa-dropbox', '...Dropbox\'s')
  ->element_exists('#cloud-connect button.cloud-provider[value=box][aria-label="Connect Box"]', '...and Box')
  ->text_is('#cloud-connect button[value=drive] span' => 'Google Drive', '...each with its name under it');
$ANSWER{'auth-start'} = [0, "url=https://accounts.google.com/o/oauth2/auth?state=S\n", ''];
$t->post_ok('/cloudbackup', form => { action => 'connect', provider => 'drive' })->status_is(200);
is_deeply asked(), [[undef, 'auth-start', 'drive']], 'connect: the sign-in starts';
$t->post_ok('/cloudbackup', form => { action => 'connect', provider => 'onedrive' })->element_exists('.alert-danger');
is_deeply asked(), [], 'a provider that is not offered: nothing';
$t->post_ok('/cloudbackup', form => { action => 'connect', provider => 'drive', own => 1, client_id => ' 123-x.apps.googleusercontent.com ', client_secret => 'GOCSPX-abc_12' });
is_deeply asked(), [["123-x.apps.googleusercontent.com\nGOCSPX-abc_12\n", 'auth-start', 'drive', 'own']], 'own key: given on the standard input';
$t->post_ok('/cloudbackup', form => { action => 'connect', provider => 'drive', own => 1, client_id => 'x', client_secret => 'a b' })->element_exists('.alert-danger');
is_deeply asked(), [], 'a key that cannot be one: nothing';
$ANSWER{'auth-start'} = [1, '', "rclone did not start the sign-in\n"];
$t->post_ok('/cloudbackup', form => { action => 'connect', provider => 'box' })->text_like('.alert-danger' => qr/could not be connected\. \(rclone did not start the sign-in\)/, 'a failure says why');
@ASKED = ();

$STATUS = "auth=waiting\tdrive\thttps://accounts.google.com/o/oauth2/auth?client_id=x&state=S\n";
$t->get_ok('/cloudbackup')->element_exists('#cloud-auth a#cloud-auth-open[href="https://accounts.google.com/o/oauth2/auth?client_id=x&state=S"][target=_blank]', 'the sign-in page, in a new tab')
  ->text_like('#cloud-auth h4' => qr/Connecting Google Drive/)->element_exists('#cloud-finish input[name=back]', 'where to paste the address')
  ->element_exists_not('#cloud-connect', 'no second sign-in meanwhile');
my $back = 'http://127.0.0.1:53682/?state=S&code=4/0Ab-c&scope=https://www.googleapis.com/auth/drive.file';
$ANSWER{'auth-finish'} = [3, '', "that address is from another sign-in\n"];
$t->post_ok('/cloudbackup', form => { action => 'finish', back => $back })->text_like('.alert-danger' => qr/not the address/);
is_deeply asked(), [["$back\n", 'auth-finish']], 'the address goes on the standard input';
$ANSWER{'auth-finish'} = [0, "account=drive1\n", ''];
$t->post_ok('/cloudbackup', form => { action => 'finish', back => "  $back  " })->text_like('.alert-success' => qr/Google Drive is connected/);
is_deeply asked(), [["$back\n", 'auth-finish']], '...trimmed';
$t->post_ok('/cloudbackup', form => { action => 'finish', back => "a\nb" })->element_exists('.alert-danger');
is_deeply asked(), [], 'two lines: nothing';
$t->post_ok('/cloudbackup', form => { action => 'cancelauth' });
is_deeply asked(), [[undef, 'auth-cancel']], 'cancel';
$STATUS = "auth=failed\tdrive\t\n";
$t->get_ok('/cloudbackup')->element_exists('#cloud-auth-ended', 'a sign-in that ended says so');

# ---- accounts, volumes, backups
%easynas::VOL = map { ($_ => [1]) } qw(pool/docs pool/photos ROOT/x);
$STATUS = join '', "account=drive1\tdrive\t1797300000\t0\n", "account=drive2\tdrive\t1797300000\t1\n", "account=box1\tbox\t1797300000\t0\n";
$t->get_ok('/cloudbackup')->status_is(200);
is_deeply $t->tx->res->dom->find('#cloud-accounts tbody tr td:first-child')->map('all_text')->map(sub { s/\s+/ /gr =~ s/^ | $//gr })->to_array,
  ['Google Drive', 'Google Drive (2) own app key', 'Box'], 'the accounts, by name';
is_deeply $t->tx->res->dom->find('#cloud-add select[name=volume] option')->map('text')->to_array, [qw(pool/docs pool/photos)], 'the volumes, not the system';
$t->element_exists('#cloud-add select[name=account] option[value=box1]')->element_exists('#cloud-add select[name=hour] option[value=2][selected]', '02:00 by default')
  ->element_exists('#cloud-add input[name=keep][value=30]')->element_exists('#cloud-add input[name=password][type=password]');

$ANSWER{'job-add'} = [0, "job=job1\n", ''];
$t->post_ok('/cloudbackup', form => { action => 'addjob', account => 'drive1', volume => 'pool/docs', schedule => 'weekly', day => 3, hour => 4, keep => 7, bwlimit => '' })
  ->text_like('.alert-success' => qr/backup is added/);
is_deeply asked(), [[undef, 'job-add', 'drive1', 'pool/docs', 0, 'weekly', 3, 4, 7, 0]], 'a backup';
$t->post_ok('/cloudbackup', form => { action => 'addjob', account => 'drive1', volume => 'pool/photos', schedule => 'daily', day => 0, hour => 2, keep => 30, bwlimit => 20,
  encrypt => 1, password => 'correct horse', password2 => 'correct horse' })->text_like('.alert-success' => qr/encrypted backup/);
is_deeply asked(), [["correct horse\n", 'job-add', 'drive1', 'pool/photos', 1, 'daily', 0, 2, 30, 20]], 'encrypted: the password on the standard input';
for my $bad ([{ password => 'short', password2 => 'short' }, qr/8 to 128/], [{ password => 'correct horse', password2 => 'correct horsE' }, qr/not the same/]) {
  $t->post_ok('/cloudbackup', form => { action => 'addjob', account => 'drive1', volume => 'pool/photos', schedule => 'daily', day => 0, hour => 2, keep => 30, encrypt => 1, %{$bad->[0]} })
    ->text_like('.alert-danger' => $bad->[1]);
}
for my $bad ({ volume => 'ROOT/x' }, { volume => 'pool/../x' }, { account => 'drive0' }, { schedule => 'hourly' }, { hour => 24 }, { keep => 4000 }, { bwlimit => -1 }, { day => 9, schedule => 'weekly' }) {
  $t->post_ok('/cloudbackup', form => { action => 'addjob', account => 'drive1', volume => 'pool/docs', schedule => 'daily', day => 0, hour => 2, keep => 30, %$bad })->element_exists('.alert-danger');
}
is_deeply asked(), [], '...none of them reach the helper';
$ANSWER{'job-add'} = [0, "job=job1\nfound=1\n", ''];
$t->post_ok('/cloudbackup', form => { action => 'addjob', account => 'drive1', volume => 'pool/docs', schedule => 'daily', day => 0, hour => 2, keep => 30 })
  ->text_like('.alert-success' => qr/already has an earlier backup of this folder.*only when you ask: restore/, 'the account has one from before: what to do first');
@ASKED = ();
$ANSWER{'job-add'} = [5, '', "pool/docs already goes to drive1\n"];
$t->post_ok('/cloudbackup', form => { action => 'addjob', account => 'drive1', volume => 'pool/docs', schedule => 'daily', day => 0, hour => 2, keep => 30 })
  ->text_like('.alert-danger' => qr/backed up to this account already/);
@ASKED = ();

$ANSWER{'account-del'} = [4, '', ''];
$t->post_ok('/cloudbackup', form => { action => 'delaccount', account => 'drive1' })->text_like('.alert-danger' => qr/A backup uses this account/);
$ANSWER{'account-test'} = [0, "total=15000000000\nused=4000000000\nfree=11000000000\n", ''];
$t->post_ok('/cloudbackup', form => { action => 'testaccount', account => 'drive1' })->text_like('.alert-success' => qr/Google Drive answers: 4\.0 GB used of 15\.0 GB, 11\.0 GB free/);
is_deeply asked(), [[undef, 'account-del', 'drive1'], [undef, 'account-test', 'drive1']], 'remove and test an account';

# the list
my $now = time;
$STATUS = join '', "account=drive1\tdrive\t1797300000\t0\n",
  "job=job1\tdrive1\tpool/docs\t0\tweekly\t3\t4\t7\t50\t1797300000\n",
  "run=job1\tok\t1797300000\t1797303600\t1.500 GiB / 1.500 GiB, 100%, 10 MiB/s, ETA 0s\t\n",
  "job=job2\tdrive1\tpool/photos\t1\tmanual\t0\t0\t0\t0\t1797300000\n",
  "run=job2\trunning\t$now\t\t\t\n", "progress=job2\t20.000 MiB / 1.000 GiB, 2%, 1 MiB/s, ETA 16m\n",
  "job=job3\tdrive1\tpool/music\t0\tdaily\t0\t2\t30\t0\t1797300000\n",
  "run=job3\tfailed\t1797300000\t1797300100\t\tthe file system pool is not mounted\n",
  "restore=job3\tok\t1797300000\t1797300100\tpool/music-restored-20261215-2000\t\n";
$t->get_ok('/cloudbackup')->status_is(200)
  ->text_is('#cloud-job-job1 .cloud-last .label-success' => 'Done')
  ->element_exists('#cloud-job-job1 button[name=action][value=run]', 'back up now')
  ->element_exists('#cloud-job-job1 a[href="?action=restoremenu&job=job1"]')->element_exists('#cloud-job-job1 a[href="?action=editmenu&job=job1"]')
  ->element_exists('#cloud-job-job2 i.fa-lock', 'encrypted')->text_like('#cloud-job-job2 td:nth-child(3)' => qr/When asked/)
  ->text_is('#cloud-job-job2 .cloud-last .label-info' => 'Running')
  ->element_exists('#cloud-job-job2 button[name=action][value=stop]', 'a running backup can be stopped')
  ->element_exists_not('#cloud-job-job2 button[name=action][value=run]')
  ->text_is('#cloud-job-job3 .cloud-last .text-danger' => 'the file system pool is not mounted', 'a failure, and why');
all_like($t, '#cloud-job-job1 td:nth-child(3)', qr/Every Wednesday at 04:00.*kept 7 days/s, 'when, and how long versions are kept');
all_like($t, '#cloud-job-job1 .cloud-last', qr{1\.500 GiB / 1\.500 GiB\s*$}, 'how much it sent');
all_like($t, '#cloud-job-job2 .cloud-last', qr/2%, 1 MiB\/s, ETA 16m/, 'how far a running one is');
all_like($t, '#cloud-job-job3 .cloud-last', qr/Restore into pool\/music-restored-20261215-2000:\s*Done/, 'and a restore');
$t->element_exists('[data-refresh="10"]', 'something runs: the page looks again');
unlike $t->tx->res->dom->at('#cloud-job-job2 td:nth-child(5)')->all_text, qr/\d/, 'one run when asked has no next time';
like $t->tx->res->dom->at('#cloud-job-job3 td:nth-child(5)')->all_text, qr/\d{4}-\d\d-\d\d 02:00/, 'a daily one, the next at 02:00';

# cut short by a restart
{ local $STATUS = join '', "account=drive1\tdrive\t1797300000\t0\n", "job=job1\tdrive1\tpool/docs\t0\tdaily\t0\t2\t7\t0\t1797300000\n",
  "run=job1\tinterrupted\t1797300000\t\t\t\n", "restore=job1\tinterrupted\t1797300000\t\tpool/docs-restored-20261216-1000\t\n";
$t->get_ok('/cloudbackup')->text_is('#cloud-job-job1 .cloud-last .label-warning' => 'Interrupted')
  ->element_exists('#cloud-job-job1 button[name=action][value=run]', '...and can run again');
all_like($t, '#cloud-job-job1 .cloud-last', qr/most likely because the NAS restarted\. The next backup continues where it stopped\./, 'an interrupted backup says why, and what happens next');
all_like($t, '#cloud-job-job1 .cloud-last', qr/Delete the restored folder and restore again/, '...a restore too');
unlike $t->tx->res->body, qr/location\.replace/, '...and nothing runs: the page does not look again';
@ASKED = (); }

for my $c (['run', 'run'], ['stop', 'stop'], ['deljob', 'job-del']) {
  $t->post_ok('/cloudbackup', form => { action => $c->[0], job => 'job1' })->element_exists('.alert-success');
  is_deeply asked(), [[undef, $c->[1], 'job1']], "$c->[0]";
}
$t->post_ok('/cloudbackup', form => { action => 'run', job => '../x' })->element_exists('.alert-danger');
is_deeply asked(), [], 'a backup that cannot be one: nothing';

# changing one
$t->get_ok('/cloudbackup?action=editmenu&job=job1')->status_is(200)
  ->element_exists('#cloud-edit select[name=schedule] option[value=weekly][selected]')->element_exists('#cloud-edit select[name=day] option[value=3][selected]')
  ->element_exists('#cloud-edit input[name=bwlimit][value=50]');
$t->post_ok('/cloudbackup', form => { action => 'setjob', job => 'job1', schedule => 'manual', day => 3, hour => 4, keep => 0, bwlimit => 0 })->element_exists('.alert-success');
is_deeply asked(), [[undef, 'job-set', 'job1', 'manual', 3, 4, 0, 0]], 'changed';

# restoring
$ANSWER{versions} = [0, "2026-12-14_020000\n2026-12-07_020000\n", ''];
$t->get_ok('/cloudbackup?action=restoremenu&job=job1')->status_is(200)
  ->element_exists('#cloud-restore option[value=current]')->text_like('#cloud-restore option[value="2026-12-14_020000"]' => qr/2026-12-14 02:00/);
is_deeply asked(), [[undef, 'versions', 'job1']], 'the versions, from the cloud';
$ANSWER{restore} = [0, "to=pool/docs-restored-20261215-2200\n", ''];
$t->post_ok('/cloudbackup', form => { action => 'restore', job => 'job1', from => '2026-12-14_020000' })->text_like('.alert-success' => qr/pool\/docs-restored-20261215-2200/);
is_deeply asked(), [[undef, 'restore', 'job1', '2026-12-14_020000']], 'restore';
$t->post_ok('/cloudbackup', form => { action => 'restore', job => 'job1', from => '../../etc' })->element_exists('.alert-danger');
is_deeply asked(), [], 'a version that cannot be one: nothing';

# the log
$ANSWER{log} = [0, "2026/12/15 NOTICE: <b>x</b>\n", ''];
$t->get_ok('/cloudbackup?action=logmenu&job=job1')->status_is(200)->text_like('#cloud-log' => qr/<b>x<\/b>/, 'the log, as text');
is_deeply asked(), [[undef, 'log', 'job1']], '...of the last backup';
$t->get_ok('/cloudbackup?action=logmenu&job=job1&which=restore');
is_deeply asked(), [[undef, 'log', 'job1', 'restore']], '...or restore';
$t->get_ok('/cloudbackup?action=logmenu&job=job9')->element_exists_not('#cloud-log', 'a backup that is not there: the list');

done_testing;
