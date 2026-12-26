#!/usr/bin/perl
# Tests for the bell at the top of every page: the administrator's alerts and
# messages (startup/notify.pl posts them), and clearing them.
#
# The layout's bell, the controller (notifications.pm) and the notification
# functions of easynas.pm are the real ones; the notices are in a scratch
# directory.
#
# Run: prove -v t/notifications-web.t      (needs Mojolicious)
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
my ($funcs) = $real =~ /^(########### notifications ###########\n.*?)^#{5,} /ms or die 'no notification functions';
my $dir = $stub->child('notices')->make_path;
$funcs =~ s{^my \$notices_dir = .*$}{my \$notices_dir = '$dir';}m or die 'no $notices_dir';
# notify.pl: a fake that keeps what it was given.
my $fake = $stub->child('notify.pl');
put_file($fake, "#!/bin/sh\nfor a; do printf '%s|' \"\$a\"; done >> $stub/notify-args\necho >> $stub/notify-args\n");
chmod 0755, $fake;
$funcs =~ s{^my \$notify_script = .*$}{my \$notify_script = '$fake';}m or die 'no $notify_script';
put_file($stub->child('easynas.pm'), <<"EOF2" . $funcs . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
my \$conf_dir = '$stub';
sub get_lang_text { our %TEXT; do "$root/lang/en-en/lang_english_easynas.pl" if !%TEXT; return %TEXT }
EOF2
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3

# The layout: the lines that read the notices, and the bell.
my $layout = slurp("$root/templates/layouts/default.html.ep");
my ($read) = $layout =~ /^( # The bell: .*?\n my \@bell = .*?;\n)/ms or die 'no @bell in the layout';
my ($bell) = $layout =~ /^(\t\t<!-- The bell: alerts and messages -->\n.*?)^\t\t<!-- Day or night -->/ms or die 'no bell in the layout';
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'),
  "<%\n use easynas;\n use POSIX ();\n my \$username = \$self->session('user');\n$read%>\n$bell<%= content %>\n");
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/notifications.pm";
like slurp("$root/lib/EasyNAS.pm"), qr{\$admin->post\('/notifications'\)->to\('notifications#clear'\)}, 'POST /notifications, for administrators';
like slurp("$root/lib/EasyNAS.pm"), qr{\$admin->get\('/notifications'\)->to\('notifications#show'\)}, 'GET /notifications too';

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
my %as;
under sub ($c) { $c->session(%as) if %as; return 1 };
put_file($stub->child('page.html.ep'), "% layout 'default';\nthe page\n");
get '/filesystem' => sub ($c) { $c->stash(TEXT => {easynas::get_lang_text()}); $c->render(template => 'page') };
get '/notifications' => sub ($c) { EasyNAS::Controller::Notifications::show(bless $c, 'EasyNAS::Controller::Notifications') };
post '/notifications' => sub ($c) { EasyNAS::Controller::Notifications::clear(bless $c, 'EasyNAS::Controller::Notifications') };
my $t = Test::Mojo->new;
$t->ua->max_connections(0);   # a new one for every request: a test below waits for as long as the server keeps an idle one
my $note = sub ($name, $time, $level, $title, $text = '') {
  put_file("$dir/$name", "time=$time\nlevel=$level\nkey=k$name\ntitle=$title\ntext=$text\n");
};

# ---- none
%as = (is_auth => 1, user => 'admin', role => 'admin');
$t->get_ok('/filesystem')->status_is(200)->content_like(qr/the page/)
  ->element_exists('#bell .fa-bell', 'a bell')
  ->element_exists_not('#bell-count', '...with no number on it')
  ->text_like('#bell-list li div', qr/No alerts or messages/, '...and nothing in it');

# ---- messages only: a blue number
$note->('1800000000-a.notice', 1800000000, 'message', 'The check of data finished', 'No errors were found.');
$note->('1800000100-b.notice', 1800000100, 'message', 'Updates are available');
$t->get_ok('/filesystem')->text_is('#bell-count', '2', 'two messages: 2')
  ->element_exists('#bell-count.label-info', '...in blue (nothing wrong)');
my @items = $t->tx->res->dom->find('#bell-list .bell-item')->each;
is scalar @items, 2, 'both listed';
is $items[0]->at('.bell-title')->text, 'Updates are available', '...newest first';
is $items[1]->at('.bell-text')->text, 'No errors were found.', '...with their text';
like $items[1]->all_text, qr/\d{4}-\d\d-\d\d \d\d:\d\d/, '...and when';

# ---- an alert: a red number, its own icon
$note->('1800000200-c.notice', 1800000200, 'alert', 'data is missing a disk', 'Put the disk back <b>now</b>.');
$t->get_ok('/filesystem')->text_is('#bell-count', '3')
  ->element_exists('#bell-count.label-danger', 'an alert among them: red')
  ->element_exists('#bell-list .bell-alert .fa-triangle-exclamation', '...marked as an alert')
  ->element_exists('#bell-list .bell-message .fa-circle-info', '...messages as messages');
like $t->tx->res->body, qr/Put the disk back &lt;b&gt;now&lt;\/b&gt;\./, 'the text is shown as text, not HTML';

# ---- by itself, for the open pages that look again
my $page = $t->tx->res->dom->at('#bell')->to_string;
$t->get_ok('/notifications?back=/filesystem')->status_is(200);
is $t->tx->res->dom->at('#bell')->to_string, $page, 'the bell alone: as on the page';
unlike $t->tx->res->body, qr/the page|<html/, '...and nothing else';
$t->header_is('Set-Cookie' => undef, '...without keeping the session alive');
$t->get_ok('/filesystem')->header_like('Set-Cookie' => qr/mojolicious=/, '(as opening a page does)');
$t->get_ok('/notifications?back=//evil.example/')->element_exists('#bell-list a.bell-clear[href$="&back=/"]', 'back only to a page of this site');

# ---- not a notice: left out
put_file("$dir/notes.txt", "time=1\nlevel=alert\ntitle=x\n");
put_file("$dir/1800000300-d.notice", "time=1800000300\nlevel=panic\ntitle=bad level\n");
$t->get_ok('/filesystem')->text_is('#bell-count', '3', 'a file that is no notice, or of no known level: left out');

# ---- clear one, back to the page
$t->get_ok('/filesystem')
  ->element_exists('#bell-list a.bell-clear[data-post][href="/notifications?id=1800000200-c.notice&back=/filesystem"]', 'each one can be cleared');
$t->post_ok('/notifications' => form => { id => '1800000200-c.notice', back => '/filesystem' })
  ->status_is(302)->header_is(Location => '/filesystem', '...back to the page');
ok !-e "$dir/1800000200-c.notice", '...gone';
$t->get_ok('/filesystem')->text_is('#bell-count', '2')->element_exists('#bell-count.label-info', 'no alert left: blue again');

# ---- clear: only notices, only in their directory
for my $bad ('../notes.txt', 'notes.txt', '1800000000-a.notice/../x', '') {
  $t->post_ok('/notifications' => form => { id => $bad, back => '/filesystem' })->status_is(302);
}
ok -e "$dir/notes.txt", 'clearing never deletes another file';
is scalar(() = glob("$dir/*.notice")), 3, '...nor another notice';
$t->post_ok('/notifications' => form => { id => '1800000000-a.notice', back => 'https://evil.example/' })
  ->header_is(Location => '/', 'back only to a page of this site');

# ---- clear all
$t->get_ok('/filesystem')->element_exists('#bell-clear-all[data-post][href="/notifications?id=all&back=/filesystem"]', 'Clear all');
$t->post_ok('/notifications' => form => { id => 'all', back => '/filesystem' })->status_is(302);
is scalar(() = glob("$dir/*.notice")), 1, '...every notice gone (the one of no known level stays)';
ok -e "$dir/notes.txt", '...and no other file';
$t->get_ok('/filesystem')->element_exists_not('#bell-count', 'nothing left');

# ---- notify(): an add-on's page posts one through notify.pl
my $args = sub { for (1 .. 50) { last if -s "$stub/notify-args"; select(undef, undef, undef, 0.1) } my $a = -e "$stub/notify-args" ? slurp("$stub/notify-args") : ''; unlink "$stub/notify-args"; $a };
is easynas::notify('message', 'jellyfin.scan', 'The library scan finished', '1,204 films'), 1, 'notify: started';
is $args->(), "add|message|jellyfin.scan|The library scan finished|1,204 films|\n", '...notify.pl add, with what it was given';
is easynas::notify('alert', 'mariadb.backup', 'The backup failed'), 1, 'no text: fine';
is $args->(), "add|alert|mariadb.backup|The backup failed||\n", '...an empty one';
for my $bad (['note', 'k', 't'], ['alert', 'a b', 't'], ['alert', '', 't'], ['alert', 'k', ' '], ['alert', 'k' x 81, 't'], []) {
  is easynas::notify(@$bad), 0, "refused: (@$bad)";
}
is $args->(), '', '...nothing run';

# ---- a NAS user: no bell
%as = (is_auth => 1, user => 'carol', role => 'user');
$note->('1800000400-e.notice', 1800000400, 'alert', 'secret');
$t->get_ok('/filesystem')->element_exists_not('#bell', 'a NAS user: no bell');
unlike $t->tx->res->body, qr/secret/, '...nor what it says';
%as = ();
$t->reset_session;
$t->get_ok('/filesystem')->element_exists_not('#bell', 'not signed in: no bell');

done_testing;
