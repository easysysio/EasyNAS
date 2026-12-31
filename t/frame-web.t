#!/usr/bin/perl
# Tests for the frame around every page of the administration: the menu at the
# bottom, the tabs of the pages behind each entry, the search, and the window
# a page is in.
#
# The layout, get_menu (easynas.pm), the add-ons' files and the strings are
# the real ones.
#
# Run: prove -v t/frame-web.t      (needs Mojolicious, Number::Bytes::Human)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings qw(once redefine);

plan skip_all => 'needs Number::Bytes::Human' unless eval { require Number::Bytes::Human; 1 };

my $root = curfile->dirname->dirname->to_abs;
my $tmp  = tempdir;
sub put { my ($f, $s) = @_; open my $fh, '>:utf8', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or die "$f: $!"; local $/; return <$fh> }

# easynas.pm, with its add-ons and strings in a scratch copy
my $addons = $tmp->child('addons')->make_path;
$_->copy_to($addons) for Mojo::File->new("$root/addons")->list->each;
# (one of a kind nobody knows, as someone else's add-on could be; one turned off)
put("$addons/other.easynas", "<addon>\n <name>other</name>\n <description>other</description>\n <type>gadgets</type>\n <icon>fa-star</icon>\n <program>other</program>\n</addon>\n");
put("$addons/off.easynas", "<addon>\n <name>off</name>\n <description>off</description>\n <type>storage</type>\n <icon>fa-star</icon>\n <program>off</program>\n <enable>false</enable>\n</addon>\n");
my $pm = slurp("$root/lib/EasyNAS/Controller/easynas.pm");
$pm =~ s{"/easynas/addons"}{"$addons"} or die 'no $addons_dir';
$pm =~ s{"/easynas/lang"}{"$root/lang"} or die 'no $lang_dir';
my $conf = $tmp->child('conf')->make_path;
$pm =~ s{"/etc/easynas"}{"$conf"} or die 'no $conf_dir';
my $keys = $tmp->child('keys')->make_path;
$pm =~ s{'/easynas/startup/registration-keys'}{'$keys'} or die 'no $registration_keys';
put($tmp->child('easynas.pm'), $pm);
unshift @INC, "$tmp";
require easynas;
my ($updates, %info) = (0, version => '9.9-1', arc => 'x86_64');
# The NAS ID, as the real easynas_info() reads it (firstboot.sh makes the file).
my $id = '0f8fad5b-d9cb-469f-a165-70867728950e';
is { easynas::easynas_info() }->{nas_id}, '', 'no NAS ID yet: empty';
put("$conf/nas.id", "$id\n");
is { easynas::easynas_info() }->{nas_id}, $id, 'the NAS ID, from its file';
# Registering: only with a key to check the portal's answer with.
my $reg = sub { my @r = map { easynas::registration() } 1 .. 3; return join '|', @r };
is $reg->(), '||', 'no key: it can not be registered';
put("$keys/README", 'x');
is $reg->(), '||', '...and a README is none';
put("$keys/portal.pem", 'x');
is $reg->(), 'open|open|open', 'a key: it can (asked again and again)';
mkdir "$conf/registration";
put("$conf/registration/pending", 'x');
is $reg->(), 'pending|pending|pending', 'a code was made';
put("$conf/registration/statement", "easynas-registration 1\nnas $id\nstate registered\nissued 2027-01-01T00:00:00Z\n");
is $reg->(), 'registered|registered|registered', 'the portal said so';
put("$conf/registration/statement", "easynas-registration 1\nnas $id\nstate ended\nissued 2027-01-01T00:00:00Z\n");
unlink "$conf/registration/pending";
is $reg->(), 'open|open|open', 'ended: it can be again';
is { easynas::easynas_info() }->{registration}, 'open', '...as About gets it';
*easynas::easynas_info     = sub { %info };
*easynas::update_progress  = sub { { state => '' } };
*easynas::get_update_count = sub { $updates };
*easynas::notice_needed    = sub { 0 };
*easynas::notifications    = sub { () };

put($tmp->child('page.html.ep'), "% layout 'default';\n<p id=\"mine\">the page</p>\n");
app->secrets(['test']);
app->renderer->paths(["$tmp", "$root/templates"]);
app->static->paths(["$root/public"]);
my %all = easynas::get_addons();
get '/*which' => { which => '' } => sub ($c) {
  my ($a) = grep { $_->{program} eq $c->stash('which') } values %all;
  $c->session(is_auth => 1, user => 'admin', role => 'admin');
  $c->render(template => 'page', TEXT => { easynas::get_lang_text('easynas') }, addon => $a);
};
my $t = Test::Mojo->new;

# ---- the menu: what it holds
my @menu = easynas::get_menu();
is_deeply [map { $_->{id} } @menu], [qw(storage sharing realm multimedia services utilities system)], 'the groups, in order (Home is the layout\'s)';
my %in;
for my $g (@menu) { push @{ $in{$_->{program}} }, $g->{id} for @{ $g->{pages} } }
my @lost = grep { !$in{$_->{program}} } grep { $_->{type} ne '' && $_->{enable} ne 'false' } values %all;
is "@{[map { $_->{name} } @lost]}", '', 'no page is left out';
is "@{[grep { @{ $in{$_} } > 1 } sort keys %in]}", '', '...nor there twice';
is $in{other}[0], 'services', 'an add-on of a kind nobody knows: under Services';
is_deeply [grep { $in{$_->{program}} && $_->{type} ne 'gadgets' && $in{$_->{program}}[0] ne $_->{type} } values %all], [], 'every other: in the group it names itself';
is_deeply [sort grep { $in{$_}[0] eq 'services' } keys %in], [qw(lxc mariadb other phpmyadmin radius)], '...LXC and MariaDB under Services';
ok !$in{off}, 'one that is turned off: not there';
my %first = map { $_->{id} => $_->{pages}[0]{program} } @menu;
is_deeply \%first, { storage => 'filesystem', sharing => 'folders', realm => 'users', multimedia => 'dlna', services => 'mariadb', utilities => 'antivirus', system => 'settings' }, 'what each shows first';

# ---- Home
$t->get_ok('/')->status_is(200)
  ->text_is('#dock a[aria-current=page] span', 'Home', 'Home: marked in the menu')
  ->element_exists('main.home', '...and in no window')
  ->element_exists_not('#window-close')->element_exists_not('#pages');
is $t->tx->res->dom->find('#dock > a, #dock > button')->size, 8, 'eight entries';
is $t->tx->res->dom->find('#dock > a > span, #dock > button > span')->map('text')->join(' '), 'Home Storage Sharing Users Media Services Utilities Settings', '...by name';
for my $g (@menu) {
  my $b = $t->tx->res->dom->at('#dock-' . $g->{id} . '[aria-expanded=false]');
  my $box = $t->tx->res->dom->at('#' . $b->attr('aria-controls') . '[hidden]');
  is $box->find('a')->map(attr => 'href')->join(' '), join(' ', map { "/$_->{program}" } @{ $g->{pages} }), "$g->{id}: closed, with all that is in it";
  is scalar(grep { !/\S/ } @{ $box->find('a')->map('all_text')->to_array }), 0, '...by name';
}

# ---- every page
my %names = easynas::get_lang_text('easynas');
for my $g (@menu) {
  for my $p (@{ $g->{pages} }) {
    $t->get_ok("/$p->{program}")->status_is(200);
    my $dom = $t->tx->res->dom;
    is $dom->find('#dock > [aria-current]')->map(attr => 'id')->join(' '), "dock-$g->{id}", "$p->{program}: its entry is marked";
    is $dom->find('#dock .group a[aria-current=page]')->map(attr => 'href')->join(' '), "/$p->{program}", '...and the page in it';
    if (@{ $g->{pages} } > 1) {
      is $dom->find('#pages a')->map(attr => 'href')->join(' '), join(' ', map { "/$_->{program}" } @{ $g->{pages} }), '...with a tab for each page of it';
      is $dom->find('#pages a[aria-current=page]')->map(attr => 'href')->join(' '), "/$p->{program}", '...its own marked';
    }
    else { ok !$dom->at('#pages'), '...the only page of it: no tabs' }
    ok $dom->at('main.window #mine') && $dom->at('#window-close[href="/"]'), '...in a window that closes';
    like $dom->at('title')->text, qr/^\S.* - EasyNAS$/, '...its name in the title';
    next if $p->{program} eq 'other';
    ok $dom->at("#find-$p->{program}")->attr('data-words') =~ /\S+ \S+/ && $names{"find_$p->{program}"}, '...and the search has words for it';
  }
}

# ---- pages behind no entry
$t->get_ok('/wizard')->element_exists_not('#dock [aria-current]', 'the wizard: no entry marked')->element_exists('main.window')->element_exists_not('#pages');

# ---- the search: hidden until something is typed, the wizard and the profile in it too
$t->get_ok('/')->element_exists('#find-list[hidden]')->element_exists('#find-wizard a[href="/wizard"]')->element_exists('#find-profile a[href="/profile"]');
is $t->tx->res->dom->find('#find-list [role=option]')->size, 2 + keys %in, 'every page is in the search';

# ---- updates waiting
$t->element_exists_not('#dock .badge', 'no updates: no number');
$updates = 3;
$t->get_ok('/addons')->text_is('#dock-system .badge', '3', 'updates waiting: their number on Settings')->text_is('#group-system a[href="/addons"] .badge', '3', '...on Add-ons in it')->text_is('#pages .badge', '3', '...and on the Add-ons tab');

# An app with an update of its own (Jellyfin): a tag on its icon.
$t->element_exists_not('#dock-multimedia .badge', 'none for the apps');
put("$conf/jellyfin.update", '');
$t->get_ok('/')->element_exists_not('#dock-multimedia .badge', 'the newest: no tag');
put("$conf/jellyfin.update", "12.5\n");
$t->get_ok('/')->text_is('#dock-multimedia .badge', '1', 'a newer one: a number on its group')->text_is('#group-multimedia a[href="/jellyfin"] .badge .sr-only', 'Update available', '...a tag on its icon')
  ->text_is('#dock-system .badge', '3', '...and not on Settings');
is $t->tx->res->dom->find('#group-multimedia .badge')->size, 1, '...on no other app';
put("$conf/jellyfin.update", "<b>x\n");
$t->get_ok('/')->element_exists_not('#dock-multimedia .badge', 'only a version counts');
unlink "$conf/jellyfin.update";

# ---- the account
$t->element_exists("#account a[href=\"$_\"]", "the account's menu: $_") for qw(/profile /wizard /addons /logout);
$t->element_exists("#account a[data-target=\"#$_\"]")->element_exists(".modal#$_", "...and the $_ box") for qw(about restart shutdown);
$t->element_exists_not('#nas-id', 'About: no line for an ID that is not there');
$info{nas_id} = $id;
$t->get_ok('/')->text_is('#about #nas-id samp' => $id, 'About shows the NAS ID')
  ->element_exists_not('#registration', '...no Register button where it can not be registered')->element_exists_not('script[src*=easynas-register]');
$info{registration} = 'open';
$t->get_ok('/')->element_exists('#about #registration .reg-open:not([hidden]) button')->element_exists('.reg-done[hidden]', '...it can: the button, no checkmark')
  ->element_exists('.reg-code[hidden] a:not([href])')->element_exists('script[src*=easynas-register]');
ok +(length $t->tx->res->dom->at('#registration')->attr("data-$_")), "...its words: $_" for qw(unreachable often failed expired);
$info{registration} = 'registered';
$t->get_ok('/')->text_like('.reg-done:not([hidden])' => qr/Registered/)->element_exists('.reg-open[hidden]', 'registered: the checkmark, no button');

# ---- the styles and scripts are all there, and marked so an update is seen
my $dom = $t->tx->res->dom;
for my $u (@{ $dom->find('link[href]')->map(attr => 'href')->to_array }, @{ $dom->find('script[src]')->map(attr => 'src')->to_array }) {
  like $u, qr{^/}, "$u: from the root";
  like $u, qr{\?v=[0-9a-f]+-[0-9a-f]+$}, '...with its date and size' if $u =~ m{/easynas};
  $t->get_ok($u)->status_is(200) unless ref app->static->file(substr($u =~ s/\?.*//r, 1));
}

# ---- a NAS user's frame: the same look, with only what is theirs
put($tmp->child('mine.html.ep'), "% layout 'user';\n<p id=\"mine\">the page</p>\n");
app->routes->get('/as-user/:which' => sub ($c) {
  my ($a) = grep { $_->{program} eq $c->stash('which') } values %all;
  $c->render(template => 'mine', TEXT => { easynas::get_lang_text('easynas') }, addon => $a, username => 'bob', home => '/files');
});
# (that catch-all above comes first: the new route goes in front of it)
unshift @{ app->routes->children }, pop @{ app->routes->children };
for my $which (qw(files profile)) {
  $t->get_ok("/as-user/$which")->status_is(200)->element_exists('body.easynas-frame > header.top')->element_exists('main.window #mine');
  my $d = $t->tx->res->dom;
  is $d->find('#dock a')->map(attr => 'href')->join(' '), '/files', "$which: the menu has only the pages open to them";
  is $d->find('#account a[href^="/"]')->map(attr => 'href')->join(' '), '/profile /logout', '...the user icon their profile and the way out';
  is $d->at('#account .dropdown-header')->text, 'bob', '...and their name';
  my %to = map { ($_->attr('href') =~ s/\?.*//r) => 1 } @{ $d->find('body a[href^="/"]')->to_array };
  is_deeply [sort keys %to], [qw(/files /logout /profile)], '...no link to anything of the administration';
  ok !$d->at('#find, #bell, #restart, #shutdown, #notice, .group'), '...nor its search, bell, restart or groups';
}
$t->element_exists('#window-close[href="/files"]', 'the profile closes back to their first page');
$t->get_ok('/as-user/files')->element_exists_not('#window-close', '...which has nothing to close to')->element_exists('#dock a[aria-current=page][href="/files"]');

# Without the file manager their profile is all there is: no empty menu.
rename "$addons/files.easynas", "$tmp/files.away" or die $!;
utime 3, 3, "$addons";   # (the list is read again when the directory has changed)
$t->get_ok('/as-user/profile')->status_is(200)->element_exists_not('#dock', 'no page open to them but their profile: no menu')
  ->element_exists('#account a[href="/logout"]')->element_exists('main.window #mine');
rename "$tmp/files.away", "$addons/files.easynas" or die $!;
utime 2, 2, "$addons";

# ---- the background: one for the whole NAS
{
  my $shown = sub ($p) { $t->get_ok($p)->tx->res->dom->at('html')->attr('data-background') };
  is $shown->('/'), 'rings', 'none chosen: the rings';
  my $css = slurp("$root/public/css/easynas.css");
  for my $b (@easynas::BACKGROUNDS) {
    is easynas::background_save($b), 1, "$b: saved";
    is $shown->('/'), $b, '...behind an administrator\'s pages';
    is $shown->('/as-user/profile'), $b, "...and a NAS user's";
    next if $b eq 'rings';
    for my $when (qw(day night)) {
      like $css, qr{url\(/images/backgrounds/$b-$when\.svg\)}, "...the stylesheet has its picture by $when";
      $t->get_ok("/images/backgrounds/$b-$when.svg")->status_is(200)->content_type_is('image/svg+xml');
      ok eval { Mojo::DOM->new->xml(1)->parse($t->tx->res->body)->at('svg > path') }, '...and it is a drawing';
    }
  }
  is easynas::background_save($_), 0, 'not one there is: not saved' for '../x', '', undef, "sea\nx";
  is easynas::background(), $easynas::BACKGROUNDS[-1], '...the last one stays';
  put("$conf/background", "\"><script>\n");
  is $shown->('/'), 'rings', 'a damaged file: the rings';
  unlink "$conf/background";
  like slurp("$root/templates/layouts/login.html.ep"), qr/<html lang="en" data-background="<%= easynas::background\(\) %>">/, 'the sign-in page has it too';
}

# ---- statistics: on, unless turned off
is easynas::stats_on(), 1, 'statistics: on at first';
is easynas::stats_save(1), 1, '...turned on when they are: fine';
is easynas::stats_save(0), 1, '...turned off';
ok -e "$conf/stats.off", '...in the file check_update.pl looks for';
is easynas::stats_on(), 0, '...off';
is easynas::stats_save(0), 1, '...again: still off';
is easynas::stats_save(1), 1, '...and on again';
is easynas::stats_on(), 1, '...on';

# ---- a group with nothing installed isn't in the menu
unlink "$addons/$_.easynas" for qw(dlna download jellyfin cloudbackup);
utime 1, 1, "$addons";
is_deeply [map { $_->{id} } easynas::get_menu()], [qw(storage sharing realm services utilities system)], 'nothing of Media installed: it is not there';
unlink "$addons/$_.easynas" for qw(antivirus lxc mariadb phpmyadmin radius other);
utime 2, 2, "$addons";
$t->get_ok('/')->element_exists_not('#dock-services', 'nothing of Services: no Services')->element_exists_not('#group-services')->element_exists('#dock-storage');
$_->copy_to($addons) for Mojo::File->new("$root/addons/mariadb.easynas"), Mojo::File->new("$root/addons/lxc.easynas");
utime 3, 3, "$addons";
is $t->get_ok('/')->tx->res->dom->find('#group-services a')->map(attr => 'href')->join(' '), '/mariadb /lxc', 'those two installed: Services is back, with them';

done_testing;
