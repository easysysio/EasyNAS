package EasyNAS::Controller::Folders;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# Shared folders: a volume, who may open it, how they reach it and how it is
# kept safe, in one form; its snapshots, and its owner and permissions for
# who needs them. (The Samba and NFS pages stay for the rest of theirs.) There
# is no other page for volumes: every one of them is a folder here, one that
# only administrators and apps can open too.
#
# Who may open it is a list kept on the volume itself (easynas-root vol
# access: POSIX ACLs), so Samba, the file manager, SSH and FTP all hold to it.
# Everything else is done by the functions of the pages it belongs to
# (createvol, savevol, snap_do and save_limit in volume.pm, add_share,
# add_export), called as the setup wizard calls them.

my $addon = get_addon_info("folders") || { name => "folders", program => "folders" };
my %TEXT  = get_lang_text($addon->{'name'});
my $FS_RE  = qr/[A-Za-z0-9_][A-Za-z0-9_-]{0,63}/;
my $VOL_RE = qr/[A-Za-z0-9_][A-Za-z0-9._-]{0,63}/;
my @EVERY  = qw(hourly daily weekly);
my %KEEP   = (hourly => 24, daily => 14, weekly => 8);     # when they are turned on

sub call { return EasyNAS::Controller::Wizard::call(@_) }
sub volume_do ($self, $fn, %form) {
  no strict 'refs';
  return call('EasyNAS::Controller::Volume', \&{"EasyNAS::Controller::Volume::$fn"}, $self, %form);
}
# The add-ons, when they are installed (their pages are loaded then).
sub smb_ready { return ref get_addon_info('samba') && EasyNAS::Controller::Samba->can('shares_of') ? 1 : 0 }
sub nfs_ready { return ref get_addon_info('nfs') && EasyNAS::Controller::Nfs->can('add_export') ? 1 : 0 }
sub running ($name) { my $a = get_addon_info($name); return ref $a && $a->{service} && get_service_status($a->{service}) ? 1 : 0 }

sub view ($self) {
  my $action = $self->param('action') // '';
  $self->stash(addon => $addon, TEXT => \%TEXT,
               result => $self->flash('result') // '', msg => $self->flash('msg') // '');

  my %do = ('create' => \&create, 'save' => \&save, 'delete' => \&remove, 'owner' => \&owner,
            'snaptake' => \&snapshot, 'snaprollback' => \&snapshot, 'snapcopy' => \&snapshot, 'snapdelete' => \&snapshot);
  if ($self->req->method eq 'POST' && $do{$action}) {
    my ($res, $msg, $to) = $do{$action}->($self);
    if (defined $to) {       # done: the page again by a GET, so a reload never repeats it
      $self->flash(result => $res, msg => $msg);
      $self->redirect_to($to);
      return;
    }
    $self->stash(result => $res, msg => $msg);
    return form($self) if $action eq 'create';
  }
  return form($self) if $action eq 'newmenu';
  if ($action eq 'foldermenu' || $action eq 'save') {
    my ($fs, $vol) = named($self);
    my %vols = defined $fs ? vol_info() : ();
    return folder($self, $fs, $vol, $vols{"$fs/$vol"}) if defined $fs && $vols{"$fs/$vol"};
    $self->stash(result => 'fail', msg => $TEXT{'folders_gone'});
  }
  return list($self);
}

# The folder in the request: (file system, volume), or none.
sub named ($self) {
  my ($fs, $vol) = map { $self->param($_) // '' } qw(fs vol);
  return $fs =~ /\A$FS_RE\z/ && $fs ne 'ROOT' && $fs ne 'BOOT' && $vol =~ /\A$VOL_RE\z/ ? ($fs, $vol) : ();
}

# Only administrators (root) and what runs as root can open it.
sub closed ($a) { return $a && !@{ $a->{who} } && !$a->{others} ? 1 : 0 }

# ---- who may open it, in words: "Everyone", "alice, bob", "3 people and groups"
sub who_text ($a) {
  return $TEXT{'folders_who_unknown'} unless $a;
  my $users = get_group_default();
  my ($all) = grep { $_->[0] eq 'group' && $_->[1] eq $users && $_->[2] ne 'no' } @{ $a->{who} };
  my @some  = grep { $_->[2] ne 'no' && !($all && $_ == $all) } @{ $a->{who} };
  my @not   = grep { $_->[2] eq 'no' } @{ $a->{who} };
  if ($all) {
    my @rw = grep { $_->[2] eq 'rw' } @some;
    return $TEXT{'folders_who_all'} . (@not ? ' ' . sprintf($TEXT{'folders_who_except'}, names(@not)) : '') if $all->[2] eq 'rw';
    return @rw ? sprintf($TEXT{'folders_who_read_some'}, names(@rw)) : $TEXT{'folders_who_read'};
  }
  return $a->{others} ? $TEXT{'folders_who_any'} : $TEXT{'folders_who_none'} unless @some;
  return names(@some);
}
sub names (@e) {
  return join(', ', map { $_->[1] } @e) if @e <= 3;
  return sprintf($TEXT{'folders_who_count'}, scalar @e);
}

##### the list #####
sub list ($self) {
  my %vols = vol_info();
  my %fs   = map { $_->{name} => 1 } places();
  my @smb_conf = smb_ready() ? root_lines(get_addon_info('samba')->{config}) : ();
  my $exports  = nfs_ready() ? root_read(get_addon_info('nfs')->{config}) // '' : '';
  my (@f, %quotas);
  for my $k (sort { lc $a cmp lc $b } keys %vols) {
    my ($id, $vol, $fs, $size) = @{ $vols{$k} };
    next unless $fs{$fs} && $vol =~ /\A$VOL_RE\z/;
    my $q = $quotas{$fs} //= fs_quotas(get_mount_dir()."/$fs") || {};
    my $access = folder_access($fs, $vol);
    my @smb = @smb_conf ? EasyNAS::Controller::Samba::shares_of($k, @smb_conf) : ();
    my %keep = EasyNAS::Controller::Volume::schedule_of($fs, $vol);
    push @f, { fs => $fs, vol => $vol, size => $size // '', who => who_text($access), closed => closed($access),
               limit => $q->{$id} && $q->{$id}[1] ? size_text($q->{$id}[1]) : '',
               smb => @smb ? 1 : 0,
               timemachine => (grep { $_->{timemachine} eq 'yes' } @smb) ? 1 : 0,
               nfs => ($exports ne '' && EasyNAS::Controller::Nfs::exported($k, $exports)) ? 1 : 0,
               every => (grep { $keep{$_} } @EVERY)[0] // '' };
  }
  $self->stash(web => ref get_addon_info('files') ? 1 : 0, folders => \@f, places => scalar keys %fs);
  $self->render(template => 'easynas/folders');
}

# Where a folder can be: the mounted file systems. { name, free, quota }
# ---- What Home shows (docs/home-design.md): how many there are and are
# shared, and those that take the most space, with their limit. The sizes are
# what the file system counts (quotas; none without them): to add up the files,
# as the list does, takes too long for Home.
# (1.5 GB, as the rest of Home)
sub home_size { return EasyNAS::Controller::Dashboard::size_of(@_) }
sub home_widget {
  my @smb_conf = smb_ready() ? root_lines(get_addon_info('samba')->{config}) : ();
  my $exports  = nfs_ready() ? root_read(get_addon_info('nfs')->{config}) // '' : '';
  my (@f, $all);
  my $shared = 0;
  for my $fs (map { $_->{name} } places()) {
    my $dir = get_mount_dir() . "/$fs";
    my $q = fs_quotas($dir) || {};
    for (root_query('subvolumes', $dir)) {
      my ($id, $vol) = /^ID (\d+) .* path (\S+)$/ or next;
      next unless $vol =~ /\A$VOL_RE\z/;
      my $is = (@smb_conf && EasyNAS::Controller::Samba::shares_of("$fs/$vol", @smb_conf))
            || ($exports ne '' && EasyNAS::Controller::Nfs::exported("$fs/$vol", $exports)) ? 1 : 0;
      $shared += $is;
      my ($size, $limit) = @{ $q->{$id} // [] };
      $all += $size if defined $size;
      my $percent = $limit ? int(100 * $size / $limit) : undef;
      $percent = 100 if defined $percent && $percent > 100;
      push @f, { name => $vol, size => $size // -1, full => defined $percent && $percent >= 90 ? 1 : 0,
                 defined $percent ? (percent => $percent) : (),
                 text => !defined $size ? $TEXT{$is ? 'home_folders_is_shared' : 'home_folders_private'}
                       : $limit ? sprintf($TEXT{'home_folders_of'}, home_size($size), home_size($limit)) : home_size($size) };
    }
  }
  return { big => $TEXT{'home_folders_none'}, sub => $TEXT{'home_folders_none_sub'} } unless @f;
  @f = sort { $b->{full} <=> $a->{full} || $b->{size} <=> $a->{size} || lc $a->{name} cmp lc $b->{name} } @f;
  my @sub = $f[0]{full} ? (sprintf($TEXT{'home_folders_full'}, $f[0]{name}))
                        : (sprintf($TEXT{'home_folders_shared'}, $shared), $all ? sprintf($TEXT{'home_folders_in'}, home_size($all)) : ());
  return { big => @f == 1 ? $TEXT{'home_folders_1'} : sprintf($TEXT{'home_folders'}, scalar @f), sub => join(', ', @sub),
           level => $f[0]{full} ? 'warn' : '',
           rows => [map { my $f = $_; { name => $f->{name}, text => $f->{text}, level => $f->{full} ? 'warn' : '',
                                        exists $f->{percent} ? (percent => $f->{percent}) : () } } @f] };
}

sub places {
  my %fs = fs_info();
  return map { { name => $_, free => $fs{$_}[4] // '' } }
         grep { $_ ne 'ROOT' && $_ ne 'BOOT' && /\A$FS_RE\z/ && ($fs{$_}[8] // '') eq 'Mounted' } sort keys %fs;
}

##### the form for a new one, with what was typed when it was refused #####
sub form ($self) {
  my @places = places();
  if (!@places) {
    $self->stash(result => 'fail', msg => $TEXT{'folders_no_place'});
    return list($self);
  }
  my $again = $self->req->method eq 'POST';
  $_->{quota} = fs_quotas(get_mount_dir()."/$_->{name}") ? 1 : 0 for @places;
  my %f = map { $_ => $self->param($_) // '' } qw(name fs limit unit who smb timemachine nfs scheduled), @EVERY;
  %f = (%f, who => 'all', smb => smb_ready(), scheduled => 1, %KEEP) unless $again;
  # (what only a folder that is there has: the template names them all)
  $self->stash(apps => []);
  $self->stash($_ => undef) for qw(access who only_root guest smb_on nfs_on size quota counted host path joined owned);
  $self->stash(gone => [], away => [], shares => [], snapshots => [], keep_max => \%EasyNAS::Controller::Volume::KEEP_MAX);
  $self->stash(new => 1, f => \%f, places => \@places, people(chosen($self)), smb_ready => smb_ready(), nfs_ready => nfs_ready());
  $self->render(template => 'easynas/folders_form');
}

##### one folder: its settings, and how to connect #####
sub folder ($self, $fs, $vol, $info) {
  my $k      = "$fs/$vol";
  my $access = folder_access($fs, $vol);
  my @smb    = smb_ready() ? EasyNAS::Controller::Samba::shares_of($k) : ();
  my %keep   = EasyNAS::Controller::Volume::schedule_of($fs, $vol);
  my $on     = (grep { $_ } values %keep) ? 1 : 0;
  my $quota  = EasyNAS::Controller::Volume::quota_of($fs, $vol);
  my %f = (name => $vol, fs => $fs, who => shape($access), smb => scalar @smb,
           timemachine => (@smb && $smb[0]{timemachine} eq 'yes') ? 1 : 0,
           nfs => (nfs_ready() && EasyNAS::Controller::Nfs::exported($k)) ? 1 : 0,
           scheduled => $on, ($on ? %keep : %KEEP), limit_text($quota));
  my %has = map { ("$_->[0]:$_->[1]" => $_->[2]) } $access ? @{ $access->{who} } : ();
  $self->stash(apps => [map { $TEXT{"folders_app_$_"} // $_ } @{ $access ? $access->{apps} // [] : [] }]);
  $self->stash(new => 0, f => \%f, places => [], people(%has), smb_ready => smb_ready(), nfs_ready => nfs_ready(),
               access => $access, who => who_text($access), only_root => closed($access),
               gone => [grep { my $k = $_; $k =~ /:\d+\z/ && !grep { /\A\Q$k\E:/ } away($access) } sort keys %has], away => [away($access)],
               shares => \@smb, snapshots => [EasyNAS::Controller::Volume::snapshots_of($fs, $vol)],
               keep_max => \%EasyNAS::Controller::Volume::KEEP_MAX, owned => owned($fs, $vol, $access),
               quota => $quota, counted => $quota ? size_text($quota->[0]) : '', size => $info->[3] // '',
               guest => (grep { $_->{guest} eq 'yes' } @smb) ? 1 : 0, smb_on => running('samba'), nfs_on => running('nfs'),
               host => $self->req->url->to_abs->host // '', path => get_mount_dir()."/$k", joined => directory_joined());
  $self->render(template => 'easynas/folders_form');
}
# Its owner and permissions, and the accounts that can have it: the NAS's
# users and groups, then root. With an access list the permissions are only
# part of the answer: what is offered in its place lets nobody else in.
sub owned ($fs, $vol, $access) {
  my %users  = users_info();
  my %groups = groups_info();
  my ($mode, $uid, $gid) = (stat(get_mount_dir()."/$fs/$vol"))[2, 4, 5];
  my $may = sub ($bits) { $bits & 2 ? 'read&write' : $bits & 4 ? 'read' : 'deny' };
  $mode = 0700 if !defined $mode || ($access && $access->{list});
  my $user  = defined $uid ? (getpwuid $uid)[0] // '' : '';
  my $group = defined $gid ? (getgrgid $gid)[0] // '' : '';
  return { users => EasyNAS::Controller::Volume::owners(%users), groups => EasyNAS::Controller::Volume::owners(%groups),
           # (one the list doesn't have, a deleted user's number: root, not the first on it)
           user => $users{$user} ? $user : 'root', group => $groups{$group} ? $group : 'root',
           user_perm => $may->($mode >> 6 & 7), group_perm => $may->($mode >> 3 & 7), others_perm => $may->($mode & 7) };
}
# Which of the form's choices a list is: all, read, some, none (only
# administrators); keep (as it is) for any other owner and permissions.
sub shape ($a) {
  return 'none' if closed($a);
  return 'keep' unless $a && $a->{list};
  my ($all) = grep { $_->[0] eq 'group' && $_->[1] eq get_group_default() } @{ $a->{who} };
  return !$all ? 'some' : $all->[2] eq 'rw' && @{ $a->{who} } == 1 ? 'all' : $all->[2] eq 'ro' ? 'read' : 'keep';
}
sub limit_text ($q) {
  return (limit => '', unit => 'GB') unless $q && $q->[1];
  my $unit = $q->[1] >= 1024**4 && $q->[1] % 1024**3 == 0 ? 'TB' : 'GB';
  (my $n = sprintf('%.2f', $q->[1] / ($unit eq 'TB' ? 1024**4 : 1024**3))) =~ s/\.?0+$//;
  return (limit => $n, unit => $unit);
}

# The users and groups to choose from, each with what %has says of it.
sub people (%has) {
  my %u = users_info();
  my %g = groups_info();
  delete @g{ get_group_default(), get_admin_group() };
  return (users  => [map { { key => "user:$_", name => $_, full => $u{$_}[2] // '', domain => ($u{$_}[5] // '') eq 'domain' ? 1 : 0, may => $has{"user:$_"} // '' } }
                     grep { ($u{$_}[5] // 'local') ne 'missing' } sort { lc $a cmp lc $b } keys %u],
          groups => [map { { key => "group:$_", name => $_, may => $has{"group:$_"} // '' } } sort { lc $a cmp lc $b } keys %g]);
}
# What the form says of each: ("user:alice" => rw|ro|no, ...).
sub chosen ($self) {
  my %h;
  for my $n (@{ $self->req->params->names }) {
    next unless $n =~ /\A(?:user|group):[A-Za-z0-9_][A-Za-z0-9_.-]{0,63}\z/;
    my $may = $self->param($n) // '';
    $h{$n} = $may if $may =~ /\A(?:rw|ro|no)\z/ && !($may eq 'no' && $n =~ /^group/);
  }
  return %h;
}
# The access list the form asks for, as vol access takes it: undef for "as it
# is" and for only administrators (that takes no list), an empty list when
# nobody was chosen.
sub wanted ($self) {
  my $who = $self->param('who') // '';
  my $all = 'group:' . get_group_default();
  return ["$all:rw"] if $who eq 'all';
  return undef unless $who eq 'read' || $who eq 'some';
  my %h = chosen($self);
  my @e = map { "$_:$h{$_}" } sort keys %h;
  return ["$all:ro", @e] if $who eq 'read';
  return (grep { !/:no\z/ } @e) ? \@e : [];
}

# The domain users on the list that can't be found now, as vol access takes
# them. The form can't show them, so it doesn't say they are off it: while the
# domain can't be reached, that would be all of them.
sub away ($a) {
  return () unless $a && $a->{list} && directory_joined();
  return map { "user:$_->[1]:$_->[2]" } grep { $_->[0] eq 'user' && $_->[1] =~ /\A\d+\z/ && $_->[1] >= 1000000 } @{ $a->{who} };
}

sub private ($self) { return ($self->param('who') // '') eq 'none' ? 1 : 0 }
# How many snapshots the form keeps; a number it doesn't have: the usual one.
sub kept ($self) { return map { $_ => $self->param($_) // $KEEP{$_} } @EVERY }

##### a new folder #####
# ('fail', message) before anything is made; else (result, message, page).
sub create ($self) {
  my ($name, $fs) = map { $self->param($_) // '' } qw(name fs);
  return ('fail', $TEXT{'folders_no_name'})  if $name eq '';
  return ('fail', $TEXT{'folders_bad_name'}) if $name !~ /\A$VOL_RE\z/ || $name =~ /\A(?:global|homes|printers)\z/i;
  return ('fail', $TEXT{'folders_no_place'}) unless grep { $_->{name} eq $fs } places();
  my $who = wanted($self);
  return ('fail', $TEXT{'folders_nobody'}) unless private($self) || ($who && @$who);
  my $k   = "$fs/$name";
  my $smb = $self->param('smb') && smb_ready() && !private($self) ? 1 : 0;
  return ('fail', sprintf($TEXT{'folders_share_taken'}, $name)) if $smb && taken($name);

  my $limit = $self->param('limit') // '';
  return ('fail', sprintf($TEXT{'folders_no_quota'}, $fs)) if $limit =~ /\S/ && !fs_quotas(get_mount_dir()."/$fs");

  # Closed until its list is set.
  my $on = $self->param('scheduled') ? 1 : 0;
  my ($res, $msg) = volume_do($self, 'createvol', name => $name, fs => $fs, user => 'root', group => 'root',
    user_perm => 'read&write', group_perm => 'deny', others_perm => 'deny', scheduled => $on, kept($self));
  return ('fail', $msg) unless $res eq 'success';
  my @bad = $msg eq ($TEXT{'vol_created'} // '') ? () : ($msg);
  push @bad, $TEXT{'folders_access_failed'} unless !$who || set_access($fs, $name, $who);
  push @bad, reach($self, $k, 1);
  my $page = "/folders?action=foldermenu&fs=$fs&vol=$name";
  return @bad ? ('fail', join(' ', sprintf($TEXT{'folders_made_but'}, $name), @bad), $page)
              : ('success', sprintf($TEXT{'folders_made'}, $name), $page);
}
# Samba's share names are the same in capitals and small letters.
sub taken ($name) {
  my $samba = get_addon_info('samba');
  return (root_read($samba->{config}) // '') =~ /^\s*\[\Q$name\E\]\s*$/mi ? 1 : 0;
}
sub set_access ($fs, $vol, $who) {
  my ($ok, $out) = root_do('vol', 'access', $fs, $vol, @$who);
  write_log('folders', $ok ? 'INFO' : 'ERROR', "$fs/$vol: who may open it: " . ($ok ? "@$who" : "not set: $out"));
  return $ok;
}

# Shared as the form says, over Samba and NFS (one for only administrators
# is not). What failed, in words.
sub reach ($self, $k, $access_changed) {
  my ($name, @bad) = $k =~ m{/(.+)\z};
  my ($smb, $nfs) = map { $self->param($_) && !private($self) ? 1 : 0 } qw(smb nfs);
  if (smb_ready()) {
    my @have = EasyNAS::Controller::Samba::shares_of($k);
    my $tm   = $self->param('timemachine') ? 'yes' : 'no';
    if ($smb && !@have) {
      if (taken($name)) { push @bad, sprintf($TEXT{'folders_share_taken'}, $name) }
      else {
        my ($res, $msg) = call('EasyNAS::Controller::Samba', \&EasyNAS::Controller::Samba::add_share, $self,
          name => $name, vol => $k, readonly => 'no', guest => 'no', browsable => 'yes', recycle => 'no', timemachine => $tm);
        if ($res eq 'success') { EasyNAS::Controller::Samba::samba_start() } else { push @bad, $msg }
      }
    }
    elsif ($smb) {
      my $a = folder_access(split m{/}, $k);
      my $n = 0;
      for my $s (@have) {
        # The first is the one the form shows; any others only follow the list.
        my %s = (%$s, $n++ ? () : (timemachine => $tm));
        # Guests are nobody, who is on no list.
        $s{guest} = 'no' if $a && $a->{list};
        next if !$access_changed && $s{guest} eq $s->{guest} && $s{timemachine} eq $s->{timemachine}
             && ($s->{listed} || !($a && $a->{list}));
        EasyNAS::Controller::Samba::change_share($self, $k, \%s) or push @bad, $TEXT{'folders_smb_failed'};
      }
    }
    else {
      for (@have) { EasyNAS::Controller::Samba::remove_share($_->{name}, $k) or push @bad, $TEXT{'folders_smb_failed'} }
    }
  }
  if (nfs_ready()) {
    my $has = EasyNAS::Controller::Nfs::exported($k);
    if ($nfs && !$has) {
      EasyNAS::Controller::Nfs::nfs_start();
      my ($res, $msg) = call('EasyNAS::Controller::Nfs', \&EasyNAS::Controller::Nfs::add_export, $self, vol => $k, per => 'rw');
      push @bad, $msg if $res eq 'fail';
    }
    elsif (!$nfs && $has) { EasyNAS::Controller::Nfs::remove_export($k) or push @bad, $TEXT{'folders_nfs_failed'} }
  }
  return @bad;
}

##### the settings of one #####
sub save ($self) {
  my ($fs, $vol) = named($self) or return ('fail', $TEXT{'folders_gone'});
  my $k = "$fs/$vol";
  my %vols = vol_info();
  return ('fail', $TEXT{'folders_gone'}) unless $vols{$k};
  my $a = folder_access($fs, $vol);
  my $who = wanted($self);
  # (Everyone may do everything: no list of people.)
  push @$who, away($a) if $who && ($self->param('who') // '') ne 'all' && !$self->param('forget');
  return ('fail', $TEXT{'folders_nobody'}) if $who && !@$who;
  my ($limit, $unit) = map { $self->param($_) } qw(limit unit);
  return ('fail', $TEXT{'vol_limit_bad'}) if defined $limit && !defined EasyNAS::Controller::Volume::limit_bytes($limit, $unit // 'GB');
  my %kept = kept($self);
  my @keep;
  call('EasyNAS::Controller::Volume', sub { @keep = EasyNAS::Controller::Volume::snap_keep($_[0]) }, $self, %kept);
  return ('fail', $TEXT{'vol_snap_bad'}) unless defined $keep[0];

  my (@bad, $changed);
  if (private($self) && !closed($a)) {
    my ($res, $msg) = volume_do($self, 'savevol', fs => $fs, vol => $vol, user => 'root', group => 'root',
                                user_perm => 'read&write', group_perm => 'deny', others_perm => 'deny');
    $changed = $res eq 'success';
    push @bad, $msg unless $changed;
  }
  elsif ($who) {
    # (A deleted account is a number there and isn't on the form: it goes when
    # the list is changed, and is no reason to.)
    my %away = map { $_ => 1 } away($a);
    my $now = $a && $a->{list} ? join(' ', sort grep { $away{$_} || !/\A\w+:\d+:/ } map { join ':', @$_ } @{ $a->{who} }) : '';
    if ($now ne join(' ', sort @$who)) {
      $changed = set_access($fs, $vol, $who);
      push @bad, $TEXT{'folders_access_kept'} unless $changed;
    }
  }
  push @bad, reach($self, $k, $changed);

  my %had = EasyNAS::Controller::Volume::schedule_of($fs, $vol);
  if ("@had{@EVERY}" ne "@keep[1..3]") {
    my ($res, $msg) = call('EasyNAS::Controller::Volume', sub { EasyNAS::Controller::Volume::snap_do($_[0], 'snapsave', $fs, $vol) },
                           $self, %kept);
    push @bad, $msg unless $res eq 'success';
  }
  if (defined $limit) {
    my %was = limit_text(EasyNAS::Controller::Volume::quota_of($fs, $vol));
    if ($limit ne $was{limit} || ($limit ne '' && ($unit // 'GB') ne $was{unit})) {
      my ($res, $msg) = volume_do($self, 'save_limit', fs => $fs, vol => $vol, limit => $limit, unit => $unit // 'GB');
      push @bad, $msg unless $res eq 'success';
    }
  }
  my $page = "/folders?action=foldermenu&fs=$fs&vol=$vol";
  return ('fail', join(' ', @bad), $page) if @bad;
  return ('success', $TEXT{$changed ? 'folders_saved_access' : 'folders_saved'}, $page);
}

##### an owner and permissions, in place of who may open it #####
sub owner ($self) {
  my ($fs, $vol) = there($self) or return ('fail', $TEXT{'folders_gone'});
  my $page = "/folders?action=foldermenu&fs=$fs&vol=$vol";
  my %o  = map { $_ => $self->param($_) // '' } qw(user group user_perm group_perm others_perm);
  my %is = (user => EasyNAS::Controller::Volume::owners(users_info()), group => EasyNAS::Controller::Volume::owners(groups_info()));
  for my $w (qw(user group)) {
    return ('fail', $TEXT{'vol_bad_owner'}, $page) unless grep { $_ eq $o{$w} } @{ $is{$w} };
  }
  return ('fail', $TEXT{'vol_not_saved'}, $page) if grep { $o{$_} !~ /\A(?:read&write|read|deny)\z/ } qw(user_perm group_perm others_perm);
  my ($res, $msg) = volume_do($self, 'savevol', fs => $fs, vol => $vol, %o);
  return ($res, $msg, $page) unless $res eq 'success';
  # Its Samba shares say who may use them by its group: they are written again.
  my @smb = smb_ready() ? EasyNAS::Controller::Samba::shares_of("$fs/$vol") : ();
  my $bad = grep { !EasyNAS::Controller::Samba::change_share($self, "$fs/$vol", $_) } @smb;
  return $bad ? ('fail', "$msg $TEXT{'folders_smb_failed'}", $page) : ($res, $msg, $page);
}
# The folder in the request, when it is there.
sub there ($self) {
  my ($fs, $vol) = named($self) or return ();
  my %vols = vol_info();
  return $vols{"$fs/$vol"} ? ($fs, $vol) : ();
}

##### its snapshots: take one now, roll back to one, copy or delete one #####
sub snapshot ($self) {
  my ($fs, $vol) = there($self) or return ('fail', $TEXT{'folders_gone'});
  my $action = $self->param('action');
  my ($res, $msg) = call('EasyNAS::Controller::Volume', sub { EasyNAS::Controller::Volume::snap_do($_[0], $action, $fs, $vol) }, $self);
  return ($res, $msg, "/folders?action=foldermenu&fs=$fs&vol=$vol");
}

##### delete one, with what is in it #####
sub remove ($self) {
  my ($fs, $vol) = named($self) or return ('fail', $TEXT{'folders_gone'});
  my $k = "$fs/$vol";
  # (Its shares only once it is gone: when it can't be deleted it stays as it was.)
  my @smb = smb_ready() ? EasyNAS::Controller::Samba::shares_of($k) : ();
  my $nfs = nfs_ready() && EasyNAS::Controller::Nfs::exported($k);
  my ($res, $msg) = volume_do($self, 'deletevol', fs => $fs, vol => $vol);
  return ('fail', $msg, "/folders?action=foldermenu&fs=$fs&vol=$vol") unless $res eq 'success';
  EasyNAS::Controller::Samba::remove_share($_->{name}, $k) for @smb;
  EasyNAS::Controller::Nfs::remove_export($k) if $nfs;
  write_log('folders', 'INFO', "$k was deleted");
  return ('success', sprintf($TEXT{'folders_deleted'}, $vol), '/folders');
}

1;
