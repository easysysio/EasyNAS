package EasyNAS::Controller::Samba;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;


# The outcome of the last action, also read by the setup wizard (wizard.pm),
# which runs the same create functions.
our $msg;
our $result;
my $addon = get_addon_info("samba");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

# Build a samba share section in the v1 format:
#   #### name #### / [name] / path / browsable / guest ok / read only /
#   vfs objects ([catia fruit streams_xattr] shadow_copy2 [recycle]) /
#   Previous Versions / [Time Machine] / [recycle] /
#   comment = name   (delete keys on the #### .. comment range)
# A Time Machine share (Mac backups) has Samba's Apple modules, in the order
# vfs_fruit asks for, and no recycle bin: Time Machine deletes its own old
# backups, and they would only fill it.
sub share_section {
 my ($share,$path,$browsable,$guest,$readonly,$recycle,$group,$timemachine,$listed)=@_;
 $recycle=0 if $timemachine;
 my $s = "#### $share ####\n";
 $s .= "[$share]\n";
 $s .= "path = $path\n";
 $s .= "browsable = $browsable\n";
 $s .= "guest ok = $guest\n";
 $s .= "read only = $readonly\n";
 # Samba-side identity only (no chown -- ownership lives with the volume):
 # a guest share maps everyone to nobody (the volume must allow "Others");
 # a group-owned volume limits access to its group members; any other is
 # for the NAS's users ("users": every local account and each added domain
 # user -- not the rest of the domain).
 if ($guest eq "yes") {
  $s .= "force user = nobody\n";
  $s .= "force group = nobody\n";
 }
 elsif (defined($group) && $group ne "") {
  $s .= "force group = $group\n";
  $s .= "valid users = \@$group\n";
  $s .= "write list = \@$group\n" if ($readonly ne "yes");
 }
 else {
  $s .= "valid users = \@users\n";
 }
 # A volume with an access list (the Shared folders page): what is made in it
 # gets the list whole, not cut down by Samba's own permissions for new files.
 $s .= "inherit acls = yes\ncreate mask = 0660\ndirectory mask = 0770\n" if $listed;
 # Previous Versions: the volume's scheduled snapshots (Shared folders page), when
 # it has any.
 $s .= "vfs objects = ".($timemachine ? "catia fruit streams_xattr " : "")."shadow_copy2".($recycle ? " recycle" : "")."\n";
 $s .= samba_shadow_lines($path);
 $s .= "fruit:time machine = yes\n" if $timemachine;
 if ($recycle) {
  $s .= "recycle:repository = recycle\n";
  $s .= "recycle:touch = Yes\n";
  $s .= "recycle:keeptree = Yes\n";
  $s .= "recycle:exclude_dir = recycle\n";
 }
 $s .= "comment = $share\n";
 return $s;
}

# A share's section in smb.conf: "#### name ####" through "comment = name".
sub share_start { my ($n)=@_; return qr/^#### \Q$n\E ####\s*$/ }
sub share_end   { my ($n)=@_; return qr/^comment = \Q$n\E\s*$/ }
sub share_exists { my ($config,$n)=@_; my $c=root_read($config) // ""; return $c =~ /^#### \Q$n\E ####\s*$/m }

# Valid form values: the share name goes into smb.conf, the volume is one
# from the list ("fs/volume").
sub share_name_ok { my ($n)=@_; return defined $n && $n =~ /^[A-Za-z0-9._-]{1,64}$/ }
sub share_vol_ok  { my ($v)=@_; return defined $v && $v =~ m{^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$} && $v !~ /\.\./ }

# Write (or overwrite) a share from the submitted form params: the smb.conf
# section (in place of the old one when $replace names it), the share marker,
# and a samba restart. Shared by add and change (edit). 1 when smb.conf took
# it.
#
# Ownership model: the VOLUME is the single source of truth for on-disk
# ownership (set in volume settings). The share only FOLLOWS it: a volume
# owned by a real group becomes a group-restricted share (force group /
# valid users derived from the directory's group); a root-owned volume is a
# plain share. Samba never chowns anything -- to change who owns the data,
# change the volume's owner and re-save the share.
sub apply_share {
 my ($self,$config,$mount_dir,$service,$replace)=@_;
 my $share=$self->param("name");
 my $vol=$self->param("vol");
 my $readonly=($self->param("readonly") // "") eq "yes" ? "yes" : "no";
 my $guest=($self->param("guest") // "") eq "yes" ? "yes" : "no";
 my $browsable=($self->param("browsable") // "") eq "yes" ? "yes" : "no";
 my $recycle=($self->param("recycle") // "") eq "yes" ? 1 : 0;
 my $timemachine=($self->param("timemachine") // "") eq "yes" ? 1 : 0;
 my $path="$mount_dir/$vol";
 my $owner_group=`/usr/bin/stat -c '%G' "$path" 2>/dev/null`;
 chomp $owner_group;
 my $has_group=($guest ne "yes"
                && $owner_group ne "" && $owner_group ne "root" && $owner_group ne "nobody"
                && `/usr/bin/getent group $owner_group 2>/dev/null` ne "");
 my $access=folder_access(split m{/}, $vol, 2);
 my $section=share_section($share,$path,$browsable,$guest,$readonly,$recycle,
                           $has_group ? $owner_group : "",$timemachine,
                           $access && $access->{list});
 my $ok;
 if (defined $replace) {
  my $conf=root_read($config);
  return 0 unless defined $conf;
  $ok=root_write($config, drop_block($conf,share_start($replace),share_end($replace)).$section);
 }
 else {
  $ok=root_append($config,$section);
 }
 return 0 unless $ok;
 write_share_marker($path,"smb",$section);
 if (get_service_status($service)) {
  service_ctl('restart',$service);
 }
 return 1;
}

# Start Samba now and at boot (smb, and nmb for network browsing).
sub samba_start {
  service_ctl('start',$service);
  service_ctl('enable',$service);
  service_ctl('start','nmb.service');
  service_ctl('enable','nmb.service');
  write_log($addon->{"name"},"INFO","Samba Service started");
}

# Add the share in the form ("name" on volume "vol", "fs/volume"). Sets
# $result/$msg. Also used by the setup wizard.
sub add_share ($self) {
  my $share=$self->param("name");
  my $vol=$self->param("vol") // "";
  my $config=$addon->{config};
  # The name goes into smb.conf, a grep pattern and sed ranges.
  if (!defined($share) || $share eq "") {
   $result="fail";
   $msg=$TEXT{'samba_missing_name'};
  }
  elsif (!share_name_ok($share) || !share_vol_ok($vol)) {
   $result="fail";
   $msg=$TEXT{'samba_bad_name'} || "A share name has letters, digits, '.', '_' and '-'; pick a folder from the list.";
  }
  elsif (share_exists($config,$share)) {
   $result="fail";
   $msg=$TEXT{'samba_share_exists'};
  }
  elsif (!apply_share($self,$config,get_mount_dir(),$service)) {
   $result="fail";
   $msg=$TEXT{'samba_share_failed'} || "The share could not be saved.";
  }
  else {
   write_log($addon->{"name"},"INFO","Samba share $share was added");
   $result="success";
   $msg=$TEXT{'samba_share_added'} || "Share added.";
  }
}

# Take the share out: smb.conf, the record in its volume, and Samba. 1 when
# it is gone. Also used by the Shared folders page.
sub remove_share {
  my ($share,$vol)=@_;
  my $config=$addon->{config};
  my $conf=share_name_ok($share) ? root_read($config) : undef;
  return 0 unless defined $conf && root_write($config,drop_block($conf,share_start($share),share_end($share)));
  remove_share_marker(get_mount_dir()."/$vol","smb") if share_vol_ok($vol);
  service_ctl('restart',$service) if get_service_status($service);
  write_log($addon->{"name"},"INFO","Samba share $share was deleted");
  return 1;
}

# The shares of the volume "fs/volume": { name, browsable, guest, readonly,
# timemachine, recycle, listed }, in the order of smb.conf (@conf: its lines,
# when they are read already).
sub shares_of {
  my ($vol,@conf)=@_;
  @conf=root_lines($addon->{config}) unless @conf;
  my $path=get_mount_dir()."/$vol";
  my (@s,$cur);
  for (@conf) {
   if (/^#### ([A-Za-z0-9._-]+) ####/) {
    $cur={name=>$1,path=>'',browsable=>'yes',guest=>'no',readonly=>'no',timemachine=>'no',recycle=>'no',listed=>0};
    push @s, $cur;
   }
   next unless $cur;
   if    (/^\s*path\s*=\s*(\S+)/)                 { $cur->{path}=$1 }
   elsif (/^\s*browsable\s*=\s*(yes|no)\b/)       { $cur->{browsable}=$1 }
   elsif (/^\s*guest ok\s*=\s*(yes|no)\b/)        { $cur->{guest}=$1 }
   elsif (/^\s*read only\s*=\s*(yes|no)\b/)       { $cur->{readonly}=$1 }
   elsif (/^\s*vfs objects?\s*=.*\brecycle\b/)    { $cur->{recycle}='yes' }
   elsif (/^\s*fruit:time machine\s*=\s*yes\s*$/i) { $cur->{timemachine}='yes' }
   elsif (/^\s*inherit acls\s*=\s*yes\s*$/)       { $cur->{listed}=1 }
  }
  return grep { $_->{path} eq $path } @s;
}

# Write the share again with these settings (as shares_of gives them). 1 when
# smb.conf took it.
sub change_share {
  my ($self,$vol,$s)=@_;
  return 0 unless share_name_ok($s->{name}) && share_vol_ok($vol);
  my $ok;
  EasyNAS::Controller::Wizard::call(__PACKAGE__, sub { $ok=apply_share($_[0],$addon->{config},get_mount_dir(),$service,$s->{name}) }, $self,
    vol => $vol, map { $_ => $s->{$_} } qw(name browsable guest readonly timemachine recycle));
  write_log($addon->{"name"},"INFO","Samba share $s->{name} was edited") if $ok;
  return $ok ? 1 : 0;
}

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action');
  my $mount_dir=get_mount_dir();
  my $config=$addon->{config};
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

##### sambaon #####
 if (defined($action) && $action eq "sambaon") {
  samba_start();
 }

#### sambaoff #####
 if (defined($action) && $action eq "sambaoff") {
  service_ctl('stop',$service);
  service_ctl('disable',$service);
  service_ctl('stop','nmb.service');
  service_ctl('disable','nmb.service');
  write_log($addon->{"name"},"INFO","Samba Service stopped");
 }

##### create menu #####
 if (defined($action) && $action eq "createmenu") {
  my %vol = vol_info();
  $self->stash(volumes => \%vol, edit => 0,
               sname => "", svol => "",
               sbrowsable => "yes", sguest => "no", sreadonly => "no", srecycle => 0, stimemachine => 0);
  $self->render(template => 'easynas/samba_create');
  return;
 }

##### edit menu (load an existing share into the form) #####
 if (defined($action) && $action eq "editmenu") {
  my $share=$self->param("share");
  if (share_name_ok($share)) {
   my %vol = vol_info();
   my @sec=split /^/, get_block(root_read($config),share_start($share),share_end($share));
   my ($spath,$sbrowsable,$sguest,$sreadonly,$srecycle,$stimemachine)=("","yes","no","no",0,0);
   foreach (@sec) {
    if    (/^\s*path\s*=\s*(\S+)/)         { $spath=$1; }
    elsif (/^\s*browsable\s*=\s*(\S+)/)    { $sbrowsable=$1; }
    elsif (/^\s*guest ok\s*=\s*(\S+)/)     { $sguest=$1; }
    elsif (/^\s*read only\s*=\s*(\S+)/)    { $sreadonly=$1; }
    elsif (/^\s*vfs objects?\s*=.*\brecycle\b/) { $srecycle=1; }
    elsif (/^\s*fruit:time machine\s*=\s*yes\s*$/i) { $stimemachine=1; }
   }
   my $svol=$spath; $svol =~ s|^\Q$mount_dir\E/||;
   $self->stash(volumes => \%vol, edit => 1,
                sname => $share, svol => $svol,
                sbrowsable => $sbrowsable, sguest => $sguest,
                sreadonly => $sreadonly, srecycle => $srecycle, stimemachine => $stimemachine);
   $self->render(template => 'easynas/samba_create');
   return;
  }
 }

##### add share #####
 if (defined($action) && $action eq "add") {
  add_share($self);
 }

##### change share (edit an existing share in place) #####
# Rename isn't supported inline (that's delete + add), so the section header
# name is fixed; everything else is rewritten by dropping the old section and
# writing the new one from the form.
 if (defined($action) && $action eq "change") {
  my $share=$self->param("name");
  if (!share_name_ok($share) || !share_vol_ok($self->param("vol"))) {
   $result="fail";
   $msg=$TEXT{'samba_missing_name'};
  }
  elsif (!apply_share($self,$config,$mount_dir,$service,$share)) {
   $result="fail";
   $msg=$TEXT{'samba_share_failed'} || "The share could not be saved.";
  }
  else {
   $result="success";
   $msg=$TEXT{'samba_share_edited'} || "Share updated.";
   write_log($addon->{"name"},"INFO","Samba share $share was edited");
  }
 }

##### delete share #####
 if (defined($action) && $action eq "delete") {
  if (!remove_share($self->param("share"),$self->param("vol"))) {
   $result="fail";
   $msg=$TEXT{'samba_share_failed'} || "The share could not be saved.";
  }
 }



##### menu ######
  my $service_active=get_service_status($service);
  my @shares;
  my ($cur,$cpath);
  my @conf=root_lines($config);
  my $push_share=sub {
   return unless (defined $cur && defined $cpath);
   my $vol=$cpath;
   $vol =~ s|^$mount_dir/||;
   # On-disk ownership, read-only context: it belongs to the volume.
   my $owner=`/usr/bin/stat -c "%U:%G" "$cpath" 2>/dev/null`;
   chomp $owner;
   push(@shares,{name=>$cur,path=>$cpath,vol=>$vol,owner=>$owner});
  };
  foreach (@conf)
  {
   if (/^#### (.+) ####/) { $push_share->(); $cur=$1; $cpath=undef; }
   elsif (defined($cur) && /^\s*path\s*=\s*(\S+)/)        { $cpath=$1; }
  }
  $push_share->();
  $self->stash(service_active => $service_active,
	       shares => \@shares,
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/samba');

}


1;
