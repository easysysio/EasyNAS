#!/usr/bin/perl
# Tests for the Shared folders page: one form that makes a volume, says who
# may open it and shares it, and the same form for one that is there.
#
# The page and what it runs (volume.pm, Samba, NFS, the setup wizard's call)
# are the real ones, against a stub of the easynas helper module that keeps
# the files and the access lists in memory and records what root is asked.
#
# Run: prove -v t/folders-web.t      (needs Mojolicious)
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
close $real;
my ($exports) = $source =~ /our \@EXPORT\s*=\s*qw\(([^)]*)\)/s or die 'no @EXPORT';
my ($access)  = $source =~ /^(sub folder_access\n.*?^\}\n)/ms or die 'no folder_access';
put_file($stub->child('easynas.pm'), <<"EOF2" . $access . <<'EOF3');
package easynas;
use Exporter 'import';
our \@EXPORT = qw($exports);
sub get_lang_text  { our %TEXT; if (!%TEXT) { do '$root/lang/en-en/lang_english_easynas.pl' } return %TEXT }
sub get_mount_dir  { '$stub/mnt' }
EOF2
our (%FILE, %ACL, %VOL, @DID, %FAIL, %ON, %QUOTA, @LOG, $JOINED);
our %ADDON = (samba => { name => 'samba', program => 'samba', config => '/smb.conf', service => 'smb.service' },
              nfs   => { name => 'nfs', program => 'nfs', config => '/exports', service => 'nfs-server.service' });
sub get_addon_info { my $n = $_[0]; return $n =~ /^(?:samba|nfs|files)$/ ? $ADDON{$n} : { name => $n, program => $n } }
sub write_log      { push @LOG, "@_" }
sub get_group_default { 'users' }
sub get_admin_group   { 'easynas-admins' }
sub directory_joined  { $JOINED ? 1 : 0 }
sub users_info  { (alice => [1000, 'alice', 'Alice P', 'users', 0, 'local'], zoe => [1001, 'zoe', '', 'users', 0, 'local'],
                   dave => [1000007, 'dave', '', 'users', 0, 'domain'], lost => [1000009, 'lost', '', '', 0, 'missing']) }
sub groups_info { (users => [100, 'users', 'local'], staff => [1002, 'staff', 'local'], 'easynas-admins' => [1003, 'easynas-admins', 'local']) }
sub fs_info     { (ROOT => ['u', 'good', '', '', '9G', '', '', '', 'Mounted'], data => ['u', 'good', '', '', '2.1T', '', '', '', 'Mounted'],
                   off => ['u', 'good', '', '', '', '', '', '', 'UnMounted']) }
sub vol_info    { map { my ($f, $v) = split m{/}; ($_ => [256, $v, $f, '1.5G']) } keys %VOL }
sub fs_quotas   { $QUOTA{on} ? { 256 => [5, $QUOTA{limit}] } : undef }
sub root_query  { return map { my ($f, $v) = split m{/}; "ID 256 gen 1 top level 5 path $v" } keys %VOL if $_[0] eq 'subvolumes'; return }
sub root_read   { $FILE{$_[0]} }
sub root_lines  { split /^/, $FILE{$_[0]} // '' }
sub root_write  { return 0 if $FAIL{$_[0]}; $FILE{$_[0]} = $_[1]; 1 }
sub root_append { return 0 if $FAIL{$_[0]}; $FILE{$_[0]} .= $_[1]; 1 }
sub drop_block  { my ($c, $a, $b) = @_; my ($in, @k); for (split /^/, $c) { $in = 1 if /$a/; push @k, $_ unless $in; $in = 0 if /$b/ } join '', @k }
sub get_service_status { $ON{$_[0]} }
sub service_ctl { my ($op, $s) = @_; push @DID, "$op $s"; $ON{$s} = 1 if $op eq 'start'; 1 }
sub root_do     {
  my @a = @_;
  if ("@a[0,1]" eq 'vol access' && @a == 4) { my $l = $ACL{"$a[2]/$a[3]"} // "mode\n"; return defined $l && $l ne 'broken' ? (1, $l) : (0, 'no') }
  push @DID, "@a";
  return (0, 'refused') if $FAIL{"@a[0,1]"};
  if ("@a[0,1]" eq 'vol create') { $VOL{"$a[2]/$a[3]"} = 1 }
  if ("@a[0,1]" eq 'vol delete') { delete $VOL{"$a[2]/$a[3]"} }
  if ("@a[0,1]" eq 'vol access') { $ACL{"$a[2]/$a[3]"} = join "\n", 'list', (map { join ' ', split /:/ } @a[4 .. $#a]), '' }
  return (1, '');
}
sub size_text      { sprintf '%gG', $_[0] / 1024**3 }
sub samba_shadow_lines { '' }
sub samba_previous_versions { $_[0] }
for my $n (@EXPORT) { no strict 'refs'; *{$n} = sub { return } unless defined &{$n} }
1;
EOF3
$stub->child('layouts')->make_path;
put_file($stub->child('layouts', 'default.html.ep'), '<%= content %>');
unshift @INC, "$stub";
# Whoever runs the test owns the directories there are; these say who that is.
our ($OWNER, $GROUP);
BEGIN {
  *CORE::GLOBAL::getpwuid = sub { defined $main::OWNER ? ($main::OWNER) : () };
  *CORE::GLOBAL::getgrgid = sub { defined $main::GROUP ? ($main::GROUP) : () };
  *CORE::GLOBAL::getpwnam = sub { my %id = (root => 0); wantarray ? ($_[0], 'x', $id{$_[0]}) : $id{$_[0]} };
  *CORE::GLOBAL::getgrnam = sub { my %id = (root => 0); wantarray ? ($_[0], 'x', $id{$_[0]}) : $id{$_[0]} };
}
require "$root/lib/EasyNAS/Controller/$_.pm" for qw(volume samba nfs wizard folders);
$EasyNAS::Controller::Volume::SNAP_CONF = "$stub/snapshots";

app->secrets(['test']);
app->renderer->paths(["$stub", "$root/templates"]);
any '/folders' => sub ($c) { $c->session(is_auth => 1, user => 'admin', role => 'admin'); EasyNAS::Controller::Folders::view($c) };
my $t = Test::Mojo->new;
$t->ua->max_redirects(1);

sub make_conf { my ($k, $s) = @_; my $f = Mojo::File->new("$stub/snapshots/$k"); $f->dirname->make_path; put_file($f, $s) }
sub reset_nas {
  %easynas::FILE = ('/smb.conf' => "[global]\n", '/exports' => '');
  %easynas::VOL = %easynas::ACL = %easynas::FAIL = %easynas::ON = %easynas::QUOTA = (); @easynas::DID = @easynas::LOG = ();
}
my $did  = sub { my ($what) = @_; my @d = grep { /^\Q$what\E/ } @easynas::DID; @easynas::DID = () if !$what; @d };
my $post = sub { my (%f) = @_; @easynas::DID = (); $t->post_ok('/folders' => form => \%f) };
my $on   = sub { my ($sel) = @_; $t->tx->res->dom->at("$sel\[checked]") ? 1 : 0 };
my $who  = sub { my $e = $t->tx->res->dom->at('input[name=who][checked]'); $e ? $e->attr('value') : '' };

# ---- nothing there yet
reset_nas();
$t->get_ok('/folders')->status_is(200)->element_exists('#folders-none')->element_exists('#folder-new[href="/folders?action=newmenu"]');

# ---- the form for a new one
$t->get_ok('/folders?action=newmenu')->status_is(200)
  ->text_like('#f-fs option', qr/^data \(2\.1T free\)$/, 'where: a mounted file system, with its free space');
is_deeply $t->tx->res->dom->find('#f-fs option')->map(attr => 'value')->to_array, ['data'], '...not the system, nor one that is not mounted';
is $who->(), 'all', 'everyone, unless something else is chosen';
ok $on->("input[name=$_]"), "$_: on" for qw(smb scheduled);
ok !$on->("input[name=$_]"), "$_: off" for qw(nfs timemachine);
is_deeply $t->tx->res->dom->find('#people select')->map(attr => 'name')->to_array, [qw(user:alice user:dave user:zoe group:staff)],
  'the people and groups: not users (everyone), the administrators, or an account that is gone';
$t->element_exists('select[name="user:alice"] option[value=no]')->element_exists_not('select[name="group:staff"] option[value=no]', 'a group cannot be kept out')
  ->element_exists_not('input[name=limit]', 'no size limit without quotas')->element_exists_not('#folder-delete');

# ---- one for everyone
$post->(action => 'create', name => 'photos', fs => 'data', who => 'all', smb => 1, scheduled => 1)->status_is(200)
  ->text_like('.alert-success', qr/photos is ready/)->element_exists('#connect');
is_deeply [$did->('vol')], ['vol create data photos', 'vol owner data photos root root 700', 'vol access data photos group:users:rw'],
  'made closed, then opened to who may open it';
is_deeply [$did->('snap')], ['snap set data photos 24 14 8'], 'snapshots';
like $easynas::FILE{'/smb.conf'}, qr{\[photos\]\npath = \Q$stub\E/mnt/data/photos\n.*inherit acls = yes\ncreate mask = 0660\ndirectory mask = 0770\n}s, 'shared, what is made in it with the whole list';
ok $easynas::ON{'smb.service'}, 'Samba was off: it is on';
is $easynas::FILE{'/exports'}, '', 'not over NFS';
$t->content_like(qr{\\\\127\.0\.0\.1\\photos})->content_like(qr{smb://127\.0\.0\.1/photos})->content_unlike(qr/127\.0\.0\.1:\//);

# ---- one for some people
$post->(action => 'create', name => 'work', fs => 'data', who => 'some', smb => 1, timemachine => 1, nfs => 1,
        'user:alice' => 'rw', 'user:dave' => 'ro', 'user:zoe' => '', 'group:staff' => 'rw', 'group:evil' => 'no', 'user:x;y' => 'rw')
  ->text_like('.alert-success', qr/work is ready/);
is_deeply [$did->('vol access')], ['vol access data work group:staff:rw user:alice:rw user:dave:ro'], 'only who was chosen, and only what can be a name';
like $easynas::FILE{'/smb.conf'}, qr/\[work\].*fruit:time machine = yes/s, 'Time Machine';
like $easynas::FILE{'/exports'}, qr{^\Q$stub\E/mnt/data/work \*\(rw,sync,no_subtree_check\)$}m, 'NFS';
ok $easynas::ON{'nfs-server.service'}, '...on';
is_deeply [$did->('snap')], [], 'no snapshots when they are not wanted';
is $who->(), 'some', 'its page shows who';
is $t->tx->res->dom->at('select[name="user:dave"] option[selected]')->attr('value'), 'ro', '...and what each may';
$t->content_like(qr{127\.0\.0\.1:\Q$stub\E/mnt/data/work});

# ---- refused, with nothing made and what was typed still there
for ([{ name => '' }, qr/Give the folder a name/], [{ name => '../x' }, qr/A name has letters/], [{ name => 'homes' }, qr/A name has letters/],
     [{ fs => 'ROOT' }, qr/needs a mounted file system/], [{ fs => 'off' }, qr/needs a mounted file system/],
     [{ who => 'some' }, qr/Choose at least one/], [{ who => 'some', 'user:zoe' => 'no' }, qr/Choose at least one/], [{ who => '' }, qr/Choose at least one/],
     [{ name => 'PHOTOS' }, qr/share called PHOTOS already/], [{ limit => '5' }, qr/needs quotas/]) {
  my ($f, $says) = @$_;
  $post->(action => 'create', name => 'new1', fs => 'data', who => 'all', smb => 1, %$f)->text_like('.alert-danger', $says, join ' ', 'refused:', %$f);
  is_deeply [$did->('vol')], [], '...nothing made';
}
$post->(action => 'create', name => 'n w', fs => 'data', who => 'read', nfs => 1, 'user:zoe' => 'rw');
$t->element_exists('#f-name[value="n w"]');
is $who->(), 'read'; ok $on->('input[name=nfs]') && !$on->('input[name=smb]'), 'the form keeps what was chosen';
is $t->tx->res->dom->at('select[name="user:zoe"] option[selected]')->attr('value'), 'rw', '...for each person too';

# ---- the list
$t->get_ok('/folders');
my %row = map { $_->attr('data-folder') => $_->find('td')->map(sub { $_->all_text =~ s/\s+/ /gr =~ s/^ | $//gr })->to_array } $t->tx->res->dom->find('#folders tbody tr')->each;
is $row{'data/photos'}[0], 'Everyone';
is $row{'data/photos'}[1], 'Windows and Mac';
is $row{'data/work'}[0], 'staff, alice, dave';
is $row{'data/work'}[1], 'Windows and Mac Linux Time Machine';
$easynas::ADDON{files} = { name => 'files', program => 'files' };
$t->get_ok('/folders')->text_like('tr[data-folder="data/photos"]', qr/^\s*$/)->content_like(qr/Web browser/, 'with the File Manager: from a browser too');
delete $easynas::ADDON{files};

# ---- a change of something else leaves who may open it alone
my @work = (action => 'save', fs => 'data', vol => 'work', who => 'some', 'user:alice' => 'rw', 'user:dave' => 'ro', 'group:staff' => 'rw');
$post->(@work, smb => 1, timemachine => 1, nfs => 1, scheduled => 1)->text_like('.alert-success', qr/^\s*The settings are saved\.\s*$/m);
is_deeply [$did->('vol access')], [], 'the same people: the list is not set again';
is_deeply [$did->('snap')], ['snap set data work 24 14 8'], 'snapshots turned on';
# ... an account that can't be found (all of the domain's, while it is away)
$easynas::ACL{'data/work'} .= "user 1000011 rw\n";
$post->(@work, smb => 1, timemachine => 1, nfs => 1);
is_deeply [$did->('vol access')], [], 'nor when one of them cannot be found now';
$t->get_ok('/folders?action=foldermenu&fs=data&vol=work')->text_like('#gone', qr/now: 1\./);
# ... in a domain they are its users: they stay on the list, whatever is changed
{
  local $easynas::JOINED = 1;
  my $was = $easynas::ACL{'data/work'} .= "user 1005 ro\n";
  $t->get_ok('/folders?action=foldermenu&fs=data&vol=work')->text_like('#away', qr/now: 1\. They keep/)->text_like('#gone', qr/now: 1\./, 'a deleted account is not one of them')
    ->element_exists('input[name=forget]:not([checked])');
  $post->(@work, smb => 1, timemachine => 1, nfs => 1);
  is_deeply [$did->('vol access')], [], 'nothing about people changed: the list is not set again';
  $post->(@work, 'user:zoe' => 'ro', smb => 1, timemachine => 1, nfs => 1);
  is_deeply [$did->('vol access')], ['vol access data work group:staff:rw user:alice:rw user:dave:ro user:zoe:ro user:1000011:rw'], 'someone added: they stay, the deleted account goes';
  $easynas::ACL{'data/work'} = "list\nuser 1000011 rw\n";
  $post->(action => 'save', fs => 'data', vol => 'work', who => 'some', smb => 1, timemachine => 1, nfs => 1)->element_exists_not('.alert-danger', 'a list of only them can be saved');
  is_deeply [$did->('vol access')], [], '...as it is';
  $post->(@work, forget => 1, smb => 1, timemachine => 1, nfs => 1);
  is_deeply [$did->('vol access')], ['vol access data work group:staff:rw user:alice:rw user:dave:ro'], 'taken off when that is ticked';
  $easynas::ACL{'data/work'} = $was;
  $easynas::FAIL{'vol access'} = 1;
  $post->(@work, 'user:zoe' => 'ro', smb => 1, timemachine => 1, nfs => 1)->text_like('.alert-danger', qr/could not be changed\. Check the list/, 'a failure doesn\'t say that it is closed now');
  delete $easynas::FAIL{'vol access'};
}

# ---- who may open it
$post->(@work, 'user:zoe' => 'no', smb => 1, timemachine => 1, nfs => 1)->text_like('.alert-success', qr/a few minutes/);
is_deeply [$did->('vol access')], ['vol access data work group:staff:rw user:alice:rw user:dave:ro user:zoe:no'], 'someone kept out';
$post->(action => 'save', fs => 'data', vol => 'work', who => 'some', smb => 1)->text_like('.alert-danger', qr/Choose at least one/);
is_deeply [$did->('')], [], 'nobody: refused, nothing done';
$post->(action => 'save', fs => 'data', vol => 'work', who => 'read', 'user:alice' => 'rw', smb => 1);
is_deeply [$did->('vol access')], ['vol access data work group:users:ro user:alice:rw'], 'everyone reads, one writes';
is $who->(), 'read';
unlike $easynas::FILE{'/smb.conf'}, qr/fruit:time machine/, 'Time Machine unticked: off';
is $easynas::FILE{'/exports'}, '', 'NFS unticked: withdrawn';

# ---- no longer shared
$post->(action => 'save', fs => 'data', vol => 'work', who => 'read', 'user:alice' => 'rw');
unlike $easynas::FILE{'/smb.conf'}, qr/\[work\]/, 'the Samba share is gone';
like $easynas::FILE{'/smb.conf'}, qr/\[photos\]/, '...that one only';
ok $easynas::VOL{'data/work'}, '...and the volume is there';

# ---- a volume made elsewhere: an owner and permissions, and guests
$easynas::VOL{'data/old'} = 1;
$easynas::ACL{'data/old'} = "mode\nuser zoe rw\nothers ro\n";
$easynas::FILE{'/smb.conf'} .= join '', map { "#### $_ ####\n[$_]\npath = $stub/mnt/data/old\nbrowsable = no\nguest ok = yes\nread only = yes\ncomment = $_\n" } qw(oldname second);
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old')->element_exists('#guest')->content_like(qr/As it is now: zoe/);
is $who->(), 'keep', 'who may open it stays unless something is chosen';
my $before = $easynas::FILE{'/smb.conf'};
$post->(action => 'save', fs => 'data', vol => 'old', who => 'keep', smb => 1);
is $easynas::FILE{'/smb.conf'}, $before, 'saved as it is: nothing changes';
is_deeply [$did->('vol')], [];
$post->(action => 'save', fs => 'data', vol => 'old', who => 'all', smb => 1);
is_deeply [$did->('vol access')], ['vol access data old group:users:rw'], 'everyone';
my @s = EasyNAS::Controller::Samba::shares_of('data/old');
is_deeply [map { [@$_{qw(name guest browsable readonly listed)}] } @s], [map { [$_, 'no', 'no', 'yes', 1] } qw(oldname second)],
  'its shares, under their own names: no guests any more, the list is followed, the rest as it was';
$easynas::ACL{'data/old'} = "mode\n";
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old')->element_exists('#who-app', 'only root: an app may keep its files there');
is $who->(), 'none', '...one for only administrators';
$easynas::ACL{'data/old'} = "mode\nothers ro\n";
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old')->element_exists_not('#who-app', '...not when anyone can open it')->content_like(qr/As it is now: Anyone/);
$easynas::ACL{'data/old'} = "mode\nothers ro\napp mariadb\n";
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old')->text_like('#who-in-use', qr/^MariaDB keeps its files/, 'an app\'s folder: whose it is, even when anyone can open it')
  ->element_exists_not('input[name=who][type=radio]', '...and who can open it is not to be chosen')->element_exists('input[name=who][type=hidden][value=keep]')
  ->element_exists_not('#folder-delete', '...nor deleted here')->text_like('#delete-in-use', qr/MariaDB keeps its files in it/, '...and why')
  ->element_exists_not('#people');
{ # Its script: what asks first is set up before anything that needs the list of people.
  my $js = $t->tx->res->dom->find('script')->last->text;
  ok index($js, "addEventListener('submit'") < index($js, "getElementById('folder-form')"), 'the question before a deletion comes first in the script';
  like $js, qr/if \(people\) people\.hidden/, '...and it does without that list'; }
$post->(action => 'save', fs => 'data', vol => 'old', who => 'keep', smb => 1);
is_deeply [$did->('vol')], [], '...the rest of it can be saved';
$easynas::ACL{'data/old'} = 'broken';
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old')->status_is(200)->content_like(qr/Not known/);
$t->get_ok('/folders')->status_is(200)->content_like(qr/Not known/);

# ---- what fails is said
$easynas::FAIL{'vol access'} = 1;
$post->(action => 'create', name => 'half', fs => 'data', who => 'all')->text_like('.alert-danger', qr/half was made, but: Who can open it could not be set/);
delete $easynas::FAIL{'vol access'}; $easynas::FAIL{'vol create'} = 1;
$post->(action => 'create', name => 'none', fs => 'data', who => 'all', smb => 1)->element_exists('.alert-danger')->element_exists('#f-name[value=none]');
unlike $easynas::FILE{'/smb.conf'}, qr/\[none\]/, 'no volume: no share';
delete $easynas::FAIL{'vol create'}; $easynas::FAIL{'/smb.conf'} = 1;
$post->(action => 'save', fs => 'data', vol => 'photos', who => 'all')->text_like('.alert-danger', qr/Samba share could not be saved/);
delete $easynas::FAIL{'/smb.conf'};

# ---- a size limit, with quotas
%easynas::QUOTA = (on => 1, limit => 500 * 1024**3);
$t->get_ok('/folders?action=foldermenu&fs=data&vol=photos')->element_exists('#f-limit[value="500"]')->text_like('#limit-help', qr/Counted now: \S+G/);
$t->get_ok('/folders')->text_is('tr[data-folder="data/photos"] td:nth-of-type(3) small', 'of 500G', 'the list: the limit too');
$post->(action => 'save', fs => 'data', vol => 'photos', who => 'all', smb => 1, scheduled => 1, limit => '500', unit => 'GB');
is_deeply [$did->('vol limit')], [], 'the same limit: not set again';
$post->(action => 'save', fs => 'data', vol => 'photos', who => 'all', smb => 1, limit => '1.5', unit => 'TB');
is_deeply [$did->('vol limit')], ['vol limit data photos 1649267441664'], 'a new one';
$post->(action => 'save', fs => 'data', vol => 'photos', who => 'some', 'user:zoe' => 'rw', limit => 'lots', unit => 'TB')->element_exists('.alert-danger');
is_deeply [$did->('')], [], 'not a size: nothing is changed at all';
%easynas::QUOTA = ();
$t->get_ok('/folders?action=foldermenu&fs=data&vol=photos')->element_exists_not('#f-limit')
  ->element_exists('#limit-off a[href="/filesystem?action=settingsmenu&fs=data#tab-quota"]', 'no quotas: where to turn them on');

# ---- only administrators: a private folder, or an app's
$post->(action => 'create', name => 'apps', fs => 'data', who => 'none', smb => 1, nfs => 1, timemachine => 1)->text_like('.alert-success', qr/apps is ready/);
is_deeply [$did->('vol')], ['vol create data apps', 'vol owner data apps root root 700'], 'root\'s alone, with no list';
unlike $easynas::FILE{'/smb.conf'}, qr/\[apps\]/, '...and not shared';
is $easynas::FILE{'/exports'}, '', '...at all';
is $who->(), 'none', 'its page says so';
$t->element_exists_not('#connect');
$post->(action => 'save', fs => 'data', vol => 'apps', who => 'none', scheduled => 1);
is_deeply [$did->('')], ['snap set data apps 24 14 8'], 'saved: it stays so, whoever owns it is not set again';
$post->(action => 'create', name => 'shut', fs => 'data', who => 'all', smb => 1);
like $easynas::FILE{'/smb.conf'}, qr/\[shut\]/;
$post->(action => 'save', fs => 'data', vol => 'shut', who => 'none', smb => 1);
is_deeply [$did->('vol')], ['vol owner data shut root root 700'], 'one that was open: closed';
unlike $easynas::FILE{'/smb.conf'}, qr/\[shut\]/, '...and no longer shared';
$easynas::FAIL{'vol owner'} = 1;
$post->(action => 'save', fs => 'data', vol => 'photos', who => 'none')->text_like('.alert-danger', qr/owner and permissions were not changed/);
delete $easynas::FAIL{'vol owner'};
$post->(action => 'save', fs => 'data', vol => 'photos', who => 'all', smb => 1);
$t->get_ok('/folders');
is $t->tx->res->dom->at('tr[data-folder="data/apps"] td')->all_text, 'Only administrators', 'the list says it';

# ---- how many snapshots are kept
my $kept = sub { [map { $t->tx->res->dom->at("#keep input[name=$_]")->attr('value') } qw(hourly daily weekly)] };
make_conf('data/work', "hourly=0\ndaily=7\nweekly=4\n");
$t->get_ok('/folders?action=foldermenu&fs=data&vol=work');
is_deeply $kept->(), [0, 7, 4], 'the numbers of its schedule';
ok $on->('input[name=scheduled]'), '...which is on';
my @keep = (action => 'save', fs => 'data', vol => 'work', who => 'read', 'user:alice' => 'rw');
$post->(@keep, scheduled => 1, hourly => 0, daily => 7, weekly => 4);
is_deeply [$did->('snap')], [], 'the same: not set again';
$post->(@keep, scheduled => 1, hourly => 48, daily => ' 7 ', weekly => '')->text_like('.alert-success', qr/saved/);
is_deeply [$did->('snap')], ['snap set data work 48 7 0'], 'others';
$post->(@keep, hourly => 48, daily => 7, weekly => 4);
is_deeply [$did->('snap')], ['snap set data work 0 0 0'], 'turned off';
$post->(@keep, 'user:zoe' => 'rw', scheduled => 1, hourly => 169, daily => 7, weekly => 4)->text_like('.alert-danger', qr/0 to 168/);
is_deeply [$did->('')], [], 'a number out of range: nothing is changed at all';
$t->get_ok('/folders?action=foldermenu&fs=data&vol=photos');
is_deeply $kept->(), [24, 14, 8], 'no schedule: what turning it on would keep';
$post->(action => 'create', name => 'few', fs => 'data', who => 'all', scheduled => 1, hourly => 1, daily => 2, weekly => 3);
is_deeply [$did->('snap')], ['snap set data few 1 2 3'], 'a new one: as many as it says';
$post->(action => 'create', name => 'many', fs => 'data', who => 'all', scheduled => 1, hourly => 999)->text_like('.alert-danger', qr/0 to 168/);
is_deeply [$did->('')], [], '...nothing made when they are out of range';
is_deeply $kept->(), [999, '', ''], '...and what was typed is still there';

# ---- its snapshots
$t->get_ok('/folders?action=foldermenu&fs=data&vol=work')->element_exists('#snap-none')->element_exists('#snap-take button[value=snaptake]');
{
  local $ENV{TZ} = 'UTC';
  my $sd = $stub->child('mnt/data/.easynas-snapshots/work');
  $sd->child($_)->make_path for '@GMT-2026.12.16-08.00.00', '@GMT-2026.12.15-08.00.00';
  put_file($sd->child('.manual'), "\@GMT-2026.12.15-08.00.00\n");
  $t->get_ok('/folders?action=foldermenu&fs=data&vol=work');
  is_deeply $t->tx->res->dom->find('#snap-list tbody td:first-child')->map(sub { $_->all_text =~ s/\s+/ /gr =~ s/^ | $//gr })->to_array,
    ['2026-12-16 08:00', '2026-12-15 08:00 by hand'], 'each, newest first, and which was taken by hand';
  $t->element_exists("#snap-list button[value=$_][data-ask]", "$_: asks first") for qw(snaprollback snapcopy snapdelete);
  my @this = (fs => 'data', vol => 'work', snapshot => '@GMT-2026.12.16-08.00.00');
  $post->(@this, action => 'snaptake')->text_like('.alert-success', qr{Snapshot of data/work taken})->element_exists('#snapshots', '...on its page');
  is_deeply [$did->('')], ['snap take data work'], 'one now';
  $post->(@this, action => 'snaprollback')->text_like('.alert-success', qr{data/work is back to how it was on 2026-12-16 08:00});
  is_deeply [$did->('snap')], ['snap rollback data work @GMT-2026.12.16-08.00.00'], 'back to one';
  $post->(@this, action => 'snapcopy')->text_like('.alert-success', qr{now the folder data/work-20261216-0800\. It isn't shared yet});
  is_deeply [$did->('')], ['snap copy data work @GMT-2026.12.16-08.00.00 work-20261216-0800'], 'a copy of one';
  $post->(@this, action => 'snapdelete')->text_like('.alert-success', qr/snapshot is deleted/);
  is_deeply [$did->('')], ['snap delete data work @GMT-2026.12.16-08.00.00'], 'one deleted';
  for my $bad ({ snapshot => '../../etc' }, { vol => '../x' }, { fs => 'ROOT' }, { vol => 'nosuch' }) {
    $post->(@this, action => 'snapdelete', %$bad)->element_exists('.alert-danger');
    is_deeply [$did->('')], [], "@{[ %$bad ]}: refused";
  }
  $t->get_ok('/folders?action=snapdelete&fs=data&vol=work&snapshot=@GMT-2026.12.16-08.00.00');
  is_deeply [$did->('')], [], 'not by a GET';
}

# ---- an owner and permissions instead
$stub->child('mnt/data/old')->make_path;
chmod 0750, $stub->child('mnt/data/old')->to_string;
$easynas::ACL{'data/old'} = "mode\nuser zoe rw\ngroup staff ro\n";
my $owned = sub { my $d = $t->tx->res->dom; [(map { my $o = $d->at("#owner-form select[name=$_] option[selected]"); $o ? $o->text : '' } qw(user group)),
                                             (map { my $r = $d->at("#owner-form input[name=$_][checked]"); $r ? $r->attr('value') : '' } qw(user_perm group_perm others_perm))] };
($OWNER, $GROUP) = ('zoe', 'staff');
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old');
is_deeply $owned->(), ['zoe', 'staff', 'read&write', 'read', 'deny'], 'as they are';
is $t->tx->res->dom->at('#owner-form')->attr('data-ask'), '', '...nothing to ask: there is no list to lose';
is_deeply $t->tx->res->dom->find('#owner-form select[name=user] option')->map('text')->to_array, [qw(alice dave zoe root)], 'the users, then root: not an account that is gone';
($OWNER, $GROUP) = ();
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old');
is_deeply [@{ $owned->() }[0, 1]], ['root', 'root'], 'a deleted user\'s: root, not the first on the list';
my %o = (action => 'owner', fs => 'data', vol => 'old', user => 'alice', group => 'staff', user_perm => 'read&write', group_perm => 'read&write', others_perm => 'deny');
$before = () = $easynas::FILE{'/smb.conf'} =~ /inherit acls/g;
$easynas::ACL{'data/old'} = "mode\nuser alice rw\ngroup staff rw\n";
$post->(%o)->text_like('.alert-success', qr/owner and permissions are saved/);
is_deeply [$did->('vol')], ['vol owner data old alice staff 770'], 'set';
is_deeply [map { [@$_{qw(name browsable readonly listed)}] } EasyNAS::Controller::Samba::shares_of('data/old')], [map { [$_, 'no', 'yes', 0] } qw(oldname second)],
  '...and its shares written again: they no longer follow a list';
for my $bad ({ user => 'nobody-here' }, { user => 'lost' }, { group => 'no-such' }, { user => '' }, { group_perm => 'all' }, { others_perm => '' }, { fs => 'ROOT' }, { vol => 'nosuch' }) {
  $post->(%o, %$bad)->element_exists('.alert-danger');
  is_deeply [$did->('')], [], "@{[ %$bad ]}: refused";
}
$easynas::ACL{'data/old'} = "list\nuser alice rw\n";
$t->get_ok('/folders?action=foldermenu&fs=data&vol=old');
is_deeply [@{ $owned->() }[2 .. 4]], ['read&write', 'deny', 'deny'], 'with a list: nobody else is let in unless it is chosen';
like $t->tx->res->dom->at('#owner-form')->attr('data-ask'), qr/list of who can open the folder is lost/, '...and it asks';
$t->get_ok('/folders?action=newmenu')->element_exists_not("#$_", "a new one: no $_") for qw(snapshots advanced);

# ---- add-ons that are not installed
{
  local %easynas::ADDON;
  $t->get_ok('/folders?action=newmenu')->element_exists("input[name=$_][disabled]", "$_: needs its add-on") for qw(smb nfs timemachine);
  $post->(action => 'create', name => 'alone', fs => 'data', who => 'all', smb => 1, nfs => 1)->text_like('.alert-success', qr/alone is ready/);
  unlike $easynas::FILE{'/smb.conf'}, qr/\[alone\]/;
}

# ---- in a domain: how the NAS's own users sign in
$easynas::JOINED = 1;
$t->get_ok('/folders?action=foldermenu&fs=data&vol=photos')->content_like(qr/NAS-NAME\\user/);
$easynas::JOINED = 0;

# ---- delete
$easynas::FAIL{'vol delete'} = 1;
$post->(action => 'delete', fs => 'data', vol => 'photos')->element_exists('.alert-danger');
like $easynas::FILE{'/smb.conf'}, qr/\[photos\]/, 'not deleted: still shared';
delete $easynas::FAIL{'vol delete'};
$post->(action => 'delete', fs => 'data', vol => 'photos')->text_like('.alert-success', qr/photos was deleted/);
unlike $easynas::FILE{'/smb.conf'}, qr/\[photos\]/, 'deleted, with its share';
$post->(action => 'delete', fs => 'ROOT', vol => 'x')->text_like('.alert-danger', qr/not there any more/);
is_deeply [$did->('vol delete')], [], 'never one of the system';
$t->get_ok('/folders?action=foldermenu&fs=data&vol=gone')->status_is(200)->text_like('.alert-danger', qr/not there any more/);
@easynas::DID = ();
$t->get_ok('/folders?action=delete&fs=data&vol=work')->status_is(200);
is_deeply [$did->('')], [], 'a GET changes nothing';

# ---- what Home shows
require "$root/lib/EasyNAS/Controller/dashboard.pm";
my $home = \&EasyNAS::Controller::Folders::home_widget;
my $row = sub { my ($h, $n) = @_; my ($r) = grep { $_->{name} eq $n } @{ $h->{rows} }; $r };
{
  no warnings 'redefine';
  my (@SUB, $Q, @ASKED);
  local *EasyNAS::Controller::Folders::root_query = sub { push @ASKED, $_[0]; $_[0] eq 'subvolumes' && $_[1] =~ m{/data$} ? @SUB : () };
  local *EasyNAS::Controller::Folders::fs_quotas  = sub { $_[0] =~ m{/data$} ? $Q : undef };
  is_deeply $home->(), { big => 'None yet', sub => 'Make one to keep files on the NAS.' }, 'Home: no folder yet';
  @SUB = map { "ID $_->[0] gen 9 top level 5 path $_->[1]\n" } [256, 'old'], [257, 'big'], [258, 'small'], [259, '@'], [260, '.easynas-snapshots/old/@GMT-2026.12.16-08.00.00'], [261, 'old/inside'];
  my $h = $home->();
  is_deeply [@$h{qw(big sub level)}], ['3 folders', '1 shared', ''], '...how many, and how many are shared; not snapshots or what is inside one';
  is_deeply [map { "$_->{name}: $_->{text}" } @{ $h->{rows} }], ['big: Private', 'old: Shared', 'small: Private'], '...no quotas, no sizes';
  $Q = { 256 => [3 * 1024**3, undef], 257 => [1024**4, 2 * 1024**4], 258 => [0, 1024**3] };
  $h = $home->();
  is $h->{sub}, '1 shared, 1.0 TB in all' =~ s/1\.0/1/r, 'with quotas: how much they hold';
  is_deeply [map { $_->{name} } @{ $h->{rows} }], [qw(big old small)], '...the biggest first';
  is_deeply $row->($h, 'big'), { name => 'big', text => '1 TB of 2 TB', level => '', percent => 50 }, '...with its limit';
  is_deeply $row->($h, 'old'), { name => 'old', text => '3 GB', level => '' }, '...or none';
  $Q->{258}[0] = 0.95 * 1024**3;
  $h = $home->();
  is_deeply [@$h{qw(sub level)}, $h->{rows}[0]{name}, $h->{rows}[0]{level}], ['small is nearly full', 'warn', 'small', 'warn'], 'nearly at its limit: said first';
  $Q->{258}[0] = 5 * 1024**3;
  is $home->()->{rows}[0]{percent}, 100, '...over it: a full bar, no more';
  pop @SUB while @SUB > 1;
  is $home->()->{big}, '1 folder', 'one';
  ok !(grep { $_ ne 'subvolumes' } @ASKED), 'the files are never added up for it (du)';
}

done_testing;
