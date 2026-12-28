package EasyNAS::Controller::Twofactor;
use strict;
use warnings;
use lib '/easynas/lib/EasyNAS/Controller';
use easynas;
use Digest::SHA qw(hmac_sha1 hmac_sha256_hex sha256_hex);
use IPC::Open2 qw(open2);
use JSON::PP ();
use Mojo::Util qw(url_escape);
use Sys::Hostname qw(hostname);

# Two-factor sign-in: after the password, a six-digit code from an
# authenticator app (TOTP, RFC 6238), or one of ten recovery codes that work
# once each. Only for the web interface: Samba, SSH and FTP know nothing of it.
#
# Off until someone turns it on for themselves; nothing ever asks them to.
# No page of its own: login.pm asks for the code, profile.pm turns it on and
# off for the account signed in, users.pm turns it off for one that lost its
# phone or is deleted, and the console menu (startup/easynas.sh) does so for admin.
#
# Everything is in one file, read at each use, so the console's change counts
# at once:
#   { "<account>": { secret  => Base32, what the app has too,
#                    last    => the time step of the last code used,
#                    codes   => [ SHA-256 of each recovery code left ],
#                    trust   => key that signs the "trust this browser" cookies } }
# <account> is "admin", or "uid:<n>": a domain user can type their name in more
# than one way, and each of them has to ask for the code.

our $FILE = '/etc/easynas/twofactor.json';   # tests point it elsewhere
our $QRENCODE = '/usr/bin/qrencode';
my $STEP       = 30;               # seconds a code lasts
my $TRUST_DAYS = 30;
my $SETUP_SECS = 15 * 60;
my %setup;                         # account -> { secret, at }: shown, not confirmed yet
my %used;                          # account -> last step used, should the file not be writable

# ---- the file ----

# All accounts, or undef when the file is there but can't be read: then
# nobody is let in without a code because of it (see on()).
sub load {
  return {} unless -e $FILE;
  open(my $fh, '<', $FILE) or return undef;
  local $/;
  my $all = eval { JSON::PP->new->utf8->decode(scalar <$fh>) };
  return ref $all eq 'HASH' ? $all : undef;
}

sub save {
  my ($all) = @_;
  my $tmp = "$FILE.new.$$";
  my $old = umask 0077;
  my $ok = open(my $out, '>', $tmp);
  umask $old;
  if ($ok) {
    $ok = print $out JSON::PP->new->utf8->canonical->pretty->encode($all);
    $ok = close($out) && $ok;
    $ok &&= rename $tmp, $FILE;
  }
  unless ($ok) { unlink $tmp; write_log('twofactor', 'ERROR', "$FILE could not be written: $!"); return 0 }
  return 1;
}

sub account {
  my ($user) = @_;
  return undef unless defined $user && $user ne '';
  my $admin = EasyNAS::Controller::Login::admin_name();
  return 'admin' if defined $admin && $user eq $admin;
  my $uid = person_uid($user);
  return defined $uid ? "uid:$uid" : undef;
}

# 1 when $user signs in with a code, 0 when not, undef when that can't be told.
sub on {
  my ($user) = @_;
  my $id  = account($user) // return undef;
  my $all = load()         // return undef;
  return $all->{$id} ? 1 : 0;
}

# ---- codes ----

sub random_bytes {
  my ($n) = @_;
  open(my $rnd, '<:raw', '/dev/urandom') or die "/dev/urandom: $!";
  read($rnd, my $bytes, $n) == $n or die '/dev/urandom: short read';
  return $bytes;
}

my @B32 = ('A' .. 'Z', 2 .. 7);
sub base32 {
  my $bits = unpack 'B*', $_[0];
  $bits .= '0' while length($bits) % 5;
  return join '', map { $B32[oct "0b$_"] } $bits =~ /(.{5})/g;
}
sub unbase32 {
  my %v; @v{@B32} = 0 .. 31;
  my $bits = join '', map { sprintf '%05b', $v{$_} } split //, $_[0];
  return pack 'B*', substr($bits, 0, 8 * int(length($bits) / 8));
}

# The code of a time step (RFC 4226, 5.3).
sub code_at {
  my ($secret, $step) = @_;
  my $h = hmac_sha1(pack('Q>', $step), unbase32($secret));
  my $n = unpack 'N', substr($h, ord(substr $h, -1) & 15, 4);
  return sprintf '%06d', ($n & 0x7fffffff) % 1_000_000;
}

# The step $code belongs to: this one, or the one before or after it, for a
# clock that is a little off. Never one at or before $last: a code works once.
sub step_of {
  my ($secret, $code, $last, $now) = @_;
  for my $step (map { int($now / $STEP) + $_ } 0, -1, 1) {
    return $step if $step > $last && EasyNAS::Controller::Login::ct_eq(code_at($secret, $step), $code);
  }
  return undef;
}

# Is $code right for $user? 'app', 'recovery' (which is used up now) or ''.
sub check {
  my ($user, $code, $now) = @_;
  $now //= time;
  my $id  = account($user) // return '';
  my $all = load()         // return '';
  my $me  = $all->{$id}    // return '';
  ($code //= '') =~ s/[\s-]//g;

  if ($code =~ /\A[0-9]{6}\z/) {
    my $last = $me->{last} // 0;
    $last = $used{$id} if ($used{$id} // 0) > $last;
    my $step = step_of($me->{secret}, $code, $last, $now) // return '';
    $used{$id} = $me->{last} = $step;
    save($all);
    return 'app';
  }
  my $hash = sha256_hex(uc($code =~ s/[^A-Za-z0-9]//gr));
  my @left = grep { $_ ne $hash } @{$me->{codes} || []};
  return '' if @left == @{$me->{codes} || []};
  $me->{codes} = \@left;
  # Used up for good, or not taken at all.
  return save($all) ? 'recovery' : '';
}

# ---- on and off ----

# A new secret for $user to put in their app. Nothing is on until confirm().
sub start {
  my ($user) = @_;
  my $id = account($user) // return undef;
  $setup{$id} = { secret => base32(random_bytes(20)), at => time };
  return $setup{$id}{secret};
}

sub starting {
  my ($user) = @_;
  my $s = $setup{ account($user) // '' } // return undef;
  return time - $s->{at} < $SETUP_SECS ? $s->{secret} : undef;
}

sub cancel { my ($user) = @_; delete $setup{ account($user) // '' }; return }

# Turn it on, once a code shows that the app has the secret and that both
# clocks agree. The recovery codes, () for a wrong code, undef when the file
# could not be written.
sub confirm {
  my ($user, $code, $now) = @_;
  my $secret = starting($user) // return ();
  ($code //= '') =~ s/\s//g;
  my $step = step_of($secret, $code, 0, $now // time) // return ();
  my $id  = account($user);
  my $all = load() // return undef;
  my @codes = make_codes();
  $all->{$id} = { secret => $secret, last => $step, trust => unpack('H*', random_bytes(32)),
                  codes => [map { sha256_hex(s/-//r) } @codes] };
  save($all) or return undef;
  delete $setup{$id};
  $used{$id} = $step;
  return @codes;
}

sub off { my ($user) = @_; return forget(account($user)) }

# The same by account id: that of a user who has just been deleted.
sub forget {
  my ($id) = @_;
  return 0 unless defined $id;
  delete $setup{$id};
  delete $used{$id};
  my $all = load() // return 0;
  return 1 unless delete $all->{$id};
  return save($all);
}

# Ten codes like K7QF2-9XWMA, without the letters and digits that look alike.
sub make_codes {
  my @c = split //, 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return map { join('', map { $c[ord($_) & 31] } split //, random_bytes(10)) =~ s/\A.{5}\K/-/r } 1 .. 10;
}

sub new_codes {
  my ($user) = @_;
  my $id  = account($user) // return ();
  my $all = load()         // return ();
  return () unless $all->{$id};
  my @codes = make_codes();
  $all->{$id}{codes} = [map { sha256_hex(s/-//r) } @codes];
  return save($all) ? @codes : ();
}

sub codes_left {
  my ($user) = @_;
  my $me = (load() || {})->{ account($user) // '' } || {};
  return scalar @{$me->{codes} || []};
}

# ---- trusted browsers ----

# A cookie per account, so two people can share a browser.
sub trust_cookie { my ($user) = @_; return 'easynas_trust_'.substr(sha256_hex(account($user) // ''), 0, 12) }

sub trust {
  my ($c, $user) = @_;
  my $id = account($user) // return;
  my $me = (load() || {})->{$id} // return;
  my $until = time + $TRUST_DAYS * 86400;
  $c->cookie(trust_cookie($user) => "$until.".hmac_sha256_hex("$id $until", $me->{trust}),
             { path => '/login', expires => $until, httponly => 1, secure => $c->req->is_secure ? 1 : 0, samesite => 'Lax' });
  return;
}

sub trusted {
  my ($c, $user) = @_;
  my $id = account($user) // return 0;
  my $me = (load() || {})->{$id} // return 0;
  my ($until, $sig) = ($c->cookie(trust_cookie($user)) // '') =~ /\A([0-9]{1,12})\.([0-9a-f]{64})\z/ or return 0;
  return 0 if $until < time;
  return EasyNAS::Controller::Login::ct_eq($sig, hmac_sha256_hex("$id $until", $me->{trust})) ? 1 : 0;
}

# A new key: no browser is trusted any more.
sub forget_browsers {
  my ($user) = @_;
  my $id  = account($user) // return 0;
  my $all = load()         // return 0;
  return 0 unless $all->{$id};
  $all->{$id}{trust} = unpack 'H*', random_bytes(32);
  return save($all);
}

# ---- what the app scans ----

sub uri {
  my ($user, $secret) = @_;
  my $nas = 'EasyNAS '.(hostname() =~ s/\..*//sr);
  $nas =~ s/://g;
  my ($n, $u) = map { url_escape $_ } $nas, $user;
  return "otpauth://totp/$n:$u?secret=$secret&issuer=$n";
}

# It as a drawing (SVG), or '' without qrencode: the page has the key as text
# too. The secret goes in on stdin, never on a command line.
sub qr {
  my ($text) = @_;
  return '' unless -x $QRENCODE;
  local $SIG{PIPE} = 'IGNORE';
  my $svg = eval {
    my $pid = open2(my $out, my $in, $QRENCODE, '-t', 'SVG', '-l', 'M', '-m', '3', '-o', '-');
    print $in $text;
    close $in;
    local $/;
    my $s = <$out>;
    waitpid $pid, 0;
    $s;
  } // '';
  return $svg =~ /(<svg\b.*<\/svg>)/s ? $1 : '';
}

1;
