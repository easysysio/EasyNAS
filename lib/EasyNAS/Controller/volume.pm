package EasyNAS::Controller::Volume;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;
use POSIX qw(strftime);
use Time::Local qw(timegm);


# The outcome of the last action, also read by the setup wizard (wizard.pm),
# which runs the same create functions.
our $msg;
our $result;
my $addon = get_addon_info("volume");
my %TEXT=get_lang_text($addon->{'name'});
my $mount_dir=get_mount_dir();
my $conf_cron=get_conf_cron();

# A volume's scheduled snapshots (easynas-root snap): where they are, and
# their schedule. (The tests point the schedule elsewhere.)
our $SNAP_CONF = '/etc/easynas/snapshots';
my $FS_RE  = qr/[A-Za-z0-9_][A-Za-z0-9_-]{0,63}/;
my $VOL_RE = qr/[A-Za-z0-9_][A-Za-z0-9._-]{0,63}/;
my $STAMP_RE = qr/\@GMT-(\d{4})\.(\d\d)\.(\d\d)-(\d\d)\.(\d\d)\.(\d\d)/;
my %KEEP_MAX = (hourly => 168, daily => 366, weekly => 260);

# The volume's snapshots, newest first: [name, time, taken by hand].
sub snapshots_of {
  my ($fs,$vol)=@_;
  my $sd="$mount_dir/$fs/.easynas-snapshots/$vol";
  opendir(my $dh, $sd) or return ();
  my %manual;
  if (!-l "$sd/.manual" && open(my $mf, '<', "$sd/.manual")) {
    while (<$mf>) { $manual{$1}=1 if /^($STAMP_RE)\s*$/ }
    close $mf;
  }
  my @s;
  for (readdir $dh) {
    next unless /^$STAMP_RE$/;
    my $t = eval { timegm($6,$5,$4,$3,$2-1,$1) } // next;
    push @s, [$_, $t, $manual{$_} ? 1 : 0];
  }
  closedir $dh;
  return sort { $b->[1] <=> $a->[1] } @s;
}
# Its schedule: (hourly => n, daily => n, weekly => n), all 0 when none.
sub schedule_of {
  my ($fs,$vol)=@_;
  my %k = (hourly => 0, daily => 0, weekly => 0);
  if (open(my $fh, '<', "$SNAP_CONF/$fs/$vol")) {
    while (<$fh>) { $k{$1} = $2 if /^(hourly|daily|weekly)=(\d{1,3})$/ }
    close $fh;
  }
  return %k;
}

# The volume's quota: undef when quotas are off on its file system, else
# [bytes counted, limit in bytes or undef].
sub quota_of {
  my ($fs,$vol)=@_;
  my $q=fs_quotas("$mount_dir/$fs") or return undef;
  my $id;
  for (root_query('subvolumes',"$mount_dir/$fs")) {
    if (/^ID (\d+) .* path (\S+)$/ && $2 eq $vol) { $id=$1; last }
  }
  return (defined $id && $q->{$id}) ? $q->{$id} : [0, undef];
}
my %UNIT = (GB => 1024**3, TB => 1024**4);
# A size limit as typed ("1.5", "2,5", or empty for none) in bytes, or
# "none"; undef when it is not a size.
sub limit_bytes {
  my ($n,$unit)=@_;
  $n //= '';
  $n =~ s/^\s+|\s+$//g;
  $n =~ s/,/./;
  return 'none' if $n eq '';
  return undef if $n !~ /^\d{1,6}(?:\.\d{1,3})?$/ || !$UNIT{$unit // ''} || $n <= 0;
  return int($n*$UNIT{$unit});
}

# Who a volume can belong to: the NAS's users or groups, then root, which the
# add-ons that run as root need (containers, MariaDB, iSCSI targets).
# A volume's owner: a user or group users_info/groups_info list (an added
# domain account the domain no longer has can't own one), and root.
sub owners (%known) {
  return [(grep { $_ ne 'root' && (ref $known{$_} ? $known{$_}[-1] // '' : '') ne 'missing' } sort keys %known), 'root'];
}

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action'); 
  $msg="";
  $result="";
  

  $self->stash(addon => $addon,
               TEXT =>\%TEXT);

##### createvol #######	     
 if (defined $action && $action eq "createvol")
 {
   createvol($self);
 }

##### savevol #####
 if (defined $action && $action eq "savevol")
 {
   savevol($self);
 }

####### deletevol ######
 if (defined $action && $action eq "deletevol") 
 {
  deletevol($self);
 }

####### the volume's size limit (its quota) ######
 if (defined $action && $action eq "savelimit")
 {
  $action=save_limit($self) ? "settingsmenu" : "";
 }

####### snapshots: the schedule, take one now, delete one, copy one ######
# (The volume's settings page again, with what happened; the camera in the
# list takes one and stays on the list.)
 if (defined $action && $action =~ /^snap(?:save|delete|copy|take|rollback)$/)
 {
  # (A volume that can't be one: the list, with why.)
  my $back=($self->param('back') // '') eq 'list';
  $action=snap_action($self,$action) && !$back ? "settingsmenu" : "";
 }

 

 ###### createvolmenu #######
 if (defined $action && $action eq "createvolmenu") 
 {
   my %users=users_info();
   my %groups=groups_info();
   my %fs=fs_info();
   
   if (keys %fs) {
    # Those with quotas: a new volume there can be given a size limit.
    my %quotas;
    for my $f (keys %fs) {
     $quotas{$f}=1 if $f ne "ROOT" && $f =~ /^$FS_RE$/ && (mounted($f) // "") eq "Mounted" && fs_quotas("$mount_dir/$f");
    }
    # A new volume starts as the setup wizard makes one: root's, shared
    # (read and write) by "users", everyone on this NAS.
    $self->stash(users => owners(%users),
	        groups => owners(%groups),
	        group_default => get_group_default(),
		quota_fs => \%quotas,
		keep_max => \%KEEP_MAX,
		filesystems => \%fs);
    $self->render(template => 'easynas/volume_create');
    return;
   }
   else {
    $result="fail";
    $msg=$TEXT{'vol_no_fs'};
   }
 }


##### settings #####
 if (defined $action && $action eq "settingsmenu")
 {
  my %users=users_info();
  my %groups=groups_info();
  my $vol=$self->param("vol");
  my $fs=$self->param("fs");
  if (!defined $vol || !defined $fs || $vol !~ /^$VOL_RE$/ || $fs !~ /^$FS_RE$/) {
   $self->redirect_to('/volume');
   return;
  }
  my $location;
  my $dir;
  my $userp;
  my $groupp;
  my $otherp;
  my $uowner;
  my $gowner;
  my $userid;
  my $groupid;
  my $dirname = "$mount_dir/$fs/$vol";
  my $perm    = sprintf '%04o', (stat($dirname))[2] & 07777;

  ### get current permmision ###
    if (substr($perm, 1, 1) eq 7 || substr($perm, 1, 1) eq 6 )
    {
	$userp = "read&write";
    }
    if (substr($perm, 1, 1) eq 5 || substr($perm, 1, 1) eq 4 )
    {
	$userp = "read";
    }
    if (substr($perm, 1, 1) eq 0 )
    {
	$userp = "deny";
    }
    if (substr($perm, 2, 1) eq 7 || substr($perm, 2, 1) eq 6 )
    {
	$groupp = "read&write";
    }
    if (substr($perm, 2, 1) eq 5 || substr($perm, 2, 1) eq 4  )
    {
	$groupp = "read";
    }
    if (substr($perm, 2, 1) eq 0 )
    {
	$groupp = "deny";
    }
    if (substr($perm, 3, 1) eq 7 || substr($perm, 3, 1) eq 6)
    {
	$otherp = "read&write";
    }
    if (substr($perm, 3, 1) eq 5 || substr($perm, 3, 1) eq 4 )
    {
	$otherp = "read";
    }
    if (substr($perm, 3, 1) eq 0 )
    {
	$otherp = "deny";
    }

    ### get current owner ###
    $userid  = (stat($dirname))[4];
    $groupid = (stat($dirname))[5];
    $uowner  = (getpwuid $userid)[0] // '';
    $gowner  = (getgrgid $groupid)[0] // '';
    # An owner the list doesn't have (a deleted user's number): root, rather
    # than whoever happens to be first.
    $uowner  = 'root' unless $users{$uowner};
    $gowner  = 'root' unless $groups{$gowner};


  my %schedule=schedule_of($fs,$vol);
  my $scheduled=grep { $_ } values %schedule;
  # Off: what is offered when it is turned on.
  %schedule=(hourly => 24, daily => 14, weekly => 8) unless $scheduled;
  my $quota=quota_of($fs,$vol);
  my ($limit,$unit)=('','GB');
  if ($quota && $quota->[1]) {
   $unit=$quota->[1] >= $UNIT{TB} && $quota->[1] % ($UNIT{TB}/1024) == 0 ? 'TB' : 'GB';
   ($limit=sprintf('%.2f',$quota->[1]/$UNIT{$unit})) =~ s/\.?0+$//;
  }
  $self->stash(quota => $quota,
               quota_counted => $quota ? size_text($quota->[0]) : '',
               limit => $limit,
               limit_unit => $unit);
  $self->stash(snapshots => [snapshots_of($fs,$vol)],
               scheduled => $scheduled,
               schedule => \%schedule,
               keep_max => \%KEEP_MAX,
               result => $result,
               msg => $msg);
  # Who may open it is set on the Shared folders page: its owner and
  # permissions would take the list's place (&owner=1: that is wanted).
  my $access=folder_access($fs,$vol);
  $self->stash(listed => $access && $access->{list} && !$self->param('owner') ? 1 : 0);
  $self->stash(vol =>$vol,
  	       fs =>$fs,
       	       users => owners(%users),
               groups => owners(%groups),
       	       uowner => $uowner,
	       gowner => $gowner,
       	       userp => $userp,
	       groupp => $groupp,
	       otherp => $otherp);
  $self->render(template => 'easynas/volume_settings');
  return;
 
 }

##### menu #######
  my %volumes=vol_info();
  # Each volume's limit, where its file system has quotas: "1.2G of 10G".
  my (%limits,%q);
  for my $k (keys %volumes) {
   my ($id,$fs)=@{$volumes{$k}}[0,2];
   $q{$fs}=fs_quotas("$mount_dir/$fs") || 0 unless exists $q{$fs};
   my $l=$q{$fs} ? $q{$fs}{$id} : undef;
   $limits{$k}=sprintf($TEXT{'vol_limit_of'} // '%s of %s', size_text($l->[0]), size_text($l->[1])) if $l && $l->[1];
  }
  $self->stash(volumes =>\%volumes);
  $self->stash(limits =>\%limits);
  $self->stash(result => $result);
  $self->stash(msg => $msg);	
  $self->render(template => 'easynas/volume');
}

########### createvol ###############
sub createvol($self) {
 my $vol=$self->param("name");
 my $fs=$self->param("fs");
 my $user=$self->param("user");
 my $group=$self->param("group");
 my $user_perm=$self->param("user_perm") // "";
 my $group_perm=$self->param("group_perm") // "";
 my $others_perm=$self->param("others_perm") // "";
 my $rc;
 my $permission=0;
 if (!defined $vol || $vol eq '')
 { 
   $result="fail";
   $msg=$TEXT{'vol_no_vol_name'};
   return;
 }

 if (!defined $fs || $fs eq '') 
 {
  $result="fail";
  $msg=$TEXT{'vol_no_fs_selected'};
  return;
 }
 # The names become a path for root commands: keep them to safe shapes, and
 # the owner to accounts that exist.
 if ($vol !~ /^[A-Za-z0-9_][A-Za-z0-9._-]{0,63}$/ || $fs !~ /^[A-Za-z0-9_-]{1,64}$/)
 {
  $result="fail";
  $msg=$TEXT{'vol_bad_name'} || "A volume name has letters, digits, '.', '_' and '-', and starts with a letter, digit or '_'.";
  return;
 }
 # Its size limit, if any, and its snapshot schedule: checked before
 # anything is made.
 my $limit=limit_bytes($self->param("limit"),$self->param("unit") // 'GB');
 if (!defined $limit)
 {
  $result="fail";
  $msg=$TEXT{'vol_limit_bad'};
  return;
 }
 my ($snap_on,@keep)=snap_keep($self);
 if (!defined $snap_on)
 {
  $result="fail";
  $msg=$TEXT{'vol_snap_bad'};
  return;
 }
 $user  = "root" if (!defined $user  || $user  eq "");
 $group = "root" if (!defined $group || $group eq "");
 # (defined: they give the account's number here, and root's is 0.)
 if (!defined getpwnam($user) || !defined getgrnam($group))
 {
  $result="fail";
  $msg=$TEXT{'vol_bad_owner'} || "The owner must be an existing user and group.";
  return;
 }
 if ($user_perm eq "read")
 {
  $permission = $permission+500;
 }
 if ($user_perm eq "read&write")
 {
  $permission = $permission+700;
 }
 if ($group_perm eq "read")
 {
  $permission = $permission+50;
 }
 if ($group_perm eq "read&write")
 {
  $permission = $permission+70;
 }
 if ($others_perm eq "read")
 {
  $permission = $permission+5;
 }
 if ($others_perm eq "read&write")
 {
  $permission = $permission+7;
 } 

 my ($ok,$out)=root_do('vol','create',$fs,$vol);
 if(!$ok)
 {
   write_log("volume","ERROR","volume $fs/$vol not created: $out");
   $result="fail";
   $msg=$TEXT{'vol_not_created'} || "The volume was not created. Is the filesystem mounted, and is the name free?";
 }
 else 
 {
   ($ok,$out)=root_do('vol','owner',$fs,$vol,$user,$group,sprintf("%03d",$permission));
   write_log("volume","ERROR","volume $fs/$vol: owner not set: $out") unless $ok;
   write_log("volume","INFO","volume $fs/$vol created");
   $result="success";
   $msg=$TEXT{'vol_created'};
   if ($limit ne 'none')
   {
    ($ok,$out)=root_do('vol','limit',$fs,$vol,$limit);
    write_log("volume",$ok ? "INFO" : "ERROR","size limit of $fs/$vol: $limit bytes".($ok ? "" : ": not set: $out"));
    $msg.=" ".$TEXT{'vol_limit_failed'} unless $ok;
    root_do('sizes') if $ok;
   }
   if ($snap_on)
   {
    ($ok,$out)=root_do('snap','set',$fs,$vol,@keep);
    write_log("volume",$ok ? "INFO" : "ERROR","snapshots of $fs/$vol: ".($ok ? "keep @keep (hourly, daily, weekly)" : "schedule not saved: $out"));
    $msg.=" ".$TEXT{'vol_snap_failed'} unless $ok;
   }

 }
 return;
}

########### savevol #############
sub savevol($self) {
 my $vol=$self->param("vol");
 my $fs=$self->param("fs");
 my $user=$self->param("user");
 my $group=$self->param("group");
 my $user_perm=$self->param("user_perm") // "";
 my $group_perm=$self->param("group_perm") // "";
 my $others_perm=$self->param("others_perm") // "";
 my $rc;
 my $permission=0;
 if ($user_perm eq "read")
 {
  $permission = $permission+500;
 }
 if ($user_perm eq "read&write")
 {
  $permission = $permission+700;
 }
 if ($group_perm eq "read")
 {
  $permission = $permission+50;
 }
 if ($group_perm eq "read&write")
 {
  $permission = $permission+70;
 }
 if ($others_perm eq "read")
 {
  $permission = $permission+5;
 }
 if ($others_perm eq "read&write")
 {
  $permission = $permission+7;
 }
 $user  = "root" if (!defined $user  || $user  eq "");
 $group = "root" if (!defined $group || $group eq "");
 my ($ok,$out)=root_do('vol','owner',$fs,$vol,$user,$group,sprintf("%03d",$permission));
 if (!$ok) {
  write_log("volume","ERROR","volume $fs/$vol: owner not set: $out");
  $result="fail";
  $msg=$TEXT{'vol_not_saved'} || "The volume's owner and permissions were not changed.";
  return;
 }
 $result="success";
 $msg=$TEXT{'vol_saved'};
 return;
}

##### the size limit #####
sub save_limit {
 my ($self)=@_;
 my $vol=$self->param("vol") // '';
 my $fs=$self->param("fs") // '';
 if ($vol !~ /^$VOL_RE$/ || $fs !~ /^$FS_RE$/ || $fs eq 'ROOT' || $fs eq 'BOOT') {
  $result="fail"; $msg=$TEXT{'vol_bad_name'};
  return 0;
 }
 my $bytes=limit_bytes($self->param('limit'),$self->param('unit') // 'GB');
 if (!defined $bytes) {
  $result="fail"; $msg=$TEXT{'vol_limit_bad'};
  return 1;
 }
 my ($ok,$out)=root_do('vol','limit',$fs,$vol,$bytes);
 write_log("volume",$ok ? "INFO" : "ERROR","size limit of $fs/$vol: ".($bytes eq 'none' ? 'none' : "$bytes bytes").($ok ? "" : ": not set: $out"));
 $result=$ok ? "success" : "fail";
 $msg=$TEXT{!$ok ? 'vol_limit_failed' : $bytes eq 'none' ? 'vol_limit_none' : 'vol_limit_saved'};
 # Its Samba shares give the limit as their size (at once, not at the next
 # minute's easynas-sizes.timer); shares saved before 2.2.0 get the line.
 if ($ok) {
  update_shares($fs,$vol);
  root_do('sizes');
 }
 return 1;
}

##### scheduled snapshots #####
# The schedule on a form (scheduled, hourly, daily, weekly): (on, hourly,
# daily, weekly), all 0 when off; (undef) when a number is out of range.
sub snap_keep {
 my ($self)=@_;
 my $on=($self->param('scheduled') // '') eq '1';
 my @k;
 for my $p (qw(hourly daily weekly)) {
  my $n=$self->param($p) // '';
  $n =~ s/^\s+|\s+$//g;
  $n=0 if !$on || $n eq '';
  return (undef) if $n !~ /^(0|[1-9][0-9]{0,2})$/ || $n > $KEEP_MAX{$p};
  push @k, $n;
 }
 $on=0 unless grep { $_ } @k;
 return ($on,@k);
}
sub snap_action {
 my ($self,$action)=@_;
 my $vol=$self->param("vol") // '';
 my $fs=$self->param("fs") // '';
 if ($vol !~ /^$VOL_RE$/ || $fs !~ /^$FS_RE$/ || $fs eq 'ROOT' || $fs eq 'BOOT') {
  $result="fail"; $msg=$TEXT{'vol_bad_name'};
  return 0;
 }
 snap_do($self,$action,$fs,$vol);
 return 1;
}
sub snap_do {
 my ($self,$action,$fs,$vol)=@_;
 if ($action eq 'snapsave') {
  my ($on,@k)=snap_keep($self);
  if (!defined $on) {
   $result="fail"; $msg=$TEXT{'vol_snap_bad'};
   return;
  }
  my ($ok,$out)=root_do('snap','set',$fs,$vol,@k);
  if (!$ok) {
   write_log("volume","ERROR","snapshots of $fs/$vol: schedule not saved: $out");
   $result="fail"; $msg=$TEXT{'vol_snap_failed'};
   return;
  }
  write_log("volume","INFO","snapshots of $fs/$vol: ".($on ? "keep @k (hourly, daily, weekly)" : "no schedule"));
  update_shares($fs,$vol) if $on;
  $result="success"; $msg=$TEXT{$on ? 'vol_snap_saved' : 'vol_snap_off'};
  return;
 }
 if ($action eq 'snaptake') {
  my ($ok,$out)=root_do('snap','take',$fs,$vol);
  write_log("volume",$ok ? "INFO" : "ERROR","snapshot of $fs/$vol ".($ok ? "taken by hand" : "not taken: $out"));
  update_shares($fs,$vol) if $ok;
  $result=$ok ? "success" : "fail";
  $msg=sprintf($TEXT{$ok ? 'vol_snap_taken' : 'vol_snap_take_failed'},"$fs/$vol");
  return;
 }
 my $name=$self->param('snapshot') // '';
 if ($name !~ /^$STAMP_RE$/) {
  $result="fail";
  $msg=$action eq 'snaprollback' ? sprintf($TEXT{'vol_snap_rollback_failed'},"$fs/$vol")
      : $TEXT{$action eq 'snapdelete' ? 'vol_snap_delete_failed' : 'vol_snap_copy_failed'};
  return;
 }
 if ($action eq 'snaprollback') {
  my ($snap)=grep { $_->[0] eq $name } snapshots_of($fs,$vol);
  my $when=strftime('%Y-%m-%d %H:%M', localtime($snap ? $snap->[1] : time));
  my ($ok,$out)=root_do('snap','rollback',$fs,$vol,$name);
  write_log("volume",$ok ? "INFO" : "ERROR","$fs/$vol ".($ok ? "rolled back to snapshot $name" : "not rolled back to $name: $out"));
  if ($ok) {
   # Samba and NFS had the old one open: they serve the volume again.
   for my $ad ("samba","nfs") {
    my $info=get_addon_info($ad);
    my $svc=ref $info ? $info->{service} : undef;
    service_ctl('restart',$svc) if $svc && get_service_status($svc);
   }
   $result="success"; $msg=sprintf($TEXT{'vol_snap_rolled_back'},"$fs/$vol",$when);
  }
  elsif (($out // '') =~ /is in use(?: by|: mounted at) ([^\n]+)/) {
   $result="fail"; $msg=sprintf($TEXT{'vol_snap_rollback_busy'},"$fs/$vol",$1);
  }
  else {
   $result="fail"; $msg=sprintf($TEXT{'vol_snap_rollback_failed'},"$fs/$vol");
  }
  return;
 }
 if ($action eq 'snapdelete') {
  my ($ok,$out)=root_do('snap','delete',$fs,$vol,$name);
  write_log("volume",$ok ? "INFO" : "ERROR","snapshot $name of $fs/$vol ".($ok ? "deleted" : "not deleted: $out"));
  $result=$ok ? "success" : "fail";
  $msg=$TEXT{$ok ? 'vol_snap_deleted' : 'vol_snap_delete_failed'};
  return;
 }
 # A copy: a new volume named after the volume and when the snapshot was
 # taken (local time).
 my ($snap)=grep { $_->[0] eq $name } snapshots_of($fs,$vol);
 my $new=substr($vol,0,48).'-'.strftime('%Y%m%d-%H%M', localtime($snap ? $snap->[1] : time));
 my ($ok,$out)=root_do('snap','copy',$fs,$vol,$name,$new);
 write_log("volume",$ok ? "INFO" : "ERROR","snapshot $name of $fs/$vol ".($ok ? "copied to $fs/$new" : "not copied: $out"));
 $result=$ok ? "success" : "fail";
 $msg=$ok ? sprintf($TEXT{'vol_snap_copied'},"$fs/$new") : $TEXT{'vol_snap_copy_failed'};
}

# The Samba shares of the volume show its snapshots as Previous Versions, and
# its size limit as their size: shares saved before 2.2.0 get the lines for
# it now (the Samba page writes them in every share it saves since).
sub update_shares {
 my ($fs,$vol)=@_;
 my $samba=get_addon_info("samba");
 my $config=ref $samba ? $samba->{config} : undef;
 return unless $config;
 my $conf=root_read($config);
 return unless defined $conf;
 my $new=samba_previous_versions($conf,"$mount_dir/$fs/$vol");
 return if $new eq $conf;
 if (root_write($config,$new)) {
  write_log("volume","INFO","the Samba shares of $fs/$vol show its snapshots and size limit");
  service_ctl('restart',$samba->{service}) if $samba->{service} && get_service_status($samba->{service});
 }
 else {
  write_log("volume","WARNING","the Samba shares of $fs/$vol: Previous Versions and size not added");
 }
}

##### deletevol #####
sub deletevol($self) {
 my $vol=$self->param("vol");
 my $fs=$self->param("fs");
 my ($ok,$out)=root_do('vol','delete',$fs,$vol);
 if (!$ok)
 {
  write_log("volume","ERROR","volume $fs/$vol not deleted: $out");
  $result="fail";
  $msg=$TEXT{'vol_faild_to_delete'};
 }
 else 
 {
  # Its jobs in easynas.cron (snapshots, ...) go with it.
  my $cron=root_read($conf_cron);
  my $kept=join('', grep { !/ \Q$mount_dir\/$fs\/$vol\E / } split /^/, $cron // "");
  if (defined $cron && $kept ne $cron && root_write($conf_cron,$kept))
  {
    service_ctl('restart','cron.service');
  }
  $result="success";
  $msg=$TEXT{'vol_deleted'};
 }
 return;
}

1;
