package EasyNAS::Controller::Disk;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;


my $msg;
my $result;
my $addon = get_addon_info("disk");
my %TEXT=get_lang_text($addon->{'name'});

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action'); 
  $msg="";
  $result=""; 
  $self->stash(addon => $addon,
		TEXT =>\%TEXT);

  ##### format #####
  if (defined $action && $action eq "format") {
   disk_format($self);
  }

###### clean_errs #####
  if (defined $action && $action eq "clean_errs") {
   clean_errs($self);
  }

 ###### healthmenu #####
 if (defined $action && $action eq "healthmenu") {
  my $disk=$self->param('disk') // "";
  my %health=health_info();
  # A pool can be on a partition (the system's is): it has counters of its own.
  if (!exists $health{$disk} && $disk =~ m{^/dev/[A-Za-z0-9]{2,32}$}) {
   $health{$disk}=["disk_unknown",device_errors($disk)];
  }
  my ($name)=$disk =~ m{^/dev/([A-Za-z0-9]{2,32})$};
  $self->stash(disk => $disk,
	       smart => (defined $name && smart_state($name)) || {},
	       health => \%health,
               result => $result,
               msg => $msg);
  $self->render(template => 'easynas/disk_health');
  return;
 }

  ##### menu ######

  my %disks=disk_info();
  my %health=health_info();
  # Those Format can do something with: nothing uses them.
  my %format=map { ($_ => 1) } grep { $disks{$_}[3] ne "disk_system" && !disk_busy($_) } keys %disks;
  $self->stash(disks =>\%disks,
               can_format =>\%format,
   	       health =>\%health,
               result => $result,
      	       msg => $msg );
  $self->render(template => 'easynas/disk'); 
}

###### format #######
sub disk_format($self) {

 my $disk = $self->param("disk");
 # The helper wipes only a disk nothing uses (mounted, swap, a pool's).
 my ($ok,$out) = root_do('disk','wipe',$disk // "");
 write_log("disk","ERROR","format $disk failed: $out") unless $ok;

 if (!$ok) {
  $result="fail";
  $msg=$TEXT{'disk_format_failed'};
  $msg.=". ".sprintf($TEXT{'fs_disk_still_member'},$1) if $out =~ /still belongs to the file system (\S+), /;
 }
 else {
  $result="success";
  $msg=$TEXT{'disk_format_success'}; 
 }
 return;
}


####### clean_errs ######
sub clean_errs($self)
{
  my $disk=$self->param("disk");
  my ($ok,$out)=root_do('fs','stats-reset',$disk // "");
  write_log("disk","ERROR","clearing the error counters of $disk failed: $out") unless $ok;

  if (!$ok) {
   $result="fail";
   $msg=$TEXT{'disk_clean_errs_failed'};
  }
  else {
   $result="success";
   $msg=$TEXT{'disk_clean_errs_success'};
  }

  return;
}


1;
