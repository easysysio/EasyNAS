package EasyNAS::Controller::Nfs;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;


# The outcome of the last action, also read by the Shared folders page
# (folders.pm), which runs the same functions.
our $msg;
our $result;
my $addon = get_addon_info("nfs");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

# Start NFS now and at boot.
sub nfs_start {
  service_ctl('start','rpcbind.service');
  service_ctl('enable','rpcbind.service');
  service_ctl('start',$service);
  service_ctl('enable',$service);
  write_log($addon->{"name"},"INFO","NFS Service started");
}

# Is the volume "fs/volume" exported? ($conf: the exports, when read already)
sub exported {
  my ($vol,$conf)=@_;
  $conf //= root_read($addon->{config}) // "";
  my $path=get_mount_dir()."/$vol";
  return $conf =~ /^\Q$path\E\s/m ? 1 : 0;
}

# Export the volume in the form ("vol", and "per": rw or ro). Sets
# $result/$msg.
sub add_export ($self) {
  my $vol=$self->param("vol") // "";
  my $per=$self->param("per") // "";
  my $path=get_mount_dir()."/$vol";
  if ($vol !~ m{^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$} || $vol =~ /\.\./ || $per !~ /^(?:rw|ro)$/) {
   $result="fail";
   $msg=$TEXT{'nfs_bad_input'} || "Pick a folder from the list.";
  }
  elsif (exported($vol)) {
   $result="fail";
   $msg=$TEXT{'nfs_exists'};
  }
  # Ownership belongs to the volume (set in Volume settings); NFS has no
  # per-share identity mapping, so the export just serves the directory
  # with whatever owner/group/permissions the volume carries.
  elsif (!root_append($addon->{config},"$path *($per,sync,no_subtree_check)\n")) {
   $result="fail";
   $msg=$TEXT{'nfs_failed'} || "The share could not be saved.";
  }
  else {
   write_share_marker($path,"nfs","$path *($per,sync,no_subtree_check)");
   root_do('nfs','reexport');
   service_ctl('restart',$service) if get_service_status($service);
   write_log($addon->{"name"},"INFO","NFS share was added");
  }
}

# Withdraw the volume "fs/volume". 1 when it is.
sub remove_export {
  my ($vol)=@_;
  my $path=get_mount_dir()."/$vol";
  my $conf=($vol =~ m{^[A-Za-z0-9_-]+/([A-Za-z0-9._-]+)$} && $1 !~ /^\.\.?$/) ? root_read($addon->{config}) : undef;
  return 0 unless defined $conf
      && root_write($addon->{config}, join('', grep { !/^\Q$path\E\s/ } split /^/, $conf));
  remove_share_marker($path,"nfs");
  root_do('nfs','reexport');   # -ra: the deleted share is withdrawn too
  service_ctl('reload',$service) if get_service_status($service);
  write_log($addon->{"name"},"INFO","NFS share was deleted");
  return 1;
}

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action');
  my $mount_dir=get_mount_dir();
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

##### nfson #####
 if (defined($action) && $action eq "nfson") {
  nfs_start();
 }

#### nfsoff #####
 if (defined($action) && $action eq "nfsoff") {
  service_ctl('stop',$service);
  service_ctl('disable',$service);
  service_ctl('stop','rpcbind.service');
  service_ctl('disable','rpcbind.service');
  write_log($addon->{"name"},"INFO","NFS Service stopped");
 }

##### create menu #####
 if (defined($action) && $action eq "createmenu") {
  my %vol = vol_info();
  $self->stash(volumes => \%vol);
  $self->render(template => 'easynas/nfs_create');
  return;
 }

##### add share #####
 if (defined($action) && $action eq "add") {
  add_export($self);
 }

##### delete share #####
 if (defined($action) && $action eq "delete") {
  if (!remove_export(($self->param("fs") // "")."/".($self->param("vol") // ""))) {
   $result="fail";
   $msg=$TEXT{'nfs_failed'} || "The share could not be saved.";
  }
 }

##### menu ######
  my $service_active=get_service_status($service);
  my @shares;
  my $path;
  my $fs;
  my $vol;
  my @nfs=grep { /^\Q$mount_dir\E\// } root_lines($addon->{config});
  foreach (@nfs)
  {
   ($path,undef)=split(" ",$_);
   (undef,undef,$fs,$vol)=split("/",$path);
   my $owner=`/usr/bin/stat -c '%U:%G' "$path" 2>/dev/null`;
   chomp $owner;
   push(@shares,{path=>$path,fs=>$fs,vol=>$vol,owner=>$owner});
  }
  $self->stash(service_active => $service_active,
	       shares => \@shares,
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/nfs');

}


1;
