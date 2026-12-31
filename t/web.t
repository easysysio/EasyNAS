#!/usr/bin/perl
# Tests for the Settings page's Repository tab, the sign-in throttle, NAS
# accounts made administrators, the Users page, and the router's rule that
# changes come by POST only.
#
# The controllers are loaded for real, against a stub of the easynas helper
# module (the real one reads the appliance's /etc and runs zypper), and pages
# are rendered from the real templates inside a bare stand-in layout.
#
# Run: prove -v t/web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;

my $root = curfile->dirname->dirname;
my $stub = tempdir;

# --- stub of lib/EasyNAS/Controller/easynas.pm ---------------------------
# (plain open, not Mojo::File::spew: that is newer than some distros' Mojolicious)
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }
put_file($stub->child('easynas.pm'), <<"EOF");
package easynas;
use Exporter 'import';
our \@EXPORT = qw(get_addon_info get_lang_text write_log get_update_state
                 get_conf_hosts get_addons is_nas_admin get_admin_group
                 directory_joined domain_accounts person_uid
                 users_info groups_info get_group_default get_mount_dir setup_needed
                 zypper_run zypper_reason service_ctl
                 root_read root_lines root_write root_append drop_block get_block
                 root_query root_do root_feed notify_settings notify_save notify_mail_test
                 background background_save stats_on stats_save);
our \@LOG;
our \$UPDATE_STATE = '';
sub get_addon_info { return { name => \$_[0], program => \$_[0] } }
sub get_lang_text  { our %TEXT; do '$root/lang/en-en/lang_english_easynas.pl' or die \$@ if !%TEXT; return %TEXT }
sub write_log      { push \@LOG, [\@_] }
sub get_update_state { \$UPDATE_STATE }
sub get_conf_hosts { '/dev/null' }
our %ADDONS;
sub get_addons     { %ADDONS }
our %NAS_ADMIN;
sub is_nas_admin    { \$NAS_ADMIN{\$_[0] // ''} ? 1 : 0 }
sub get_admin_group { 'easynas-admins' }
# While \$JOINED: dave, an added domain user, and gone, one the domain no
# longer has. (lab_staff: a domain group, not used -- never a NAS group.)
our \$JOINED = 0;
sub directory_joined { \$JOINED }
sub domain_accounts { { user => {} } }
sub users_info  { (alice => [1000, 'alice', 'Alice', 'users staff', is_nas_admin('alice'), 'local'],
                   bob   => [1001, 'bob',   'Bob',   'users',       is_nas_admin('bob'), 'local'],
                   (\$JOINED ? (dave => [1011448, 'dave', 'Dave Lab', 'staff', is_nas_admin('dave'), 'domain'],
                                gone => [1011450, 'gone', '', '', 0, 'missing']) : ())) }
sub groups_info { (users => [100, 'users', 'local'], staff => [1000, 'staff', 'local']) }
sub person_uid  { my %u = users_info(); my \$u = \$u{\$_[0] // ''}; return \$u && \$u->[5] ne 'missing' ? \$u->[0] : undef }
sub get_group_default { 'users' }
our (\%MAIL, \@MAILTEST, \$MAIL_SAVED);
sub notify_settings { return +{ \%MAIL } }
sub notify_save { \$MAIL_SAVED = { \%{\$_[0]} }; \%MAIL = \%{\$_[0]}; 1 }
sub notify_mail_test { push \@main::SYS, ['mail-test']; \@MAILTEST ? \@MAILTEST : (1, '') }
our \@BACKGROUNDS = qw(rings mountains sea dunes);
our (\$BACKGROUND, \$BACKGROUND_OK, \$STATS, \$STATS_OK) = ('rings', 1, 1, 1);
sub stats_on       { \$STATS }
sub stats_save     { return 0 unless \$STATS_OK; \$STATS = \$_[0]; 1 }
sub background      { \$BACKGROUND }
sub background_save { return 0 unless \$BACKGROUND_OK && grep { \$_ eq \$_[0] } \@BACKGROUNDS; \$BACKGROUND = \$_[0]; 1 }
sub get_mount_dir { '/mnt' }
our \$SETUP = 0;
sub setup_needed { \$SETUP }
# zypper, recorded like system() is below and answered from \@RC/\@OUT.
sub zypper_run { push \@main::SYS, ['easynas-root', 'zypper', \@_]; my \$rc = shift(\@main::RC) // 0; return (\$rc, shift(\@main::OUT) // '') }
sub service_ctl { push \@main::SYS, ['service_ctl', \@_]; return 1 }
sub root_read   { '' }
sub root_lines  { () }
sub root_write  { push \@main::SYS, ['root_write', \@_]; 1 }
sub root_append { push \@main::SYS, ['root_append', \@_]; 1 }
sub root_do     { push \@main::SYS, ['easynas-root', \@_]; my \$rc = shift(\@main::RC) // 0; return (\$rc == 0 ? 1 : 0, shift(\@main::DO_OUT) // '') }
sub root_feed   { shift; push \@main::SYS, ['easynas-root', \@_]; 1 }
sub root_query  { () }
sub drop_block  { \$_[0] }
sub get_block   { '' }
sub zypper_reason { my \$o = shift // ''; \$o =~ s/\\s+/ /g; \$o =~ s/^ | \$//g; return \$o }
1;
EOF
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', $_), '<%= content %>') for qw(default.html.ep login.html.ep);
put_file($stub->child('layouts', 'user.html.ep'), '<nav id="user-frame"><%= $username %></nav><%= content %>');

unshift @INC, "$stub";
BEGIN {
  *CORE::GLOBAL::system = sub { push our @SYS, [@_]; my $rc = shift(our @RC) // 0; $? = $rc; return $rc };
}
require "$root/lib/EasyNAS/Controller/settings.pm";
require "$root/lib/EasyNAS/Controller/login.pm";
require "$root/lib/EasyNAS/Controller/users.pm";
require "$root/lib/EasyNAS/Controller/groups.pm";
require "$root/lib/EasyNAS/Controller/profile.pm";
require "$root/lib/EasyNAS/Controller/twofactor.pm";
{ no warnings 'once';
  $EasyNAS::Controller::Twofactor::FILE = "$stub/twofactor.json";
  $EasyNAS::Controller::Login::MARKS = "$stub/sessions.json";
  $EasyNAS::Controller::Twofactor::QRENCODE = "$stub/no-qrencode"; }

app->renderer->paths(["$stub", "$root/templates"]);
app->routes->namespaces(['EasyNAS::Controller']);

# ===================== Repository tab =====================
my $xml = <<'EOF';
<?xml version='1.0'?>
<stream>
<repo-list>
<repo alias="EasyNAS_Beta" name="EasyNAS_Beta" type="rpm-md" priority="99" enabled="1" autorefresh="1" gpgcheck="1" repo_gpgcheck="1" pkg_gpgcheck="0"><url>https://repo.easysys.io/easynas/testing/RPMS/</url></repo>
<repo alias="Tumbleweed" name="Tumbleweed OSS" type="rpm-md" priority="99" enabled="0" autorefresh="1" gpgcheck="1"><url>https://download.opensuse.org/tumbleweed/repo/oss</url></repo>
</repo-list>
</stream>
EOF

my @repos = EasyNAS::Controller::Settings::parse_repos($xml);
is scalar @repos, 2, 'zypper repo list parsed';
is_deeply $repos[0], { alias => 'EasyNAS_Beta', name => 'EasyNAS_Beta',
                       url => 'https://repo.easysys.io/easynas/testing/RPMS/', enabled => 1 },
  'repo fields';
is $repos[1]{enabled}, 0, 'disabled repo';
is_deeply [EasyNAS::Controller::Settings::parse_repos('')], [], 'no output, no repos';
is_deeply [EasyNAS::Controller::Settings::parse_repos(undef)], [], 'undef output, no repos';

is EasyNAS::Controller::Settings::active_channel(@repos), 'testing', 'testing repo enabled -> testing';
is EasyNAS::Controller::Settings::active_channel(), 'stable', 'no repos -> stable';
is EasyNAS::Controller::Settings::active_channel({ alias => 'EasyNAS_Beta', enabled => 0 }),
  'stable', 'disabled testing repo does not count';
is EasyNAS::Controller::Settings::active_channel({ alias => 'EasyNAS', enabled => 1 }),
  'stable', 'stable repo -> stable';

# The template, rendered as the controller stashes it.
get '/settings_page' => sub {
  my $c = shift;
  our %TEXT;
  $c->stash(addon => {}, TEXT => \%TEXT, hostname => 'nas', port => 1443, snapshots => '',
            today => '2026-11-22', now => '10:00', cert_info => '', result => '', msg => '',
            repos => [@repos], channel => $c->param('ch'), channels => {},
            ntp => { map { split /=/, $_, 2 } split /,/, ($c->param('ntp') // '') },
            mail => {}, open_tab => '', stats => 1, background => 'rings', backgrounds => ['rings']);
  $c->render(template => 'easynas/settings');
};

my $t = Test::Mojo->new;
$t->get_ok('/settings_page?ch=testing')->status_is(200)
  ->element_exists('#tabs-4 form[method=post] input[name=action][value=setchannel]')
  ->element_exists('#tabs-4 input[name=channel][value=testing][checked]')
  ->element_exists_not('#tabs-4 input[name=channel][value=stable][checked]')
  ->text_is('#tabs-4 tbody tr:nth-child(1) td:nth-child(1)' => 'EasyNAS_Beta')
  ->element_exists('#tabs-4 tbody tr:nth-child(1) .fa-check')
  ->element_exists('#tabs-4 tbody tr:nth-child(2) .fa-xmark')
  ->element_exists_not('#tabs-5', 'placeholder tab gone');
like $t->tx->res->dom->at('#tabs-4 form')->attr('onsubmit'),
  qr/confirm\("Testing builds are previews[^"]*"\)/, 'testing confirm is a JS string';
$t->get_ok('/settings_page?ch=stable')
  ->element_exists('#tabs-4 input[name=channel][value=stable][checked]');

# The clock: set automatically (NTP), or by hand
$t->get_ok('/settings_page?ch=stable&ntp=on=yes,servers=default,synced=yes,source=195.189.140.250')
  ->element_exists('#ntp-form input[name=action][value=setntp]')
  ->element_exists('#ntp-form input[name=ntp][checked]')
  ->element_exists('#ntp-form input[name=servers][value=""]')
  ->element_exists('#ntp-status .label-success')
  ->element_exists_not('#date-form', 'no setting by hand while NTP is on')
  ->element_exists_not('#ntp-domain');
$t->get_ok('/settings_page?ch=stable&ntp=on=yes,servers=192.168.7.11,synced=no,domain=yes')
  ->element_exists('#ntp-form input[name=servers][value="192.168.7.11"]')
  ->element_exists('#ntp-status .label-warning')
  ->element_exists('#ntp-domain');
$t->get_ok('/settings_page?ch=stable&ntp=on=no,servers=default')
  ->element_exists_not('#ntp-form input[name=ntp][checked]')
  ->element_exists('#ntp-status .label-default')
  ->element_exists('#date-form input[name=action][value=setdate]');

# --- switching channels, through the page, with zypper mocked -------------
# Every system() the controller makes is recorded, and answered from @RC
# (exit status, shifted like system() returns it; 0 when @RC runs out).
our (@SYS, @RC, @OUT, @DO_OUT);
my $on = 'testing';                      # what repo_list reports
{
  no warnings qw(redefine once);
  *EasyNAS::Controller::Settings::repo_list = sub {
    return () if $on eq 'unknown';
    return ({ alias => 'Tumbleweed', url => 'u', enabled => 1 }) if $on eq 'none';
    return ({ alias => 'EasyNAS', url => 'u', enabled => 0 }) if $on eq 'disabled';
    return ({ alias => ($on eq 'testing' ? 'EasyNAS_Beta' : 'EasyNAS'), url => 'u', enabled => 1 });
  };
}
any '/settings' => sub { EasyNAS::Controller::Settings::view(shift) };
get '/signin' => sub { my $c = shift; $c->session(is_auth => 1); $c->render(text => 'ok') };

my $ts = Test::Mojo->new;
$ts->get_ok('/signin');
my $switch = sub ($method, $channel) {
  @SYS = ();
  $method eq 'GET'
    ? $ts->get_ok("/settings?action=setchannel&channel=$channel")
    : $ts->post_ok('/settings' => form => { action => 'setchannel', channel => $channel });
  return $ts;
};
my $zyp = sub { [grep { $_->[1] eq 'zypper' } @SYS] };

$switch->(GET => 'stable')->status_is(200);
is_deeply $zyp->(), [], 'GET never switches the channel';

$switch->(POST => 'bogus')->content_like(qr/Unknown update channel/);
is_deeply $zyp->(), [], 'unknown channel: nothing run';

$switch->(POST => 'testing')->content_like(qr/already on this channel/);
is_deeply $zyp->(), [], 'same channel: nothing run';

# ===================== Settings: statistics =====================
{
  $ts->get_ok('/settings')->element_exists('#tabs-1 #stats-form input[name=stats][checked]', 'statistics: on, on the first tab')
    ->text_like('#stats-form .help-block small' => qr/NAS ID.*EasyNAS version.*processor/, '...with what is sent')
    ->text_like('#stats-form .help-block small' => qr/internet address they come from is kept/, '...and what the portal keeps besides');
  $ts->get_ok('/settings?action=setstats');
  is $easynas::STATS, 1, 'a GET changes nothing';
  $ts->post_ok('/settings' => form => { action => 'setstats' })->text_like('.alert-success' => qr/No more statistics/);
  is $easynas::STATS, 0, 'not ticked: off';
  $ts->element_exists('#stats-form input[name=stats]:not([checked])', '...and shown so');
  { local $easynas::STATS_OK = 0;
    $ts->post_ok('/settings' => form => { action => 'setstats', stats => 1 })->element_exists('.alert-danger', 'not saved: it says so') }
  is $easynas::STATS, 0, '...and it stays as it was';
  $ts->post_ok('/settings' => form => { action => 'setstats', stats => 1 })->text_like('.alert-success' => qr/are sent/);
  is $easynas::STATS, 1, 'ticked: on';
}

# ===================== Settings > Appearance: the background picture =====================
{
  my $set = sub ($n) { $ts->post_ok('/settings' => form => { action => 'setbackground', background => $n }); return $ts };
  $ts->get_ok('/settings');
  is $ts->tx->res->dom->find('#background-form input[name=background]')->map(attr => 'value')->join(' '), 'rings mountains sea dunes', 'four backgrounds to choose from';
  is $ts->tx->res->dom->find('#background-form label')->map('all_text')->map(sub { s/\s+//gr })->join(' '), 'Rings Mountains Sea Dunes', '...each with its name';
  $ts->element_exists('#background-form input[value=rings][checked]', 'the one in use is marked');
  $set->('sea')->status_is(200)->text_like('.alert-success' => qr/The background picture is changed/)
    ->element_exists('#background-form input[value=sea][checked]', 'saved, and marked')
    ->content_like(qr/addEventListener\('DOMContentLoaded', function \(\) \{ \$\('a\[href="#tabs-look"\]'\)\.tab\('show'\)/, '...on its own tab, once jQuery is there');
  is $easynas::BACKGROUND, 'sea', '...that one';
  $ts->get_ok('/settings?action=setbackground&background=dunes');
  is $easynas::BACKGROUND, 'sea', 'a GET changes nothing';
  $set->('../x')->element_exists('.alert-danger', 'one there is not: refused');
  { local $easynas::BACKGROUND_OK = 0; $set->('dunes')->text_like('.alert-danger' => qr/could not be saved/) }
  is $easynas::BACKGROUND, 'sea', '...and it stays as it was';
}

# ===================== Settings > Notifications: where alerts are emailed =====================
{
  my $mail = sub (%f) { @SYS = (); $easynas::MAIL_SAVED = undef; $ts->post_ok('/settings' => form => { action => 'setmail', %f }); return $ts };
  my %good = (to => 'admin@example.com', server => 'smtp.example.com', security => 'starttls', port => '', user => 'nas@example.com', password => 'app-pw');
  $mail->(%good)->content_like(qr/Saved: alerts will be emailed/)
    ->element_exists('script', '...the Notifications tab shown again');
  like $ts->tx->res->body, qr/tab\('show'\)/, '...by a script that opens it';
  is_deeply $easynas::MAIL_SAVED, { %good, from => '', messages => 0 }, 'saved as given (messages not ticked: 0)';
  $mail->(%good, password => '', messages => 1);
  is $easynas::MAIL_SAVED->{password}, 'app-pw', 'the password left empty: the saved one kept';
  is $easynas::MAIL_SAVED->{messages}, 1, '...messages ticked';
  $mail->(%good, user => '', password => 'x');
  is $easynas::MAIL_SAVED->{password}, '', 'no user name: no password';
  $mail->(to => '')->content_like(qr/no email \(alerts are on the bell only\)/);
  is $easynas::MAIL_SAVED->{to}, '', 'no address: email off';
  for my $bad ([{ %good, to => 'not an address' }, qr/send to is not an email address/],
               [{ %good, to => 'a@b' }, qr/send to is not an email address/],
               [{ %good, from => 'x' }, qr/sender is not an email address/],
               [{ %good, server => '' }, qr/Give the mail server/],
               [{ %good, server => 'smtp;id' }, qr/mail server is a name/],
               [{ %good, port => '70000' }, qr/port is a number/],
               [{ %good, port => '0' }, qr/port is a number/],
               [{ %good, user => "a\x01b" }, qr/one line each/]) {
    $mail->(%{$bad->[0]})->content_like($bad->[1]);
    is $easynas::MAIL_SAVED, undef, "...not saved ($bad->[1])";
  }
  $mail->(%good, security => 'bogus');
  is $easynas::MAIL_SAVED->{security}, 'starttls', 'an unknown security: STARTTLS';
  @SYS = ();
  $ts->get_ok('/settings?action=setmail&to=evil@example.com&server=x');
  is $easynas::MAIL{to}, 'admin@example.com', 'a GET saves nothing';

  # The test email: saved, then sent with what was saved
  @SYS = ();
  $ts->post_ok('/settings' => form => { action => 'mailtest', %good })->content_like(qr/A test email was sent/);
  is_deeply [grep { $_->[0] eq 'mail-test' } @SYS], [['mail-test']], '...sent once';
  @easynas::MAILTEST = (0, 'the server refused the user name or password: 535 bad credentials');
  $ts->post_ok('/settings' => form => { action => 'mailtest', %good })
    ->content_like(qr/The test email was not sent: the server refused the user name or password: 535 bad credentials/);
  @easynas::MAILTEST = ();
  @SYS = ();
  $ts->post_ok('/settings' => form => { action => 'mailtest', %good, port => 'x' })->content_like(qr/port is a number/);
  is_deeply [grep { $_->[0] eq 'mail-test' } @SYS], [], 'settings that are wrong: no test sent';
  $mail->(to => '');
  @SYS = ();
  $ts->post_ok('/settings' => form => { action => 'mailtest', to => '' })->content_like(qr/Give an address to send to first/);
  is_deeply [grep { $_->[0] eq 'mail-test' } @SYS], [], '...nor with no address';
  $ts->get_ok('/settings')->element_exists('#tabs-mail #mail-form input[name=to]', 'the tab: where to send')
    ->element_exists('#tabs-mail button[name=action][value=mailtest]', '...and a test button');
  %easynas::MAIL = (%good, messages => 1);
  $ts->get_ok('/settings')->element_exists('#tabs-mail input[name=to][value="admin@example.com"]', 'the settings shown')
    ->element_exists('#tabs-mail input[name=messages][checked]')
    ->element_exists('#tabs-mail input[name=password][placeholder*="leave empty"]', '...the password not shown, only that one is saved')
    ->element_exists_not('#tabs-mail input[name=password][value]');
  unlike $ts->tx->res->body, qr/app-pw/, '...nowhere in the page';
  %easynas::MAIL = ();
}

$easynas::UPDATE_STATE = 'updating';
$switch->(POST => 'stable')->content_like(qr/An update is running/);
is_deeply $zyp->(), [], 'update running: nothing run';
$easynas::UPDATE_STATE = '';

@easynas::LOG = ();
$switch->(POST => 'stable')->content_like(qr/Update channel changed/);
is_deeply [map { [@$_[2 .. $#$_]] } @{ $zyp->() }], [
  ['removerepo', 'EasyNAS'],
  ['addrepo', 'EasyNAS'],
  ['refresh', 'EasyNAS'],
  ['removerepo', 'EasyNAS_Beta'],
], 'testing -> stable: add and refresh the new repo (by alias: the helper has the address), then drop the old one';
ok((grep { "@$_" eq 'easynas-root addons check' } @SYS), 'update check started');
is $easynas::LOG[0][2], 'update channel changed from testing to stable', 'logged';

# The new repo can't be reached: it is removed again and the old one kept.
@RC = (0, 0, 1 << 8);
$switch->(POST => 'stable')->content_like(qr/could not be reached/);
is_deeply [map { "$_->[2] $_->[-1]" } @{ $zyp->() }],
  ['removerepo EasyNAS', 'addrepo EasyNAS', 'refresh EasyNAS', 'removerepo EasyNAS'],
  'unreachable: new repo removed, old one untouched';

# zypper's reason reaches the page and the log.
@easynas::LOG = ();
@RC = (0, 0, 4 << 8);
@OUT = ('', '', "Repository 'EasyNAS' is invalid.\n[EasyNAS|https://repo] Valid metadata not found at specified URL\n");
$switch->(POST => 'stable')->content_like(qr/could not be reached.*\(zypper: Repository (?:'|&#39;)EasyNAS(?:'|&#39;) is invalid\. \[EasyNAS\|https:\/\/repo\] Valid metadata not found at specified URL\)/s,
                                           'an unreachable channel says what zypper said');
like $easynas::LOG[0][2], qr/zypper refresh failed: .*Valid metadata not found/, '...and logs it';
@RC = (0, 1 << 8);
@OUT = ('', "Repository named 'EasyNAS' already exists. Please use another alias.\n");
$switch->(POST => 'stable')->content_like(qr/Could not change the update channel\. \(zypper: Repository named/, 'a failed addrepo too');
is scalar @{ $zyp->() }, 2, '...and stops there';
@OUT = ();

# zypper locked by an add-on install.
@RC = (0, 7 << 8);
$switch->(POST => 'stable')->content_like(qr/package manager is busy/);
is scalar @{ $zyp->() }, 2, 'locked: stops after addrepo';

$on = 'stable';
$switch->(POST => 'testing')->content_like(qr/Update channel changed/);
is_deeply [map { $_->[-1] } @{ $zyp->() }], [qw(EasyNAS_Beta EasyNAS_Beta EasyNAS_Beta EasyNAS)],
  'stable -> testing';

# A NAS that lost its channel (updated from an early 1.99 package).
for my $how (qw(none disabled)) {
  $on = $how;
  $switch->(POST => 'stable')->content_like(qr/Update channel changed/, "no channel ($how): choosing stable puts it back");
  is_deeply [map { "$_->[2] $_->[-1]" } @{ $zyp->() }],
    ['removerepo EasyNAS', 'addrepo EasyNAS', 'refresh EasyNAS', 'removerepo EasyNAS_Beta'], '...and does not remove it again';
}
$on = 'none';
$switch->(POST => 'testing')->content_like(qr/Update channel changed/, '...or testing');
$on = 'unknown';
$switch->(POST => 'stable')->content_like(qr/already on this channel/, 'no answer from zypper: nothing is touched');
is_deeply $zyp->(), [], '...nothing run';

# ===================== sign-in throttle =====================
my $L = 'EasyNAS::Controller::Login';
{
  no strict 'refs';
  my ($locked, $fail, $clear) = map { \&{"${L}::$_"} } qw(locked_for note_failure clear_failures);
  my $T = 1_000_000;

  is $locked->('10.0.0.1', $T), 0, 'fresh address is not locked';
  $fail->('10.0.0.1', 'admin', $T + $_) for 0 .. 3;
  is $locked->('10.0.0.1', $T + 4), 0, 'four failures: still free';
  $fail->('10.0.0.1', 'admin', $T + 4);
  is $locked->('10.0.0.1', $T + 4), 60, 'fifth failure locks for a minute';
  is $locked->('10.0.0.1', $T + 64), 0, '... and only a minute';
  $fail->('10.0.0.1', 'admin', $T + 70);
  is $locked->('10.0.0.1', $T + 70), 120, 'next failure doubles it';
  $fail->('10.0.0.1', 'admin', $T + 200 + $_ * 1000) for 0 .. 5;
  my $now = $T + 5200;
  is $locked->('10.0.0.1', $now), 900, 'capped at 15 minutes';
  is $locked->('10.0.0.2', $now), 0, 'other addresses unaffected';

  # Someone with an account here guesses the administrator's password, and
  # signs in to their own between the tries.
  for my $n (0 .. 3) { $fail->('10.0.0.5', 'admin', $T + $n); $clear->('10.0.0.5', 'eve') }
  is $locked->('10.0.0.5', $T + 4), 0, 'four for admin, and signing in as eve between: still free';
  $fail->('10.0.0.5', 'admin', $T + 5);
  is $locked->('10.0.0.5', $T + 5), 60, '...the fifth locks: eve\'s sign-ins did not clear them';
  $fail->('10.0.0.6', 'bob', $T + $_) for 0 .. 3;
  $clear->('10.0.0.6', 'bob');
  $fail->('10.0.0.6', 'bob', $T + 5);
  is $locked->('10.0.0.6', $T + 5), 0, 'one\'s own wrong tries are forgotten after signing in';

  # Quiet for the window, counted from the END of the lockout: at the cap the
  # lockout is as long as the window, so the count must not reset the moment
  # the lockout ends.
  $fail->('10.0.0.1', 'admin', $now + 900);
  is $locked->('10.0.0.1', $now + 900), 900, 'right after a lockout: locked again';
  $fail->('10.0.0.1', 'admin', $now + 900 + 900 + 901);
  is $locked->('10.0.0.1', $now + 2701), 0, 'after the window: fresh tries';

  $fail->('10.0.0.3', 'x', $T + $_) for 0 .. 4;
  ok $locked->('10.0.0.3', $T + 5), 'locked';
  $clear->('10.0.0.3');
  is $locked->('10.0.0.3', $T + 5), 0, 'a successful sign-in clears it';

  @easynas::LOG = ();
  $fail->('10.0.0.4', "a\nb\"c" . ('x' x 50), $T + $_) for 0 .. 4;
  is scalar @easynas::LOG, 1, 'one log line, at the lockout';
  like $easynas::LOG[0][2], qr/^5 failed sign-ins from 10\.0\.0\.4 \(last as "a\?b\?cx{27}"\); locked out for 60 seconds$/,
    'log line: name sanitised and truncated';
}

# Passwords are UTF-8; one set before 2.4.4 as Latin-1 still signs in.
{
  no warnings 'redefine';
  my $stored;
  local *EasyNAS::Controller::Login::read_admin_credential = sub { ('admin', $stored) };
  my $ok = sub { EasyNAS::Controller::Login::admin_ok('admin', $_[0]) };
  $stored = crypt("caf\xc3\xa9", '$6$testsalt$');
  is $ok->("caf\x{e9}"), 1, 'a password with a letter like e-acute';
  is $ok->('cafe'), 0, '...and no other';
  $stored = crypt("caf\xe9", '$6$testsalt$');
  is $ok->("caf\x{e9}"), 1, '...as it was set before 2.4.4';
  $stored = crypt("\xd7\xa9\xd7\x9c\xd7\x95\xd7\x9d", '$6$testsalt$');
  is $ok->("\x{5e9}\x{5dc}\x{5d5}\x{5dd}"), 1, 'one in Hebrew';
}

# End to end through the login page: wrong passwords until locked out, after
# which even the right one is turned away.
{
  no warnings 'redefine';
  my $hash = crypt('secret', '$6$testsalt$');
  local *EasyNAS::Controller::Login::read_admin_credential = sub { ('admin', $hash) };
  any '/login' => sub { EasyNAS::Controller::Login::view(shift) };
  my $tl = Test::Mojo->new;
  $tl->post_ok('/login' => form => { action => 'login', user => 'admin', pass => 'wrong' })
     ->content_like(qr/Wrong user name or password/) for 1 .. 5;
  $tl->post_ok('/login' => form => { action => 'login', user => 'admin', pass => 'secret' })
     ->content_like(qr/Too many failed sign-in attempts\. Try again in 1 minute\(s\)\./,
                    'locked out even with the right password');
}
{
  no warnings 'redefine';
  my $hash = crypt('secret', '$6$testsalt$');
  local *EasyNAS::Controller::Login::read_admin_credential = sub { ('admin', $hash) };
  # A different client address is not affected.
  my $orig = \&Mojo::Transaction::remote_address;
  local *Mojo::Transaction::remote_address = sub { my $tx = shift; @_ ? $tx->$orig(@_) : '192.0.2.9' };
  my $tl = Test::Mojo->new;
  $tl->post_ok('/login' => form => { action => 'login', user => 'admin', pass => 'secret' })
     ->status_is(302, 'another address signs in')->header_is(Location => '/');
  local $easynas::SETUP = 1;
  Test::Mojo->new->post_ok('/login' => form => { action => 'login', user => 'admin', pass => 'secret' })
     ->status_is(302)->header_is(Location => '/wizard', 'a new appliance: the admin starts with the setup wizard');
}

# ===================== port change =====================
# systemd holds the socket: a port change goes through web-port.sh, which
# copies the port into the socket's drop-in and restarts the right units.
{
  @SYS = ();
  no warnings 'once';
  my $confdir = tempdir;
  local $EasyNAS::Controller::Settings::CONF_DIR = "$confdir";
  my $tp = Test::Mojo->new;
  $tp->get_ok('/signin');
  $tp->post_ok('/settings' => form => { action => 'changesettings', port => '8443', hostname => 'nas' });
  open(my $cf, '<', "$EasyNAS::Controller::Settings::CONF_DIR/easynas.conf");
  is(($cf ? join('', <$cf>) : undef), "EASYNAS_PORT=8443\n", 'port written to the conf');
  ok((grep { "@$_" eq '/usr/bin/sudo /easynas/startup/easynas-root hostname nas' } @SYS),
     'host name set through the root helper');
  ok((grep { "@$_" eq 'easynas-root system web-port' } @SYS),
     'applied by web-port.sh, in its own unit (through the root helper)');
  ok(!(grep { "@$_" =~ /systemctl (restart|daemon-reload)/ } @SYS), 'no restart of its own');
  $tp->element_exists('#port-saved', 'the answer says it was saved, where the script looks for it')
     ->element_exists('#general-form[data-port="8443"]', '...and which port it is')->element_exists('#port-moving[hidden]');
  my $script = $tp->tx->res->dom->find('script')->map('all_text')->join("\n")->to_string;
  my %id = map { $_ => 1 } $script =~ /\$\('(port-[^']+)'\)/g;
  ok keys(%id) >= 4, 'the script\'s elements found';
  is_deeply [grep { !$tp->tx->res->dom->at("#$_") } sort keys %id], [], '...and every one is on the page';

  # a port something else has: refused, or the web interface could not open it
  require IO::Socket::INET;
  my $other = IO::Socket::INET->new(Listen => 1, LocalAddr => '0.0.0.0', Proto => 'tcp') or die $!;
  @SYS = ();
  $tp->post_ok('/settings' => form => { action => 'changesettings', port => $other->sockport, hostname => 'nas' })->content_like(qr/used by another program/)
     ->element_exists_not('#port-saved', 'refused: the page does not move');
  is scalar(grep { "@$_" !~ /system ntp status/ } @SYS), 0, 'a port in use changes nothing';
  close $other;
  SKIP: {
    require IO::Socket::IP;
    my $six = IO::Socket::IP->new(Listen => 1, LocalHost => '::', LocalPort => 0, V6Only => 1) or skip 'no IPv6 here', 2;
    $tp->post_ok('/settings' => form => { action => 'changesettings', port => $six->sockport, hostname => 'nas' })->content_like(qr/used by another program/, 'also when it is open on IPv6 only');
  }
  { no warnings 'once';
    local %easynas::ADDONS = (phpmyadmin => {name => 'phpmyadmin'});
    @SYS = ();
    unlink "$confdir/easynas.conf";
    $tp->post_ok('/settings' => form => { action => 'changesettings', port => '8443', hostname => 'nas' })->content_like(qr/Port 8443 belongs to phpMyAdmin/, 'an add-on\'s port, turned on or not');
    ok !-e "$confdir/easynas.conf", '...not saved';
    is scalar(grep { "@$_" !~ /system ntp status/ } @SYS), 0, '...and nothing changes'; }

  @SYS = ();
  $tp->post_ok('/settings' => form => { action => 'changesettings', port => '8443x; reboot', hostname => 'nas' });
  is scalar(grep { "@$_" !~ /system ntp status/ } @SYS), 0, 'a port that is not a number changes nothing';

  @SYS = ();
  $tp->post_ok('/settings' => form => { action => 'changesettings', port => '8443', hostname => 'nas;reboot' });
  is scalar(grep { "@$_" !~ /system ntp status/ } @SYS), 0, 'a host name that is not one changes nothing';
}

# ===================== the clock: NTP =====================
{
  my $tn = Test::Mojo->new;
  $tn->get_ok('/signin');
  my $ntp_calls = sub { [map { join ' ', @$_[1 .. $#$_] } grep { "@$_" =~ /^easynas-root system ntp (?:on|off)/ } @SYS] };
  @SYS = ();
  $tn->post_ok('/settings' => form => { action => 'setntp', ntp => 1, servers => 'time.example.com, 192.168.7.11' })
     ->content_like(qr/set automatically now/);
  is_deeply $ntp_calls->(), ['system ntp on time.example.com 192.168.7.11'], 'NTP on, with the servers given';
  @SYS = ();
  $tn->post_ok('/settings' => form => { action => 'setntp', ntp => 1, servers => '' });
  is_deeply $ntp_calls->(), ['system ntp on'], '...none: openSUSE\'s pool';
  @SYS = ();
  $tn->post_ok('/settings' => form => { action => 'setntp' })->content_like(qr/set by hand now/);
  is_deeply $ntp_calls->(), ['system ntp off'], 'NTP off';
  for my $bad ('a b c d', 'time;reboot', '-x', 'bad_name.example') {
    @SYS = ();
    $tn->post_ok('/settings' => form => { action => 'setntp', ntp => 1, servers => $bad })->content_like(qr/Up to three time servers/);
    is_deeply $ntp_calls->(), [], "refused: \"$bad\"";
  }
  @SYS = ();
  $tn->get_ok('/settings?action=setntp&ntp=1&servers=evil.example');
  is_deeply $ntp_calls->(), [], 'a GET never changes it';
}

# ===================== NAS accounts as administrators =====================
{
  no warnings 'redefine';
  my $hash = crypt('secret', '$6$testsalt$');
  local *EasyNAS::Controller::Login::read_admin_credential = sub { ('admin', $hash) };
  no warnings 'once';
  local *EasyNAS::Controller::Login::nas_user_ok = sub ($u, $p) { $p eq 'pw' ? 1 : 0 };
  my $orig = \&Mojo::Transaction::remote_address;
  local *Mojo::Transaction::remote_address = sub { my $tx = shift; @_ ? $tx->$orig(@_) : '192.0.2.20' };
  get '/whoami' => sub ($c) { $c->render(json => { role => $c->session('role'), nas_admin => $c->session('nas_admin'),
                                                    user => $c->session('user') }) };
  local %easynas::NAS_ADMIN = (alice => 1);

  my $tl = Test::Mojo->new;
  $tl->post_ok('/login' => form => { action => 'login', user => 'alice', pass => 'pw' })
     ->status_is(302)->header_is(Location => '/', 'an administrator lands on the dashboard');
  $tl->get_ok('/whoami')->json_is('/role' => 'admin')->json_is('/nas_admin' => 1)->json_is('/user' => 'alice');
  ok((grep { $_->[2] eq 'NAS user alice signed in as an administrator' } @easynas::LOG), 'logged');
  {
    local $easynas::SETUP = 1;
    Test::Mojo->new->post_ok('/login' => form => { action => 'login', user => 'alice', pass => 'pw' })
      ->status_is(302)->header_is(Location => '/wizard', '...or on the setup wizard while the appliance is new');
  }

  $tl = Test::Mojo->new;
  $tl->post_ok('/login' => form => { action => 'login', user => 'alice', pass => 'nope' })
     ->content_like(qr/Wrong user name or password/, 'an administrator still needs the right password');
  $tl = Test::Mojo->new;
  $tl->post_ok('/login' => form => { action => 'login', user => 'bob', pass => 'pw' })
     ->status_is(302)->header_is(Location => '/profile', 'not an administrator, and no File Manager: their own profile');
  $tl->get_ok('/whoami')->json_is('/role' => 'user')->json_is('/nas_admin' => undef);
  {
    local %easynas::ADDONS = (files => { program => 'files', access => 'user', enable => '' });
    Test::Mojo->new->post_ok('/login' => form => { action => 'login', user => 'bob', pass => 'pw' })
      ->status_is(302)->header_is(Location => '/files', '...with it, the File Manager');
  }
  $tl = Test::Mojo->new;
  $tl->post_ok('/login' => form => { action => 'login', user => 'bob', pass => 'nope' })
     ->content_like(qr/Wrong user name or password/, '...with the right password only');
  $tl->get_ok('/whoami')->json_is('/role' => undef);
}

# ===================== Users page =====================
{
  no warnings qw(redefine once);
  my @pw;
  local *EasyNAS::Controller::Users::set_passwords = sub { push @pw, [@_]; '' };
  any '/users' => sub ($c) { EasyNAS::Controller::Users::view($c) };
  my $tu = Test::Mojo->new;
  $tu->get_ok('/signin');
  my $cmd = sub ($tool) { [grep { ($_->[1] // '') eq $tool } @SYS] };
  local %easynas::NAS_ADMIN = (alice => 1);

  # The form and the list
  $tu->get_ok('/users?action=createusermenu')->status_is(200)
     ->element_exists('form[method="post"][action="/users"] input[name="admin"][type="checkbox"]')
     ->content_like(qr/Administrator/);
  $tu->get_ok('/users')->status_is(200)
     ->element_exists('form[method="post"] input[name="action"][value="deleteuser"]', 'delete is a POST')
     ->content_like(qr{alice\s*<span class="label label-primary"[^>]*>Administrator</span>}, 'administrators are marked');
  unlike $tu->tx->res->body, qr{bob\s*<span class="label}, '...others are not';
  $tu->get_ok('/users?action=settingsmenu&username=alice')
     ->element_exists('input[name="admin"][checked]', 'settings: Administrator ticked for an administrator')
     ->element_exists('input[name="groups"][value="staff"][checked]', '...and the groups the user is in');
  $tu->get_ok('/users?action=settingsmenu&username=bob')
     ->element_exists_not('input[name="admin"][checked]')
     ->element_exists_not('input[name="groups"][value="staff"][checked]');

  # Changes only by POST: a link can't create an administrator.
  @SYS = ();
  $tu->get_ok('/users?action=createuser&name=evil&password1=x&password2=x&admin=1');
  is scalar @SYS, 0, 'GET changes nothing';
  $tu->get_ok('/users?action=deleteuser&username=bob');
  is scalar @SYS, 0, '...not even a delete';

  # The web administrator's name is no one else's.
  for my $n (qw(admin Admin)) {
    @SYS = (); @pw = ();
    $tu->post_ok('/users' => form => { action => 'createuser', name => $n, password1 => 'x', password2 => 'x' })
       ->content_like(qr/web administrator/);
    is_deeply [@SYS, @pw], [], "no NAS user named $n";
  }

  # Create an administrator
  @SYS = (); @pw = ();
  $tu->post_ok('/users' => form => { action => 'createuser', name => 'carol', desc => "Carol: IT\n",
                                     password1 => 'p w$', password2 => 'p w$', groups => ['staff', 'nosuch'], admin => 1 })
     ->content_like(qr/User created successfully/);
  is_deeply $cmd->('group')->[0], ['easynas-root', 'group', 'add-admins'],
    'the admin group is created when missing' if !getgrnam('easynas-admins');
  is_deeply $cmd->('user')->[0], ['easynas-root', 'user', 'add', 'carol', 'Carol IT', 'staff,easynas-admins'],
    'user add through the root helper: unknown groups dropped, admin group added, description cleaned';
  is_deeply \@pw, [['carol', 'p w$']], 'password set, handed over as data';

  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'createuser', name => 'dave', password1 => 'a', password2 => 'a' })
     ->content_like(qr/User created successfully/);
  is $cmd->('user')->[0][5], '', 'no groups ticked: none';
  is scalar @{$cmd->('group')}, 0, 'not an administrator: no admin group';

  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'createuser', name => 'x;reboot', password1 => 'a', password2 => 'a' })
     ->content_like(qr/A user name starts with a letter/);
  is scalar @SYS, 0, 'a bad name runs nothing';

  # Take the flag away / give it
  @SYS = (); @easynas::LOG = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'alice', desc => 'Alice', groups => ['staff'] })
     ->content_like(qr/Settings Saved/);
  is_deeply $cmd->('user')->[0], ['easynas-root', 'user', 'set', 'alice', 'Alice', 'staff'],
    'unticked: the admin group is dropped from the list';
  ok((grep { $_->[2] eq 'user alice is no longer an administrator' } @easynas::LOG), 'logged');

  @SYS = (); @easynas::LOG = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'bob', desc => 'Bob', admin => 1 });
  is $cmd->('user')->[0][5], 'easynas-admins', 'ticked: the admin group is added';
  ok((grep { $_->[2] eq 'user bob made an administrator' } @easynas::LOG), 'logged');

  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'root', admin => 1 })
     ->content_like(qr/Settings failed to be saved/);
  $tu->post_ok('/users' => form => { action => 'deleteuser', username => 'root' })
     ->content_like(qr/Failed to delete user/);
  $tu->post_ok('/users' => form => { action => 'changepassword', username => 'root', password1 => 'a', password2 => 'a' })
     ->content_like(qr/Failed to change the password/);
  is scalar @SYS, 0, 'accounts the page does not list are left alone';

  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'deleteuser', username => 'bob' })->content_like(qr/User deleted/);
  is_deeply $cmd->('user')->[0], ['easynas-root', 'user', 'delete', 'bob'], 'user delete through the root helper';

  # Signed in as alice, an administrator: her own account can't be deleted,
  # nor lose its flag -- she would be locked out.
  any '/signin-as-alice' => sub ($c) { $c->session(is_auth => 1, user => 'alice'); $c->render(text => 'ok') };
  my $ta = Test::Mojo->new;
  $ta->get_ok('/signin-as-alice');
  $ta->get_ok('/users')->status_is(200);
  my $row = sub ($who) { $ta->tx->res->dom->find('tbody tr')->first(sub { $_->find('td')->[2]->all_text =~ /^\s*\Q$who\E\b/ }) };
  ok !$row->('alice')->at('input[name="action"][value="deleteuser"]'), 'the list: no delete for the account signed in';
  ok $row->('alice')->at('i.fa-trash[title*="signed in with"]'), '...a greyed one that says why';
  ok $row->('bob')->at('input[name="action"][value="deleteuser"]'), '...others still have it';
  @SYS = (); @easynas::LOG = ();
  $ta->post_ok('/users' => form => { action => 'deleteuser', username => 'alice' })
     ->content_like(qr/delete the account you are signed in with/);
  is scalar @SYS, 0, 'deleting yourself: refused, nothing run';
  ok((grep { $_->[2] =~ /alice: not deleted, it is the one signed in/ } @easynas::LOG), '...and logged');

  $ta->get_ok('/users?action=settingsmenu&username=alice')
     ->element_exists('input[type="hidden"][name="admin"][value="1"]', 'settings: your own flag is sent as it is')
     ->element_exists('input[type="checkbox"][checked][disabled]', '...shown ticked, not to be changed')
     ->element_exists_not('input[type="checkbox"][name="admin"]')
     ->element_exists('#users-admin-self', '...saying why');
  @SYS = ();
  $ta->post_ok('/users' => form => { action => 'changesettings', username => 'alice', desc => 'Alice', groups => ['staff'] })
     ->content_like(qr/take away the Administrator rights of the account you are signed in with/);
  is scalar @SYS, 0, 'unticking your own flag: refused, nothing run';
  @SYS = ();
  $ta->post_ok('/users' => form => { action => 'changesettings', username => 'alice', desc => 'Alice A', groups => ['staff'], admin => 1 })
     ->content_like(qr/Settings Saved/);
  is $cmd->('user')->[0][4], 'Alice A', '...the rest of your own settings can change';
  $ta->get_ok('/users?action=settingsmenu&username=bob')
     ->element_exists('input[type="checkbox"][name="admin"]:not([disabled])', 'another account\'s flag can change');
}

# ===================== Domain users on the Users page =====================
{
  no warnings qw(redefine once);
  my @pw;
  local *EasyNAS::Controller::Users::set_passwords = sub { push @pw, [@_]; '' };
  my $tu = Test::Mojo->new;
  $tu->get_ok('/signin');
  my $dir = sub { [map { join ' ', @$_[1 .. $#$_] } grep { $_->[0] eq 'easynas-root' && ($_->[1] // '') eq 'directory' } @SYS] };
  my $local = sub { scalar grep { $_->[0] eq 'easynas-root' && ($_->[1] // '') eq 'user' } @SYS };
  # (the admin group is made first where this system has none: its answer comes first)
  my @admins_made = getgrnam('easynas-admins') ? () : ('');

  # Not in a domain: only local accounts
  local $easynas::JOINED = 0;
  $tu->get_ok('/users?action=createusermenu')->status_is(200)->element_exists_not('#users-add-domain');
  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => 'carol' })
     ->content_like(qr/not in a domain/);
  is scalar @SYS, 0, 'not joined: no domain user added';

  $easynas::JOINED = 1;
  $tu->get_ok('/users?action=createusermenu')->status_is(200)
     ->element_exists('#users-add-domain form[method="post"][action="/users"] input[name="action"][value="adddomainuser"]', 'joined: a domain user can be added')
     ->element_exists('#users-add-domain input[name="domain_name"][required]')
     ->element_exists('#users-add-domain input[name="admin"][type="checkbox"]', '...as an administrator too')
     ->element_exists_not('input[name="groups"][value="lab_staff"]', '...a local account picks local groups only')
     ->content_like(qr/Create a Local User/);

  # Added: by name ("LAB\carol" is carol), then made an administrator by id
  @SYS = (); @DO_OUT = (@admins_made, "id=1011451\nname=carol");
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => ' LAB\carol ', admin => 1 })
     ->content_like(qr/Domain user carol added/);
  is_deeply $dir->(), ['directory add user carol', 'directory admin 1011451 on', 'directory groups 1011451 -'],
    'added through the helper, then the flag, then the local groups ticked (none)';
  is $local->(), 0, '...no local account made';
  @SYS = (); @DO_OUT = ("id=1011452\nname=erin");
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => 'erin@lab.test' });
  is_deeply $dir->(), ['directory add user erin', 'directory groups 1011452 -'], 'erin@lab.test is erin; not an administrator, no group ticked: in none';
  @SYS = (); @DO_OUT = ("id=1011453\nname=fay");
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => 'fay', groups => ['staff', 'lab_staff', 'nosuch', 'staff'] })
     ->content_like(qr/Domain user fay added/);
  is_deeply $dir->(), ['directory add user fay', 'directory groups 1011453 staff'], '...local groups ticked: put in them (domain and unknown ones dropped)';
  for my $bad ('a b', 'x;reboot', '', '-o') {
    @SYS = ();
    $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => $bad })->content_like(qr/domain user name uses only/);
    is scalar @SYS, 0, "a bad name runs nothing: '$bad'";
  }
  @SYS = (); @RC = (3 << 8); @DO_OUT = ("easynas-root: the domain has no user zed");
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => 'zed' })->content_like(qr/The domain has no user zed/);
  @SYS = (); @RC = (5 << 8); @DO_OUT = ("easynas-root: a local user is named bob");
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => 'bob' })->content_like(qr/This NAS has its own user named bob/);
  @SYS = (); @RC = (4 << 8); @DO_OUT = ("easynas-root: carol is added already");
  $tu->post_ok('/users' => form => { action => 'adddomainuser', domain_name => 'carol' })->content_like(qr/carol is added already/);
  @RC = (); @DO_OUT = ();

  # The list: marked, and no password to change here
  $tu->get_ok('/users')->status_is(200);
  my $row = sub ($who) { $tu->tx->res->dom->find('tbody tr')->first(sub { $_->find('td')->[2]->all_text =~ /^\s*\Q$who\E\b/ }) };
  ok $row->('dave')->at('.users-kind') && $row->('dave')->at('.users-kind')->text eq 'Domain', 'a domain user is marked';
  ok !$row->('dave')->at('a[href*="passwordmenu"]'), '...no password to change';
  is $row->('gone')->at('.users-kind')->text, 'Not found in the domain', 'one the domain no longer has is marked so';
  ok !$row->('alice')->at('.users-kind'), 'a local account is not marked';
  ok $row->('alice')->at('a[href*="passwordmenu"]'), '...and has its password';

  # Settings: the Administrator flag and the local groups
  $tu->get_ok('/users?action=createusermenu')
     ->element_exists('#users-add-domain input[name="groups"][value="staff"]', 'the add form offers the local groups')
     ->element_exists('#users-add-domain input[name="groups"][value="users"][checked]', '..."users" ticked: the plain shares')
     ->element_exists_not('#users-add-domain input[name="groups"][value="staff"][checked]', '...no other')
     ->element_exists_not('#users-add-domain input[name="groups"][value="lab_staff"]', '...not the domain\'s');
  $tu->get_ok('/users?action=settingsmenu&username=dave')
     ->element_exists('#users-domain-settings')->element_exists_not('input[name="desc"]')
     ->element_exists_not('#users-domain-groups', 'no domain groups: they are not used')
     ->element_exists('#users-local-groups input[name="groups"][value="staff"][checked]', 'its local groups, ticked')
     ->element_exists_not('#users-local-groups input[name="groups"][value="users"][checked]')
     ->element_exists_not('input[name="groups"][value="lab_staff"]', 'no box for a domain group');
  $tu->get_ok('/users?action=settingsmenu&username=gone')
     ->element_exists_not('#users-local-groups', 'one the domain no longer has: no groups to change');
  @SYS = (); @easynas::LOG = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'dave', desc => 'x', groups => ['staff', 'users', 'lab_staff'], admin => 1 })
     ->content_like(qr/Settings Saved/);
  is_deeply $dir->(), ['directory admin 1011448 on', 'directory groups 1011448 staff,users'], 'the flag by id, then the local groups (no domain group)';
  is $local->(), 0, '...nothing else changed';
  ok((grep { $_->[2] eq 'domain user dave made an administrator' } @easynas::LOG), 'logged');
  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'dave' });
  is_deeply $dir->(), ['directory groups 1011448 -'], 'the flag as it was, nothing ticked: out of every local group';
  {
    local %easynas::NAS_ADMIN = (dave => 1);
    @SYS = ();
    $tu->post_ok('/users' => form => { action => 'changesettings', username => 'dave', groups => ['staff'] })->content_like(qr/Settings Saved/);
    is_deeply $dir->(), ['directory admin 1011448 off', 'directory groups 1011448 staff'], 'unticked: off';
  }
  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'gone', groups => ['staff'] });
  is_deeply $dir->(), [], 'one the domain no longer has: no groups changed';
  # A group that is no NAS group (a domain one) is dropped
  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'changesettings', username => 'bob', desc => 'Bob', groups => ['staff', 'lab_staff'] });
  is_deeply [map { [@$_] } grep { $_->[0] eq 'easynas-root' && $_->[1] eq 'user' } @SYS], [['easynas-root', 'user', 'set', 'bob', 'Bob', 'staff']],
    'a local account: a group that is no NAS group dropped from its list';

  # Its password is the domain's
  @SYS = (); @pw = ();
  $tu->post_ok('/users' => form => { action => 'changepassword', username => 'dave', password1 => 'a', password2 => 'a' })
     ->content_like(qr/password is changed in the domain/);
  is scalar(@pw) + scalar(@SYS), 0, '...nothing changed';

  # Removed: off EasyNAS only
  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'deleteuser', username => 'dave' })->content_like(qr/the domain keeps it/);
  is_deeply $dir->(), ['directory remove user 1011448'], 'removed by id';
  is $local->(), 0, '...not userdel';
  @SYS = ();
  $tu->post_ok('/users' => form => { action => 'deleteuser', username => 'gone' });
  is_deeply $dir->(), ['directory remove user 1011450'], 'one the domain no longer has can be removed too';

  # Signed in as dave: his own account stays
  any '/signin-as-dave' => sub ($c) { $c->session(is_auth => 1, user => 'dave'); $c->render(text => 'ok') };
  my $td = Test::Mojo->new;
  $td->get_ok('/signin-as-dave');
  @SYS = ();
  $td->post_ok('/users' => form => { action => 'deleteuser', username => 'dave' })->content_like(qr/signed in with/);
  is scalar @SYS, 0, 'a domain user can\'t remove himself';
  $easynas::JOINED = 0;
}

# ===================== No domain groups on the Groups page =====================
# Who may open what is the NAS's groups' to say: a domain group is never added.
{
  any '/groups' => sub ($c) { EasyNAS::Controller::Groups::view($c) };
  my $tg = Test::Mojo->new;
  $tg->get_ok('/signin');
  local $easynas::JOINED = 1;
  $tg->get_ok('/groups?action=creategroupmenu')->status_is(200)
     ->element_exists_not('#groups-add-domain', 'joined: no domain group to add')
     ->element_exists('input[name="action"][value="creategroup"]', '...a NAS group, as ever');
  @SYS = ();
  $tg->post_ok('/groups' => form => { action => 'adddomaingroup', domain_group => 'staff' })->status_is(200);
  is scalar @SYS, 0, '...and a post to add one runs nothing';
  $tg->get_ok('/groups')->status_is(200)->element_exists_not('.groups-kind', 'the groups unmarked: all the NAS\'s');
  @SYS = ();
  $tg->post_ok('/groups' => form => { action => 'deletegroup', group => 'staff' });
  is_deeply [map { join ' ', @$_[1 .. $#$_] } grep { $_->[0] eq 'easynas-root' } @SYS], ['group delete staff'], 'a group: groupdel, as before';
}

# Sign-in: only a person (a local NAS account or an added domain user) gets
# as far as the password check.
{
  local $easynas::JOINED = 1;
  is EasyNAS::Controller::Login::nas_user_ok('root', 'pw'), 0, 'sign-in: root is no person';
  is EasyNAS::Controller::Login::nas_user_ok('gone', 'pw'), 0, '...nor a domain user the domain no longer has';
  is EasyNAS::Controller::Login::nas_user_ok('mallory', 'pw'), 0, '...nor a domain account not added';
  is EasyNAS::Controller::Login::nas_user_ok('dave', ''), 0, '...no password, no sign-in';
}

# ===================== profile: change your own password =====================
{
  no warnings qw(redefine once);
  my (@set, @admin_set);
  local *EasyNAS::Controller::Users::set_passwords      = sub { push @set, [@_]; '' };
  local *EasyNAS::Controller::Users::set_admin_password = sub { push @admin_set, [@_]; '' };
  local *EasyNAS::Controller::Login::nas_user_ok = sub ($u, $p) { $p eq 'old' ? 1 : 0 };
  local *EasyNAS::Controller::Login::admin_ok    = sub ($u, $p) { $u eq 'admin' && $p eq 'adminpw' ? 1 : 0 };
  my $orig = \&Mojo::Transaction::remote_address;
  my $ip = '192.0.2.30';
  local *Mojo::Transaction::remote_address = sub { my $tx = shift; @_ ? $tx->$orig(@_) : $ip };
  any '/profile' => sub ($c) { EasyNAS::Controller::Profile::view($c) };
  get '/signin_as' => sub ($c) {
    $c->session(is_auth => 1, role => $c->param('role'), user => $c->param('user'),
                nas_admin => $c->param('nas_admin') ? 1 : undef);
    $c->render(text => 'ok');
  };
  my $change = sub ($t, %f) { $t->post_ok('/profile' => form => { action => 'changepassword', %f }) };

  # A domain user: the password is the domain's, so no form, and a POST
  # changes nothing (signed in for the file manager, or as an administrator).
  {
    local $easynas::JOINED = 1;
    for my $who (['role=user&user=dave', 'user'], ['role=admin&user=dave&nas_admin=1', 'administrator']) {
      my $td = Test::Mojo->new;
      $td->get_ok("/signin_as?$who->[0]");
      $td->get_ok('/profile')->status_is(200)
         ->element_exists('#profile-domain', "a domain $who->[1]: the profile says the password is the domain's")
         ->text_like('#profile-domain .panel-heading b', qr/^dave$/)
         ->content_like(qr/changed there/)
         ->element_exists_not('input[name="password1"]', '...no form to change it')
         ->element_exists('#two-factor button[value="twostart"]', '...two-factor sign-in is EasyNAS\'s own: they can have it');
      @set = ();
      $change->($td, current => 'old', password1 => 'new1', password2 => 'new1')
         ->content_like(qr/This is a domain account/);
      is scalar @set, 0, '...and a POST changes nothing';
    }
  }

  # A NAS user, signed in for the file manager
  my $tp = Test::Mojo->new;
  $tp->get_ok('/signin_as?role=user&user=bob');
  $tp->get_ok('/profile')->status_is(200)
     ->element_exists('nav#user-frame', 'a NAS user gets the bare frame')
     ->element_exists('form[method="post"][action="/profile"] input[name="current"][type="password"]')
     ->element_exists('input[name="password1"]')->element_exists('input[name="password2"]')
     ->content_like(qr/also your password for the file shares/);

  @set = ();
  $change->($tp, current => 'nope', password1 => 'new1', password2 => 'new1')
     ->content_like(qr/The current password is not right/);
  is scalar @set, 0, 'wrong current password: nothing changed';
  $change->($tp, current => 'old', password1 => 'new1', password2 => 'new2')
     ->content_like(qr/The new passwords don&#39;t match/);
  $change->($tp, current => 'old', password1 => '', password2 => '')
     ->content_like(qr/Enter a new password/);
  is scalar @set, 0, '...nor with a mismatch or an empty one';

  $tp->get_ok('/profile?action=changepassword&current=old&password1=x&password2=x');
  is scalar @set, 0, 'a GET changes nothing';

  @easynas::LOG = ();
  $change->($tp, current => 'old', password1 => 'n3w pw', password2 => 'n3w pw')
     ->content_like(qr/Your password has been changed\. It is your password for the file shares/);
  is_deeply \@set, [['bob', 'n3w pw']], 'system and Samba passwords set for that account';
  ok((grep { $_->[2] eq 'bob changed their own password' } @easynas::LOG), 'logged');
  $change->($tp, username => 'alice', current => 'old', password1 => 'x', password2 => 'x');
  is $set[-1][0], 'bob', 'always the signed-in account, whatever the form says';

  # The full name
  $tp->get_ok('/profile')->element_exists('#profile-details form[method="post"] input[name="full_name"]', 'their full name can be edited');
  my $name = sub ($t, %f) { @SYS = (); $t->post_ok('/profile' => form => { action => 'savename', %f }) };
  my $described = sub { [map { [@$_[1 .. $#$_]] } grep { $_->[0] eq 'easynas-root' } @SYS] };
  $name->($tp, full_name => " Jos\x{e9} P: x\n ")->content_like(qr/Your full name has been saved/)
    ->element_exists("input[name=full_name][value=\"Jos\x{e9} P x\"]", '...shown as saved');
  is_deeply $described->(), [['user', 'describe', 'bob', "Jos\xc3\xa9 P x"]], '...as text /etc/passwd can hold, in UTF-8';
  $name->($tp, username => 'alice', user => 'alice', full_name => 'B');
  is $described->()->[0][2], 'bob', '...always the signed-in account';
  $name->($tp, full_name => "\x{e9}" x 100);
  is $described->()->[0][3], "\xc3\xa9" x 64, '...128 bytes at most, never half a letter';
  @SYS = ();
  $tp->get_ok('/profile?action=savename&full_name=evil');
  is_deeply $described->(), [], 'a GET changes nothing';
  { local @main::RC = (1); $name->($tp, full_name => 'B')->content_like(qr/could not be saved/) }
  {
    local $easynas::JOINED = 1;
    my $td = Test::Mojo->new;
    $td->get_ok('/signin_as?role=user&user=dave');
    $name->($td, full_name => 'B')->content_like(qr/This is a domain account/);
    is_deeply $described->(), [], 'a domain user: their name is the domain\'s';
  }
  my $tw = Test::Mojo->new;
  $tw->get_ok('/signin_as?role=admin&user=admin');
  $tw->get_ok('/profile')->element_exists_not('#profile-details', 'the web administrator is no NAS account: no full name');
  $name->($tw, full_name => 'B')->content_like(qr/could not be saved/);
  is_deeply $described->(), [], '...nor by a POST';

  # Wrong current passwords count towards the sign-in lockout
  $ip = '192.0.2.31';
  $change->($tp, current => 'nope', password1 => 'x', password2 => 'x') for 1 .. 5;
  @set = ();
  $change->($tp, current => 'old', password1 => 'x', password2 => 'x')
     ->content_like(qr/Too many failed sign-in attempts/);
  is scalar @set, 0, 'locked out: not even the right one';
  $ip = '192.0.2.30';

  # The web administrator: admin.conf
  @set = (); @admin_set = ();
  my $ta = Test::Mojo->new;
  $ta->get_ok('/signin_as?role=admin&user=admin');
  $ta->get_ok('/profile')->element_exists_not('nav#user-frame', 'administrators get the normal layout')
     ->content_unlike(qr/file shares/);
  $change->($ta, current => 'old', password1 => 'a', password2 => 'a')->content_like(qr/not right/,
     'the admin is checked against admin.conf, not the NAS accounts');
  $change->($ta, current => 'adminpw', password1 => 'a2', password2 => 'a2')
     ->content_like(qr/Your password has been changed\. Anywhere/);
  is_deeply \@admin_set, [['a2']], 'admin.conf rewritten';
  is scalar @set, 0, '...and no system account touched';

  # A NAS account made an administrator: its own system password
  @set = (); @admin_set = ();
  my $tn = Test::Mojo->new;
  $tn->get_ok('/signin_as?role=admin&user=alice&nas_admin=1');
  $change->($tn, current => 'old', password1 => 'b', password2 => 'b');
  is_deeply \@set, [['alice', 'b']], 'a NAS administrator changes their system password';
  is scalar @admin_set, 0, '...not the admin one';
}

# ===================== a new password ends the other sessions =====================
{
  no warnings qw(redefine once);
  my ($pw, $hash) = ('pw', crypt('adminpw', '$6$testsalt$'));
  my $orig = \&Mojo::Transaction::remote_address;
  local *Mojo::Transaction::remote_address = sub { my $tx = shift; @_ ? $tx->$orig(@_) : '192.0.2.50' };
  local *EasyNAS::Controller::Login::read_admin_credential = sub { ('admin', $hash) };
  local *EasyNAS::Controller::Login::nas_user_ok = sub ($u, $p) { $p eq $pw ? 1 : 0 };
  local *EasyNAS::Controller::Users::set_admin_password = sub ($p) { $hash = crypt($p, '$6$testsalt$'); '' };
  local $EasyNAS::Controller::Login::MARKS = "$stub/marks.json";
  my $st = 0;
  local *EasyNAS::Controller::Users::root_feed = sub { $pw = $_[0] =~ s/\n//r; wantarray ? ($st ? 0 : 1, $st) : !$st };
  get '/still' => sub ($c) { $c->render(text => EasyNAS::Controller::Login::still_signed_in($c) ? 'in' : 'out') };
  get '/old-session' => sub ($c) { $c->session(is_auth => 1, role => 'user', user => $c->param('user')); delete @{$c->session}{qw(account mark)}; $c->render(text => 'ok') };
  my $in = sub ($u, $p) { my $b = Test::Mojo->new; $b->post_ok('/login' => form => { action => 'login', user => $u, pass => $p })->status_is(302); $b };
  my $is = sub ($b, $what, $why) { $b->get_ok('/still')->content_is($what, $why) };

  my ($here, $there, $alice, $admin) = ($in->('bob', 'pw'), $in->('bob', 'pw'), $in->('alice', 'pw'), $in->('admin', 'adminpw'));
  $is->($_, 'in', 'signed in') for $here, $there, $alice, $admin;
  $here->post_ok('/profile' => form => { action => 'changepassword', current => 'pw', password1 => 'new', password2 => 'new' })->content_like(qr/you are signed out/);
  $is->($here, 'in', 'a new password: where it was set goes on');
  $is->($there, 'out', '...another browser is signed out');
  $is->($_, 'in', '...nobody else') for $alice, $admin;
  $is->($in->('bob', 'new'), 'in', '...and they can sign in with the new one');
  is sprintf('%o', (stat $EasyNAS::Controller::Login::MARKS)[2] & 07777), '600', 'the file is private';

  # set by an administrator
  $admin->post_ok('/users' => form => { action => 'changepassword', username => 'bob', password1 => 'x1', password2 => 'x1' });
  $is->($here, 'out', 'an administrator sets it: signed out');
  $is->($admin, 'in', '...not the administrator');
  $st = 3; my $b = $in->('bob', 'x1');
  $admin->post_ok('/users' => form => { action => 'changepassword', username => 'bob', password1 => 'x2', password2 => 'x2' });
  $is->($b, 'out', 'only Samba\'s was not set: signed out too');
  $st = 1; $pw = 'x2'; $b = $in->('bob', 'x2');
  $admin->post_ok('/users' => form => { action => 'changepassword', username => 'bob', password1 => 'x3', password2 => 'x3' });
  $is->($b, 'in', 'it was not changed: they stay');
  $st = 0; $pw = 'x2';

  # the web administrator's, here and on the console
  my $admin2 = $in->('admin', 'adminpw');
  $admin->post_ok('/users' => form => { action => 'changepassword', username => 'admin', password1 => 'a2', password2 => 'a2' });
  $is->($admin, 'in', 'admin\'s: where it was set goes on');
  $is->($admin2, 'out', '...the other is signed out');
  $hash = crypt('a3', '$6$other$');
  $is->($admin, 'out', 'set on the console: everywhere');

  # a domain user, with the domain out of reach
  { my $d = $in->('alice', 'x2');
    local *EasyNAS::Controller::Twofactor::account = sub { undef };
    $is->($d, 'in', 'an account that can\'t be looked up now stays signed in'); }

  # a deleted account; one from before the update; a file that can't be read
  $admin = $in->('admin', 'a3'); $b = $in->('bob', 'x2');
  $admin->post_ok('/users' => form => { action => 'deleteuser', username => 'bob' })->content_like(qr/User deleted/);
  $is->($b, 'out', 'a deleted account: signed out');
  my $old = Test::Mojo->new;
  $old->get_ok('/old-session?user=alice');
  $is->($old, 'in', 'a session from before the update goes on');
  $pw = 'x4';
  $admin->post_ok('/users' => form => { action => 'changepassword', username => 'alice', password1 => 'x4', password2 => 'x4' });
  $is->($old, 'out', '...and ends like the others');
  $is->($alice, 'out', '...');
  $alice = $in->('alice', 'x4');
  put_file("$stub/marks.json", 'not json');
  $is->($alice, 'out', 'the file can\'t be read: signed out');
  $is->($in->('alice', 'x4'), 'in', '...but can sign in again');
  $is->($admin, 'in', '...and admin stays');
}

# ===================== two-factor sign-in =====================
{
  no warnings qw(redefine once);
  my $two  = sub { my $n = shift; no strict 'refs'; &{"EasyNAS::Controller::Twofactor::$n"}(@_) };
  my $code = sub ($secret, $ahead = 0) { $two->('code_at', $secret, int(time / 30) + $ahead) };
  my $hash = crypt('adminpw', '$6$testsalt$');
  local *EasyNAS::Controller::Login::read_admin_credential = sub { ('admin', $hash) };
  local *EasyNAS::Controller::Login::nas_user_ok = sub ($u, $p) { $p eq 'pw' ? 1 : 0 };
  my $orig = \&Mojo::Transaction::remote_address;
  my $ip = '192.0.2.60';
  local *Mojo::Transaction::remote_address = sub { my $tx = shift; @_ ? $tx->$orig(@_) : $ip };
  my $in    = sub ($t, $u, $p) { $t->post_ok('/login' => form => { action => 'login', user => $u, pass => $p }) };
  my $give  = sub ($t, $c, %f) { $t->post_ok('/login' => form => { action => 'code', code => $c, %f }) };
  my $do    = sub ($t, $what, %f) { $t->post_ok('/profile' => form => { action => "two$what", %f }) };
  my $nobody = sub ($t, $why) { $t->get_ok('/whoami')->json_is('/role' => undef, $why)->json_is('/user' => undef) };

  get '/logout' => sub ($c) { EasyNAS::Controller::Login::logout($c) };

  # Nobody has to: the password is enough until someone turns it on.
  my $t = Test::Mojo->new;
  $in->($t, 'bob', 'pw')->status_is(302)->header_is(Location => '/profile', 'off: the password is enough');
  $t->get_ok('/profile')->element_exists('#two-factor button[value="twostart"]', 'the profile offers it')
    ->element_exists_not('#two-factor .label-success', '...as off')->content_unlike(qr/two-setup/);

  # On: the password, the key, a code
  $do->($t, 'start', current => 'nope')->content_like(qr/The current password is not right/)->element_exists_not('#two-setup', 'not without the password');
  $t->get_ok('/profile?action=twostart&current=pw')->element_exists_not('#two-setup', 'nor by a GET');
  $do->($t, 'start', current => 'pw')->element_exists('#two-setup', 'the key to put in the app');
  my $secret = $t->tx->res->dom->at('#two-key')->text =~ s/\s//gr;
  is $two->('on', 'bob'), 0, 'not on before the app has it';
  $do->($t, 'confirm', code => '000000')->content_like(qr/That code is not right/)->element_exists('#two-setup', 'a wrong code: try again');
  is $t->tx->res->dom->at('#two-key')->text =~ s/\s//gr, $secret, '...with the same key';
  @easynas::LOG = ();
  $do->($t, 'confirm', code => $code->($secret))->content_like(qr/Two-factor sign-in is on/)->element_exists('#two-codes pre', 'on, with the recovery codes');
  my @codes = split /\s+/, $t->tx->res->dom->at('#two-codes pre')->text;
  is scalar @codes, 10, '...ten';
  ok((grep { $_->[2] eq 'bob turned two-factor sign-in on' } @easynas::LOG), 'logged');
  $t->get_ok('/profile')->element_exists('#two-factor .label-success')->content_unlike(qr/\Q$codes[0]\E/, '...the codes only once')->content_unlike(qr/\Q$secret\E/);
  $do->($t, 'start', current => 'pw')->element_exists_not('#two-setup', 'no second key while it is on');

  # Signing in takes both
  $t = Test::Mojo->new;
  $in->($t, 'bob', 'nope')->content_like(qr/Wrong user name or password/)->element_exists_not('#code-form', 'a wrong password: no word about the code');
  $in->($t, 'bob', 'pw')->status_is(200)->element_exists('#code-form input[name="code"]', 'the password alone: the code is asked for');
  $nobody->($t, 'nobody is signed in yet');
  $t->get_ok('/login')->element_exists('#code-form', 'a reload asks again');
  $give->($t, '000000')->content_like(qr/That code is not right/)->element_exists('#code-form');
  $nobody->($t, '...nor after a wrong code');
  $give->($t, $codes[0])->status_is(302)->header_is(Location => '/profile', 'a recovery code lets them in');
  $t->get_ok('/whoami')->json_is('/role' => 'user')->json_is('/user' => 'bob');
  ok((grep { $_->[2] eq 'bob used a recovery code; 9 left' } @easynas::LOG), 'logged, with how many are left');
  $t = Test::Mojo->new;
  $give->($t, $codes[1])->content_like(qr/That took too long/, 'a code without the password first');
  $nobody->($t, '...signs nobody in');
  $in->($t, 'bob', 'pw');
  $t->post_ok('/login' => form => { action => 'startover' })->element_exists_not('#code-form')->element_exists('input[name="pass"]', 'another account instead');

  # An administrator's account, and the web administrator
  $t = Test::Mojo->new;
  { local %easynas::NAS_ADMIN = (bob => 1);
    $in->($t, 'bob', 'pw');
    $nobody->($t, 'an administrator too');
    $give->($t, $codes[1])->header_is(Location => '/');
    $t->get_ok('/whoami')->json_is('/nas_admin' => 1); }
  $t = Test::Mojo->new;
  $in->($t, 'admin', 'adminpw')->header_is(Location => '/', 'admin has not turned it on: the password is enough');

  # A trusted browser
  $t = Test::Mojo->new;
  $in->($t, 'bob', 'pw');
  $give->($t, $codes[2], trust => 1);
  $t->get_ok('/logout');
  $nobody->($t, 'signed out');
  $in->($t, 'bob', 'pw')->status_is(302, 'a trusted browser: just the password');
  $t->get_ok('/logout');
  $nobody->($t, 'signed out');
  $in->($t, 'bob', 'nope')->content_like(qr/Wrong user name/, '...but the password it takes');
  my $o = Test::Mojo->new;
  $o->get_ok('/signin_as?role=user&user=bob');
  $do->($o, 'forget', current => 'pw')->content_like(qr/No browser is trusted any more/);
  $in->($t, 'bob', 'pw')->element_exists('#code-form', '...until it is forgotten');

  # Wrong codes lock, from any address, and the password doesn't clear them
  $ip = "192.0.2.$_", $give->($t, '000000') for 61 .. 65;
  $ip = '192.0.2.70';
  $give->($t, $codes[3])->content_like(qr/Too many failed sign-in attempts/, 'five wrong codes: locked, from another address too');
  $nobody->($t, '...even with a right one');
  EasyNAS::Controller::Login::clear_failures('anywhere, with codes for uid:1001');
  $give->($t, $codes[3])->status_is(302, 'later it works again');

  # Off again
  $do->($o, 'codes', current => 'pw')->element_exists('#two-codes pre', 'new recovery codes');
  $do->($o, 'off', current => 'nope')->content_like(qr/not right/);
  is $two->('on', 'bob'), 1, 'off takes the password';
  $do->($o, 'off', current => 'pw')->content_like(qr/Two-factor sign-in is off/);
  is $two->('on', 'bob'), 0, 'off';

  # The Users page: for someone who lost their phone
  my $on = sub ($u) { my $s = $two->('start', $u); $two->('confirm', $u, $code->($s)) };
  my $a = Test::Mojo->new;
  $a->get_ok('/signin_as?role=admin&user=admin');
  $a->get_ok('/users?action=settingsmenu&username=bob')->element_exists_not('#users-two-factor', 'nothing about it for a user without it');
  $on->('bob');
  $a->get_ok('/users?action=settingsmenu&username=bob')->element_exists('#users-two-factor', 'an administrator can turn it off');
  $a->get_ok('/users?action=twofactoroff&username=bob');
  is $two->('on', 'bob'), 1, 'a GET changes nothing';
  $a->post_ok('/users' => form => { action => 'twofactoroff', username => 'bob' })->content_like(qr/Two-factor sign-in is off for bob/);
  is $two->('on', 'bob'), 0, 'off';

  # A deleted user's goes too, but not when deleting fails
  $on->('bob');
  { local @main::RC = (1); $a->post_ok('/users' => form => { action => 'deleteuser', username => 'bob' }) }
  is $two->('on', 'bob'), 1, 'not deleted: still on';
  $a->post_ok('/users' => form => { action => 'deleteuser', username => 'bob' })->content_like(qr/User deleted/);
  is $two->('on', 'bob'), 0, 'deleted: a later user with the same number starts without';

  # A file that can't be read lets nobody in
  put_file($EasyNAS::Controller::Twofactor::FILE, 'broken{');
  $t = Test::Mojo->new;
  $in->($t, 'bob', 'pw')->content_like(qr/could not be read/);
  $nobody->($t, 'settings that can\'t be read are not "off"');
  unlink $EasyNAS::Controller::Twofactor::FILE;
}

# ===================== the router's re-check =====================
# The real app: a NAS administrator's session ends once the flag is gone.
{
  unshift @INC, "$root/lib";
  require EasyNAS;
  # Mojolicious loads every file under EasyNAS/Controller at start; here that
  # would load the real helper module over its stand-in.
  { no warnings 'once'; *EasyNAS::warmup = sub {}; }
  # One add-on page, standing in for every admin page; it records what reached it.
  no warnings 'once';
  local %easynas::ADDONS = (nfs => { program => 'nfs' }, user_profile => { program => 'profile', access => 'all' });
  eval q{ package EasyNAS::Controller::Profile; no warnings 'redefine';
          sub view { shift->render(text => 'profile page') } 1 } or die $@;
  eval q{ package EasyNAS::Controller::Nfs; use Mojo::Base 'Mojolicious::Controller';
          sub view { my $c = shift; push @main::seen, [$c->req->method, $c->param('action') // '']; $c->render(text => 'nfs page') } 1 }
    or die $@;
  # A stand-in for the page behind the gate, so the real one isn't loaded.
  eval q{ package EasyNAS::Controller::Dashboard; use Mojo::Base 'Mojolicious::Controller';
          sub view { shift->render(text => 'dashboard') } 1 } or die $@;
  my $ta = Test::Mojo->new('EasyNAS');
  $ta->app->log->level('fatal');
  $ta->app->routes->get('/t_signin_user/:user' => sub ($c) {
    $c->session(is_auth => 1, role => 'user', nas_admin => undef, user => $c->param('user'));
    delete @{$c->session}{qw(account mark)};     # (as signing in would)
    $c->render(text => 'ok');
  });
  $ta->app->routes->get('/t_signin/:user' => sub ($c) {
    $c->session(is_auth => 1, role => 'admin', nas_admin => 1, user => $c->param('user'));
    $c->render(text => 'ok');
  });
  local %easynas::NAS_ADMIN = (alice => 1);
  $ta->get_ok('/t_signin/alice');
  $ta->get_ok('/')->status_is(200)->content_is('dashboard', 'still an administrator: let through');
  delete $easynas::NAS_ADMIN{alice};
  @easynas::LOG = ();
  $ta->get_ok('/')->status_is(302)->header_like(Location => qr{/login$}, 'flag taken away: sent to sign in');
  ok((grep { $_->[2] eq 'signed alice out: no longer an administrator' } @easynas::LOG), 'logged');
  $easynas::NAS_ADMIN{alice} = 1;
  $ta->get_ok('/')->status_is(302, '...and the session is over, even if the flag comes back');

  # ---- changes by POST only
  $ta->get_ok('/t_signin/alice');
  @main::seen = (); @easynas::LOG = ();
  $ta->get_ok('/nfs?action=delete&share=pool/vol')->status_is(302)
     ->header_like(Location => qr{/nfs$}, 'a GET asking for a change: sent back to the bare page');
  is_deeply \@main::seen, [], '...and the page never ran';
  ok((grep { $_->[1] eq 'WARNING' && $_->[2] =~ m{refused a GET of /nfs asking for action "delete"} } @easynas::LOG), 'logged');
  $ta->get_ok('/?action=reboot')->status_is(302, 'same for the dashboard');
  $ta->get_ok('/firmware')->status_is(302)->header_like(Location => qr{/addons$}, 'the old Firmware page leads to Add-ons');
  $ta->get_ok('/volume')->status_is(302)->header_like(Location => qr{/folders$}, 'the old Volumes page: every one is a shared folder');
  $ta->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(302)
     ->header_like(Location => qr{/folders\?action=foldermenu&fs=pool&vol=data$}, '...a volume\'s settings: its page there');
  $ta->get_ok('/volume?action=createvolmenu')->header_like(Location => qr{/folders\?action=newmenu$}, '...a new one');
  $ta->get_ok('/volume?fs=a%26b&vol=%0Ax')->status_is(302)->header_like(Location => qr{fs=a%26b&vol=%0Ax$}, '...whatever is asked stays one value');
  @easynas::LOG = ();
  $ta->get_ok('/nfs?action=x%22%0A%3Cb%3E');
  like $easynas::LOG[0][2], qr/action "x\?\?\?b\?"/, 'the logged action is made harmless';

  @main::seen = ();
  $ta->get_ok('/nfs')->status_is(200)->content_is('nfs page');
  $ta->get_ok('/nfs?action=createmenu')->status_is(200, 'a "...menu" action is a GET');
  $ta->get_ok('/?action=progress')->status_is(200, 'so are the polled read-only ones');
  $ta->post_ok('/nfs' => form => { action => 'delete', share => 'pool/vol' })->status_is(200);
  $ta->post_ok('/nfs?action=delete')->status_is(200, 'a POST may carry the action in its URL');
  is_deeply \@main::seen, [['GET', ''], ['GET', 'createmenu'], ['POST', 'delete'], ['POST', 'delete']],
    'what reached the page';

  # <access>all</access>: every signed-in account reaches it, a NAS user too
  $ta->get_ok('/t_signin_user/bob');
  $ta->get_ok('/profile')->status_is(200)->content_is('profile page', 'a NAS user reaches an "all" page');
  $ta->get_ok("/$_")->status_is(302)->header_like(Location => qr{/profile$}, "...but not an administrator's page (/$_): back to their profile") for '', 'nfs';
  @main::seen = ();
  $ta->post_ok('/nfs' => form => { action => 'delete' })->status_is(302);
  is_deeply \@main::seen, [], '...nor change anything there';

  ok EasyNAS::view_action($_), "view action: $_" for qw(createmenu settingsmenu stats status progress display);
  ok !EasyNAS::view_action($_), "a change: $_" for qw(delete reboot nfson update refresh terminal menus);
}

done_testing;
