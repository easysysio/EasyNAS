#!/usr/bin/perl
# Tests for who the Volumes page lets a volume belong to: the NAS's users and
# groups, and root (which containers, MariaDB and iSCSI need). The settings
# form shows the owner the volume has, so saving it changes nothing else.
#
# The controller and templates are the real ones, against a stub of the
# easynas helper module.
#
# Run: prove -v t/volume-web.t      (needs Mojolicious)
use Mojo::Base -strict;
use Test::More;
use Test::Mojo;
use Mojo::File qw(curfile tempdir);
use Mojolicious::Lite -signatures;
no warnings 'once';

my $root = curfile->dirname->dirname;
my $stub = tempdir;
sub put_file { my ($f, $s) = @_; open my $fh, ">", $f or die "$f: $!"; print $fh $s; close $fh }

open(my $real, '<', "$root/lib/EasyNAS/Controller/easynas.pm") or die $!;
my ($exports) = do { local $/; <$real> } =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
close $real;
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our \@DID;
sub get_addon_info { return { name => \$_[0], program => \$_[0] } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl' } return %TEXT }
sub get_mount_dir  { '$stub/mnt' }
sub users_info  { (zoe => [1001, 'zoe', '', 'users', 0], alice => [1000, 'alice', '', 'users', 0]) }
sub groups_info { (users => [100, 'users']) }
sub fs_info     { (ROOT => [], pool => []) }
sub vol_info    { () }
sub root_do     { push \@DID, [\@_]; return (1, '') }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
$stub->child('mnt/pool/data')->make_path;
chmod 0755, $stub->child('mnt/pool/data')->to_string;
unshift @INC, "$stub";

# Whoever runs the test owns the directory; these say who that is.
our ($OWNER, $GROUP);
# As the real ones: the number alone in scalar context, and root's is 0.
sub account { my ($id, $name) = @_; return wantarray ? (defined $id ? ($name, 'x', $id) : ()) : $id }
BEGIN {
  *CORE::GLOBAL::getpwuid = sub { defined $OWNER ? ($OWNER) : () };
  *CORE::GLOBAL::getgrgid = sub { defined $GROUP ? ($GROUP) : () };
  *CORE::GLOBAL::getpwnam = sub { my %id = (root => 0, alice => 1000, zoe => 1001); account($id{$_[0] // ''}, @_) };
  *CORE::GLOBAL::getgrnam = sub { my %id = (root => 0, users => 100); account($id{$_[0] // ''}, @_) };
}
require "$root/lib/EasyNAS/Controller/volume.pm";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/volume' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Volume::view($c) };
my $t = Test::Mojo->new;
my $options  = sub { my ($name) = @_; $t->tx->res->dom->find("select[name=$name] option")->map('text')->to_array };
my $selected = sub { my ($name) = @_; $t->tx->res->dom->find("select[name=$name] option[selected]")->map('text')->to_array };

for my $page ('createvolmenu', 'createsnapshotmenu&fs=pool&vol=data', 'settingsmenu&fs=pool&vol=data') {
  ($OWNER, $GROUP) = ('alice', 'users');
  $t->get_ok("/volume?action=$page")->status_is(200);
  is_deeply $options->('user'),  [qw(alice zoe root)], "$page: the users by name, then root";
  is_deeply $options->('group'), [qw(users root)], '...and the groups';
}

# The settings form shows the owner as it is.
for (['zoe', 'users', 'zoe', 'users', 'a user'], ['root', 'root', 'root', 'root', 'root'],
     [undef, undef, 'root', 'root', 'a deleted user: root, not the first on the list']) {
  my ($o, $g, $want_u, $want_g, $what) = @$_;
  ($OWNER, $GROUP) = ($o, $g);
  $t->get_ok('/volume?action=settingsmenu&fs=pool&vol=data')->status_is(200);
  is_deeply [$selected->('user'), $selected->('group')], [[$want_u], [$want_g]], "settings: owned by $what";
}

# What containers, MariaDB and iSCSI ask for can be set here.
@easynas::DID = ();
$t->post_ok('/volume' => form => {action => 'savevol', fs => 'pool', vol => 'data', user => 'root', group => 'root',
  user_perm => 'read&write', group_perm => 'read', others_perm => 'read'})->status_is(200);
is_deeply \@easynas::DID, [[qw(vol owner pool data root root 755)]], 'owner root, mode 755';

# ...and for a new volume.
for (['root', 'root'], ['alice', 'users']) {
  my ($u, $g) = @$_;
  @easynas::DID = ();
  $t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => $u, group => $g,
    user_perm => 'read&write', group_perm => 'read', others_perm => 'deny'})->status_is(200)->element_exists('.alert-success');
  is_deeply \@easynas::DID, [[qw(vol create pool new)], [qw(vol owner pool new), $u, $g, '750']], "a new volume of $u:$g";
}
for (['nobody-here', 'users'], ['alice', 'no-such']) {
  @easynas::DID = ();
  $t->post_ok('/volume' => form => {action => 'createvol', fs => 'pool', name => 'new', user => $_->[0], group => $_->[1]})
    ->text_like('.alert-danger', qr/existing user and group/);
  is_deeply \@easynas::DID, [], "$_->[0]:$_->[1]: no such account, nothing made";
}

done_testing;
