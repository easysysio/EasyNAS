#!/usr/bin/perl
# Tests for the notice an administrator agrees to once, before using the NAS:
# a NAS is no backup, and EasyNAS comes without warranty. A box over every
# page until then.
#
# The layout's box, the controller (notice.pm) and notice_needed/notice_agree
# from easynas.pm are the real ones; the agreement is kept in a scratch
# directory.
#
# Run: prove -v t/notice-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">:utf8", $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or die "$f: $!"; local $/; return <$fh> }

my $real = slurp("$root/lib/EasyNAS/Controller/easynas.pm");
my ($exports) = $real =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
my ($notice) = $real =~ /^(my \$notice_agreed .*?)^#{5,}/ms or die 'no notice functions';
my $conf = $stub->child('conf')->make_path;
put_file($stub->child('easynas.pm'), <<"EOF2" . $notice . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
my \$conf_dir = '$conf';
our (\@LOG, \$NEW);
sub setup_needed { \$NEW }
sub write_log { push \@LOG, [\@_] }
sub get_lang_text { our %TEXT; do "$root/lang/en-en/lang_english_easynas.pl" if !%TEXT; return %TEXT }
EOF2
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3

# The layout: the line that decides, and the box.
my $layout = slurp("$root/templates/layouts/default.html.ep");
my ($decide) = $layout =~ /^( my \$notice = .*?;\n)/m or die 'no $notice in the layout';
my ($box) = $layout =~ /^(% if \(\$notice\) \{\n.*?^% \} # notice\n)/ms or die 'no notice box in the layout';
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'),
  "<%\n use easynas;\n my \$username = \$self->session('user');\n$decide%>\n<%= content %>\n$box");
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/notice.pm";
like slurp("$root/lib/EasyNAS.pm"), qr{\$admin->post\('/notice'\)->to\('notice#agree'\)}, 'POST /notice, for administrators';

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
my %as;
under sub ($c) { $c->session(%as) if %as; return 1 };
put_file($stub->child('page.html.ep'), "% layout 'default';\nthe page\n");
get '/filesystem' => sub ($c) { $c->stash(TEXT => {easynas::get_lang_text()}); $c->render(template => 'page') };
post '/notice' => sub ($c) { EasyNAS::Controller::Notice::agree($c) };
my $t = Test::Mojo->new;
my $file = "$conf/notice.agreed";

# ---- not agreed yet: a box over the page, that only goes by agreeing
%as = (is_auth => 1, user => 'admin', role => 'admin');
$t->get_ok('/filesystem')->status_is(200)->content_like(qr/the page/)
  ->element_exists('#notice[role=dialog][aria-modal=true]', 'a box over the page')
  ->text_like('#notice-title' => qr/^\s*Before you go on\s*$/)
  ->content_like(qr/a NAS is not a backup/)->content_like(qr/without any warranty.*not liable for any loss of data/s)
  ->element_exists('#notice form[method=post][action="/notice"] input[name=agree][value=1]')
  ->element_exists('#notice input[name=back][value="/filesystem"]', '...back to this page')
  ->text_is('#notice-agree' => 'I understand and agree')
  ->element_exists('#notice a#notice-signout[href="/logout"]', '...or sign out')
  ->element_exists_not('#notice [data-dismiss]', 'no way to close it');

# ---- a NAS user, or nobody signed in: not theirs to agree to
%as = (is_auth => 1, user => 'carol', role => 'user');
$t->get_ok('/filesystem')->element_exists_not('#notice', 'a NAS user: no box');
%as = ();
$t->reset_session;
$t->get_ok('/filesystem')->element_exists_not('#notice', 'not signed in: no box');

# ---- without "agree", nothing is kept
%as = (is_auth => 1, user => 'admin', role => 'admin');
$t->post_ok('/notice' => form => {back => '/filesystem'})->status_is(302);
ok !-e $file, 'not agreed: nothing kept';

# ---- agreed: when and by whom, and the box is gone
$t->post_ok('/notice' => form => {agree => 1, back => '/filesystem'})->status_is(302)->header_is(Location => '/filesystem', 'back to the page');
ok -e $file, 'agreed: kept';
like slurp($file), qr/\A\d+ admin\n\z/, '...when and by whom';
like $easynas::LOG[-1][2], qr/admin agreed to the notice/, '...and in the log';
$t->get_ok('/filesystem')->element_exists_not('#notice', 'the box is gone');
%as = (is_auth => 1, user => 'bob', role => 'admin');
$t->get_ok('/filesystem')->element_exists_not('#notice', '...for every administrator: once for the NAS');

# ---- where it goes back to: a page of this NAS only
for my $bad ('//elsewhere.example', 'https://elsewhere.example/', '/a/../b', "/x\nLocation: /y", '') {
  $t->post_ok('/notice' => form => {agree => 1, back => $bad})->header_is(Location => '/', "not back to \"$bad\"");
}
$t->post_ok('/notice' => form => {agree => 1, back => '/filesystem/x-1'})->header_is(Location => '/filesystem/x-1');

# ---- a new NAS: from Home on to the setup wizard, once agreed
$easynas::NEW = 1;
$t->post_ok('/notice' => form => {agree => 1, back => '/'})->header_is(Location => '/wizard', 'a new NAS: Home leads to the wizard');
$t->post_ok('/notice' => form => {agree => 1, back => '/wizard'})->header_is(Location => '/wizard');
$t->post_ok('/notice' => form => {agree => 1, back => '/filesystem'})->header_is(Location => '/filesystem', '...any other page is gone back to');
$t->post_ok('/notice' => form => {back => '/'})->header_is(Location => '/', '...and not without agreeing');
$easynas::NEW = 0;
$t->post_ok('/notice' => form => {agree => 1, back => '/'})->header_is(Location => '/', 'one that is set up: Home');

%as = (is_auth => 1, user => 'a b;c', role => 'admin');
$t->post_ok('/notice' => form => {agree => 1, back => '/'});
like slurp($file), qr/\A\d+ admin\n\z/, 'a strange name is kept as "admin"';

done_testing;
