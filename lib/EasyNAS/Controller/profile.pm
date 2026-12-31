package EasyNAS::Controller::Profile;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;
use Mojo::Util qw(encode);

# The signed-in account's own page: its full name, its password and its
# two-factor sign-in. Open to
# every signed-in account (<access>all</access>): the web administrator, a NAS
# account made an administrator, and a NAS user, who lands here when there is
# no file manager -- see login.pm's user_home.
#
# The password is checked and set the same way sign-in checks it and the
# Users page sets it: admin.conf for the web administrator, the system and
# Samba passwords for a NAS account. Wrong current passwords count towards
# the sign-in lockout of the client's address, so this page can't be used to
# guess one either.

my $addon = get_addon_info("user_profile");
my %TEXT  = get_lang_text($addon->{'name'});

sub view ($self) {
  my $user     = $self->session('user') // '';
  my $is_admin = ($self->session('role') // 'admin') eq 'admin';
  # The web administrator: an admin session that isn't a NAS account's.
  my $web_admin = ($is_admin && !$self->session('nas_admin')) ? 1 : 0;
  # An added domain user: its password is the domain's, changed there (as
  # on Windows, Ctrl+Alt+Del), never here.
  my $uid = $web_admin ? undef : person_uid($user);
  my $domain = (defined $uid && $uid >= 1000000) ? 1 : 0;
  my ($result, $msg) = ('', '');
  # The full name: the description on the Users page. A domain user's is the
  # domain's too, and the web administrator is no NAS account and has none.
  my $full = defined $uid ? (getpwuid($uid))[6] // '' : '';
  utf8::decode($full);

  # Changes by POST only: the session cookie is SameSite=Lax, which another
  # site can't make a browser send with a POST.
  if ($self->req->method eq 'POST' && ($self->param('action') // '') eq 'changepassword') {
    ($result, $msg) = $domain ? ('fail', $TEXT{'profile_domain'}) : change_password($self, $user, $web_admin);
  }
  elsif ($self->req->method eq 'POST' && ($self->param('action') // '') eq 'savename') {
    ($result, $msg, my $now) = $domain        ? ('fail', $TEXT{'profile_domain'})
                             : !defined $uid ? ('fail', $TEXT{'profile_name_failed'})
                             : save_name($self, $user);
    $full = $now if defined $now;
  }

  # Two-factor sign-in (twofactor.pm), for every kind of account.
  my ($two_secret, @two_codes);
  if ($self->req->method eq 'POST' && ($self->param('action') // '') =~ /\Atwo(start|confirm|cancel|off|codes|forget)\z/) {
    ($result, $msg, my $codes) = two_factor($self, $user, $web_admin, $1);
    @two_codes  = @{$codes || []};
    $two_secret = EasyNAS::Controller::Twofactor::starting($user) if $1 eq 'start' || $1 eq 'confirm';
  }
  my $two = EasyNAS::Controller::Twofactor::on($user);

  $self->stash(addon     => $addon,
               TEXT      => \%TEXT,
               username  => $user,
               is_admin  => $is_admin ? 1 : 0,
               web_admin => $web_admin,
               domain    => $domain,
               full_name => $full,
               has_name  => (defined $uid && !$domain) ? 1 : 0,
               two       => $two,
               two_left  => $two ? EasyNAS::Controller::Twofactor::codes_left($user) : 0,
               two_codes => \@two_codes,
               two_secret => $two_secret,
               two_qr    => defined $two_secret ? EasyNAS::Controller::Twofactor::qr(EasyNAS::Controller::Twofactor::uri($user, $two_secret)) : '',
               home      => ($is_admin ? '/' : EasyNAS::Controller::Login::user_home()),
               result    => $result,
               msg       => $msg);
  $self->render(template => 'easynas/profile');
}

# The full name on the form. ('success'|'fail', message, the name as saved)
sub save_name ($self, $user) {
  # What /etc/passwd can hold: no ":" nor control characters, 128 bytes.
  (my $name = $self->param('full_name') // '') =~ s/[:\x00-\x1f\x7f]//g;
  $name =~ s/^\s+|\s+$//g;
  chop $name while length(encode('UTF-8', $name)) > 128;
  my ($ok, $out) = root_do('user', 'describe', $user, encode('UTF-8', $name));
  if (!$ok) {
    write_log("profile", "ERROR", "the full name of $user was not saved: $out");
    return ('fail', $TEXT{'profile_name_failed'});
  }
  write_log("profile", "INFO", "$user changed their own full name");
  return ('success', $TEXT{'profile_name_saved'}, $name);
}

# undef when $current is $user's password, else what to tell them. Wrong ones
# count towards the sign-in lockout.
sub wrong_password ($self, $user, $web_admin, $current) {
  my $ip = $self->tx->remote_address // '?';
  if (my $left = EasyNAS::Controller::Login::locked_for($ip)) {
    return sprintf($TEXT{'login_locked'}, int(($left + 59) / 60));
  }
  if ($web_admin ? EasyNAS::Controller::Login::admin_ok($user, $current)
                 : EasyNAS::Controller::Login::nas_user_ok($user, $current)) {
    EasyNAS::Controller::Login::clear_failures($ip, $user);
    return undef;
  }
  EasyNAS::Controller::Login::note_failure($ip, $user);
  return $TEXT{'profile_wrong_current'};
}

# Two-factor sign-in: ('success'|'fail'|'', message, [recovery codes to show])
sub two_factor ($self, $user, $web_admin, $what) {
  if ($what eq 'cancel') {
    EasyNAS::Controller::Twofactor::cancel($user);
    return ('', '');
  }
  if ($what eq 'confirm') {
    return ('fail', $TEXT{'two_late'}) unless defined EasyNAS::Controller::Twofactor::starting($user);
    my @codes = EasyNAS::Controller::Twofactor::confirm($user, $self->param('code'));
    return ('fail', $TEXT{'two_wrong_code'}) unless @codes;
    return ('fail', $TEXT{'two_failed'})     unless defined $codes[0];
    write_log("profile", "INFO", "$user turned two-factor sign-in on");
    return ('success', $TEXT{'two_now_on'}, \@codes);
  }

  # The rest takes the password: an open browser is not enough.
  if (my $wrong = wrong_password($self, $user, $web_admin, $self->param('current') // '')) {
    return ('fail', $wrong);
  }
  if ($what eq 'start') {
    my $on = EasyNAS::Controller::Twofactor::on($user);
    return ('fail', $TEXT{'two_failed'}) if !defined $on || $on;
    EasyNAS::Controller::Twofactor::start($user);
    return ('', '');
  }
  if ($what eq 'codes') {
    my @codes = EasyNAS::Controller::Twofactor::new_codes($user);
    return ('fail', $TEXT{'two_failed'}) unless @codes;
    write_log("profile", "INFO", "$user made new recovery codes");
    return ('success', $TEXT{'two_new_codes_made'}, \@codes);
  }
  if ($what eq 'forget') {
    return ('fail', $TEXT{'two_failed'}) unless EasyNAS::Controller::Twofactor::forget_browsers($user);
    write_log("profile", "INFO", "$user made EasyNAS forget their trusted browsers");
    return ('success', $TEXT{'two_forgotten'});
  }
  return ('fail', $TEXT{'two_failed'}) unless EasyNAS::Controller::Twofactor::off($user);
  write_log("profile", "WARNING", "$user turned two-factor sign-in off");
  return ('success', $TEXT{'two_now_off'});
}

# ('success'|'fail', message)
sub change_password ($self, $user, $web_admin) {
  my $current = $self->param('current')   // '';
  my $new     = $self->param('password1') // '';
  my $again   = $self->param('password2') // '';
  return ('fail', $TEXT{'profile_empty'}    || 'Enter a new password.') if $new eq '';
  return ('fail', $TEXT{'profile_mismatch'} || "The new passwords don't match.") if $new ne $again;

  if (my $wrong = wrong_password($self, $user, $web_admin, $current)) { return ('fail', $wrong) }

  my $err = $web_admin ? EasyNAS::Controller::Users::set_admin_password($new)
                       : EasyNAS::Controller::Users::set_passwords($user, $new);
  EasyNAS::Controller::Login::keep_session($self, $user);     # the others end
  return ('fail', $TEXT{'profile_failed'} || 'The password could not be changed.') if $err;

  write_log("profile", "INFO", "$user changed their own password");
  return ('success', $web_admin
    ? ($TEXT{'profile_changed'} || 'Your password has been changed.')
    : ($TEXT{'profile_changed_shares'} || 'Your password has been changed. It is your password for the file shares (Samba, SSH, FTP) too.'));
}

1;
