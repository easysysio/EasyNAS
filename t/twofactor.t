#!/usr/bin/perl
# Two-factor sign-in: the codes themselves (lib/EasyNAS/Controller/twofactor.pm)
# and the console menu's way to turn it off for admin (startup/easynas.sh).
# The sign-in, the profile and the Users page with it are in t/web.t.
#
# Run: prove -v t/twofactor.t      (needs Mojolicious)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Basename qw(dirname);
use Cwd qw(abs_path);
use JSON::PP;

my $root = abs_path(dirname(__FILE__).'/..');
my $tmp  = tempdir(CLEANUP => 1);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; return scalar <$fh> }

BEGIN {
  $INC{'easynas.pm'} = 1;
  package easynas;
  our (%UID, @LOG) = (bob => 1001, 'LAB\\bob' => 1001000, 'lab\\bob' => 1001000);
  %UID = (bob => 1001, 'LAB\\bob' => 1001000, 'lab\\bob' => 1001000);
  sub import { no strict 'refs'; my $to = caller; *{"${to}::$_"} = \&{"easynas::$_"} for qw(person_uid write_log) }
  sub person_uid { $UID{$_[0]} }
  sub write_log { push @LOG, [@_] }
}
{ package EasyNAS::Controller::Login; sub admin_name { 'admin' } sub ct_eq { $_[0] eq $_[1] } }
require "$root/lib/EasyNAS/Controller/twofactor.pm";
{ no warnings 'once'; $EasyNAS::Controller::Twofactor::FILE = "$tmp/two.json"; }
no strict 'refs';
my $f = sub { my $n = shift; &{"EasyNAS::Controller::Twofactor::$n"}(@_) };
use strict 'refs';

# ---- RFC 6238, appendix B (SHA-1), and RFC 4648's Base32
my $rfc = $f->('base32', '12345678901234567890');
is $rfc, 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'Base32';
is $f->('unbase32', $rfc), '12345678901234567890', '...and back';
my %want = (59 => '287082', 1111111109 => '081804', 1111111111 => '050471', 1234567890 => '005924', 2000000000 => '279037', 20000000000 => '353130');
is $f->('code_at', $rfc, int($_ / 30)), $want{$_}, "the RFC's code at $_" for sort { $a <=> $b } keys %want;

# ---- off until it is turned on, with a code that is right
my $now = 1_800_000_000;
my $code = sub { my ($secret, $at) = @_; $f->('code_at', $secret, int($at / 30)) };
is $f->('on', 'admin'), 0, 'off at first';
is $f->('on', 'nobody-here'), undef, 'an account there is not: can\'t tell';
ok !-e "$tmp/two.json", '...no file';
my $secret = $f->('start', 'admin');
like $secret, qr/\A[A-Z2-7]{32}\z/, 'a secret of 160 bits';
isnt $f->('start', 'bob'), $secret, '...another for the next one';
is $f->('on', 'admin'), 0, 'shown, not on yet';
is_deeply [$f->('confirm', 'admin', $code->($secret, $now - 300), $now)], [], 'a wrong code: still off';
my @codes = $f->('confirm', 'admin', $code->($secret, $now), $now);
is scalar @codes, 10, 'ten recovery codes';
like $_, qr/\A[A-HJ-NP-Z2-9]{5}-[A-HJ-NP-Z2-9]{5}\z/, "...$_" for @codes[0, 9];
is $f->('on', 'admin'), 1, 'on';
is $f->('on', 'bob'), 0, '...for that account only';
is sprintf('%04o', (stat "$tmp/two.json")[2] & 07777), '0600', 'the file is for the web interface only';
(my $plain = $codes[0]) =~ s/-//;
unlike slurp("$tmp/two.json"), qr/$plain/, '...no recovery code in it';

# ---- the codes
is $f->('check', 'admin', $code->($secret, $now), $now), '', 'the code that turned it on is used up';
is $f->('check', 'admin', $code->($secret, $now + 30), $now + 30), 'app', 'the next one is right';
is $f->('check', 'admin', $code->($secret, $now + 30), $now + 30), '', '...once';
is $f->('check', 'admin', $code->($secret, $now + 90), $now + 60), 'app', 'a phone 30 seconds ahead';
is $f->('check', 'admin', $code->($secret, $now + 60), $now + 60), '', '...then none from before that';
is $f->('check', 'admin', $code->($secret, $now + 300), $now + 150), '', 'too far ahead';
(my $spaced = $code->($secret, $now + 600)) =~ s/(...)/$1 /;
is $f->('check', 'admin', $spaced, $now + 600), 'app', 'typed with a space, as apps show it';
is $f->('check', 'admin', $_, $now), '', 'refused: '.($_ // 'nothing') for undef, '', '12345', 'abcdef', '-' x 10;
is $f->('check', 'bob', '123456', $now), '', 'an account without it has no right code';
is $f->('check', 'admin', lc $codes[0], $now), 'recovery', 'a recovery code, in small letters';
is $f->('check', 'admin', $codes[0], $now), '', '...once';
is $f->('codes_left', 'admin'), 9, 'nine left';
my @new = $f->('new_codes', 'admin');
is $f->('check', 'admin', $codes[1], $now), '', 'new recovery codes: the old ones are gone';
is $f->('check', 'admin', $new[1], $now), 'recovery', '...the new ones work';

# ---- a domain user, however the name is typed
$secret = $f->('start', 'LAB\\bob');
$f->('confirm', 'LAB\\bob', $code->($secret, $now), $now);
is $f->('on', 'lab\\bob'), 1, 'another spelling of the name does not get round it';
is $f->('off', 'lab\\bob'), 1, 'off';
is $f->('on', 'LAB\\bob'), 0, '...it is';
is $f->('forget', undef), 0, 'no account: nothing to forget';

# ---- a file that can't be read lets nobody in without a code
my $good = slurp("$tmp/two.json");
put("$tmp/two.json", 'broken{');
is $f->('on', 'admin'), undef, 'unreadable: can\'t tell, not "off"';
is $f->('check', 'admin', $new[2], $now), '', '...and no code is right';

# ---- what the app scans
like $f->('uri', 'LAB\\bob', $rfc), qr{\Aotpauth://totp/EasyNAS%20[^:/]*:LAB%5Cbob\?secret=$rfc&issuer=EasyNAS%20[^:&]*\z}, 'the address in the picture';
{
  no warnings 'once';
  local $EasyNAS::Controller::Twofactor::QRENCODE = "$tmp/none";
  is $f->('qr', 'x'), '', 'without qrencode: no picture';
  put("$tmp/qr", "#!/bin/sh\necho \"\$@\" > '$tmp/args'\ncat > '$tmp/in'\necho '<?xml version=\"1.0\"?><svg><path/></svg>'\n"); chmod 0755, "$tmp/qr";
  $EasyNAS::Controller::Twofactor::QRENCODE = "$tmp/qr";
  is $f->('qr', 'otpauth://secret'), '<svg><path/></svg>', 'the drawing alone';
  is slurp("$tmp/in"), 'otpauth://secret', '...the secret on stdin';
  unlike slurp("$tmp/args"), qr/otpauth/, '...not on the command line';
}

# ---- the console menu
{
  my ($fn) = slurp("$root/startup/easynas.sh") =~ /^(two_factor_off\(\) \{\n.*?^\}\n)/ms;
  ok $fn, 'the console menu\'s function';
  my $run = sub { my ($answer) = @_;
    put("$tmp/run.sh", "TWO_FACTOR='$tmp/two.json'\n$fn\ntwo_factor_off\n");
    return scalar `echo '$answer' | bash '$tmp/run.sh' 2>&1`;
  };
  put("$tmp/two.json", encode_json({ admin => { secret => 'A' }, 'uid:1001' => { secret => 'B' } }));
  like $run->('n'), qr/Nothing was changed/, 'asks first';
  ok decode_json(slurp("$tmp/two.json"))->{admin}, '...no: nothing changed';
  like $run->('y'), qr/is off for admin/, 'off for admin';
  is_deeply decode_json(slurp("$tmp/two.json")), { 'uid:1001' => { secret => 'B' } }, '...others keep theirs';
  is sprintf('%04o', (stat "$tmp/two.json")[2] & 07777), '0600', '...the file still private';
  put("$tmp/two.json", 'broken{');
  like $run->('y'), qr/off for every account/, 'a file that can\'t be read';
  ok !-e "$tmp/two.json" && -e "$tmp/two.json.unreadable", '...is moved away';
  like $run->('y'), qr/off already/, 'nothing to turn off';
}

done_testing;
