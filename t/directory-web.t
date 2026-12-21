#!/usr/bin/perl
# Tests for the Directory page (Active Directory): it shows how the NAS
# stands, checks a join before asking for it, warns about the NAS's own users,
# and passes the password on stdin, never as an argument.
#
# The controller and template are the real ones, against a stub of the
# easynas helper module.
#
# Run: prove -v t/directory-web.t      (needs Mojolicious)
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
like $exports, qr/\broot_feed_do\b/, 'easynas.pm exports root_feed_do';
put_file($stub->child('easynas.pm'), <<"EOF2");
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
our (\@DID, \@FED, %ANSWER, \@USERS);
sub get_addon_info { return { name => \$_[0], program => \$_[0], description => 'directory_manager' } }
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl' } return %TEXT }
sub users_info  { map { (\$_ => [1000, \$_, '', 'users', 0]) } \@USERS }
sub root_do     { push \@DID, [\@_]; my \$a = \$ANSWER{\$_[1]} // [1, '']; return \@\$a }
sub root_feed_do { my (\$text, \@args) = \@_; push \@FED, [\$text, \@args]; my \$a = \$ANSWER{"feed-\$args[1]"} // [1, '']; return \@\$a }
sub write_log { }
for my \$n (\@EXPORT) { no strict 'refs'; *{\$n} = sub { return } unless defined &{\$n} }
1;
EOF2
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
put_file($stub->child('net'), "#!/bin/sh\n");
chmod 0755, $stub->child('net')->to_string;
put_file($stub->child('hostname'), "easynas\n");
unshift @INC, "$stub";
require "$root/lib/EasyNAS/Controller/directory.pm";
$EasyNAS::Controller::Directory::NET = $stub->child('net')->to_string;
$EasyNAS::Controller::Directory::HOSTNAME_FILE = $stub->child('hostname')->to_string;

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/directory' => sub ($c) { $c->session(is_auth => 1); EasyNAS::Controller::Directory::view($c) };
my $t = Test::Mojo->new;
sub reset_calls { @easynas::DID = (); @easynas::FED = () }
my %join = (action => 'join', dc => '192.168.7.11', realm => 'lab.test', admin => 'Administrator', password => 'Dom-P4ss!');

# Not joined, no local users
%easynas::ANSWER = (status => [1, "joined=no\n"]);
@easynas::USERS = ();
$t->get_ok('/directory')->status_is(200)
  ->element_exists('form#dir-join')->element_exists_not('#dir-local-warning')->element_exists_not('form#dir-leave')
  ->element_exists('form#dir-join input[name=admin][value=Administrator]');

# Local users: the warning names them as HOST\name, and must be ticked
@easynas::USERS = qw(alice zoe);
$t->get_ok('/directory')->element_exists('#dir-local-warning')
  ->text_like('#dir-local-warning strong', qr/^EASYNAS\\alice, EASYNAS\\zoe$/)
  ->element_exists('#dir-local-warning input[name=understood][required]');
reset_calls();
$t->post_ok('/directory' => form => \%join)->status_is(200)->content_like(qr/Tick &quot;I understand&quot;/);
is scalar(@easynas::FED), 0, 'not ticked: no join';

# The checks come first; their problems are listed, and nothing is joined
reset_calls();
$easynas::ANSWER{check} = [0, "domain=LAB\nrealm=LAB.TEST\nhost=easynas\nproblem=the clock is 400 seconds off the controller's (no more than 300 may be)\n"];
$t->post_ok('/directory' => form => { %join, understood => 1 })
  ->content_like(qr/can&#39;t join the domain yet/)->text_like('#dir-problems li', qr/the clock is 400 seconds off/);
is_deeply $easynas::DID[0], ['directory', 'check', '192.168.7.11', 'lab.test'], 'checked first';
is scalar(@easynas::FED), 0, '...a problem: no join';
$t->element_exists('form#dir-join input[name=dc][value="192.168.7.11"]');

# Checks pass: the join, with the password on stdin
reset_calls();
$easynas::ANSWER{check} = [1, "domain=LAB\nrealm=LAB.TEST\nhost=easynas\n"];
$t->post_ok('/directory' => form => { %join, understood => 1 })->content_like(qr/now a member of LAB\.TEST/);
is_deeply $easynas::FED[0], ["Dom-P4ss!\n", 'directory', 'join', '192.168.7.11', 'lab.test', 'Administrator'], 'joined: password on stdin';
ok !grep({ /P4ss/ } map { @$_ } @easynas::DID), '...never in an argument';

# The join fails: what the helper said is shown, without its name
reset_calls();
$easynas::ANSWER{'feed-join'} = [0, "easynas-root: the join failed (the admin's name or password, or the controller refused it)"];
$t->post_ok('/directory' => form => { %join, understood => 1 })
  ->content_like(qr/The join failed\. the join failed \(the admin/)->content_unlike(qr/easynas-root:/);
delete $easynas::ANSWER{'feed-join'};

# Bad input is refused before the root helper is asked
for my $bad ([dc => '192.168.7.300', qr/IPv4 address/], [realm => 'lab', qr/look like example\.lan/],
             [admin => 'admin%pw', qr/letters, digits/], [password => '', qr/Enter the domain administrator/]) {
  reset_calls();
  $t->post_ok('/directory' => form => { %join, understood => 1, $bad->[0] => $bad->[1] })->content_like($bad->[2]);
  is scalar(@easynas::DID) + scalar(@easynas::FED), 1, "bad $bad->[0]: only the status asked";
}

# A GET never joins
reset_calls();
$t->get_ok('/directory?' . join('&', map { "$_=$join{$_}" } keys %join) . '&understood=1');
is scalar(@easynas::FED), 0, 'a GET does not join';

# Joined: the status, and the leave form
%easynas::ANSWER = (status => [1, "joined=yes\nrealm=LAB.TEST\ndomain=LAB\ncontroller=192.168.7.11\ntrust=ok\ncontroller_answers=yes\n"]);
$t->get_ok('/directory')->element_exists_not('form#dir-join')->element_exists('form#dir-leave')
  ->text_like('#dir-status td', qr/LAB\.TEST \(LAB\)/)->text_is('#dir-trust', 'Working');
$t->get_ok('/directory')->element_exists_not('#dir-clashes', 'no clashes: no warning');
$easynas::ANSWER{status}[1] .= "clash_users=yariv zoe\nclash_groups=staff\n";
$t->get_ok('/directory')->text_like('#dir-clashes', qr/same names/)
  ->text_is('#dir-clashes strong', 'yariv, zoe, staff', 'the local users and groups the domain has namesakes of');
$easynas::ANSWER{status}[1] =~ s/clash_\w+=.*\n//g;
$easynas::ANSWER{status}[1] =~ s/trust=ok/trust=failed/;
$t->get_ok('/directory')->text_like('#dir-trust', qr/^Not working/);

reset_calls();
$t->post_ok('/directory' => form => { action => 'leave', admin => 'Administrator', password => 'Dom-P4ss!' })
  ->content_like(qr/has left the domain/);
is_deeply $easynas::FED[0], ["Dom-P4ss!\n", 'directory', 'leave', 'Administrator'], 'leave: password on stdin';
reset_calls();
$t->post_ok('/directory' => form => { action => 'leave', local_only => 1 })->content_like(qr/has left the domain/);
is_deeply $easynas::DID[0], ['directory', 'leave', '-'], 'leave, this NAS only: no password';
is scalar(@easynas::FED), 0, '...nothing on stdin';

# Samba missing: no form, a note
%easynas::ANSWER = (status => [1, "joined=no\n"]);
$EasyNAS::Controller::Directory::NET = $stub->child('none')->to_string;
$t->get_ok('/directory')->element_exists('#dir-no-samba')->element_exists_not('form#dir-join');

done_testing;
