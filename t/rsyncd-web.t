#!/usr/bin/perl
# Tests for the rsync page: shares, with a password and a NAS user's access.
#
# The controller and its pages are the real ones, against a stub of the easynas
# helper module that keeps the config and the passwords in memory.
#
# Run: prove -v t/rsyncd-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname->to_abs;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }
open(my $real, '<', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
my $source = do { local $/; <$real> };
my ($exports) = $source =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
my $subs = join '', map { $source =~ /^(sub $_\b[^\n]*\n?.*?^\})/ms ? "$1\n" : die "no $_" } qw(blocks);
put_file($stub->child('easynas.pm'), <<"EOF2" . $subs . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
sub get_lang_text { our %TEXT; if (!%TEXT) { do "$root/lang/en-en/\$_" for qw(lang_english_easynas.pl lang_english_rsync.pl) } return %TEXT }
EOF2
sub drop_block { return (blocks(@_))[0] }
our ($CONF, %PASS, @DID, $FAIL, %OTHERS);
sub get_addon_info { return { name => 'rsyncd', program => 'rsyncd', description => 'rsyncd', config => '/rsyncd.conf', service => 'easynas-rsyncd.service' } }
sub get_mount_dir  { '/mnt' }
sub get_service_status { 1 }
sub vol_info       { ('data/photos' => [1], 'data/open' => [2]) }
sub users_info     { (alice => [1000, 'alice', '', '', 0, 'local'], dave => [1000007, 'dave', '', '', 0, 'domain']) }
sub folder_access  { return { list => 1, who => [], others => $OTHERS{"$_[0]/$_[1]"} // '' } }
sub root_read      { $CONF }
sub root_lines     { split /^/, $CONF }
sub root_write     { return 0 if $FAIL; $CONF = $_[1]; 1 }
sub root_feed      { my ($p, @a) = @_; push @DID, "@a"; $PASS{$a[2]} = $p =~ s/\n\z//r; 1 }
sub root_do        { push @DID, "@_"; delete $PASS{$_[2]} if "@_[0,1]" eq 'rsyncd no-password'; return (1, '') }
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/rsyncd.pm";
app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/rsyncd' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Rsyncd::view($c) };
my $t = Test::Mojo->new;
my $post = sub { @easynas::DID = (); $t->post_ok('/rsyncd' => form => {@_})->status_is(200) };

my $head = "pid file = /run/easynas-rsyncd.pid\nuse chroot = yes\n";
my $old  = "#### old ####\n[old]\npath = /mnt/data/open\nread only = yes\ncomment = old\n";
$easynas::CONF = "$head$old";
$easynas::OTHERS{'data/open'} = 'ro';
my $row = sub ($n) { $t->get_ok('/rsyncd'); return $t->tx->res->dom->find('tbody tr')->grep(sub { $_->at('td')->text eq $n })->first };

# ---- one from before: as it was, and it says that nobody is asked
like $row->('old')->at('.rsync-password .label')->text, qr/No password/, 'a share without a password says so';
ok !$row->('old')->at('.rsync-closed'), '...of a folder anyone can open';
$t->get_ok('/rsyncd?action=createmenu')->element_exists('input[name=ask][checked]', 'a new share: a password is offered')
  ->element_exists('select[name=uid] option[value=alice]')->element_exists_not('option[value=dave]', '...the NAS\'s own users');

# ---- a new one, with a password and alice's access
my @new = (action => 'add', name => 'photos', vol => 'data/photos');
$post->(@new, ask => 1, password => "s\x{e9}cret pw", uid => 'alice');
my $block = "#### photos ####\n[photos]\npath = /mnt/data/photos\nread only = no\nauth users = photos\nsecrets file = /etc/easynas/rsyncd/rsyncd.secrets\nuid = alice\ngid = *\ncomment = photos\n";
is $easynas::CONF, "$head$old$block", 'the share asks for its password, and opens the folder as alice';
is $easynas::PASS{photos}, "s\xc3\xa9cret pw", '...which is kept, in UTF-8';
unlike $t->tx->res->body, qr/cret pw/, '...and never shown';
my $r = $row->('photos');
like $r->at('.rsync-password')->all_text, qr/Yes\s*User name: photos|Yes\s*Username: photos/, 'the list: the name to connect with';
like $r->all_text, qr/alice/;
$post->(@new, ask => 1, password => 'another password')->content_like(qr/already exists/);
is $easynas::PASS{photos}, "s\xc3\xa9cret pw", 'the same name again: the password stays';

# ---- what is refused, with the form as it was
my $conf = $easynas::CONF;
for my $bad ([{ask => 1}, qr/Type a password/], [{ask => 1, password => 'short'}, qr/8 to 128/], [{ask => 1, password => "eight\nchars"}, qr/8 to 128/],
             [{uid => 'alice'}, qr/must ask for a password/], [{ask => 1, password => 'long enough', uid => 'root'}, qr/could not be saved/],
             [{ask => 1, password => 'long enough', uid => 'dave'}, qr/could not be saved/], [{name => 'a b'}, qr/Missing rsync share name/],
             [{name => 'Global'}, qr/Missing rsync share name/], [{vol => '../etc'}, qr/Missing rsync share name/]) {
  $post->(action => 'add', name => 'bad', vol => 'data/photos', %{$bad->[0]})->text_like('.alert-danger', $bad->[1])->element_exists('form input[name=action][value=add]');
  is_deeply [$easynas::CONF, @easynas::DID], [$conf], '...nothing changed';
}
{ local $easynas::FAIL = 1;
  $post->(action => 'add', name => 'bad', vol => 'data/photos', ask => 1, password => 'long enough')->element_exists('.alert-danger');
  ok !exists $easynas::PASS{bad}, 'not saved: no password is left behind'; }

# ---- change one
$t->get_ok('/rsyncd?action=editmenu&share=photos')->element_exists('input[name=share][value=photos]')->element_exists('option[value=alice][selected]')
  ->element_exists('input[name=ask][checked]')->element_exists_not('input[name=vol], select[name=vol]')->content_like(qr/keep the password it has/);
$post->(action => 'save', share => 'photos', ask => 1, uid => 'alice', readonly => 'yes')->element_exists('.alert-success');
like $easynas::CONF, qr/^\[photos\]\npath = \S+\nread only = yes\nauth users = photos\n/m, 'changed';
is_deeply \@easynas::DID, [], '...the password left empty: it stays';
$post->(action => 'save', share => 'photos', readonly => 'yes');
is $easynas::CONF, "$head$old#### photos ####\n[photos]\npath = /mnt/data/photos\nread only = yes\ncomment = photos\n", 'no password any more';
ok !exists $easynas::PASS{photos}, '...and it is gone';
like $row->('photos')->at('.rsync-closed')->text, qr/can't open this folder/, 'nobody\'s access, and a folder with a list: it says that it won\'t work';
$post->(action => 'save', share => 'old', ask => 1, password => 'long enough');
like $easynas::CONF, qr/^\[old\]\npath = \/mnt\/data\/open\nread only = no\nauth users = old\n/m, 'a share from before gets one';
$post->(action => 'save', share => 'nosuch', ask => 1, password => 'long enough')->element_exists('.alert-danger');
unlike $easynas::CONF, qr/nosuch/;

# ---- delete one
$post->(action => 'delete', share => 'old', vol => 'data/open');
unlike $easynas::CONF, qr/\[old\]/, 'deleted';
like $easynas::CONF, qr/\[photos\]/, '...that one only';
ok !exists $easynas::PASS{old}, '...with its password';
done_testing;
