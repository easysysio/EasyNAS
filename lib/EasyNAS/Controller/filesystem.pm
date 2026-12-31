package EasyNAS::Controller::Filesystem;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

my $conf_cron=get_conf_cron();
# The outcome of the last action, also read by the setup wizard (wizard.pm),
# which runs the same create functions.
our $msg;
our $result;
my $addon = get_addon_info("filesystem");
my %TEXT=get_lang_text($addon->{'name'});

####### disk counts #######
# The disks a RAID level is meant to run on.
my %RAID_MIN = (single=>1, raid0=>2, raid1=>2, raid1c3=>3, raid1c4=>4, raid5=>3, raid6=>4, raid10=>4);
# The metadata a RAID 5/6 pool should have (as startup/easynas-root makes it).
my %META = (raid5=>'raid1', raid6=>'raid1c3');

####### input validation #######
# Every action interpolates the fs name (and often the uuid) into sudo shell
# commands, mountpoint paths and sed patterns -- restrict them to safe shapes
# before anything runs. On failure these set the standard fail message.
# How a file system without a name of its own is called here (fs_nameless).
my $UUID_RE = qr/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

sub valid_fs {
 my $fs=shift;
 return 1 if (defined $fs && $fs =~ /^[A-Za-z0-9_-]{1,64}$/);
 $result="fail";
 $msg=$TEXT{'fs_invalid_name'} || "Invalid file system name.";
 return 0;
}
sub valid_uuid {
 my $uuid=shift;
 return 1 if (defined $uuid && $uuid =~ /^[0-9a-fA-F-]{8,40}$/);
 $result="fail";
 $msg=$TEXT{'fs_invalid_name'} || "Invalid identifier.";
 return 0;
}

####### build_mount_opts #######
# One canonical mount-option builder for create + change-settings, from only
# the parts that are set: no empty ",," (mount rejects it) and no bogus
# "compress=none" (not a valid kernel option). Compression is whitelisted --
# the value reaches fstab and a shell command.
sub build_mount_opts {
 my ($access,$compress,$ssd,$defrag)=@_;
 my @opt;
 push @opt, (defined $access && $access eq "readonly") ? "ro" : "rw";
 push @opt, "compress=$compress"
   if (defined $compress && $compress =~ /^(?:lzo|zlib|zstd)$/);
 push @opt, "ssd", "discard", "noatime" if ($ssd);
 push @opt, "autodefrag"                if ($defrag);
 return join(",", @opt);
}

####### remount_opts #######
# The same for a file system that is mounted: a remount keeps every option it
# does not name, so those that are off are named too.
sub remount_opts {
 my ($access,$compress,$ssd,$defrag)=@_;
 my @opt=build_mount_opts($access,$compress,$ssd,$defrag);
 push @opt, "compress=no"                    unless ($opt[0] =~ /compress=/);
 push @opt, "nossd", "nodiscard", "relatime" unless ($ssd);
 push @opt, "noautodefrag"                   unless ($defrag);
 return join(",", @opt);
}

####### fstab_remove #######
# Remove the lines that name this mountpoint (" /mnt/<fs> ") from a file the
# root helper manages (/etc/fstab, easynas.cron). 1 when done.
sub fstab_remove {
 my ($fs,$file)=@_;
 my $mount_dir=get_mount_dir();
 my $text=root_read($file);
 return 0 unless defined $text;
 my $kept=join('', grep { !/ \Q$mount_dir\/$fs\E / } split /^/, $text);
 return 1 if $kept eq $text;
 return root_write($file,$kept);
}

####### fstab_line #######
# The pool's line in /etc/fstab, by label: it can't come out empty (as a UUID
# read from btrfs could), and it survives device reshuffles. The options after
# $optstr let the NAS start when a disk of the pool is missing, and keep the
# rest of the pool mounted when one goes: see startup/fstab-nofail.pl, which
# gives them to the lines older releases wrote.
sub fstab_line {
 my ($fs,$optstr)=@_;
 my $mount_dir=get_mount_dir();
 return "LABEL=$fs $mount_dir/$fs btrfs $optstr,nofail,x-systemd.before=local-fs.target,x-systemd.device-bound=no 0 0\n";
}

####### fstab_add #######
# Add it. 1 when done.
sub fstab_add {
 return root_append("/etc/fstab",fstab_line(@_));
}

####### deny_if_missing #######
# While a disk of it is missing, the first thing to do is to replace it: no
# work that rewrites the rest. 1 when denied.
sub deny_if_missing {
 my $fs=shift;
 return 0 unless (grep { $_->{missing} } fs_devices(root_query('btrfs-show',$fs)));
 $result="fail";
 $msg=$TEXT{'fs_missing_first'} || "A disk of this file system is missing. Replace it first.";
 return 1;
}

####### fs_do #######
# A change through the root helper; on failure log what it said and set the
# page's fail message. 1 when done.
our $said;     # what the helper said
sub fs_do {
 my ($what,$fail,@args)=@_;
 my ($ok,$out)=root_do(@args);
 $said=$out;
 return 1 if $ok;
 $out =~ s/\s+/ /g;
 write_log("filesystem","ERROR","$what failed: $out");
 $result="fail";
 $msg=$fail;
 # A disk of a mounted file system, back under another name.
 $msg.=" ".sprintf($TEXT{'fs_disk_still_member'},$1) if $out =~ /still belongs to the file system (\S+), /;
 return 0;
}

####### users_of #######
# What keeps a file system in use: add-ons ("lxc", "mariadb"...), programs.
sub users_of { return grep { /\S/ } map { s/\s+\z//r } root_query('using',$_[0]) }

####### detach_containers #######
# Virtualization lets go of its folder: 1 when done. Its helper refuses while
# there is a container, or one is being made.
sub detach_containers { return system('/usr/bin/sudo','-n','/easynas/startup/lxc-helper.sh','detach') == 0 ? 1 : 0 }

####### in_use #######
# 1, and the message says by what, while an add-on keeps something on the file
# system or a program still has it mounted (beside /mnt/<fs> itself).
# What is in @but doesn't count.
sub in_use {
 my ($fs,@but)=@_;
 my @who=grep { my $w=$_; !grep { $_ eq $w } @but } users_of($fs);
 return 0 unless @who;
 write_log("filesystem","WARNING","$fs is still in use by: @who");
 $result="fail";
 $msg=sprintf($TEXT{'fs_used_by'}, $fs, join(', ', map { $TEXT{"fs_user_$_"} // $_ } @who));
 return 1;
}

####### fs_op_info #######
# The background operation on a filesystem, as (type, percent, paused):
# ("balance", 42, 0), ("scrub", 10, 0), ("replace", 55, 0), ("remove", 70, 0),
# or () when idle.
# A paused balance still counts as an operation (the array is mid-rewrite).
sub fs_op_info {
 my $fs=shift;
 return () unless (mounted($fs) eq "Mounted");
 my $mount=fs_mount($fs);
 my @show=root_query('btrfs-show',$fs);
 my ($uuid)=join('',@show) =~ /uuid:\s*([0-9a-fA-F-]{36})/;
 my ($disk,$moved)=fs_removing($uuid,@show);
 return ("remove",$moved,0) if (defined $disk);
 my $out=root_query('status','balance',$mount);
 if ($out =~ /running|paused/i) {
  my $pct=($out =~ /(\d+)% left/) ? (100-$1) : "";
  return ("balance",$pct,($out =~ /paused/i) ? 1 : 0);
 }
 $out=root_query('status','scrub',$mount);
 if ($out =~ /running/i) {
  my $pct=($out =~ /\(([\d.]+)%\)/) ? int($1) : "";
  return ("scrub",$pct,0);
 }
 $out=root_query('status','replace',$mount);
 if ($out =~ /([\d.]+)% done/ && $out !~ /finished|never started|canceled/i) {
  return ("replace",int($1),0);
 }
 # Between its steps (replace, then balance) btrfs has nothing to show.
 return ("restore","",0) if (fs_restoring($uuid));
 return ();
}

####### fs_running_op #######
# Human-readable form of fs_op_info -- "balance 42%", "scrub (paused)" -- or
# "" when idle. Drives the in-progress badge and the deny_if_op lock.
sub fs_running_op {
 my $fs=shift;
 my ($type,$pct,$paused)=fs_op_info($fs);
 return "" unless (defined $type);
 my $s=$TEXT{"fs_op_$type"} || $type;
 $s.=" $pct%" if ($pct ne "");
 $s.=" (".($TEXT{'fs_paused'} || 'paused').")" if ($paused);
 return $s;
}

####### deny_if_op #######
# Refuse an action while a balance/scrub/replace runs on the filesystem --
# device operations rewrite the array and must not be stacked or reconfigured
# mid-flight. Sets the standard fail message; returns 1 when denied.
sub deny_if_op {
 my $fs=shift;
 my $op=fs_running_op($fs);
 return 0 if ($op eq "");
 $result="fail";
 $msg=($TEXT{'fs_op_running'} || "A background operation is running on this filesystem; settings are locked until it finishes")." ($op)";
 return 1;
}


sub view($self) {
    if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
    }
    my $action=$self->param('action'); 
    $msg="";
    $result="";
    # One without a name of its own: only a name, or deleting it.
    if (defined $action && ($self->param('fs') // '') =~ $UUID_RE && $action !~ /^(?:changename|deletefs)$/) {
     ($result,$msg,$action)=("fail",$TEXT{'fs_name_first'},undef);
    }
    $self->stash(addon => $addon,
                TEXT =>\%TEXT);


#--------- createfs ----------
    if (defined $action && $action eq "createfs") {
      &createfs($self);
    }


#---------deletefs ----------
    if (defined $action && $action eq "deletefs") {
      &deletefs($self);
    }       
        

#-------- Unmount ---------
    if (defined $action && $action eq "unmount") {
        &unmount($self);
    }

#-------- mount ---------
    if (defined $action && $action eq "mount") {
        &mount($self);
    }


#------- changesettings -------
   if (defined $action && $action eq "changesettings") {
        &changesettings($self);
    }

#-------ChangeName -------
   if (defined $action && $action eq "changename")  {
     &changename($self);
   }

#-------ChangeRaid -------
   if (defined $action && $action eq "changeraid")  {
     &changeraid($self);
   }

#------- Balance / Scrub (whole filesystem) -------
   if (defined $action && $action eq "Balance") { &balance($self); }
   if (defined $action && $action eq "Scrub")   { &scrub($self);   }

#------- How often it is checked (scrubbed) -------
   if (defined $action && $action eq "setcheck") { &setcheck($self); }

#------- Quotas: what each volume holds is counted, for its size limit -------
   if (defined $action && $action eq "setquota") { &setquota($self); }

#------- Pause / Resume / Stop a running operation -------
   if (defined $action && $action =~ /^(pauseop|resumeop|stopop)$/) {
     &opcontrol($self,$action);
     # Pause/resume keep the operation alive -- land back on its progress
     # view; stop falls through to the filesystem list.
     my $opfs=$self->param("fs");
     if ($action ne "stopop" && defined $opfs
         && $opfs =~ /^[A-Za-z0-9_-]{1,64}$/ && fs_running_op($opfs) ne "") {
       $self->redirect_to("/filesystem?action=progress&fs=$opfs");
       return;
     }
   }

#------- A disk that was missing is back -------
   if (defined $action && $action eq "restore")   { &restore($self); }

#------- Operation progress view -------
# Clicking a filesystem that has a balance/scrub/replace running lands here
# (instead of the locked settings page): a live progress bar with
# pause/resume/stop controls, auto-refreshing until the operation ends.
   if (defined $action && $action eq "progress") {
     my $fs=$self->param("fs");
     if (valid_fs($fs)) {
       my ($type,$pct,$paused)=fs_op_info($fs);
       if (defined $type) {
         $self->stash(fs_name => $fs, op_type => $type,
                      op_pct => $pct, op_paused => $paused,
                      result => $result, msg => $msg);
         $self->render(template => 'easynas/filesystem_progress');
         return;
       }
       # Operation finished -- fall through to the normal list.
     }
   }

#------- Per-disk actions -------
   if (defined $action && $action eq "removehd")  { &removehd($self);  }
   if (defined $action && $action eq "repairhd")  { &repairhd($self);  }
   if (defined $action && $action eq "addhd")     { &addhd($self);     }
   if (defined $action && $action eq "replacehd") { &replacehd($self); }

#------- Add / Replace disk selection menu -------
   if (defined $action && $action eq "display") {
     my $menu=$self->param("menu") // "";
     if ($menu eq "add_hd" || $menu eq "exchange") {
       my $fs=$self->param("fs");
       my $uuid=$self->param("uuid");
       my $olddisk=$self->param("disk");
       my %disks=disk_info();
       my @free_disks;
       foreach (sort(keys(%disks))) {
         push(@free_disks,$_." ".$disks{$_}[2]) if ($disks{$_}[3] eq "disk_free");
       }
       if (!@free_disks) {
         $result="fail";
         $msg=$TEXT{'no_free_disk'};
       }
       else {
         $self->stash(mode => ($menu eq "add_hd" ? "add" : "replace"),
                      fs_name => $fs, uuid => $uuid, olddisk => $olddisk,
                      freedisks => \@free_disks);
         $self->render(template => 'easynas/filesystem_disk');
         return;
       }
     }
   }



#--------- Create Menu ----------
    if (defined $action && $action eq "createfsmenu") {
      my %disks = disk_info();
      my $size;
      my $number_free = 0;  
      my @free_disks; 
      my %raid;

      foreach (sort(keys(%disks)))
      {
        if ($disks{$_}[3] eq "disk_free")
        {
            $size=$disks{$_}[2];
            push(@free_disks,$_." ".$size);
            $number_free++;
        }
      }
      if ($number_free eq 0)
      {
	$result="fail";     
	$msg=$TEXT{'no_free_disk'};
      }
      else 
      {
        $self->stash(freedisks => \@free_disks,
	             numberoffree => $number_free);
        $self->render(template => 'easynas/filesystem_create');
        return;
      }	
    }

#--------- settingsmenu ---------
    if (defined $action && $action eq "settingsmenu") {
      my $fs=$self->param("fs");
      my $uuid=$self->param("uuid");
      # Both feed shell commands below (raid_status, btrfs show) -- on a bad
      # value fall through to the main menu with the standard fail message.
      # While a balance/scrub/replace runs, settings are locked: show the
      # operation's progress view instead.
      if (valid_fs($fs) && fs_running_op($fs) ne "") {
        $self->redirect_to("/filesystem?action=progress&fs=$fs");
        return;
      }
      if (valid_fs($fs) && (!defined $uuid || $uuid eq "" || valid_uuid($uuid))) {
      # Current RAID profile, canonicalised to the radio values (single/raidN),
      # so the RAID tab pre-selects the level the filesystem is actually on.
      my $current_raid = lc(raid_status($fs) // "");
      $current_raid = "single" if ($current_raid eq "jbod" || $current_raid eq "");
      # Current live mount options, so the Settings tab reflects the real state
      # (compression, read-only, ssd, autodefrag) instead of hardcoded defaults.
      my $mount_dir = get_mount_dir();
      my $sdir = ($fs eq "ROOT") ? "/" : "$mount_dir/$fs";
      my $opts = "";
      foreach (mount_table()) {
        my ($dev,$mp,$type,$o) = @$_;
        if ($mp eq $sdir && $type eq "btrfs") { $opts=$o; last; }
      }
      # Not mounted: what it is mounted with at the next start. (Shown as all
      # off, a click on Apply would save that over it.)
      my $fstab = root_read("/etc/fstab");
      my ($saved) = ($fstab // "") =~ /^\S+\s+\Q$sdir\E\s+btrfs\s+(\S+)/m;
      $opts = $saved // "" if ($opts eq "");
      my %mopt = map { $_ => 1 } split(/,/,$opts);
      my $cur_compress = ($opts =~ /compress(?:-force)?=(\w+)/) ? $1 : "none";
      my $cur_ro     = $mopt{ro} ? 1 : 0;
      my $cur_ssd    = $mopt{ssd} ? 1 : 0;
      my $cur_defrag = $mopt{autodefrag} ? 1 : 0;
      my @show = root_query('btrfs-show', (defined $uuid && $uuid ne "") ? $uuid : $fs);
      my @devices = fs_devices(@show);
      my ($real_uuid) = join('',@show) =~ /uuid:\s*([0-9a-fA-F-]{36})/;
      my %health = health_info();
      my $number_disks = 0;
      my @fsdisks;
      # One row for each disk, also one that is missing.
      my $missing = 0;
      foreach my $d (@devices)
      {
	$number_disks++;
	$missing++ if ($d->{missing});
	my $disk = $d->{dev};
	my $status = $d->{missing} ? ($TEXT{'fs_disk_missing'} || 'Missing') : exists $health{$disk}
	             ? ($TEXT{$health{$disk}[0]} || $TEXT{'disk_used'} || 'Used')
	             : ($TEXT{'disk_used'} || 'Used');
	push @fsdisks, { number => $d->{id}, disk => $disk, missing => $d->{missing},
	                 size => $d->{size}, used => $d->{used}, status => $status,
	                 state => (exists $health{$disk} ? $health{$disk}[0] : '') };
      }
      # For the Status tab: what the File System page shows of it.
      my %all = fs_info();
      $self->stash( fs_name => $fs,
		    info => $all{$fs} || [],
		    room => room_for($all{$fs}),
		    uuid => $uuid,
		    check => fs_check($real_uuid),
		    is_mounted => (mounted($fs) eq "Mounted" ? 1 : 0),
		    number_disks => $number_disks,
		    current_raid => $current_raid,
		    # A RAID 5/6 pool made before 2.1.1 has its metadata at its own
		    # level: what it should be, to offer moving it.
		    meta_fix => ($META{$current_raid} && mounted($fs) eq "Mounted"
		                 && lc(raid_status($fs,'Metadata') // '') ne $META{$current_raid}) ? $META{$current_raid} : '',
		    cur_compress => $cur_compress,
		    cur_ro => $cur_ro,
		    cur_ssd => $cur_ssd,
		    cur_defrag => $cur_defrag,
		    cur_automount => (defined $saved || !defined $fstab) ? 1 : 0,
		    # Quotas: on (1), off (0), or none to offer (the system's, or
		    # not mounted).
		    quotas => ($fs ne "ROOT" && mounted($fs) eq "Mounted") ? (fs_quotas($sdir) ? 1 : 0) : undef,
		    missing => $missing,
		    # A level with second copies, and enough disks without it?
		    # Then it can be left out for good.
		    can_drop => ($missing == 1 && ($current_raid // '') =~ /^raid[1-9]/ && $number_disks - $missing >= ($RAID_MIN{$current_raid} // 1)) ? 1 : 0,
		    fsdisks => \@fsdisks);
      $self->render(template => 'easynas/filesystem_settings');
      return;
      }
    }


#------- Menu --------
   my %fs=fs_info();
   # Running balance/scrub/replace per filesystem, for the in-progress badge
   # and the pause/resume/stop action set; the page auto-refreshes while any
   # operation is active.
   my %fs_ops;
   foreach my $f (keys %fs) {
     my ($type,$pct,$paused)=fs_op_info($f);
     next unless (defined $type);
     my $label=$TEXT{"fs_op_$type"} || $type; $label.=" $pct%" if ($pct ne ""); $label.=" (".($TEXT{'fs_paused'} || 'paused').")" if ($paused);
     $fs_ops{$f}={ type=>$type, pct=>$pct, paused=>$paused, label=>$label };
   }
   $self->stash(filesystems =>\%fs);
   $self->stash(fs_ops => \%fs_ops);
   $self->stash(room => { map { $_ => room_for($fs{$_}) } keys %fs });
   $self->stash(nameless => [map { { uuid => $_->{uuid}, label => $_->{label}, disks => [map { "$_->{dev} ($_->{size})" } grep { !$_->{missing} } fs_devices(@{$_->{lines}})] } } fs_nameless()]);
   $self->stash(notes => { map { $_ => fs_note($fs{$_}[0]) } keys %fs });
   $self->stash(checks => { map { $_ => fs_check($fs{$_}[0]) } keys %fs });
   $self->stash(result => $result);
   $self->stash(msg => $msg);
   $self->render(template => 'easynas/filesystem');
}



#--------- deletefs ---------
sub deletefs($self) {
    my $mount_dir=get_mount_dir();
    my $fs         = $self->param("fs");
    my $uuid       = $self->param("uuid");
    my $disk;

    # Both values reach sudo shell commands (grep/btrfs/wipefs/rm) -- and this
    # is the one action that destroys data, so validate hardest.
    return unless valid_fs($fs);
    return unless valid_uuid($uuid);
    if ($fs eq "ROOT" || $fs eq "BOOT")
    {
	$result="fail";
	$msg=$TEXT{'reserved_fs'};
	return;
    }

    # Something is kept on it, or still has it open: said before anything is
    # unmounted, not once it is. (The containers' folder: below.)
    return if in_use($fs,'lxc');

    my @volumes    = (mounted($fs) eq "Mounted") ? root_query('subvolumes',"$mount_dir/$fs") : ();

    if (@volumes)
    {
	$result="fail";
	$msg=$TEXT{'fs_filesystem_contain_vol'};
	return;
    }
    # The containers' folder with no container left goes with it.
    if (grep { $_ eq 'lxc' } users_of($fs))
    {
	write_log("filesystem","INFO","The containers' folder, empty, is detached from $fs") if detach_containers();
	return if in_use($fs);
    }
    if (mounted($fs) eq "Mounted")
    {
	# Plain umount, NOT lazy: wiping member devices while open files keep
	# the super alive would corrupt a filesystem that is still in use.
	if (!fs_do("deletefs: umount $mount_dir/$fs",$TEXT{'fs_failed_unmounting_fs'},'fs','umount',$fs))
	{
	    # Who has a file open on it, as unmounting it says.
	    my @holders = map { s/\s+\z//r } root_query('holders',"$mount_dir/$fs");
	    $msg .= " ".join(', ',@holders) if (@holders);
	    return;
	}
    }
    # Refuse while the super is still active in the kernel (lazy-unmount
    # zombie: clean mount table, devices still claimed) -- wipefs would fail
    # or, worse, tear signatures out from under a live filesystem.
    if (-e "/sys/fs/btrfs/".lc($uuid))
    {
	in_use($fs) or ($result,$msg)=("fail",$TEXT{'fs_busy'});
	return;
    }
    # The helper wipes the btrfs signature off every member device.
    return unless fs_do("deletefs: wipe $uuid",$TEXT{'fs_failed_formating_disk'},'fs','wipe',$uuid);
    if ($fs !~ $UUID_RE) {
     fstab_remove($fs,"/etc/fstab");
     root_do('fs','rmdir',$fs);
    }
    fstab_remove($fs,$conf_cron);
     $result="success";
     $msg=$TEXT{'fs_deleted'};
     return;
}


####### changeraid #######
# Convert an existing filesystem to a different btrfs RAID profile with an
# online 'btrfs balance ... -dconvert/-mconvert'. This rewrites every block
# group, so it can run for a long time on a full array -- kick it off detached
# (logging to /var/log/easynas/balance.log) and just report that it started.
sub changeraid($self) {
 my $fs    = $self->param("fs");
 my $raid  = $self->param("raid");
 my $force = $self->param("force");

 return unless valid_fs($fs);
 # Whitelist the target profile: this value goes into a shell command below.
 unless (defined $raid && $raid =~ /^(?:single|raid0|raid1|raid5|raid6|raid10)$/) {
   $result="fail";
   $msg=$TEXT{'fs_bad_raid'} || "Invalid RAID level.";
   return;
 }

 # A balance/convert only works on a mounted filesystem.
 if (mounted($fs) ne "Mounted") {
   $result="fail";
   $msg=$TEXT{'fs_not_mounted'} || "The filesystem must be mounted to change its RAID level.";
   return;
 }

 return if deny_if_op($fs);
 return if deny_if_missing($fs);

 # Current profile, canonicalised to the radio values (single/raidN).
 my $current = lc(raid_status($fs));
 $current = "single" if $current eq "jbod";
 # The same RAID 5/6 level again: only its metadata moves, to copies.
 my $meta_only = ($current eq $raid && $META{$raid}
                  && lc(raid_status($fs,'Metadata') // '') ne $META{$raid}) ? 1 : 0;
 if ($current eq $raid && !$meta_only) {
   $result="fail";
   $msg=$TEXT{'raid_the_same'};
   return;
 }

 # Changing the RAID level changes redundancy, so require an explicit confirm.
 if (!$force) {
   $result="fail";
   $msg=$TEXT{'raid_require_force'};
   return;
 }

 # Enforce the device-count minimum for the target profile.
 my @show   = root_query('btrfs-show',$fs);
 my @devs   = grep { /devid/ } @show;
 my $number = scalar(@devs);
 my %req = ( raid0  => [2,'raid_0_require_two'],   raid1  => [2,'raid_1_require_two'],
            raid10 => [4,'raid_10_require_four'], raid5  => [3,'raid_5_require_three'],
            raid6  => [4,'raid_6_require_four'] );
 if (exists $req{$raid} && $number < $req{$raid}[0]) {
   $result="fail";
   $msg=$TEXT{$req{$raid}[1]};
   return;
 }

 # And the room: btrfs finds out only on the way that the files don't fit.
 my $name = $raid eq "single" ? "JBOD" : uc $raid;
 if (!$meta_only and my ($files,$room)=too_full($name,\@show,fs_devices(@show))) {
   $result="fail";
   $msg=sprintf($TEXT{'raid_no_room'} || "Nothing was changed. The files take %s, and with %s these disks have room for %s.",in_words($files),$name,in_words($room));
   return;
 }

 my $mount = ($fs eq "ROOT") ? "/" : get_mount_dir()."/".$fs;
 # The user already confirmed via the force checkbox (required above), so pass
 # --force to btrfs too: conversions that reduce metadata redundancy (e.g.
 # raid1 -> single) are otherwise refused with "use --force if you want this".
 return unless fs_do("changeraid $fs to $raid",$TEXT{'fs_op_ctl_failed'} || "Could not start the conversion.",
                    'fs','convert',$mount,$raid);
 $result="success";
 $msg=$meta_only ? sprintf($TEXT{'fs_meta_moving'} || "Moving its metadata to %s in the background.", uc $META{$raid}) : $TEXT{'raid_converting'}
      || "Converting the filesystem to $raid in the background. This can take a while.";
 return;
}


####### disk-action helpers #######
# Mount point for a filesystem name (ROOT lives at /).
sub fs_mount { my $fs=shift; return ($fs eq "ROOT") ? "/" : get_mount_dir()."/".$fs; }

# Guard: the device operations below all need the filesystem mounted -- and a
# name that is safe to interpolate (fs_mount feeds shell commands).
sub require_mounted {
 my $fs=shift;
 return 0 unless valid_fs($fs);
 return 1 if mounted($fs) eq "Mounted";
 $result="fail";
 $msg=$TEXT{'fs_not_mounted'} || "The filesystem must be mounted for this action.";
 return 0;
}


####### opcontrol #######
# Pause / resume / stop the operation currently running on a filesystem.
# balance supports all three; scrub and replace support cancel (a canceled
# scrub checkpoints and a later Scrub start resumes from it).
sub opcontrol {
 my ($self,$what)=@_;
 my $fs=$self->param("fs");
 return unless valid_fs($fs);
 my ($type)=fs_op_info($fs);
 if (!defined $type) {
  $result="fail";
  $msg=$TEXT{'fs_no_op'} || "No operation is running on this filesystem.";
  return;
 }
 my $mount=fs_mount($fs);
 my @do;
 if ($type eq "balance") {
  my %cmd=(pauseop=>"pause", resumeop=>"resume", stopop=>"cancel");
  @do=('fs','balance',$cmd{$what},$mount);
 }
 elsif ($what eq "stopop" && $type eq "scrub") {
  @do=('fs','scrub','cancel',$mount);
 }
 elsif ($what eq "stopop" && $type eq "replace") {
  @do=('fs','replace-cancel',$mount);
 }
 elsif ($what eq "stopop" && $type eq "remove") {
  @do=('fs','remove-cancel',$mount);
 }
 else {
  $result="fail";
  $msg=$TEXT{'fs_op_no_pause'} || "This operation can only be stopped, not paused.";
  return;
 }
 return unless fs_do("opcontrol $what ($type) on $fs",$TEXT{'fs_op_ctl_failed'} || "Could not control the operation.",@do);
 write_log("filesystem","INFO","$type $what on $fs");
 $result="success";
 $msg=$TEXT{'fs_op_ctl_done'} || "Done.";
}


####### balance #######
# Rebalance the filesystem's block groups across its devices. Long-running on a
# full array, so run detached; 'btrfs balance status <mount>' shows progress.
sub balance($self) {
 my $fs=$self->param("fs");
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 return if deny_if_missing($fs);
 my $mount=fs_mount($fs);
 return unless fs_do("balance $fs",$TEXT{'fs_balance_failed'},'fs','balance','start',$mount);
 $result="success";
 $msg=$TEXT{'fs_balancing'} || "Balancing the filesystem in the background.";
}


####### scrub #######
# Verify (and repair from redundancy) every block. Runs in the background
# (startup/fs-check.pl, which also notes what it found: the filesystem's health
# shows it); 'btrfs scrub status' shows progress.
sub scrub($self) {
 my $fs=$self->param("fs");
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 my $mount=fs_mount($fs);
 return unless fs_do("scrub $fs",$TEXT{'fs_op_ctl_failed'} || "Could not start the scrub.",'fs','scrub','start',$mount);
 $result="success";
 $msg=$TEXT{'fs_scrubbing'} || "Scrub started; the filesystem is being verified.";
}


####### restore #######
# Every disk is there again after the file system was used without one: give it
# what it missed (startup/fs-redundancy.pl).
sub restore($self) {
 my $fs=$self->param("fs");
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 return if deny_if_missing($fs);
 return unless fs_do("restore $fs",$TEXT{'fs_op_ctl_failed'} || "Could not start it.",'fs','restore',fs_mount($fs));
 $result="success";
 $msg=$TEXT{'fs_restoring'} || "Restoring the second copies in the background.";
}


####### setcheck #######
# How often the filesystem is checked by itself (easynas-check.timer).
sub setquota($self) {
 my $fs=$self->param("fs");
 my $on=$self->param("quota") // "";
 return unless valid_fs($fs);
 my $fail=$TEXT{'fs_quota_failed'} || "Quotas were not changed.";
 if ($fs eq "ROOT" || $on !~ /\A(?:on|off)\z/) { $result="fail"; $msg=$fail; return; }
 return unless fs_do("quotas $on on $fs",$fail,'fs','quota',get_mount_dir()."/$fs",$on);
 write_log("filesystem","INFO","quotas on $fs: $on");
 $result="success";
 $msg=$TEXT{$on eq 'on' ? 'fs_quota_on_done' : 'fs_quota_off_done'};
}

sub setcheck($self) {
 my $fs=$self->param("fs");
 my $every=$self->param("every") // "";
 return unless valid_fs($fs);
 my $fail=$TEXT{'fs_check_not_saved'} || "Could not save how often to check the filesystem.";
 unless ($every =~ /\A(?:weekly|monthly|quarterly|never)\z/) { $result="fail"; $msg=$fail; return; }
 return unless fs_do("check $fs $every",$fail,'fs','check-every',$fs,$every);
 $result="success";
 $msg=$TEXT{'fs_check_saved'} || "Saved.";
}


####### repairhd #######
# btrfs has no per-disk repair -- a scrub rewrites any corrupted block from a
# good copy on the redundant devices, which is the repair path for a bad disk.
sub repairhd($self) {
 my $fs=$self->param("fs");
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 my $mount=fs_mount($fs);
 return unless fs_do("repair (scrub) $fs",$TEXT{'fs_op_ctl_failed'} || "Could not start the repair.",'fs','scrub','start',$mount);
 $result="success";
 $msg=$TEXT{'fs_repairing'} || "Repair started: a scrub rebuilds bad blocks from redundancy.";
}


####### deny_if_too_few #######
# Before a disk is removed: are the others enough for the RAID level, and do
# the files fit on them? btrfs itself goes down to 2 disks with RAID 5, and
# finds out only on the way, in the background, that the room is too small.
sub deny_if_too_few {
 my ($fs,$disk)=@_;
 my @show=root_query('btrfs-show',$fs);
 my @left=grep { !$_->{missing} && $_->{dev} ne $disk } fs_devices(@show);
 return 0 unless (@left);                   # the only one: btrfs refuses that
 my $raid=raid_status($fs) // '';
 my $min=$RAID_MIN{lc $raid} // 1;
 if (@left < $min) {
  $result="fail";
  $msg=sprintf($TEXT{'fs_remove_too_few'} || "Nothing was changed. %s needs at least %d disks, and only %d would be left.",$raid,$min,scalar(@left));
  return 1;
 }
 my ($files,$room)=too_full($raid,\@show,@left) or return 0;
 $result="fail";
 $msg=sprintf($TEXT{'fs_remove_no_room'} || "Nothing was changed. The files take %s, and the other disks have room for %s.",in_words($files),in_words($room));
 return 1;
}

# Do the files of a file system (btrfs filesystem show) not fit on these of its
# disks, at this level? Then: the bytes they take, and the room. btrfs needs
# some of it free to move them: a block, which is 1 GB or a tenth of it.
sub too_full {
 my ($raid,$show,@disks)=@_;
 my ($files)=map { /FS bytes used\s+(\S+)/ ? to_bytes($1) : () } @$show;
 my $room=room($raid,map { to_bytes($_->{size}) } @disks);
 return () unless ($files && $room);
 my $free=$room/10 < 1024**3 ? $room/10 : 1024**3;
 return $files + $free > $room ? ($files,$room) : ();
}


####### removehd #######
# Remove a device from the pool. btrfs migrates its data onto the remaining
# devices first, so this is long-running -- run detached
# (startup/fs-redundancy.pl, which posts a notice at the end). "missing": the one
# that is gone, where the others are enough; its data is copied again from them.
sub removehd($self) {
 my $fs=$self->param("fs");
 my $disk=$self->param("disk");
 unless (defined $disk && $disk =~ m{^(?:/dev/[A-Za-z0-9]{2,32}|missing)$}) { $result="fail"; $msg=$TEXT{'fs_bad_disk'} || "Invalid disk."; return; }
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 return if ($disk ne "missing" && deny_if_missing($fs));
 return if deny_if_too_few($fs,$disk);
 my $mount=fs_mount($fs);
 return unless fs_do("remove $disk from $fs",$TEXT{'fs_remove_failed'},'fs','device-remove',$mount,$disk);
 $result="success";
 $msg=$TEXT{'fs_removing_disk'} || "Removing the disk in the background; its data is being migrated.";
}


####### addhd #######
# Add a free device to the pool. Adding is quick (no data moves yet); the user
# runs Balance afterward to spread existing data across the new device. The
# form's disk value is "sdX <size>", so take the first field.
sub addhd($self) {
 my $fs=$self->param("fs");
 my @disks=map { (split(" ",$_))[0] // "" } @{$self->every_param("disk")};
 unless (@disks) { $result="fail"; $msg=$TEXT{'no_disks_were_selected'}; return; }
 if (grep { !/^[A-Za-z0-9]+$/ } @disks) { $result="fail"; $msg=$TEXT{'fs_bad_disk'} || "Invalid disk."; return; }
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 my $mount=fs_mount($fs);
 my @added;
 foreach my $disk (@disks) {
  if (!fs_do("add /dev/$disk to $fs",sprintf($TEXT{'fs_failed_adding_disk'},$disk),'fs','device-add',$mount,"/dev/$disk")) {
   return unless @added;
   $msg.=" ".sprintf($TEXT{'fs_disk_added_only'},join(", ",@added));
   $self->stash(balance_now => $fs);    # the message has a button for it
   return;
  }
  push(@added,$disk);
 }
 # Btrfs puts new files on the new disk only where the RAID level finds room
 # on enough disks: on full ones, none of its space can be used before this.
 if (grep { $_->{missing} } fs_devices(root_query('btrfs-show',$fs))) {
  $result="success";
  $msg=$TEXT{'fs_disk_added_missing'};
  return;
 }
 if (!fs_do("balance $fs after adding a disk",$TEXT{'fs_disk_added_no_balance'},'fs','balance','start',$mount)) {
  $self->stash(balance_now => $fs);
  return;
 }
 $result="success";
 $msg=$TEXT{'fs_disk_added'};
}


####### replacehd #######
# Replace an existing device with a free one; btrfs copies the old device's
# contents onto the new one -- long-running, so run detached. olddisk is a
# /dev path, or the disk's number in the file system when it is gone; the new
# disk comes from the form as "sdX <size>".
sub replacehd($self) {
 my $fs=$self->param("fs");
 my $olddisk=$self->param("olddisk");
 my ($newdisk)=split(" ",$self->param("disk") // "");
 unless (defined $olddisk && $olddisk =~ m{^(?:/dev/[A-Za-z0-9]{2,32}|[1-9][0-9]{0,4})$}) { $result="fail"; $msg=$TEXT{'fs_bad_disk'} || "Invalid disk."; return; }
 unless (defined $newdisk && $newdisk =~ /^[A-Za-z0-9]+$/) { $result="fail"; $msg=$TEXT{'fs_bad_disk'} || "Invalid disk."; return; }
 return unless require_mounted($fs);
 return if deny_if_op($fs);
 my $mount=fs_mount($fs);
 return unless fs_do("replace $olddisk with /dev/$newdisk in $fs",
                    $TEXT{'fs_replace_failed'} || "Could not replace the disk. The new one must be at least as big as the old one.",
                    'fs','replace',$mount,$olddisk,"/dev/$newdisk");
 $result="success";
 $msg=$TEXT{'fs_replacing_disk'} || "Replacing the disk in the background.";
}


####### createfs #######
sub createfs($self) {

    my $disks      = $self->every_param("disks");
    my $fs         = $self->param("name");
    my $raid       = $self->param("raid");
    my $access     = $self->param("mount");      # "readonly" | "read&write"
    my $automount  = $self->param("automount");
    my $ssd        = $self->param("ssd");
    my $defrag     = $self->param("defrag");
    my $compress   = $self->param("compress");
    my $mount_dir=get_mount_dir();
    my @raid_disks;
    my $number     = 0;
    my $uuid;
    my $btrfs;
    my $disk;
    my $rc;
    foreach (@{$disks})
    {
	($disk,undef) = split(" ", $_);
	# Form values are "sdX <size>"; the device part must be a bare name.
	next unless (defined $disk && $disk =~ /^[A-Za-z0-9]+$/);
	push @raid_disks, "/dev/".$disk;
	$number++;
    }

    if ($number == 0)
    {
	$result="fail";
        $msg=$TEXT{'no_disks_were_selected'};
	return;
    }
    if (!defined $fs || $fs eq '')
    {
	$result="fail";
	$msg=$TEXT{'no_fs_name_was_entered'};
	return;
    }
    # The name becomes the btrfs label, a mountpoint path, a shell argument
    # and an fstab line -- same restriction as changename.
    return unless valid_fs($fs);
    if ($fs eq "ROOT" || $fs eq "BOOT")
    {
	$result="fail";
        $msg=$TEXT{'reserved_fs'};
	return;
    }
    unless (defined $raid && $raid =~ /^(?:single|raid0|raid1|raid5|raid6|raid10)$/)
    {
	$result="fail";
	$msg=$TEXT{'fs_bad_raid'} || "Invalid RAID level.";
	return;
    }

    if (($raid eq "raid0") && ($number<2))
    {
	$result="fail";    
        $msg=$TEXT{'raid_0_require_two'};
	return;
    }
    if (($raid eq "raid1") && ($number<2))
    {
	$result="fail";    
        $msg=$TEXT{'raid_1_require_two'};
	return;
    }
    if (($raid eq "raid10") && ($number<4))
    {
	$result="fail";    
        $msg=$TEXT{'raid_10_require_four'};
	return;
    }
    if (($raid eq "raid5") && ($number<3))
    {
	$result="fail";    
        $msg=$TEXT{'raid_5_require_three'};
	return;
    }
    if (($raid eq "raid6") && ($number<4))
    {
	$result="fail";    
        $msg=$TEXT{'raid_6_require_four'};
	return;
    }

    return unless fs_do("mkdir $mount_dir/$fs",$TEXT{'failed_creating_directory'},'fs','mkdir',$fs);
    # The helper checks that no disk is in use (mounted, swap, a pool's).
    return unless fs_do("mkfs.btrfs -L $fs",$TEXT{'failed_creating_fs'},'fs','mkfs',$fs,$raid,@raid_disks);

    if ($automount)
    {
	my $optstr = build_mount_opts($access,$compress,$ssd,$defrag);
	# Mount by label rather than UUID: it always resolves (the label was
	# just written by mkfs).
	unless (fstab_add($fs,$optstr)) { $result="fail"; $msg=$TEXT{'failed_mounting_fs'}; return; }
	return unless fs_do("mount $mount_dir/$fs after create",$TEXT{'failed_mounting_fs'},'fs','mount',$fs);
	# Quotas from the start, while it is empty: everything is counted.
	# Without them it works as before, so this is only noted.
	my ($ok,$out)=root_do('fs','quota',"$mount_dir/$fs",'on');
	write_log("filesystem",$ok ? "INFO" : "WARNING","quotas on $fs: ".($ok ? "on" : "not turned on: $out"));
    }

    $result="success";
    $msg=$TEXT{'fs_created'};
    return;
}

##### unmount #####
sub unmount($self) {

    my $fs = $self->param("fs");
    my $mount_dir=get_mount_dir();

    return unless valid_fs($fs);
    if ($fs eq "ROOT" || $fs eq "BOOT")
    {
      $result="fail";
      $msg=$TEXT{'fs_failed_unmounting_fs'};
      return;
    }
    # Plain umount, NOT lazy (-l): a lazy unmount "succeeds" while open files
    # keep the super active in the kernel with every member device claimed --
    # the mount table looks clean but label/raid changes then fail with
    # "device busy" and nothing explains why. Fail honestly instead, and name
    # the processes holding files open so the user can close them.
    my ($ok,$out) = root_do('fs','umount',$fs);
    if (!$ok) {
      my $holders=join('', map { chomp; " $_" } root_query('holders',"$mount_dir/$fs"));
      write_log("filesystem","ERROR","umount $mount_dir/$fs failed: $out; holders:".($holders||" none found"));
      $result="fail";
      $msg=$TEXT{'fs_failed_unmounting_fs'}.($holders ? ":".$holders : "");
      return;
    }
#    $rc = system("/usr/bin/sudo /usr/bin/sed -i '$mount_dir.$fs /d' /etc/fstab > /dev/null");
    $result="success";
    $msg=$TEXT{'fs_unmounted_ok'} || "File system unmounted";
}


######## mount ########
sub mount($self)
{
 my $fs = $self->param("fs");
 my $rc;
 my @old;
 my $mount_dir=get_mount_dir();

 return unless valid_fs($fs);

 # The mountpoint may not exist (fresh /mnt after an OS reinstall).
 root_do('fs','mkdir',$fs);

 # `mount <mountpoint>` needs an /etc/fstab entry to know the device. After a
 # reinstall (system disk wiped) -- or for a pool imported from another box --
 # there is none, so add one by btrfs label (the label equals the filesystem
 # name; see mkfs.btrfs -L in createfs) so it mounts now and at every boot.
 if ((root_read("/etc/fstab") // "") !~ / \Q$mount_dir\/$fs\E /) {
  fstab_add($fs,"defaults");
 }

 if ($self->param("degraded")) {
  # Without a disk that is missing, as the page asked and the admin confirmed;
  # with the options of its fstab line that are btrfs's.
  my ($opts)=(root_read("/etc/fstab") // "") =~ / \Q$mount_dir\/$fs\E\s+btrfs\s+(\S+)/;
  $opts=join(",", grep { /^(?:rw|ro|ssd|discard|noatime|autodefrag|compress=(?:lzo|zlib|zstd))$/ } split(/,/,$opts // "")) || "defaults";
  return unless fs_do("mount $mount_dir/$fs without a disk",
                      $TEXT{'fs_degraded_failed'} || "The file system can't be mounted without that disk. Only RAID 1, 10, 5 and 6 can do without one.",
                      'fs','mount-degraded',$fs,$opts);
 }
 else {
  if (!fs_do("mount $mount_dir/$fs",$TEXT{'fs_failed_mounting'},'fs','mount',$fs)) {
   # Why, as mount says it.
   my ($why)=$said =~ m{^mount: (?:/\S+: )?(.+?)\.?\s*$}m;
   $msg.=": $why" if defined $why;
   return;
  }
  @old=$said =~ m{^old copy: (/dev/\w+)$}mg;
 }
 # Re-apply any NFS/Samba shares recorded inside the volumes of this pool
 # (their in-volume markers survive a reinstall; see rediscover_shares).
 rediscover_shares();
 $result="success";
 $msg=$TEXT{'fs_mounted'};
 $msg.=". ".sprintf($TEXT{'fs_old_copy'},join(", ",@old)) if @old;
}


######## changesettings ########
sub changesettings($self) {
 my $fs        = $self->param("fs");
 my $compress  = $self->param("compress");
 my $access    = $self->param("mount");       # "readonly" | "read&write"
 my $ssd       = $self->param("ssd");
 my $defrag    = $self->param("defrag");
 my $automount = $self->param("automount");
 my $mount_dir = get_mount_dir;
 my $dir       = "$mount_dir/$fs";
 my $rc;

 return unless valid_fs($fs);
 return if deny_if_op($fs);
 # The system's own is mounted by the system.
 if ($fs eq "ROOT" || $fs eq "BOOT")
 {
  $result="fail";
  $msg=$TEXT{'fs_settings_system'} || "The system's file system has no settings to change here.";
  return;
 }
 # It mounts what isn't mounted, which can't work without one of its disks.
 return if (mounted($fs) ne "Mounted" && deny_if_missing($fs));
 my $optstr = build_mount_opts($access,$compress,$ssd,$defrag);

 return unless fs_do("mkdir $dir",$TEXT{'fs_failed_creating_dir'},'fs','mkdir',$fs);

 # Drop any existing fstab entry for this mountpoint, then (when auto-mount is
 # on) write the new one -- appending blindly would pile up duplicate lines.
 my $fstab=root_read("/etc/fstab");
 my $new=join('', grep { !/ \Q$dir\E / } split /^/, $fstab // "");
 $new.=fstab_line($fs,$optstr) if ($automount);
 if (!defined $fstab || ($new ne $fstab && !root_write("/etc/fstab",$new))) {
  $result="fail";
  $msg=$TEXT{'fs_failed_mounting'};
  return;
 }

 # Apply live: remount in place when already mounted (you can't plain-mount an
 # already-mounted fs), otherwise a fresh mount by label (independent of the
 # fstab entry, which is only written when auto-mount is on).
 my @how = (mounted($fs) eq "Mounted") ? ('remount',$fs,remount_opts($access,$compress,$ssd,$defrag))
                                       : ('mount-label',$fs,$optstr);
 return unless fs_do("changesettings: mount $dir ($how[2])",$TEXT{'fs_failed_mounting'},'fs',@how);
 $result="success";
 $msg=$TEXT{'fs_mounted'};
}


##### room for files #####
# What fits on the disks at each level, as btrfs shares it out: at least and
# at most so many disks at a time (0: all that have room), how many copies it
# keeps, and how many disks' worth of parity.
my %LAYOUT = (jbod => [1,1,1,0], dup => [1,1,2,0], raid0 => [1,0,1,0], raid1 => [2,2,2,0], raid1c3 => [3,3,3,0],
              raid1c4 => [4,4,4,0], raid10 => [2,0,2,0], raid5 => [2,0,1,1], raid6 => [3,0,1,2]);

# The bytes of files that disks of these sizes hold. A block at a time from
# those with the most room left, as btrfs does, so disks of different sizes
# come out right too.
sub room {
  my ($level,@left)=@_;
  my $l=$LAYOUT{lc($level // '')} or return 0;
  my ($min,$max,$copies,$parity)=@$l;
  my ($big)=sort { $b <=> $a } @left;
  my $block=int(($big // 0)/1024) or return 0;
  my $room=0;
  while (1) {
    @left=sort { $b <=> $a } @left;
    my $n=grep { $_ >= $block } @left;
    $n=$max if ($max && $n > $max);
    $n-- if (lc $level eq 'raid10' && $n % 2);
    last if ($n < $min);
    $_ -= $block foreach (@left[0..$n-1]);
    $room += $block*($n-$parity)/$copies;
  }
  return $room;
}

# "10.00GiB" in bytes, and bytes as "10 GB".
sub to_bytes { return ($_[0] // '') =~ /^([\d.]+)([KMGTPE]?)i?B?$/ ? $1*1024**index(' KMGTPE',$2 || ' ') : 0; }
sub in_words {
  my ($n)=@_;
  my @u=qw(B KB MB GB TB PB EB);
  while ($n >= 1024 && @u > 1) { $n /= 1024; shift @u }
  return (sprintf('%.1f',$n) =~ s/\.0\z//r)." $u[0]";
}

# For one of fs_info's: [the room for files, the size of its disks], in words.
# Nothing when it isn't known: not mounted, or a disk is missing.
sub room_for {
  my ($f)=@_;
  return undef unless ($f && ($f->[8] // '') eq 'Mounted' && ($f->[0] // '') ne '');
  my @disks=fs_devices(root_query('btrfs-show',$f->[0]));
  return undef if (!@disks || grep { $_->{missing} } @disks);
  my $room=room($f->[9],map { to_bytes($_->{size}) } @disks) or return undef;
  return [in_words($room),in_words(to_bytes($f->[2]))];
}


##### changename #######
sub changename($self) {
  my $fs    = $self->param("fs");
  my $newfs = $self->param("newfs");
  # Both names reach shell commands, paths and the fstab sed below.
  return unless valid_fs($fs);
  my %fs_info=fs_info();
  my $path=$fs_info{$fs}[7];
  my $uuid=$fs_info{$fs}[0];
  # One without a name of its own comes by its uuid.
  if ($fs =~ $UUID_RE) {
   my ($f)=grep { lc $_->{uuid} eq lc $fs } fs_nameless();
   ($uuid,$path)=(lc $fs,(map { $_->{dev} } grep { $_->{dev} ne "" } fs_devices(@{$f->{lines}}))[0]) if $f;
  }
  my $mounted=mounted($fs);

  # The new label becomes a mountpoint path, a shell argument and a sed
  # pattern for fstab -- restrict it to characters safe in all three.
  if (!defined $newfs || $newfs !~ /^[A-Za-z0-9_-]+$/)
  {
   $result="fail";
   $msg=$TEXT{'fs_invalid_name'};
   return;
  }

  if ($fs eq $newfs)
  {
   $result="fail";
   $msg=$TEXT{'filesystem_not_changed'};
   return;
  }

  if ($fs eq "ROOT" || $fs eq "BOOT")
  {
   $msg=$TEXT{'filesystem_not_changed'};
   $result="fail";
   return;
  }

  if ($mounted eq "Mounted")
  {
   $msg=$TEXT{'fs_umount_first'};
   $result="fail";
   return;
  }

  # The mount table can be clean while the fs is still ACTIVE in the kernel
  # (open files after a lazy unmount keep the super alive and every member
  # device claimed); relabeling would fail with "device busy". The super is
  # active exactly when /sys/fs/btrfs/<uuid> exists.
  if (defined $uuid && $uuid ne "" && -e "/sys/fs/btrfs/$uuid")
  {
   in_use($fs) or ($result,$msg)=("fail",$TEXT{'fs_busy'});
   return;
  }

  if (!defined $path || $path eq "")
  {
   write_log("filesystem","ERROR","changename: no device path known for '$fs'");
   $result="fail";
   $msg=$TEXT{'fs_failed_changing_label'};
   return;
  }

  # Capture stderr (stdout is discarded): on failure the real btrfs error
  # lands in the easynas log instead of vanishing behind a generic message.
  # The helper relabels it, renames its /mnt directory, and changes the name
  # where it is written down: fstab, shares, schedules, add-ons.
  return unless fs_do("relabel $fs to $newfs",$TEXT{'fs_failed_changing_label'},'fs','label',$fs,$newfs);

   $msg=$TEXT{'fs_name_changed'};
   $result="success";
   return;
}


1;

