#!/usr/bin/perl
# Tests for the Antivirus page: what it shows of what the root helper says, and
# what it asks it to do.
#
# The controller and template are the real ones, against a stub of the easynas
# helper module; startup/antivirus-helper.pl has its own (t/antivirus-helper.t).
#
# Run: prove -v t/antivirus-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }
my ($exports) = Mojo::File->new("$root/lib/EasyNAS/Controller/easynas.pm")->slurp =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our \@LOG;
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => \$_[0], service => '' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do "$root/lang/en-en/lang_english_\$_.pl" for qw(easynas antivirus) } return %TEXT }
sub write_log      { push \@LOG, "\@_[1,2]" }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/antivirus.pm";
my $A = 'EasyNAS::Controller::Antivirus';

our (@HELP, $SAYS, $RC, $OUT);
$EasyNAS::Controller::Antivirus::helper = sub { return (0, $SAYS) if $_[0] eq 'status'; push @HELP, join ' ', @_; return ($RC, $OUT) };
sub helps { my $h = join '; ', @HELP; @HELP = (); return $h }
($RC, $OUT) = (0, '');
my $SHA = 'a' x 64;
my $NEW = "memory=8000\t6000\t1500\nsettings=all\tnever\t0\t2\nfolder=pool/docs\nfolder=pool/films\n";
my $now = time;

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/antivirus' => sub ($c) { $c->session(is_auth => 1) unless $c->param('out'); EasyNAS::Controller::Antivirus::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;
my $post = sub { my (%f) = @_; $t->post_ok('/antivirus' => form => \%f)->status_is(200) };

$t->get_ok('/antivirus?out=1&action=scan')->status_is(302);
is helps(), '', 'not signed in: nothing is done';

# ---- a new one
$SAYS = $NEW;
$t->get_ok('/antivirus')->status_is(200)->text_like('#av-last', qr/Not scanned yet/)->element_exists('a#av-scan[data-post][href="?action=scan"]')
  ->element_exists_not('#av-found')->element_exists_not('#av-memory')->element_exists_not('#service-switch', 'nothing to turn on or off')
  ->text_like('#av-signatures b', qr/Virus/)->content_like(qr/Not downloaded yet/)->content_like(qr/Nothing is in quarantine/)
  ->element_exists('input[name=which][value=all][checked]')->element_exists('select[name=schedule] option[value=never][selected]');
is_deeply $t->tx->res->dom->find('input[name=folder]')->map(attr => 'value')->to_array, [qw(pool/docs pool/films)], 'the folders to pick from';
is_deeply $A->can('home_widget')->(), { big => 'Not scanned yet', sub => 'Start a scan on the Antivirus page.' }, 'Home';
($SAYS = $NEW) =~ s/8000\t6000/1950\t1229/;
$t->get_ok('/antivirus')->text_like('#av-memory', qr/needs 1\.5 GB free, and 1\.2 GB of the 1\.9 GB in this NAS is free/, 'too little memory is free: said');
($SAYS = $NEW) =~ s/8000\t6000/1950\t1600/;
$t->get_ok('/antivirus')->element_exists_not('#av-memory', 'a small NAS with enough of it free: nothing to say');

# ---- scanning
$SAYS = $NEW . "scan=loading\t$now\t\t0\t0\t0\t0\t0\t\t\n";
$t->get_ok('/antivirus')->text_like('#av-progress-text', qr/Starting the scanner/)->element_exists('#av-stop')->element_exists_not('#av-scan');
$SAYS = $NEW . "scan=running\t$now\t\t120\t2097152\t1\t0\t0\tpool/docs\t\n";
$t->get_ok('/antivirus?action=status')->json_is('/busy' => 1)->json_is('/text' => 'Scanning pool/docs: 120 files (2.0 MB) so far, 1 infected.');
is_deeply $A->can('home_widget')->(), { big => 'Scanning', sub => '120 files so far' };

# ---- what was found, with a name that is no good
my $FOUND = "found=0123456789abcdef\t$now\tEicar-Test\t68\tpool/docs/%3Cscript%3Ealert(1)%3C/script%3E%0A%C3%A9.txt\n";
$SAYS = $NEW . "signatures=" . ($now - 3600) . "\t27865\nupdate=ok\t$now\t\nscan=ok\t$now\t$now\t120\t2097152\t1\t2\t3\t\t\n$FOUND"
  . "kept=pool\t1700000000-0123abcd\t$now\tEicar-Test\t68\tpool/docs/old.txt\ntrusted=$SHA\t$now\tEicar-Test\tpool/docs/ok.txt\n";
$t->get_ok('/antivirus')->text_like('#av-last', qr/120 files \(2\.0 MB\) scanned, 1 infected/)->content_like(qr/2 files larger than 100 MB, and 3 that could not be read/)
  ->content_unlike(qr/<script>alert/, 'a file\'s name is text')->text_is('#av-found tbody td:nth-child(2)', "pool/docs/<script>alert(1)</script>?\x{e9}.txt", '...as it is')
  ->element_exists('#av-kept a[data-post][data-sure][href="?action=restore&fs=pool&id=1700000000-0123abcd"]')
  ->element_exists('#av-kept a[data-post][data-sure][href="?action=delete&fs=pool&id=1700000000-0123abcd"]')
  ->element_exists(qq{#av-trusted a[data-post][href="?action=untrust&sha=$SHA"]})->text_is('#tab-quarantine .badge', 1)
  ->content_like(qr/version 27865/)->element_exists('#av-signatures .text-muted', 'new signatures');
my $w = $A->can('home_widget')->();
is_deeply [@$w{qw(big level)}], ['1 infected file', 'warn'], 'Home: a warning';
$SAYS =~ s/^signatures=\d+/'signatures=' . ($now - 8 * 86400)/me;
$t->get_ok('/antivirus')->element_exists('#av-signatures .text-danger', 'old signatures: in red');
$SAYS = $NEW . join '', map { sprintf "found=%016x\t$now\tX\t1\tpool/docs/%d\n", $_, $_ } 1 .. 503;
$t->get_ok('/antivirus')->content_like(qr/And 3 more/, 'a long list is cut');
is $t->tx->res->dom->find('#av-found input[name=id]')->size, 500;
for (['failed', qr/failed: it broke\./], ['stopped', qr/was stopped after 7 files/], ['interrupted', qr/was cut short/]) {
  $SAYS = $NEW . "scan=$_->[0]\t$now\t$now\t7\t0\t0\t0\t0\t\tit broke\n";
  $t->get_ok('/antivirus')->content_like($_->[1], $_->[0]);
}

# ---- what it asks for
$SAYS = $NEW;
$post->(action => 'scan'); is helps(), 'scan';
$post->(action => 'stop'); is helps(), 'stop';
$post->(action => 'update'); is helps(), 'update';
$post->(action => 'quarantine', id => [qw(0123456789abcdef 1123456789abcdef)]); is helps(), 'quarantine 0123456789abcdef 1123456789abcdef';
$t->text_like('.alert-success', qr/Moved to quarantine/);
$post->(action => 'trust', id => '0123456789abcdef'); is helps(), 'trust 0123456789abcdef';
$post->(action => 'quarantine'); is helps(), '', 'none ticked: nothing asked'; $t->text_like('.alert-danger', qr/Tick the files first/);
$post->(action => 'untrust', sha => $SHA); is helps(), "untrust $SHA";
$post->(action => 'restore', fs => 'pool', id => '1700000000-0123abcd'); is helps(), 'restore pool 1700000000-0123abcd';
$t->element_exists('#tabs-quarantine.active', 'back on the same tab');
$post->(action => 'delete', fs => 'pool', id => '1700000000-0123abcd'); is helps(), 'delete pool 1700000000-0123abcd';
$post->(action => 'setsettings', which => 'all', folder => 'pool/docs', schedule => 'daily', day => 0, hour => 3); is helps(), 'set all daily 0 3';
$post->(action => 'setsettings', which => 'some', folder => ['pool/docs', 'pool/films', '../etc'], schedule => 'weekly', day => 6, hour => 3);
is helps(), 'set pool/docs,pool/films weekly 6 3';
$post->(action => 'setsettings', which => 'some', schedule => 'daily', day => 0, hour => 3); is helps(), '', 'no folder picked';
$t->text_like('.alert-danger', qr/Pick at least one folder/)->element_exists('#tabs-settings.active');
for ([6, qr/not enough free memory/], [7, qr/changed or deleted since the scan/], [8, qr/is not there any more/], [9, qr/a file with that name/], [1, qr/could not be done: <b>/]) {
  ($RC, $OUT) = ($_->[0], "<b>\nx");
  $post->(action => 'restore', fs => 'pool', id => '1700000000-0123abcd')->text_like('.alert-danger', $_->[1], "exit $_->[0]");
}
helps();
{ local $EasyNAS::Controller::Antivirus::helper = sub { (1, 'sudo: no') }; $t->get_ok('/antivirus')->status_is(200)->text_like('.alert-danger', qr/could not be read/, 'the helper fails: said') }

done_testing;
