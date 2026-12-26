#!/usr/bin/perl
# Tests for how the Add-ons page and the update banner follow the install/
# update queue: the percentage, the badges, and no page that reloads itself
# while the queue runs.
#
# The controller, the page and the layout's banner are the real ones, against
# a stub of the easynas helper module with the real update_progress() in it.
#
# Run: prove -v t/addons-web.t      (needs Mojolicious)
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
my ($state) = $real =~ /^(sub get_update_state\n.*?^\}\n)/ms or die 'no get_update_state';
$state =~ s{"/run/easynas/}{"\$UPDATE_RUN/} or die 'update.status';
my ($progress) = $real =~ /^(our \$UPDATE_RUN.*?^\}\n)/ms or die 'no update_progress';
$stub->child('run')->make_path;
put_file($stub->child('easynas.pm'), <<"EOF2" . $progress . $state . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
sub get_lang_text  { our %TEXT; do "$root/lang/en-en/lang_english_easynas.pl" if !%TEXT; return %TEXT }
sub get_update_file { '$stub/none' }
sub get_addon_info { return { name => \$_[0], program => 'addons', description => 'addons', icon => 'fa-x' } }
sub addons_info    { ('easynas-fs-samba' => ['samba', 'fs', 'Samba', 'up-to-date', '1'], 'easynas-fs-nfs' => ['nfs', 'fs', 'NFS', '', '1'],
                       'easynas-stg-cloudbackup' => ['cloudbackup', 'stg', 'Cloud Backup', '', '1'],
                       'easynas-srv-antivirus' => ['antivirus', 'srv', 'Antivirus addon for EasyNAS', '', '1'],
                       'easynas-srv-lxc' => ['lxc', 'srv', 'Virtualization addon for EasyNAS', '', '1'],
                       'easynas-lang-german' => ['german', 'lang', 'German Language for EasyNAS', '', '1']) }
EOF2
$UPDATE_RUN = $INC{'easynas.pm'} =~ s/easynas\.pm$/run/r;
$UPDATE_LOG = "$UPDATE_RUN/update.log";
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3
# The layout: its banner only, with what the page says it needs.
my $layout = slurp("$root/templates/layouts/default.html.ep");
my ($banner) = $layout =~ /^(% if \(\$update->\{state\}.*?^% \}\n)/ms or die 'no banner in the layout';
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), "% my \$update = easynas::update_progress();\n$banner<%= content %>");
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/addons.pm";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/addons' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Addons::view($c) };
get '/login' => { text => 'login' } => 'login';
my $t = Test::Mojo->new;

my @files = qw(update.status addonq addonq.cur addonq.done update.log);
sub state_is ($what, $want, %f) {
  unlink "$stub/run/$_" for @files;
  put_file($stub->child('run', $_), $f{$_}) for keys %f;
  my $got = $t->get_ok('/addons?action=progress')->status_is(200)->tx->res->json;
  is_deeply [@$got{qw(state percent phase step total)}], $want, $what or diag explain $got;
  return $got->{queue};
}
my %on = ('update.status' => "updating\n");

# ---- the percentage
state_is 'idle', ['', 0, '', 0, 0];
my $old = "Loading repository data...\nRetrieving: a-1-1.noarch (EasyNAS) (2/2), 1 KiB\n(1/2) Installing: a [done]\n(2/2) Installing: b [done]\n";
state_is 'queued, not started: an older run in the log does not count', ['updating', 3, 'preparing', 0, 1],
  %on, addonq => "install\teasynas-fs-nfs\n", 'update.log' => $old;
my $at = length $old;
my @run = (
  ['started'             => 'Loading repository data...',                                      3,  'preparing'],
  ['the first download'  => 'Retrieving: a-1-1.noarch (EasyNAS) (1/2), 1.0 KiB (2 KiB unpacked)', 25, 'downloading'],
  ['its own lines'       => 'Retrieving: a-1-1.noarch.rpm [.done (1.2 KiB/s)]',                25, 'downloading'],
  ['an older zypper'     => 'Retrieving package b-1-1.x86_64       (2/2), 1.0 KiB',            50, 'downloading'],
  ['installing'          => '(1/2) Installing: a-1-1.noarch [...done]',                        75, 'installing'],
  ['the last one'        => '(2/2) Installing: b-1-1.x86_64 [...done]',                        99, 'installing'],
);
my $log = $old;
for (@run) {
  my ($what, $line, $pct, $phase) = @$_;
  $log .= "$line\n";
  state_is "one package, $what: $pct%", ['updating', $pct, $phase, 1, 1], %on, 'update.log' => $log, 'addonq.cur' => "install\teasynas-fs-nfs\t$at\t0\n";
}

# Four packages, the way addon-worker.sh writes them down: it never goes back.
my ($last, $bad) = (0, 0);
$log = $old;
for my $n (0 .. 3) {
  my $from = length $log;
  my $wait = join '', map { "update\teasynas-p$_\n" } $n + 1 .. 3;
  for my $line ('', map { $_->[1] . "\n" } @run) {
    $log .= $line;
    unlink "$stub/run/$_" for @files;
    my %f = (%on, 'update.log' => $log, addonq => $wait, 'addonq.cur' => "update\teasynas-p$n\t$from\t$n\n");
    put_file($stub->child('run', $_), $f{$_}) for keys %f;
    my $p = easynas::update_progress();
    $bad++ if $p->{percent} < $last || $p->{step} != $n + 1 || $p->{total} != 4;
    $last = $p->{percent};
  }
}
is $bad, 0, 'a queue of four: one bar, only forward';
is $last, 99, '...to the end';

state_is 'the log was emptied meanwhile', ['updating', 3, 'preparing', 1, 1], %on, 'update.log' => "x\n", 'addonq.cur' => "install\teasynas-fs-nfs\t9999\t0\n";
state_is 'an older worker: only its last run', ['updating', 25, 'downloading', 1, 1],
  %on, 'addonq.cur' => "update\teasynas\n", 'update.log' => $old . "Loading repository data...\nRetrieving: a-1-1.noarch (EasyNAS) (1/2), 1 KiB\n";

# ---- the badges
my $q = state_is 'two of three done', ['updating', 66, 'preparing', 3, 3], %on, 'update.log' => '',
  'addonq.cur' => "install\teasynas-fs-nfs\t0\t2\n", 'addonq.done' => "easynas\tdone\neasynas-fs-samba\tfailed\n";
is_deeply $q, { easynas => 'done', 'easynas-fs-samba' => 'failed', 'easynas-fs-nfs' => 'installing' }, 'how each one stands';
# The old language packs are still in the repository, but 2.3.0 is English
# only and EasyNAS obsoletes them: not offered.
$t->get_ok('/addons')->status_is(200)->element_exists('[data-pkg="easynas-fs-nfs"], #cat-fs', 'the add-ons are listed')
  ->content_unlike(qr/easynas-lang-german|German Language/, 'no language pack')->element_exists_not('#cat-lang', 'nor a Languages section');
$t->text_is('#cat-srv .easynas-tiles b', 'Virtualization', 'LXC goes by the name people know, installed or not')
  ->element_exists('#cat-srv .addon-info[data-name="Virtualization"]', '...in its details too')
  ->element_exists('#cat-srv a[href="?action=install_addon&package=easynas-srv-lxc"]', '...and is the same package')
  ->text_is('#cat-backup .panel-heading b', 'Backup')->element_exists('#cat-backup a[href="?action=install_addon&package=easynas-stg-cloudbackup"]', 'Cloud Backup is under Backup')
  ->element_exists_not('#cat-stg', '...not under Storage')
  ->text_is('#cat-utilities .panel-heading b', 'Utilities')->element_exists('#cat-utilities a[href="?action=install_addon&package=easynas-srv-antivirus"]', 'Antivirus is under Utilities')
  ->element_exists_not('#cat-srv a[href$="easynas-srv-antivirus"]', '...not under Services');
$t->get_ok('/addons')->status_is(200)
  ->element_exists('.addon-q[data-pkg="easynas-fs-nfs"][data-state=installing]', 'a badge on the one being installed')
  ->element_exists_not('a[href="?action=install_addon&package=easynas-fs-nfs"]', '...and no Install button')
  ->element_exists_not('.addon-q[data-pkg="easynas-fs-samba"]', 'none on a finished one');
is_deeply $t->tx->res->dom->find('#addon-q-looks .addon-q')->map(attr => 'data-state')->to_array, [qw(done failed installing updating waiting)], 'what a badge can become';
is $t->tx->res->dom->at('#upd-bar')->attr('aria-valuenow'), 66, 'the bar starts where the update is, not at 3%';
$t->content_unlike(qr/setTimeout\(function\(\)\{ location/, 'no reload on a timer');

unlink "$stub/run/$_" for @files;
put_file($stub->child('run', 'update.status'), "updating\n");
put_file($stub->child('run', 'addonq.cur'), "install\teasynas-fs-nfs\t0\t0\n");
put_file($stub->child('run', 'addonq.done'), "easynas-fs-nfs\tdone\n");
$t->get_ok('/addons?action=progress')->json_is('/queue', { 'easynas-fs-nfs' => 'done' }, 'the last one, while the web interface restarts: done');
$t->get_ok('/addons')->element_exists('.btn.disabled .fa-refresh', 'no checking for updates until it is over');

unlink "$stub/run/$_" for @files;
$t->get_ok('/addons')->element_exists_not('#upd-banner', 'idle: no banner')->element_exists_not('#addon-q-looks')
  ->element_exists('a[data-post][href*="install_addon"]');

done_testing;
