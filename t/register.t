#!/usr/bin/perl
# Registering the NAS (easynas-root register; docs/registration-design.md):
# what is sent to the portal, and that its answer counts only with its
# signature. curl is a fake that gives the answers below.
#
# Run: prove -v t/register.t      (core Perl only; a real openssl if it knows Ed25519)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Digest::SHA qw(sha512);
use JSON::PP qw(encode_json);
use MIME::Base64 qw(encode_base64 decode_base64);

my $helper = "$FindBin::Bin/../startup/easynas-root";
my $d = tempdir(CLEANUP => 1);
sub put { my ($f, $s) = @_; open my $fh, '>:raw', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<:raw', $f or return ''; local $/; my $s = <$fh>; close $fh; $s }
make_path("$d/root/etc/easynas", "$d/root/run", "$d/bin", "$d/keys");
@ENV{qw(EASYNAS_ROOT_PREFIX EASYNAS_BIN_DIR EASYNAS_REG_KEYS)} = ("$d/root", "$d/bin", "$d/keys");
my $reg = "$d/root/etc/easynas/registration";
my $NAS = '0f8fad5b-d9cb-469f-a165-70867728950e';
chomp(my $arch = `uname -m`);
put("$d/root/etc/ImageVersion", "EasyNAS-2.4.0-380\n");

# ---- signing: with the real openssl, else a stand-in that knows a "key" by its text
my ($openssl) = grep { -x && `$_ genpkey -algorithm ed25519 2>/dev/null` =~ /PRIVATE KEY/ } qw(/usr/bin/openssl);
diag $openssl ? "signatures: $openssl" : 'signatures: a stand-in (this openssl has no Ed25519)';
BAIL_OUT('CI has to test real signatures') if !$openssl && $ENV{CI};
sub new_key {
  my ($n) = @_;
  if ($openssl) { system("$openssl genpkey -algorithm ed25519 -out $d/$n.key 2>/dev/null; $openssl pkey -in $d/$n.key -pubout -out $d/$n.pem") == 0 or die }
  else          { put("$d/$n.key", "key $n\n"); put("$d/$n.pem", "key $n\n") }
}
sub sign {
  my ($n, $text) = @_;
  return sha512(slurp("$d/$n.key") . $text) unless $openssl;
  put("$d/tosign", $text);
  system("$openssl pkeyutl -sign -rawin -inkey $d/$n.key -in $d/tosign -out $d/signed") == 0 or die;
  return slurp("$d/signed");
}
if ($openssl) { symlink $openssl, "$d/bin/openssl" }
else {
  put("$d/bin/openssl", <<'EOF');
#!/usr/bin/perl
use Digest::SHA qw(sha512);
sub slurp { open my $f, '<:raw', $_[0] or exit 1; local $/; <$f> }
exit 1 unless "@ARGV[0..4]" eq 'pkeyutl -verify -rawin -pubin -inkey' && $ARGV[6] eq '-sigfile' && $ARGV[8] eq '-in';
exit(sha512(slurp($ARGV[5]) . slurp($ARGV[9])) eq slurp($ARGV[7]) ? 0 : 1);
EOF
  chmod 0755, "$d/bin/openssl";
}
new_key($_) for qw(ours second other);

# ---- the portal
put("$d/bin/curl", "#!/bin/sh\necho \"\$*\" >> $d/args\ncat >> $d/sent; echo >> $d/sent\ncat $d/answer\n");
chmod 0755, "$d/bin/curl";
sub portal { my ($status, $body) = @_; put("$d/answer", (ref $body ? encode_json($body) : $body) . "\n$status") }
sub statement { my ($state, $issued, $nas) = @_; return "easynas-registration 1\nnas " . ($nas // $NAS) . "\nstate $state\nissued $issued\n" }
sub says { my ($text, $key, $signed) = @_; portal(200, { state => 'x', statement => $text, signature => encode_base64(sign($key, $signed // $text), '') }) }
sub register {
  unlink "$d/args", "$d/sent";
  my $out = `"$^X" "$helper" register @_ 2>"$d/err" </dev/null`;
  return ($? >> 8, $out);
}
my $is = sub { my ($op, $rc, $out, $name) = @_; my @got = register($op); is_deeply \@got, [$rc, $out], $name or diag slurp("$d/err") };

# ---- not before there is something to register, and a key to trust
$is->('start', 2, '', 'no ID: refused');
put("$d/root/etc/easynas/nas.id", "$NAS\n");
$is->('start', 2, '', 'no key of the portal\'s: refused');
$is->('refresh', 0, '', '...and the weekly question is silent');
ok !-e "$d/args", '...nobody is asked anything';
rename "$d/ours.pem", "$d/keys/1.pem" or die;
rename "$d/second.pem", "$d/keys/2.pem" or die;
$is->($_, 2, '', "refused: $_") for '', 'stop', 'start now';
$is->('check', 0, "none\n", 'nothing was started');
$is->('refresh', 0, '', 'not registered: the weekly question is not asked');
ok !-e "$d/args", '...nobody hears of this NAS';

# ---- a code
my ($s1, $s2) = ('a' x 64, 'b' x 64);
portal(200, { code => 'KXTP-4M7Q', secret => $s1, seconds => 900, url => 'https://evil.example/' });
$is->('start', 0, "KXTP-4M7Q 900 https://my.easynas.org/add?code=KXTP-4M7Q\n", 'a code, and our own address for it');
is slurp("$d/sent"), "nas=$NAS\n", 'the portal gets the ID, nothing else';
like slurp("$d/args"), qr{--proto =https .*https://my\.easynas\.org/api/1/pair$}ms, '...over https';
is slurp("$reg/pending"), "$s1\n", 'the secret is kept';
is sprintf('%o', (stat "$reg/pending")[2] & 07777), '600', '...for root only';
for my $bad ({ code => "KXTP-4M7Q\nx", secret => $s2, seconds => 900 }, { code => 'KXTP-4M7Q', secret => 'x', seconds => 900 },
             { code => ['KXTP-4M7Q'], secret => $s2, seconds => 900 }, { code => 'KXTP-4M7Q', secret => $s2, seconds => '9; reboot' }, [], 'not JSON', '') {
  portal(200, $bad);
  $is->('start', 3, '', 'an answer that is not the portal\'s');
}
portal(429, { error => 'too often' });
$is->('start', 4, '', 'too often');
put("$d/answer", "\n000");
$is->('start', 3, '', 'no connection');
is slurp("$reg/pending"), "$s1\n", '...the code from before still counts';

# ---- waiting for the user
portal(200, { state => 'waiting' });
$is->('check', 0, "waiting\n", 'not confirmed yet');
is slurp("$d/sent"), "arch=$arch&nas=$NAS&secret=$s1&version=2.4.0-380\n", 'asked with the secret; what it runs on is told';
unlike slurp("$d/args"), qr/$s1/, '...which is not among the arguments';

# ---- the answer has to be signed, about this NAS, and well formed
my $good = statement('registered', '2027-01-01T10:00:00Z');
says($good, 'other');                                   $is->('check', 5, '', 'signed by someone else');
says($good, 'ours', $good =~ s/01T10/01T11/r);          $is->('check', 5, '', 'the signature of another text');
portal(200, { state => 'registered' });                 $is->('check', 3, '', 'no statement at all');
portal(200, { state => 'registered', statement => $good, signature => '' });
$is->('check', 5, '', 'no signature');
says(statement('registered', '2027-01-01T10:00:00Z', '1f8fad5b-d9cb-469f-a165-70867728950e'), 'ours');
$is->('check', 3, '', 'about another NAS');
says(statement('gold', '2027-01-01T10:00:00Z'), 'ours'); $is->('check', 3, '', 'a state nobody knows');
says("easynas-registration 2\n" . $good =~ s/^.*\n//r, 'ours'); $is->('check', 3, '', 'another kind of statement');
ok !-e "$reg/statement", '...none of it was kept';
says($good, 'ours');
$is->('check', 0, "registered\n", 'signed by the portal: registered');
is slurp("$reg/statement"), $good, 'the statement is kept';
is sprintf('%o', (stat "$reg/statement")[2] & 07777), '644', '...for the web interface to read';
is slurp("$reg/secret"), "$s1\n", 'the secret is the one in use now';
ok !-e "$reg/pending", '...and nothing waits any more';

# ---- once a week
$is->('refresh', 0, '', 'just asked');
ok !-e "$d/args", '...so not again';
my $weekly = sub { my ($name, $rc) = @_; utime time - 8 * 86400, time - 8 * 86400, "$reg/statement"; $is->('refresh', $rc // 0, '', $name) };
my $more = statement('registered', '2027-01-08T10:00:00Z') . "product backup until 2028-01-08\n";
says($more, 'second');
$weekly->('a week later: asked, without a word');
is slurp("$reg/statement"), $more, '...the second key is as good, and a line it does not know does no harm';
$is->('refresh', 0, '', 'asked just now');
ok !-e "$d/args", '...so not again';

# ---- after an update the portal hears the new version, once
put("$d/root/etc/ImageVersion", "EasyNAS-2.4.1-9\n");
put("$d/answer", "\n000");
$is->('refresh', 3, '', 'updated, but the portal is down');
says($more, 'second');
$is->('refresh', 0, '', '...so it is told next time');
like slurp("$d/sent"), qr/&version=2\.4\.1-9$/, '...the new version';
$is->('refresh', 0, '', '...and then');
ok !-e "$d/args", '...not again';
put("$d/root/etc/ImageVersion", "EasyNAS-2.4&nas=x\n");
$is->('check', 0, "registered\n", 'a version that is none');
like slurp("$d/sent"), qr/&version=$/, '...is not sent';

says(statement('ended', '2027-01-07T10:00:00Z'), 'ours');
$is->('check', 5, '', 'an older statement says nothing about today');
put("$d/answer", "\n000");
$weekly->('the portal is down', 3);
is slurp("$reg/statement"), $more, '...still registered';
portal(404, { state => 'unknown' });
$is->('check', 0, "none\n", 'the portal does not know it');
is slurp("$reg/statement"), $more, '...without a signature that changes nothing';

# ---- registered again: the old one counts until the new one is confirmed
portal(200, { code => 'AAAA-BBBB', secret => $s2, seconds => 900 });
$is->('start', 0, "AAAA-BBBB 900 https://my.easynas.org/add?code=AAAA-BBBB\n", 'a new code');
is slurp("$reg/secret"), "$s1\n", '...next to the secret in use';
portal(404, { state => 'unknown' });
$is->('check', 0, "expired\n", 'nobody confirmed it');
ok !-e "$reg/pending" && -e "$reg/secret", '...forgotten, the one in use is not';

# ---- removed in the portal
says(statement('ended', '2027-02-01T10:00:00Z'), 'ours');
$weekly->('removed there');
like slurp("$reg/statement"), qr/^state ended$/m, '...the checkmark goes';
ok !-e "$reg/secret" && !-e "$reg/told", '...and it is not asked about again';
$is->('refresh', 0, '', 'a week later');
ok !-e "$d/args", '...silence';

# ---- the keys EasyNAS comes with: Ed25519 public keys and nothing else, above
# all not a private one
for my $f (grep { !m{/README$} } glob "$FindBin::Bin/../startup/registration-keys/{*,.[!.]*}") {
  my ($name) = $f =~ m{([^/]+)$};
  my ($b64) = slurp($f) =~ m{\A-----BEGIN PUBLIC KEY-----\n([A-Za-z0-9+/=]+)\n-----END PUBLIC KEY-----\n\z};
  my $der = decode_base64($b64 // '');
  ok $name =~ /\.pem$/ && length $der == 44 && index($der, pack('H*', '302a300506032b6570032100')) == 0, "$name: a public Ed25519 key";
}

# ---- the directory has to be root's
system('rm', '-r', $reg) if $reg =~ /^\Q$d\E/;
mkdir "$d/elsewhere";
symlink "$d/elsewhere", $reg;
portal(200, { code => 'AAAA-BBBB', secret => $s2, seconds => 900 });
$is->('start', 2, '', 'a link in its place: refused');
is_deeply [glob "$d/elsewhere/*"], [], '...and not followed';
is_deeply [grep { -d } glob "$d/root/run/*"], [], 'nothing is left behind';

done_testing;
