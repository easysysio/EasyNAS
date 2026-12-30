package EasyNAS::Controller::Volume;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;
use POSIX qw(strftime);
use Time::Local qw(timegm);

# What is done to a volume -- a Btrfs subvolume, which the pages call a shared
# folder: make it, delete it, its owner and permissions, its size limit and
# its snapshots. It has no page of its own: the Shared folders page
# (folders.pm) and the setup wizard (wizard.pm) call these, each with its form
# as the request's parameters.

# The outcome of the last action.
our $msg;
our $result;
my %TEXT=get_lang_text("volume");
my $mount_dir=get_mount_dir();
my $conf_cron=get_conf_cron();

# A volume's scheduled snapshots (easynas-root snap): where they are, and
# their schedule. (The tests point the schedule elsewhere.)
our $SNAP_CONF = '/etc/easynas/snapshots';
my $FS_RE  = qr/[A-Za-z0-9_][A-Za-z0-9_-]{0,63}/;
my $VOL_RE = qr/[A-Za-z0-9_][A-Za-z0-9._-]{0,63}/;
my $STAMP_RE = qr/\@GMT-(\d{4})\.(\d\d)\.(\d\d)-(\d\d)\.(\d\d)\.(\d\d)/;
our %KEEP_MAX = (hourly => 168, daily => 366, weekly => 260);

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
  $msg=$TEXT{'vol_bad_name'} || "A folder name has letters, digits, '.', '_' and '-', and starts with a letter, digit or '_'.";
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
   $msg=$TEXT{'vol_not_created'} || "The folder was not created. Is the filesystem mounted, and is the name free?";
 }
 else 
 {
   ($ok,$out)=root_do('vol','owner',$fs,$vol,$user,$group,sprintf("%03d",$permission));
   if (!$ok)
   {
    # As it was made anyone on the NAS can read it: not one to leave there.
    write_log("volume","ERROR","volume $fs/$vol: owner not set: $out");
    my ($gone,$why)=root_do('vol','delete',$fs,$vol);
    write_log("volume",$gone ? "INFO" : "ERROR","volume $fs/$vol ".($gone ? "deleted again" : "not deleted again: $why"));
    $result="fail";
    $msg=$gone ? $TEXT{'vol_owner_failed'} : sprintf($TEXT{'vol_owner_failed_left'},"$fs/$vol");
    return;
   }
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
  $msg=$TEXT{'vol_not_saved'} || "The folder's owner and permissions were not changed.";
  return;
 }
 $result="success";
 $msg=$TEXT{'vol_saved'};
 write_log("volume","INFO","volume $fs/$vol: owner $user, group $group, mode ".sprintf("%03d",$permission));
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
   ($result,$msg)=("fail","$msg $TEXT{'vol_snap_access_inside'}") if inside_failed($out);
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
 ($result,$msg)=("fail","$msg $TEXT{'vol_snap_access_inside'}") if $ok && inside_failed($out);
}
# The folder itself has the access it is to have, but not what is in it.
sub inside_failed { return ($_[0] // '') =~ /who may open what is in it was not set/ ? 1 : 0 }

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
  $msg=sprintf($TEXT{'vol_delete_in_use'},$1) if $out =~ /is used by ([a-z, ]+)/;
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
