package EasyNAS::Controller::Login;
use lib "/easynas/lib/EasyNAS/Controller";
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;
use Digest::SHA qw(sha256_hex);
use JSON::PP ();
use Mojo::Util qw(encode);

my $msg;
my $result;
my %TEXT=get_lang_text('login');

# The web administrator is authenticated against a single hashed credential in
# the config layer -- NOT a local system account. See docs/identity-design.md.
my $admin_conf = "/etc/easynas/admin.conf";

# Sign-in throttling, per client address. The $FREE_TRIES-th wrong password in
# a row locks the address out for a minute, and each further one doubles that,
# up to $MAX_LOCK. An address left quiet for $WINDOW (counted from the end of
# any lockout) starts afresh, and a successful sign-in clears it. That leaves
# a guesser a handful of tries per quarter hour instead of thousands a minute,
# while a user who mistypes a few times is never stopped. Per address rather than per
# account, so nobody can lock the administrator out by failing as "admin".
# Kept in memory: the app is a single process, and a restart forgetting the
# counts costs a guesser more time than it saves.
my %throttle;                   # address -> { fails, last, until, by => { account -> fails } }
my $FREE_TRIES = 5;
my $WINDOW     = 15 * 60;
my $MAX_LOCK   = 15 * 60;

# How long after the password the code (two-factor sign-in) can be typed.
my $CODE_SECS  = 5 * 60;

sub view ($self) {
   
    if ($self->session('is_auth')) {
        $self->redirect_to('/');
    }

    my $action = $self->param('action');
    $msg="";
    $result="";

#-------- Login ---------
    if (defined $action && $action eq "login") {
	login($self);
    }

#-------- The code, after the password (twofactor.pm) ---------
    if (defined $action && $action eq "code" && $self->req->method eq 'POST') {
	login_code($self);
    }
    if (defined $action && $action eq "startover" && $self->req->method eq 'POST') {
	delete $self->session->{two_user};
    }

#-------- Logout --------     
    if (defined $action && $action eq "logout") {
	logout($self);
    }

#-------- Menu ----------    
    $self->stash(result => $result,
                 msg => $msg,
		 username => '',
                 title => 'EasyNAS',
		 TEXT => \%TEXT,
                 ask_code => defined waiting_for_code($self) ? 1 : 0,
                 url => '/login');
    $self->render(template => 'easynas/login');
    
}


sub login ($self) {
  my $user = $self->param('user') // '';
  my $pass = $self->param('pass') // '';
  my $ip   = $self->tx->remote_address // '?';

  # Locked out: refuse without looking at the password, so a guess made
  # during the lockout tells nothing even when it is right.
  if (my $left = locked_for($ip)) {
    $result="failed";
    my $min = int(($left + 59) / 60);
    $msg = sprintf($TEXT{'login_locked'} // "Too many failed sign-in attempts. Try again in %d minute(s).", $min);
    return;
  }

  # admin.conf holds one line, "<user>:<$6$ crypt hash>". Absent until the
  # first-boot console prompt seeds it.
  my ($auth_user, $stored) = read_admin_credential();
  if (!defined $stored || $stored eq '') {
    $result="failed";
    $msg=$TEXT{'login_no_admin'} // "The administrator account is not set up yet. Finish the first-boot setup on the console.";
    return;
  }

  if ( !admin_ok($user, $pass) && !($user ne $auth_user && nas_user_ok($user, $pass)) ) {
    $result="failed";
    $msg=$TEXT{'login_bad'} // "Wrong user name or password";
    note_failure($ip, $user);
    return;
  }

  # The password is right. With two-factor sign-in on, that is only the first
  # half: nothing is signed in yet, and the failures of this address stay
  # counted, or whoever knows the password could clear them between guesses.
  my $two = EasyNAS::Controller::Twofactor::on($user);
  if (!defined $two) {
    write_log("login","ERROR","$user not signed in: the two-factor settings could not be read");
    $result="failed";
    $msg=$TEXT{'login_code_unreadable'};
    return;
  }
  if ($two && !EasyNAS::Controller::Twofactor::trusted($self, $user)) {
    $self->session(two_user => $user, two_at => time);
    return;
  }
  sign_in($self, $user);
  return;
}

# The account whose password was right and whose code is still to come, or
# undef when there is none, or it was too long ago.
sub waiting_for_code ($self) {
  my $user = $self->session('two_user') // return undef;
  return time - ($self->session('two_at') // 0) < $CODE_SECS ? $user : undef;
}

# The second half: the code from the app, or a recovery code. A wrong one
# counts like a wrong password for the address, and for the account from any
# address: only who knows its password gets here, so no stranger can lock it.
sub login_code ($self) {
  my $user = waiting_for_code($self);
  if (!defined $user) {
    $result="failed";
    $msg=$TEXT{'login_code_late'};
    return;
  }
  my $ip    = $self->tx->remote_address // '?';
  my $codes = "anywhere, with codes for ".(EasyNAS::Controller::Twofactor::account($user) // '?');
  if (my $left = locked_for($ip) || locked_for($codes)) {
    $result="failed";
    $msg = sprintf($TEXT{'login_locked'}, int(($left + 59) / 60));
    return;
  }
  my $how = EasyNAS::Controller::Twofactor::check($user, $self->param('code'));
  if (!$how) {
    note_failure($_, $user) for $ip, $codes;
    $result="failed";
    $msg=$TEXT{'login_code_bad'};
    return;
  }
  clear_failures($codes);
  if ($how eq 'recovery') {
    write_log("login","WARNING","$user used a recovery code; ".EasyNAS::Controller::Twofactor::codes_left($user)." left");
  }
  EasyNAS::Controller::Twofactor::trust($self, $user) if $self->param('trust');
  sign_in($self, $user);
  return;
}

# $user is who they say: start their session.
sub sign_in ($self, $user) {
  $result="success";
  delete @{$self->session}{qw(two_user two_at)};
  $self->session(is_auth => 1);
  $self->session(user => $user);
  mark_session($self);
  clear_failures($self->tx->remote_address // '?', $user);
  if ($user eq (admin_name() // '')) {
    $self->session(role => 'admin');
    # A new appliance: start with the setup wizard.
    $self->redirect_to(setup_needed() ? '/wizard' : '/');
  }
  # Not the administrator: a NAS account. One made an administrator on the
  # Users page gets the same session as admin, marked nas_admin so the router
  # re-checks the flag on every request (see EasyNAS.pm). Any other gets role
  # "user", which the router confines to the pages open to them: the file
  # manager, when it is installed, and their own profile.
  elsif (is_nas_admin($user)) {
    $self->session(role => 'admin', nas_admin => 1);
    write_log("login","INFO","NAS user $user signed in as an administrator");
    $self->redirect_to(setup_needed() ? '/wizard' : '/');
  }
  else {
    $self->session(role => 'user');
    write_log("login","INFO","NAS user $user signed in");
    $self->redirect_to(user_home());
  }
  return;
}

# ---- which sessions still count ----
# A session has the mark its account had when it signed in. A new password
# gives the account another mark, so every session from before it ends on its
# next request, whoever has it. The web administrator's is made from the hash
# in admin.conf (the console sets that too); a NAS account's is a random word in
# $MARKS, { "uid:<n>": "<mark>" }, with none until the password is first set.
our $MARKS = '/etc/easynas/sessions.json';   # tests point it elsewhere

sub marks {
  return {} unless -e $MARKS;
  open(my $fh, '<', $MARKS) or return undef;
  local $/;
  my $all = eval { JSON::PP->new->utf8->decode(scalar <$fh>) };
  return ref $all eq 'HASH' ? $all : undef;
}

# The mark of the account $id ("admin", "uid:<n>": see twofactor.pm) now.
sub mark ($id) {
  return substr(sha256_hex('session ' . ((read_admin_credential())[1] // '')), 0, 32) if $id eq 'admin';
  my $all = marks() // return 'unreadable';     # (what signed in before it was, ends)
  return $all->{$id} // '';
}

# Give this session the mark of its account. The account's number is kept with
# it: a domain user's can't be looked up while the domain can't be reached.
sub mark_session ($self) {
  my $id = EasyNAS::Controller::Twofactor::account($self->session('user'));
  $self->session(account => $id, mark => defined $id ? mark($id) : undef);
}

# End the sessions of the account $id ("uid:<n>", see twofactor.pm).
sub end_sessions ($id) {
  return 1 if !defined $id || $id eq 'admin';
  my $all = marks() // {};
  $all->{$id} = unpack 'H*', EasyNAS::Controller::Twofactor::random_bytes(16);
  my $tmp = "$MARKS.new.$$";
  my $old = umask 0077;
  my $ok = open(my $out, '>', $tmp);
  umask $old;
  if ($ok) {
    $ok = print $out JSON::PP->new->utf8->canonical->pretty->encode($all);
    $ok = close($out) && $ok;
    $ok &&= rename $tmp, $MARKS;
  }
  unless ($ok) { unlink $tmp; write_log("login","ERROR","the sessions of $id were not ended: $MARKS could not be written: $!"); return 0 }
  return 1;
}

# $user has a new password: the session that set it goes on, if it is theirs.
sub keep_session ($self, $user) {
  mark_session($self) if defined $user && $user eq ($self->session('user') // '');
}

# 1 while the session is one its account still has.
sub still_signed_in ($self) {
  my ($id, $mark) = ($self->session('account'), $self->session('mark'));
  # One from before 2.4.4 has none. It gets it now, so that an update doesn't
  # sign out who started it.
  if (!defined $id || !defined $mark) { mark_session($self); return 1 }
  return ct_eq(mark($id), $mark) ? 1 : 0;
}

# Seconds $ip is still locked out for; 0 when it may try.
sub locked_for ($ip, $now = time) {
  my $t = $throttle{$ip} or return 0;
  my $left = ($t->{until} // 0) - $now;
  return $left > 0 ? $left : 0;
}

# Count a wrong password from $ip, and lock it out once it is past its free
# tries. $user is only for the log line.
sub note_failure ($ip, $user, $now = time) {
  if (keys %throttle > 10000) {          # bound the memory a scan could use
    delete @throttle{ grep { $now - ($throttle{$_}{until} // $throttle{$_}{last}) > $WINDOW
                                && $now - $throttle{$_}{last} > $WINDOW } keys %throttle };
  }
  my $t = $throttle{$ip};
  my $quiet_since = $t ? (($t->{until} // 0) > $t->{last} ? $t->{until} : $t->{last}) : 0;
  $t = $throttle{$ip} = { fails => 0 } if !$t || $now - $quiet_since > $WINDOW;
  $t->{fails}++;
  $t->{by}{substr($user // '', 0, 64)}++;
  $t->{last} = $now;
  return if $t->{fails} < $FREE_TRIES;
  my $lock = 60 * 2 ** ($t->{fails} - $FREE_TRIES);
  $lock = $MAX_LOCK if $lock > $MAX_LOCK;
  $t->{until} = $now + $lock;
  (my $who = substr($user // '', 0, 32)) =~ s/[^A-Za-z0-9_.\@-]/?/g;
  write_log("login", "WARNING", "$t->{fails} failed sign-ins from $ip (last as \"$who\"); locked out for $lock seconds");
}

# $user signed in from $ip: their own wrong passwords no longer count. Those for
# other accounts do, or anyone with an account here could guess another's
# password, signing in to their own between the tries. Without $user: all.
sub clear_failures ($ip, $user = undef) {
  my $t = $throttle{$ip} or return;
  $t->{fails} -= delete $t->{by}{substr($user, 0, 64)} // 0 if defined $user;
  delete $throttle{$ip} if !defined $user || $t->{fails} <= 0;
}

# The page a NAS user lands on: the first enabled addon that declares
# <access>user</access> (the file manager), else their profile.
sub user_home {
  my %addons = get_addons();
  foreach my $name (sort keys %addons) {
    next unless ($addons{$name}{access} // '') eq 'user';
    next if ($addons{$name}{enable} // '') eq 'false';
    return '/'.$addons{$name}{program};
  }
  return '/profile';
}

# Check a NAS account's password against its /etc/shadow hash, the same way
# the admin's is checked against admin.conf. Only ordinary accounts -- the uid
# range the Users page manages -- and only ones with a real password: a locked
# ("!", "*") or empty entry never matches.
sub nas_user_ok ($user, $pass) {
  return 0 unless defined $pass && $pass ne '';
  # A local NAS account or an added domain user (whose password the domain
  # controller checks, through the helper).
  return 0 unless defined person_uid($user);
  return 0 if $pass =~ /[\x00\r\n]/;
  # The root helper checks it against /etc/shadow (the hash never comes here):
  # the password on stdin, never on a command line.
  for my $p (pass_bytes($pass)) {
    open(my $h, '|-', '/usr/bin/sudo', '-n', '/easynas/startup/easynas-root', 'auth', $user) or return 0;
    print $h "$p\n";
    close($h);
    return 1 if $? == 0;
  }
  return 0;
}

# A password as the bytes that are checked: UTF-8, as everything else on the NAS
# writes it. Before 2.4.4 one with letters like \x{e9}, but none beyond Latin-1, was
# set as Latin-1: that still signs in here, until it is changed.
sub pass_bytes ($pass) {
  my @p = (encode('UTF-8', $pass));
  push @p, encode('ISO-8859-1', $pass) if $pass =~ /[^\x00-\x7f]/ && $pass !~ /[^\x00-\xff]/;
  return @p;
}

# 1 when $user/$pass are the web administrator's (admin.conf). crypt() with
# the stored hash as salt re-derives it from the entered password; compare in
# constant time so a wrong guess leaks no timing.
sub admin_ok ($user, $pass) {
  my ($auth_user, $stored) = read_admin_credential();
  return 0 unless defined $stored && $stored ne '' && defined $user && defined $pass;
  return 0 unless $user eq $auth_user;
  for my $p (pass_bytes($pass)) {
    my $hash = crypt($p, $stored);
    return 1 if defined $hash && ct_eq($hash, $stored);
  }
  return 0;
}

# The web administrator's account name ("admin"), or undef before first boot.
sub admin_name { my ($u) = read_admin_credential(); return $u; }

# Read "<user>:<hash>" from admin.conf; returns (undef,undef) if unreadable.
sub read_admin_credential {
  open(my $fh, '<', $admin_conf) or return (undef, undef);
  my $line = <$fh>;
  close($fh);
  return (undef, undef) unless defined $line;
  chomp $line;
  my ($u, $h) = split(/:/, $line, 2);
  return ($u, $h);
}

# Constant-time string comparison: no early exit on the first differing byte.
sub ct_eq {
  my ($a, $b) = @_;
  return 0 if !defined($a) || !defined($b) || length($a) != length($b);
  my $r = 0;
  $r |= ord(substr($a, $_, 1)) ^ ord(substr($b, $_, 1)) for 0 .. length($a) - 1;
  return $r == 0;
}

sub logout ($self) {
  $self->session(expires => 1);
  $self->session(is_auth => 0);
  $self->redirect_to('login');
}

1;
