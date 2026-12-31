package EasyNAS::Controller::Rsyncd;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;
use Mojo::Util qw(encode);

# Shares of the rsync daemon. One can ask for a password: its user name is the
# share's own name, and the password is only for rsync (root keeps it in the
# secrets file, through the helper). With a password a share can use a NAS
# user's access, and so open the folders that user can. Without one it is
# "nobody" for rsync, who is not even one of the NAS's users.

my $SECRETS = '/etc/easynas/rsyncd/rsyncd.secrets';
my $NAME_RE = qr/[A-Za-z0-9_-]{1,64}/;
my $msg;
my $result;
my $addon = get_addon_info("rsyncd");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action');
  my $mount_dir=get_mount_dir();
  my $rc;
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

##### rsyncdon #####
 if (defined($action) && $action eq "rsyncdon") {
  service_ctl('start',$service);
  service_ctl('enable',$service);
  write_log($addon->{"name"},"INFO","RSync Service started");
 }

#### rsyncdoff #####
 if (defined($action) && $action eq "rsyncdoff") {
  service_ctl('stop',$service);
  service_ctl('disable',$service);
  write_log($addon->{"name"},"INFO","RSync Service stopped");
 }

##### the form: a new share, or one there is #####
 if (defined($action) && ($action eq "createmenu" || $action eq "editmenu")) {
  my ($share) = $action eq "editmenu" ? grep { $_->{name} eq ($self->param("share") // "") } shares() : ();
  if ($share || $action eq "createmenu") { form($self, $share); return }
 }

##### add share #####
 if (defined($action) && $action eq "add") {
  my $name=$self->param("name");
  my $vol=$self->param("vol");
  # The module name becomes a config section header and a sed pattern on
  # delete -- keep it to safe characters.
  if (!defined $name || $name !~ /\A$NAME_RE\z/ || $name =~ /\Aglobal\z/i
      || !defined $vol || $vol !~ m{^[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$} || $vol =~ /\.\./) {
   $result="fail";
   $msg=$TEXT{'rsyncd_missing_name'};
  }
  elsif ((root_read($addon->{config}) // "") =~ /^(?:#### \Q$name\E ####|\[\Q$name\E\])\s*$/mi) {
   $result="fail";
   $msg=$TEXT{'rsyncd_exists'};
  }
  elsif (save_share($self,{name=>$name,vol=>$vol})) {
   write_share_marker("$mount_dir/$vol","rsyncd","$name");
   write_log($addon->{"name"},"INFO","RSync share was added");
  }
  if ($result eq "fail") { form($self, undef); return }
 }

##### change a share #####
 if (defined($action) && $action eq "save") {
  my ($share) = grep { $_->{name} eq ($self->param("share") // "") } shares();
  if (!$share) { $result="fail"; $msg=$TEXT{'rsyncd_failed'}; }
  elsif (save_share($self,$share)) {
   $result="success";
   $msg=$TEXT{'rsyncd_saved'};
   write_log($addon->{"name"},"INFO","RSync share $share->{name} was changed");
  }
  else { form($self, $share); return }
 }

##### delete share #####
 if (defined($action) && $action eq "delete") {
  my $name=$self->param("share");
  my $vol=$self->param("vol") // "";
  my $conf=(defined $name && $name =~ /^[A-Za-z0-9_-]{1,64}$/) ? root_read($addon->{config}) : undef;
  if (defined $conf
      && root_write($addon->{config}, drop_block($conf, qr/^#### \Q$name\E ####\s*$/, qr/^comment = \Q$name\E\s*$/))) {
   root_do('rsyncd','no-password',$name);
   remove_share_marker("$mount_dir/$vol","rsyncd") if ($vol =~ m{^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$} && $vol !~ /\.\./);
   if (get_service_status($service)) {
    service_ctl('restart',$service);
   }
   write_log($addon->{"name"},"INFO","RSync share was deleted");
  }
 }

##### menu ######
  $self->stash(service_active => get_service_status($service),
	       shares => [map { +{ %$_, closed => closed($_) } } shares()],
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/rsyncd');
}

# The shares in the config: "#### name ####", then its lines up to the comment.
sub shares {
  my $mount_dir=get_mount_dir();
  my (@shares,$s);
  foreach (root_lines($addon->{config})) {
   if (/^#### (\S+) ####/) { push @shares,$s={name=>$1,path=>"",vol=>"",readonly=>"no",password=>0,uid=>""}; next }
   next unless $s;
   if    (/^path\s*=\s*(\S+)/)       { $s->{path}=$1; $s->{vol}=$1 =~ m{^\Q$mount_dir\E/(.+)$} ? $1 : ""; }
   elsif (/^read only\s*=\s*(\S+)/)  { $s->{readonly}=$1; }
   elsif (/^auth users\s*=\s*\S/)    { $s->{password}=1; }
   elsif (/^uid\s*=\s*(\S+)/)        { $s->{uid}=$1; }
  }
  return grep { $_->{path} ne "" } @shares;
}

# 1 when rsync can't open the folder of a share that uses nobody's access.
sub closed ($s) {
  return 0 if $s->{uid} ne "" || $s->{vol} !~ m{^[^/]+/[^/]+$};
  my $a=folder_access(split m{/}, $s->{vol}) or return 0;
  return $a->{others} ? 0 : 1;
}

# The NAS's own users: a share can use the access of one.
sub people { my %u=users_info(); return grep { ($u{$_}[5] // 'local') eq 'local' } sort { lc $a cmp lc $b } keys %u }

# $share: undef for a new one. After a mistake, the form as it was filled in.
sub form ($self,$share) {
  my %vol=vol_info();
  my $back=$result eq "fail";
  my %f=$back ? (readonly => $self->param("readonly") ? "yes" : "no", password => $self->param("ask") ? 1 : 0, uid => $self->param("uid") // "")
      : $share ? %$share : (readonly => "no", password => 1, uid => "");
  $self->stash(share => $share, f => \%f, name => $self->param("name") // "", vol => $self->param("vol") // "",
               volumes => \%vol, people => [people()], result => $result, msg => $msg);
  $self->render(template => 'easynas/rsyncd_create');
}

# Write $share (its name, folder, and whether it has a password) as the form
# says. 1 when done; else 0, and $msg says why.
sub save_share ($self,$share) {
  my ($name,$vol)=@$share{qw(name vol)};
  my $readonly=($self->param("readonly") // "") eq "yes" ? "yes" : "no";
  my $ask=$self->param("ask") ? 1 : 0;
  my $uid=$self->param("uid") // "";
  my $pass=$self->param("password") // "";
  my $no=sub { $result="fail"; $msg=$_[0]; return 0 };
  # Anyone in the network would have that user's access.
  return $no->($TEXT{'rsyncd_user_needs_password'}) if $uid ne "" && !$ask;
  return $no->($TEXT{'rsyncd_failed'}) if $uid ne "" && !grep { $_ eq $uid } people();
  return $no->($TEXT{'rsyncd_password_needed'}) if $ask && $pass eq "" && !$share->{password};
  my $new=$ask && $pass ne "";
  return $no->($TEXT{'rsyncd_password_bad'}) if $new && (length($pass) < 8 || length($pass) > 128 || $pass =~ /[\x00-\x1f\x7f]/);

  my $conf=root_read($addon->{config});
  return $no->($TEXT{'rsyncd_failed'}) unless defined $conf;
  # The password first: a share that asks for one it doesn't have lets nobody in.
  return $no->($TEXT{'rsyncd_failed'}) if $new && !root_feed(encode('UTF-8',$pass)."\n",'rsyncd','password',$name);
  my $text="#### $name ####\n[$name]\npath = ".get_mount_dir()."/$vol\nread only = $readonly\n"
    .($ask ? "auth users = $name\nsecrets file = $SECRETS\n" : "")
    .($uid ne "" ? "uid = $uid\ngid = *\n" : "")."comment = $name\n";
  $conf=drop_block($conf,qr/^#### \Q$name\E ####\s*$/,qr/^comment = \Q$name\E\s*$/);
  $conf.="\n" if $conf ne "" && $conf !~ /\n\z/;
  if (!root_write($addon->{config},$conf.$text)) {
   root_do('rsyncd','no-password',$name) if $new && !$share->{password};
   return $no->($TEXT{'rsyncd_failed'});
  }
  root_do('rsyncd','no-password',$name) if !$ask && $share->{password};
  # (rsync reads its config again at each connection: nothing to restart.)
  return 1;
}

1;
