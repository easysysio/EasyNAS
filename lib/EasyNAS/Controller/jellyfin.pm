package EasyNAS::Controller::Jellyfin;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# Jellyfin runs in a container (easynas-jellyfin.service). Everything about it
# that needs root is in startup/jellyfin-helper.sh: the volume it is kept on
# (which it makes itself, on the filesystem picked here), which volumes it may read, downloading and updating it. Its own settings, library
# and accounts are in its own web interface, on port 8096.

my $msg;
my $result;
my $addon = get_addon_info("jellyfin");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

our $PORT = 8096;
my $FS_RE  = qr{^[A-Za-z0-9_][A-Za-z0-9_-]*\z};
my $VOL_RE = qr{^[A-Za-z0-9_-]+/[A-Za-z0-9_][A-Za-z0-9_.-]*\z};

##### helper #####
# LIST form, no shell. The helper's exit status: 0 done, 3 the volume Jellyfin
# is kept on is not root's alone, anything else failed.
sub helper {
 return system("/usr/bin/sudo","/easynas/startup/jellyfin-helper.sh",@_) >> 8;
}

##### status #####
# (volume => "fs/vol" or "", version => , media => [...], state => ,
#  update => the newer version there is, "none" or "unknown")
sub status {
 my %s=(volume=>"", version=>"", media=>[], state=>"idle", update=>"unknown");
 foreach (`/usr/bin/sudo /easynas/startup/jellyfin-helper.sh status 2>/dev/null`) {
  chomp;
  my ($k,$v)=/^(volume|version|media|state|update)=(.*)$/ or next;
  if ($k eq "media") { push @{$s{media}}, $v; } else { $s{$k}=$v; }
 }
 return %s;
}

##### readable #####
# Whether Jellyfin can read the volume: it has the rights of the volume's
# group, and of everyone; with an access list (the Shared folders page) those
# of "users", every user of the NAS (startup/jellyfin-helper.sh, "run").
sub readable {
 my ($vol)=@_;
 my $access=folder_access(split m{/}, $vol, 2);
 if ($access && $access->{list}) {
  return (grep { $_->[0] eq 'group' && $_->[1] eq get_group_default() && $_->[2] ne 'no' } @{$access->{who}}) ? 1 : 0;
 }
 my @st=stat(get_mount_dir()."/$vol") or return 0;
 my ($mode,$gid)=@st[2,5];
 return 1 if ($mode & 0005) == 0005;
 return ($gid != 0 && ($mode & 0050) == 0050) ? 1 : 0;
}

##### view #####
sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
        return;
  }
  my $action=$self->param('action') // "";
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

 if ($action eq "jellyfinon") {
  if (service_ctl('start',$service)) {
   service_ctl('enable',$service);
   helper('clear');
   write_log($addon->{"name"},"INFO","Jellyfin started");
  } else {
   $result="fail"; $msg=$TEXT{'jellyfin_start_failed'};
  }
 }
 elsif ($action eq "jellyfinoff") {
  service_ctl('stop',$service);
  service_ctl('disable',$service);
  write_log($addon->{"name"},"INFO","Jellyfin stopped");
 }
 elsif ($action eq "install") { install($self); }
 elsif ($action eq "setmedia") {
  if (set_media($self)) { $result="success"; $msg=$TEXT{'jellyfin_media_saved'}; }
 }
 elsif ($action eq "update") {
  my $rc=helper('update');
  if ($rc==0) { write_log($addon->{"name"},"INFO","Jellyfin update started"); }
  else { $result="fail"; $msg=$TEXT{$rc==3 ? 'jellyfin_bad_owner' : 'jellyfin_update_failed'}; }
 }
 elsif ($action eq "check") {
  if (helper('check') != 0) { $result="fail"; $msg=$TEXT{'jellyfin_check_failed'}; }
 }

  my %s=status();
  my %vol=vol_info();
  # A volume Jellyfin was given stays on the list while its pool is away, so
  # that saving the list doesn't drop it unseen.
  my %media=map { $_ => 1 } @{$s{media}};
  # Jellyfin's own volume isn't offered: it is for the program.
  my @volumes=sort keys %{{ map { $_ => 1 } grep({ /$VOL_RE/ && $_ ne $s{volume} } keys %vol), keys %media }};
  my %fs=fs_info();

  # The address the browser used for EasyNAS, with Jellyfin's port.
  my $host=$self->req->url->to_abs->host // "";
  $host="[$host]" if $host =~ /:/ && $host !~ /^\[/;

  $self->stash(service_active => get_service_status($service),
	       jelly => \%s,
	       busy => $s{state} =~ /^(?:downloading|moving)$/ ? 1 : 0,
	       filesystems => [sort grep { /$FS_RE/ && $_ ne "ROOT" && $_ ne "BOOT" } keys %fs],
	       home_there => exists $vol{$s{volume}} ? 1 : 0,
	       folders => [sort grep { /$VOL_RE/ && !m{^(?:ROOT|BOOT)/} && $_ ne $s{volume} && !m{/jellyfin(?:-[2-5])?$} && !$media{$_} } keys %vol],
	       media_volumes => \@volumes,
	       media => \%media,
	       unreadable => [grep { !readable($_) } sort keys %media],
	       url => "http://$host:$PORT/",
	       port => $PORT,
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/jellyfin');
}

##### set_media #####
# The ticked volumes, in place of the ones before. 1 when saved.
sub set_media($self) {
 my @media=@{$self->every_param('media')};
 if (grep { !/$VOL_RE/ } @media) {
  $result="fail"; $msg=$TEXT{'jellyfin_bad_vol'}; return 0;
 }
 if (helper('media',@media) != 0) {
  $result="fail"; $msg=$TEXT{'jellyfin_media_failed'}; return 0;
 }
 write_log($addon->{"name"},"INFO","Jellyfin media volumes: ".(join(", ",@media) || "none"));
 return 1;
}

##### install #####
# Where to keep Jellyfin: a filesystem, for a folder of its own there (the first
# time with the media picked in the same form), or one of the admin's folders;
# or the folder it is on, again, after a download that failed.
sub install($self) {
 my $fs=$self->param("fs") // "";
 if ($fs !~ $FS_RE && $fs !~ $VOL_RE) {
  $result="fail"; $msg=$TEXT{'jellyfin_bad_fs'}; return;
 }
 return if $self->param("first") && !set_media($self);
 my $rc=helper('install',$fs);
 if ($rc==0) {
  write_log($addon->{"name"},"INFO","Jellyfin is being set up on $fs");
 } else {
  $result="fail"; $msg=$TEXT{$rc==3 ? 'jellyfin_bad_owner' : $rc==5 ? 'jellyfin_full' : $rc==6 ? 'jellyfin_on' : 'jellyfin_install_failed'};
 }
}

1;
