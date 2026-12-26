package EasyNAS::Controller::Dlna;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;


my $msg;
my $result;
my $addon = get_addon_info("dlna");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

# minidlna.conf with each key=value of %set in place of that key's line(s),
# or added at the end when the file has none. 1 when written.
sub set_config {
  my ($config,%set)=@_;
  my $conf=root_read($config);
  return 0 unless defined $conf;
  my $out="";
  for my $l (split /^/, $conf) {
   if ($l =~ /^([a-z_]+)=/ && exists $set{$1}) {
    next unless defined $set{$1};
    $l="$1=$set{$1}\n";
    $set{$1}=undef;
   }
   $out.=$l;
  }
  $out.="\n" if $out ne "" && $out !~ /\n\z/;
  $out.="$_=$set{$_}\n" for grep { defined $set{$_} } sort keys %set;
  return root_write($config,$out);
}

sub app_folder {
  my ($fs,$vol)=split m{/}, $_[0], 2;
  my $access=folder_access($fs,$vol);
  return $access && @{$access->{apps}} ? 1 : 0;
}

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

##### dlnaon #####
 if (defined($action) && $action eq "dlnaon") {
  service_ctl('enable',$service);
  service_ctl('start',$service);
  write_log($addon->{"name"},"INFO","DLNA Service started");
 }

#### dlnaoff #####
 if (defined($action) && $action eq "dlnaoff") {
  service_ctl('disable',$service);
  service_ctl('stop',$service);
  write_log($addon->{"name"},"INFO","DLNA Service stopped");
 }

##### media dir #####
 if (defined($action) && $action eq "update") {
  my $sel=$self->param("radio_sel") // "";
  my $vol=$self->param("vol") // "";
  my $fs=$self->param("fs") // "";
  my $dir="";
  if    ($sel eq "nas")                                        { $dir=$mount_dir; }
  elsif ($sel eq "fs"  && $fs  =~ m{^[A-Za-z0-9_-]+$})         { $dir="$mount_dir/$fs"; }
  elsif ($sel eq "vol" && $vol =~ m{^[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$}) { $dir="$mount_dir/$vol"; }
  if ($dir ne "" && !set_config($addon->{config}, media_dir=>$dir)) {
   $result="fail";
   $msg=$TEXT{'dlna_failed'} || "The settings could not be saved.";
  }
  elsif ($dir ne "") {
   if (get_service_status($service)) {
    service_ctl('restart',$service);
   }
   write_log($addon->{"name"},"INFO","DLNA media directory set to $dir");
  }
  else {
   $result="fail";
   $msg=$TEXT{'dlna_bad_input'} || "Select what to serve.";
  }
 }

##### settings #####
 if (defined($action) && $action eq "change") {
  my $port=$self->param("port") // "";
  my $host=$self->param("host") // "";
  my $scan=$self->param("rescan") // "";
  my $max=$self->param("max") // "";
  if ($port !~ /^\d+$/ || $port < 1 || $port > 65535
      || $host !~ /^[A-Za-z0-9_. -]{1,64}$/
      || $scan !~ /^\d+$/ || $scan < 1 || $scan > 9999
      || $max !~ /^\d{1,5}$/) {
   $result="fail";
   $msg=$TEXT{'dlna_bad_input'} || "Invalid settings.";
  }
  elsif (!set_config($addon->{config}, port=>$port, friendly_name=>$host,
                      notify_interval=>$scan, max_connections=>$max)) {
   $result="fail";
   $msg=$TEXT{'dlna_failed'} || "The settings could not be saved.";
  }
  else {
   if (get_service_status($service)) {
    service_ctl('restart',$service);
   }
   write_log($addon->{"name"},"INFO","DLNA settings updated");
  }
 }

##### menu ######
  # Current config values for the form.
  my %cfg=(media_dir=>"",port=>"",friendly_name=>"",notify_interval=>"",max_connections=>"");
  foreach (root_lines($addon->{config})) {
   if (/^(media_dir|port|friendly_name|notify_interval|max_connections)=(.*)$/) { $cfg{$1}=$2; }
  }
  # Which radio matches the current media_dir: whole NAS, one fs, or one volume.
  my $rel=$cfg{media_dir}; $rel =~ s{^\Q$mount_dir\E/?}{};
  my ($sel_nas,$sel_fs,$sel_vol)=("","","");
  if    ($rel eq "")      { $sel_nas="checked"; }
  elsif ($rel =~ m{/})    { $sel_vol="checked"; }
  else                    { $sel_fs="checked";  }
  my %fs = fs_info();
  my %vol = vol_info();
  # What it is to show but can't read: it runs as one of the NAS's users. (An
  # app's own folder is not media.)
  my @served = grep { $rel eq "" || $_ eq $rel || index($_,"$rel/") == 0 } sort keys %vol;
  my @unreadable = $cfg{media_dir} eq "" ? () : grep { !users_can_read($_) && !app_folder($_) } @served;
  $self->stash(service_active => get_service_status($service),
	       cfg => \%cfg, cur => $rel,
	       sel_nas => $sel_nas, sel_fs => $sel_fs, sel_vol => $sel_vol,
	       unreadable => \@unreadable,
	       filesystems => \%fs, volumes => \%vol,
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/dlna');
}

1;
