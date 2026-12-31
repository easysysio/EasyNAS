#! /usr/bin/perl -w 
#
# easynas.pm
# 
# EasyNAS is free software: You can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2017
#
# Homepage    : https://easynas.org
# Sourceforge : https://sourceforge.net/projects/easynas/
#
#########################################################################

package easynas;

use strict;
use warnings;
use File::Path qw( make_path );
use Exporter;
use Number::Bytes::Human qw(format_bytes parse_bytes);
use Mojo::JSON ();
our @ISA = qw(Exporter);
our @EXPORT_OK = qw();
our @EXPORT    = qw( get_mount_dir get_conf_cron get_addons_file get_update_file get_update_count app_updates mounted mount_table
                     get_group_default get_conf_webui get_conf_hosts  get_addons_update_dir 
		     get_lang_text get_service_status get_menu asset_url get_addons get_addon_info 
		     write_log easynas_info addons_info fs_info fs_nameless vol_info users_info groups_info
                     disk_info disk_busy health_info fs_check fs_devices fs_note fs_restoring fs_removing smart_state disk_of device_errors networks_info cpu_info memory_info
                     write_share_marker remove_share_marker rediscover_shares samba_shadow_lines samba_previous_versions
                     fs_quotas size_text folder_access users_can_read
                     get_update_state update_progress raid_status notice_needed notice_agree
                     notifications notification_clear notify notify_settings notify_save notify_mail_test
                     home_layout home_layout_save background background_save stats_on stats_save
                     get_admin_group is_nas_admin directory_joined domain_accounts person_uid
                     setup_needed setup_done zypper_run zypper_reason service_ctl
                     root_read root_lines root_write root_append drop_block get_block
                     root_query root_do root_feed root_feed_do root_feed_status text_of);

############# Declarations #####################
my $authentication_enable = 1;
my $demo_site   = "demo.easynas.org";
my $lang_default="en-en";
# The root helper (sudo allows it this one program): see startup/easynas-root.
my $ROOT_HELPER = '/easynas/startup/easynas-root';
my $registration_keys = '/easynas/startup/registration-keys';
my $group_default = "users";
# NAS accounts made administrators on the Users page are members of this
# system group (a gid below 1000, so the Groups page never lists it).
my $admin_group = "easynas-admins";
my %compress = ( 'no'=>'None','lzo'=>'Faster','zlib'=>'Better');
my %mount_options = ( 'rw'=>'Read&Write','ro'=>'ReadOnly');


############# Configuration dirs ###############
my $addons_dir = "/easynas/addons";
our $lang_dir= "/easynas/lang";   # tests point it elsewhere
my $conf_dir= "/etc/easynas";
my $log_dir= "/var/log/easynas";
my $mount_dir = "/mnt";
my $addons_update_dir = $conf_dir."/addons";

##########  Configuration files ############
our $lang_conf=$conf_dir."/easynas.lang";
my $conf_cron="/etc/cron.d/easynas.cron";
my $conf_roles=$conf_dir."/easynas.roles";
my $conf_cert  = $conf_dir."/easynas.pem";
my $conf_hosts = "/etc/hosts";
my $conf_webui = "/usr/lib/systemd/system/easynas.service";
my $log_file = $log_dir."/easynas.log";
my $addons_file= $addons_update_dir."/easynas.addons";
my $update_file = $conf_dir."/addons/easynas.updates";   # root's (check_update.pl, addon-worker.sh)

# get_addons() cache. The addon catalog (~25 files under $addons_dir) is parsed
# on every page render -- often several times (get_menu/get_addon_info call it) --
# but only changes when an addon is installed/removed. In the persistent daemon
# this cache survives across requests; it is keyed on the directory mtime so it
# self-invalidates the moment an addon file is added or deleted.
my %addons_cache;        # the last parsed catalog
my $addons_cache_mtime;  # $addons_dir mtime the cache was built from

######## easynas_info #######
sub easynas_info
{
 my $arc=`/usr/bin/uname -m`;
 my $version;
 my %easynas;
 # Display the installed easynas package's version-release -- this always
 # includes the build number (the RPM release) and is accurate even if
 # /etc/ImageVersion is stale. Fall back to parsing /etc/ImageVersion
 # ("EasyNAS-<version>-<release>") when the package isn't queryable, e.g. when
 # running from a source checkout.
 $version=`/usr/bin/rpm -q --qf '%{VERSION}-%{RELEASE}' easynas 2>/dev/null`;
 if ($? != 0 || $version eq "" || $version =~ /not installed/) {
   my $imageversion=`/usr/bin/cat /etc/ImageVersion 2>/dev/null`;
   (undef,$version)=split("-",$imageversion,2);
 }
 chomp($version);
 # The NAS ID: firstboot.sh makes it (docs/registration-design.md).
 my $nas_id='';
 if (open(my $fh,'<',"$conf_dir/nas.id")) { $nas_id=<$fh> // ''; close $fh; chomp($nas_id); }
 $easynas{'version'}=$version;
 $easynas{'arc'}=$arc;
 $easynas{'nas_id'}=$nas_id;
 $easynas{'registration'}=registration();
 return(%easynas);
}


######## registration #######
# What About shows (docs/registration-design.md): "registered", "pending" (a
# code was made, and it is not known yet how that went), "open" (it can be),
# or "" (it can't: no key to check the portal's answer with). The root helper
# checked the signature before it kept the portal's statement; the directory
# is root's.
sub registration
{
 my $state='';
 if (open(my $fh,'<',"$conf_dir/registration/statement")) {
   while (my $line=<$fh>) { $state=$1 if $line =~ /^state ([a-z]+)$/ }
   close $fh;
 }
 return 'registered' if $state eq 'registered';
 my @keys=glob("$registration_keys/*.pem");
 return '' unless @keys;
 return -e "$conf_dir/registration/pending" ? 'pending' : 'open';
}

######## cpu_info #######
sub cpu_info
{
 my %cpu;
 my $model;
 my $cores;
 my $load1;
 my $load5;
 my $load15;
 my $usage=0;
 my @stat1;
 my @stat2;
 my $total1=0;
 my $total2=0;
 my $idle1;
 my $idle2;

 $model=`/usr/bin/grep -m1 'model name' /proc/cpuinfo | /usr/bin/cut -d: -f2`;
 $model =~ s/^\s+|\s+$//g;
 if ($model eq "") {
  $model=`/usr/bin/uname -m`;
  chomp($model);
 }
 $cores=`/usr/bin/grep -c ^processor /proc/cpuinfo`;
 chomp($cores);
 ($load1,$load5,$load15)=split(" ",`/usr/bin/cat /proc/loadavg`);

 ### usage from two /proc/stat samples 0.25s apart:
 ### fields after the cpu label are user nice system idle iowait irq ...
 @stat1=split(" ",`/usr/bin/grep -m1 '^cpu ' /proc/stat`);
 select(undef,undef,undef,0.25);
 @stat2=split(" ",`/usr/bin/grep -m1 '^cpu ' /proc/stat`);
 shift(@stat1);
 shift(@stat2);
 $total1 += $_ foreach @stat1;
 $total2 += $_ foreach @stat2;
 $idle1=$stat1[3]+($stat1[4] || 0);
 $idle2=$stat2[3]+($stat2[4] || 0);
 if (($total2-$total1) > 0) {
  $usage=int(100*(($total2-$total1)-($idle2-$idle1))/($total2-$total1));
 }

 $cpu{'model'}=$model;
 $cpu{'cores'}=$cores;
 $cpu{'load1'}=$load1;
 $cpu{'load5'}=$load5;
 $cpu{'load15'}=$load15;
 $cpu{'usage'}=$usage;
 return(%cpu);
}


######## memory_info #######
sub memory_info
{
 my %memory;
 my $total=0;
 my $available=0;
 my $swap_total=0;
 my $swap_free=0;
 my $used;
 my @meminfo=`/usr/bin/cat /proc/meminfo`;

 ### /proc/meminfo values are in kB
 foreach (@meminfo)
 {
  if ($_ =~ /^MemTotal:/) {
   (undef,$total)=split(" ",$_);
  }
  if ($_ =~ /^MemAvailable:/) {
   (undef,$available)=split(" ",$_);
  }
  if ($_ =~ /^SwapTotal:/) {
   (undef,$swap_total)=split(" ",$_);
  }
  if ($_ =~ /^SwapFree:/) {
   (undef,$swap_free)=split(" ",$_);
  }
 }
 $used=$total-$available;
 $memory{'total'}=format_bytes($total*1024);
 $memory{'used'}=format_bytes($used*1024);
 $memory{'available'}=format_bytes($available*1024);
 $memory{'percentage'}=0;
 if ($total > 0) {
  $memory{'percentage'}=int($used/$total*100);
 }
 $memory{'has_swap'}=0;
 $memory{'swap_percentage'}=0;
 if ($swap_total > 0) {
  $memory{'has_swap'}=1;
  $memory{'swap_total'}=format_bytes($swap_total*1024);
  $memory{'swap_used'}=format_bytes(($swap_total-$swap_free)*1024);
  $memory{'swap_percentage'}=int(($swap_total-$swap_free)/$swap_total*100);
 }
 return(%memory);
}


# A name from outside (a Wi-Fi network's), as text: UTF-8, or else Latin-1,
# and never a control character.
sub text_of
{
 my ($bytes) = @_;
 require Encode;
 my $copy = $bytes;
 my $text = eval { Encode::decode('UTF-8', $copy, Encode::FB_CROAK()) };
 $text = Encode::decode('ISO-8859-1', $bytes) unless defined $text;
 $text =~ s/[\x00-\x1f\x7f-\x9f\x{200e}\x{200f}\x{202a}-\x{202e}\x{2066}-\x{2069}]/?/g;
 return $text;
}


######## networks_info #######
sub networks_info
{   
 my %networks;
 my @nmcli;
 my $nmcli;
 my $device;
 my $type;
 my $hwaddr;
 my $mtu;
 my $state;
 my $ipv4;
 my $ip;
 my $subnet;
 my $gateway;
 my $dns1;
 my $dns2;
 my $domain;
 my $method;
 my $wifi;
 my @interfaces = `ls /sys/class/net | /usr/bin/grep -vx lo`;
 foreach (@interfaces)
    {
        $device=$_;
	chomp($device);
        next unless ($device =~ /^[A-Za-z0-9_][A-Za-z0-9_.-]{0,14}$/);
        # the containers' bridge and cables are LXC's, not settings of the NAS
        next if ($device =~ /^(?:lxcbr0|veth.*)$/);
        # Reading NetworkManager's state needs no root.
        @nmcli = `/usr/bin/nmcli device show $device`;
        foreach (@nmcli)
	{
	 if ($_ =~ /GENERAL.TYPE:/s) {
            (undef,$type) = split(" ",$_);
         }
	 if ($_ =~ /GENERAL.HWADDR:/s) {
            (undef,$hwaddr) = split(" ",$_);
         }
	 if ($_ =~ /GENERAL.MTU:/s) {
            (undef,$mtu) = split(" ",$_);
         }
	 if ($_ =~ /GENERAL.STATE:/s) {
            (undef,undef,$state) = split(" ",$_);
         }
	 if ($_ =~ /IP4.ADDRESS/s) {
            (undef,$ipv4) = split(" ",$_);
	    ($ip,$subnet)=split("/",$ipv4);
         }
	 if ($_ =~ /IP4.GATEWAY/s) {
            (undef,$gateway) = split(" ",$_);
            $gateway="" if (($gateway // "") eq "--");   # nmcli's way to say none
         }
	 if ($_ =~ /IP4.DNS.1./s) {
            (undef,$dns1) = split(" ",$_);
         }
	 if ($_ =~ /IP4.DNS.2./s) {
            (undef,$dns2) = split(" ",$_);
         }
	 if ($_ =~ /IP4.DOMAIN/s) {
            (undef,$domain) = split(" ",$_);
         }
	}
      # Its connection may have any name ("Wired connection 1"): ask by UUID.
      my $uuid = `/usr/bin/nmcli -g GENERAL.CON-UUID device show $device 2>/dev/null` // "";
      if ($uuid =~ /^([0-9a-fA-F-]{36})$/m) {
       $uuid = $1;
       $nmcli = `/usr/bin/nmcli -g ipv4.method con show uuid $uuid 2>/dev/null` // "";
       ($method)=split(" ",$nmcli);
       if (($type // "") eq "wifi") {      # the network it is on, by name
        $wifi = `/usr/bin/nmcli -g 802-11-wireless.ssid con show uuid $uuid 2>/dev/null` // "";
        chomp $wifi;
        $wifi =~ s/\\(.)/$1/g;             # nmcli's : and \
        $wifi = text_of($wifi);
       }
      }
      $networks{$device}=[$device,$type,$state,$ipv4,$ip,$subnet,$gateway,$dns1,$dns2,$domain,$method,$wifi];
      $wifi=undef;
      $device="";
      $type="";
      $state="";
      $ipv4="";
      $ip="";
      $subnet="";
      $gateway="";
      $dns1="";
      $dns2="";
      $domain="";
      $method="";
     }
 return(%networks);
}       



############# get_mount_dir ####################
sub get_mount_dir
{
 return($mount_dir);
}

########### get_group_default ###########
sub get_group_default
{
 return($group_default);
}

############# get_admin_group ###############
sub get_admin_group
{
 return($admin_group);
}

############# is_nas_admin ###############
# 1 when the NAS account $user is an administrator: a member of the admin
# group. Read from the group database on every call, so taking the flag away
# (or deleting the account) counts at once.
sub is_nas_admin
{
 my ($user)=@_;
 return 0 unless defined $user && $user ne '';
 my @g = getgrnam($admin_group);
 return 0 unless @g;
 return (grep { $_ eq $user } split(' ', $g[3] // '')) ? 1 : 0;
}

############# zypper_run ###############
# Ask the root helper for a zypper action (repos, refresh <repo>, addrepo
# <repo>, removerepo <repo>, remove <package> ...; see easynas-root) and return
# (exit status as system() gives it, what it printed). zypper's messages say
# why it failed -- "Valid metadata not found at specified URL", a lock -- which
# a page can then show instead of a bare "failed"; a lock is exit 7. List
# arguments, no shell.
sub zypper_run
{
 my @args = @_;
 require IPC::Open3;
 my ($in, $fh, $out);
 my $pid = eval { IPC::Open3::open3($in, $fh, undef, '/usr/bin/sudo', '-n', $ROOT_HELPER, 'zypper', @args) };
 return (255 << 8, "zypper did not start: $@") unless $pid;
 close $in;
 { local $/; $out = <$fh> // ''; }
 close $fh;
 waitpid($pid, 0);
 return ($?, $out);
}

# The last few lines zypper printed, for a page message.
sub zypper_reason
{
 my ($out) = @_;
 my @l = grep { /\S/ && !/^(Retrieving|Building|Loading|Reading|Refreshing|Repository .* is up to date)/ } split /\n/, ($out // '');
 my $r = join(' ', @l[ ($#l > 2 ? $#l - 2 : 0) .. $#l ]);
 $r =~ s/\s+/ /g;
 return substr($r, 0, 300);
}

############# setup_needed ###############
# 1 while the appliance looks new: the setup wizard (wizard.pm) hasn't been
# finished or dismissed, and there is no data filesystem yet. The admin's
# sign-in lands on the wizard then. An appliance set up before the wizard
# existed has a filesystem, so it never sees it unasked.
my $wizard_done = "$conf_dir/wizard.done";
sub setup_needed
{
 return 0 if -e $wizard_done;
 my %fs = fs_info();
 return (grep { $_ ne 'ROOT' && $_ ne 'BOOT' } keys %fs, map { $_->{label} } fs_nameless()) ? 0 : 1;
}

# Mark the wizard finished (or dismissed): sign-in goes to the dashboard.
sub setup_done
{
 open(my $fh, '>', $wizard_done) or return 0;
 print $fh time(), "\n";
 close $fh;
 return 1;
}

############# notice ###############
# The notice an administrator agrees to once, before using the NAS: that it
# is no backup, and comes without warranty. When and by whom, in
# notice.agreed (easynas's; a factory reset deletes it).
my $notice_agreed = "$conf_dir/notice.agreed";
sub notice_needed { return -e $notice_agreed ? 0 : 1 }
sub notice_agree
{
 my ($user) = @_;
 $user = ($user // '') =~ /\A[A-Za-z0-9._-]{1,64}\z/ ? $user : 'admin';
 open(my $fh, '>', $notice_agreed) or return 0;
 print $fh time(), " $user\n";
 close $fh;
 write_log("easynas", "INFO", "$user agreed to the notice: a NAS is no backup, and comes without warranty");
 return 1;
}

########### home ###########
# What each administrator chose to see on Home, by name, in home.json (the web
# interface's own file; a factory reset deletes it):
#   widgets [[name, small|wide], ...] and hidden [name, ...]
#   favourites [program, ...]         the apps in the row
# What is in neither list is new since (an add-on installed): the Dashboard
# decides. undef for one who never changed anything.
my $home_file = "$conf_dir/home.json";
sub home_layouts
{
 open(my $fh, '<:raw', $home_file) or return {};
 local $/;
 my $h = eval { Mojo::JSON::decode_json(<$fh> // '') };
 close $fh;
 return ref $h eq 'HASH' ? $h : {};
}
sub home_layout
{
 my ($user) = @_;
 my $l = home_layouts()->{$user // ''};
 return ref $l eq 'HASH' ? $l : undef;
}
# Without a layout: back to the standard one.
sub home_layout_save
{
 my ($user, $layout) = @_;
 return 0 unless ($user // '') ne '';
 my $h = home_layouts();
 if ($layout) { $h->{$user} = $layout } else { delete $h->{$user} }
 my $old = umask 0077;
 my $ok = open(my $fh, '>:raw', "$home_file.new");
 umask $old;
 return 0 unless $ok;
 $ok = print $fh Mojo::JSON::encode_json($h);
 return (close($fh) && $ok && rename("$home_file.new", $home_file)) ? 1 : 0;
}

########### the background ###########
# What is behind every page, the sign-in page too: one for the whole NAS, its
# name in the web interface's own file "background" (a factory reset deletes
# it). The layouts put it on <html>, css/easynas.css draws it.
our @BACKGROUNDS = qw(rings mountains sea dunes);
my $background_file = "$conf_dir/background";
sub background
{
 open(my $fh, '<', $background_file) or return $BACKGROUNDS[0];
 my $n = <$fh> // '';
 close $fh;
 chomp $n;
 return (grep { $_ eq $n } @BACKGROUNDS) ? $n : $BACKGROUNDS[0];
}
sub background_save
{
 my ($n) = @_;
 return 0 unless grep { $_ eq ($n // '') } @BACKGROUNDS;
 open(my $fh, '>', "$background_file.new") or return 0;
 my $ok = print $fh "$n\n";
 return (close($fh) && $ok && rename("$background_file.new", $background_file)) ? 1 : 0;
}

########### statistics ###########
# check_update.pl sends a few with each check for updates, unless the web
# interface's own file "stats.off" is there. A factory reset leaves it: a NAS
# told not to send any never starts again by itself.
my $stats_off = "$conf_dir/stats.off";
sub stats_on { return -e $stats_off ? 0 : 1 }
sub stats_save
{
 my ($on) = @_;
 return (!-e $stats_off || unlink($stats_off)) ? 1 : 0 if $on;
 open(my $fh, '>', $stats_off) or return 0;
 return close($fh) ? 1 : 0;
}

########### notifications ###########
# The administrator's alerts and messages, on the bell at the top of every
# page: startup/notify.pl posts them, one file each in $notices_dir
# (root:easynas 0770), and the bell lists and clears them (deletes the file).
# Its email settings are the web interface's own file, notify.conf.
my $notices_dir = "/var/lib/easynas/notices";
my $notify_conf = "$conf_dir/notify.conf";
my $notify_script = "/easynas/startup/notify.pl";
my $NOTICE_RE = qr/\d{1,12}-[0-9a-f]{1,8}\.notice/;
# [{id, time, level (alert|message), title, text}], newest first.
sub notifications
{
 my @n;
 opendir(my $dh, $notices_dir) or return ();
 for my $f (grep { /\A$NOTICE_RE\z/ } readdir $dh)
  {
   open(my $fh, '<', "$notices_dir/$f") or next;
   my %h = map { /\A(time|level|title|text)=(.*)\z/ ? ($1 => $2) : () } map { chomp; $_ } <$fh>;
   close $fh;
   next unless ($h{level} // '') =~ /\A(?:alert|message)\z/ && ($h{time} // '') =~ /\A\d+\z/;
   push @n, { id => $f, time => $h{time}, level => $h{level}, title => $h{title} // '', text => $h{text} // '' };
  }
 closedir $dh;
 return sort { $b->{time} <=> $a->{time} || $a->{id} cmp $b->{id} } @n;
}
# Clear one (its id) or all of them ("all").
sub notification_clear
{
 my ($id) = @_;
 my @ids = ($id // '') eq 'all' ? map { $_->{id} } notifications()
         : ($id // '') =~ /\A($NOTICE_RE)\z/ ? ($1) : ();
 unlink "$notices_dir/$_" for @ids;
 return scalar @ids;
}
# Post an alert or a message on the bell, and email it when that is set up:
# for an add-on's page (its root side runs notify.pl add itself). $key is
# "<add-on>.<what>": a newer one with the same key replaces one not yet
# cleared. notify.pl goes on by itself -- an email may take a while to send --
# so this doesn't hold up the page: 1 when it was started.
#   notify('message', 'jellyfin.scan', 'The library scan finished', '1,204 films');
sub notify
{
 my ($level, $key, $title, $text) = @_;
 return 0 unless ($level // '') =~ /\A(?:alert|message)\z/ && ($key // '') =~ /\A[A-Za-z0-9._:-]{1,80}\z/
              && ($title // '') =~ /\S/;
 require POSIX;
 my $pid = fork() // return 0;
 if (!$pid)
  {
   POSIX::setsid();
   my $again = fork() // POSIX::_exit(1);
   POSIX::_exit(0) if $again;
   open(STDIN, '<', '/dev/null'); open(STDOUT, '>', '/dev/null'); open(STDERR, '>', '/dev/null');
   { no warnings 'exec'; exec { $notify_script } $notify_script, 'add', $level, $key, $title, $text // ''; }
   POSIX::_exit(127);
  }
 waitpid($pid, 0);
 return $? == 0 ? 1 : 0;
}
# The email settings: to, from, server, port, security, user, password, messages.
my @NOTIFY_KEYS = qw(to from server port security user password messages);
sub notify_settings
{
 my %c;
 if (open(my $fh, '<', $notify_conf))
  {
   while (my $l = <$fh>) { chomp $l; $c{$1} = $2 if $l =~ /\A([a-z]+)=(.*)\z/ && grep { $_ eq $1 } @NOTIFY_KEYS }
   close $fh;
  }
 return \%c;
}
# Keep them: only the web interface and root read the file (the password is
# in it). The page checked the values.
sub notify_save
{
 my ($c) = @_;
 my $text = join('', map { my $v = $c->{$_} // ''; $v =~ s/[\r\n]//g; "$_=$v\n" } @NOTIFY_KEYS);
 my $old = umask 0077;
 my $ok = open(my $fh, '>', "$notify_conf.new");
 umask $old;
 return 0 unless $ok;
 chmod 0600, $fh;
 $ok = print $fh $text;
 return (close($fh) && $ok && rename("$notify_conf.new", $notify_conf)) ? 1 : 0;
}
# Send a test email with the settings kept: (1, '') or (0, what went wrong).
sub notify_mail_test
{
 open(my $p, '-|', $notify_script, 'mail-test') or return (0, "$notify_script: $!");
 my $out = do { local $/; <$p> } // '';
 close $p;
 chomp $out;
 return $? == 0 ? (1, '') : (0, $out);
}

############# get_conf_cron ###############
sub get_conf_cron
{
 return($conf_cron);
}

############# get_addons_file ###############
sub get_addons_file
{
 return($addons_file);
}

############# get_addons_update_dir ###############
sub get_addons_update_dir
{
 return($addons_update_dir);
}

############# get_update_file ###############
sub get_update_file
{
 return($update_file);
}

############# get_update_count ###############
# Number of pending EasyNAS package updates (base + addons), from the list
# check_update.pl writes. Count OCCURRENCES with grep -o, not lines (-c):
# zypper --xmlout emits the whole update list on a single line, so a line
# count reports "1" no matter how many updates are pending.
sub get_update_count
{
 # Count "<update " occurrences natively -- this runs on every page render, so
 # avoid forking grep|wc (two processes) each time in the single-process daemon.
 open(my $fh,'<',$update_file) or return 0;
 local $/;                       # slurp
 my $xml=<$fh>;
 close $fh;
 my $c=()=($xml =~ /<update /g); # count matches in list context
 return $c;
}

############# app_updates ################
# The apps that have an update of their own, not an EasyNAS package:
# (program => newer version). Their helpers write <program>.update, which is
# empty when there is none.
sub app_updates
{
 my %new;
 foreach my $file (glob("$conf_dir/*.update")) {
  my ($app)=$file =~ m{/([a-z][a-z0-9_]*)\.update\z} or next;
  open(my $fh,'<',$file) or next;
  my ($version)=(<$fh> // "") =~ /\A([0-9][0-9A-Za-z.-]{0,30})\s*\z/;
  close $fh;
  $new{$app}=$version if defined $version;
 }
 return %new;
}

############# get_conf_hosts ################
sub get_conf_hosts
{
 return($conf_hosts);
}


########### get_conf_webui ############
sub get_conf_webui
{
 return($conf_webui);
}


########### check_env ###########
sub check_env
{
  if ( !-e $lang_conf) {
   open(FH, '>', $lang_conf) or die $!;
   print FH $lang_default;
   close(FH);
  }

}

########### write_log ###########
sub write_log
{
 my $addon=$_[0];
 my $type=$_[1];
 my $message=$_[2];
 my $timestamp=localtime();
 my $FH;
 # '>>' makes the file when it isn't there: easynas makes files in
 # /var/log/easynas (startup/conf-perms.sh), so no root is needed.
 open($FH, '>>', $log_file) or return;
 print $FH $timestamp." "."[$addon]"." ".$type." ".$message."\n";
 close $FH;
}


########## get_addon_info ##########
sub get_addon_info
{
    my $addon = $_[0];
    my %addons = get_addons();
    return($addons{$addon});
}


####### mounted ########
sub mounted
{   
    my $fs = $_[0];
    my $result="Mounted";
    
    # Match the exact mountpoint ("on <dir> type"), not a prefix -- a bare
    # grep for /mnt/Data also matches /mnt/Data2's mount line.
    my $dir = "$mount_dir/$fs";
    if (!(grep { $_->[1] eq $dir } mount_table()) && ($fs ne "ROOT"))
    {
        $result="UnMounted";
    }
    return $result;
}    

######## get_service_status ########
# 1 while the unit runs. Reading a unit's state needs no root (and no shell).
sub get_service_status
{
    my $service=$_[0];
    return 0 unless defined $service && $service =~ /^[A-Za-z0-9][A-Za-z0-9@._-]*$/;
    return system('/usr/bin/systemctl','is-active','--quiet',$service) == 0 ? 1 : 0;
}

######## service_ctl ########
# Start/stop/restart/restart-later/reload/enable/disable systemd units, as
# root, through the root helper (startup/easynas-root), which only touches
# units EasyNAS manages. 1 when every one of them did it.
sub service_ctl
{
    my ($action, @units) = @_;
    my $ok = 1;
    for my $u (@units) {
        $ok = 0 if system('/usr/bin/sudo', '/easynas/startup/easynas-root', 'service', $action, $u) != 0;
    }
    return $ok;
}

# The config files the root daemons read (smb.conf, /etc/exports, rsyncd.conf,
# RADIUS clients, DLNA, TFTP) are read and changed through the root helper,
# which checks what a change adds (startup/easynas-root "file"). No shell: the
# text goes through a pipe.

# The file's text; '' when it doesn't exist, undef when it can't be read.
sub root_read
{
    my ($path) = @_;
    open(my $fh, '-|', '/usr/bin/sudo', $ROOT_HELPER, 'file', 'read', $path) or return undef;
    local $/;
    my $s = <$fh>;
    close $fh;
    return $? == 0 ? ($s // '') : undef;
}

# Its lines, as backticks gave them.
sub root_lines
{
    my $s = root_read(@_);
    return () unless defined $s && $s ne '';
    return split /^/, $s;
}

# Replace the file with $text (or, with 'append', add $text at its end).
# 1 when done; 0 when the helper refused it or failed (it says why in the
# web server's log).
sub root_write
{
    my ($path, $text, $op) = @_;
    open(my $fh, '|-', '/usr/bin/sudo', $ROOT_HELPER, 'file', $op // 'write', $path) or return 0;
    print $fh $text;
    close $fh;
    return $? == 0 ? 1 : 0;
}
sub root_append { return root_write($_[0], $_[1], 'append') }

# The root helper's read-only answers (startup/easynas-root "query ..."):
# what it printed, as lines in list context (as backticks gave them), else as
# one string. Nothing when it refused. (Its exit status isn't the answer:
# `btrfs balance status` exits 1 while a balance runs.)
sub root_query
{
    my @args = @_;
    open(my $fh, '-|', '/usr/bin/sudo', $ROOT_HELPER, 'query', @args) or return wantarray ? () : '';
    my @l = <$fh>;
    close $fh;
    return wantarray ? @l : join('', @l);
}

# A change through the root helper ("fs ...", "vol ...", "disk ..."):
# (1, its output) when done, else (0, what it said: the program's error, or
# why the helper refused).
sub root_do
{
    my @args = @_;
    require IPC::Open3;
    my ($in, $fh, $out);
    my $pid = eval { IPC::Open3::open3($in, $fh, undef, '/usr/bin/sudo', $ROOT_HELPER, @args) };
    return (0, "the root helper did not start: $@") unless $pid;
    close $in;
    { local $/; $out = <$fh> // ''; }
    close $fh;
    waitpid($pid, 0);
    my $ok = $? == 0 ? 1 : 0;
    chomp $out;
    return ($ok, $out);
}

# A change that takes its input on stdin (a password): 1 when done, 0 when
# not; in list context also the helper's exit status (some say which part
# failed).
sub root_feed
{
    my ($text, @args) = @_;
    open(my $fh, '|-', '/usr/bin/sudo', '-n', $ROOT_HELPER, @args) or return wantarray ? (0, 1) : 0;
    print $fh $text;
    close $fh;
    my $st = $? >> 8;
    return wantarray ? (($? == 0 ? 1 : 0), $st) : ($? == 0 ? 1 : 0);
}

# A change that takes its input on stdin and whose answer is shown (a domain
# join): (1, its output) when done, else (0, what it said).
sub root_feed_do
{
    my ($text, @args) = @_;
    require IPC::Open3;
    my ($in, $fh, $out);
    my $pid = eval { IPC::Open3::open3($in, $fh, undef, '/usr/bin/sudo', '-n', $ROOT_HELPER, @args) };
    return (0, "the root helper did not start: $@") unless $pid;
    print $in $text;
    close $in;
    { local $/; $out = <$fh> // ''; }
    close $fh;
    waitpid($pid, 0);
    my $ok = $? == 0 ? 1 : 0;
    chomp $out;
    return ($ok, $out);
}

# The same, with the helper's exit status, which can say what went wrong:
# (1 or 0, status, what it said).
sub root_feed_status
{
    my ($text, @args) = @_;
    my ($ok, $out) = root_feed_do("$text\n", @args);
    return ($ok, $? >> 8, $out);
}

# Mount points, from the kernel (no root needed).
sub mount_table
{
    my @m;
    # (Its own $_: a caller's, in a loop over file systems, stays as it was.)
    local $_;
    open(my $fh, '<', '/proc/mounts') or return ();
    while (<$fh>) { my ($src, $mp, $type, $opts) = split ' '; push @m, [$src, $mp, $type, $opts] if defined $type; }
    close $fh;
    return @m;
}

# The blocks of $text: the lines from one matching $start through the next one
# matching $end. A block whose end is gone (edited by hand) stops before the
# next one's "#### name ####", or before a second [section], and not at the end
# of the file: what follows is someone else's.
# drop_block is the text without them, get_block the first of them.
sub drop_block { return (blocks(@_))[0] }
sub get_block  { return (blocks(@_))[1] // '' }
sub blocks
{
    my ($text, $start, $end) = @_;
    my ($rest, @blocks, $in, $section) = ('');
    for my $l (split /^/, $text // '') {
        my $sec = $l =~ /^\s*\[[^\]]+\]/;
        $in = 0 if $in && ($l =~ /^#### .+ ####\s*$/ || ($sec && $section));
        if (!$in && $l =~ $start) { ($in, $section) = (1, 0); push @blocks, $l; next }
        if (!$in) { $rest .= $l; next }
        $section ||= $sec;
        $blocks[-1] .= $l;
        $in = 0 if $l =~ $end;
    }
    return ($rest, @blocks);
}

########### get_compress_status ##########
# The live compression algorithm of a mounted filesystem, from /proc/mounts:
# "zstd", "lzo", "zlib", or "none" -- the same raw-algo vocabulary the settings
# page parses, translated to a label by the templates (fs_optimized/fs_faster/
# fs_better/fs_none). Native read, no forks (this runs once per filesystem per
# list render). The mountpoint is matched as an exact field, not a prefix, so
# /mnt/Data never matches /mnt/Data2's line. The kernel may report a level
# suffix ("compress=zstd:3") -- capture stops at the ":".
sub get_compress_status
{
 my $fs=$_[0];
 open(my $mf,'<','/proc/mounts') or return "none";
 while (my $l=<$mf>) {
  my (undef,$mp,undef,$opts)=split(' ',$l);
  next unless (defined $mp && $mp eq "$mount_dir/$fs");
  close $mf;
  return ($opts =~ /(?:^|,)compress(?:-force)?=(\w+)/) ? $1 : "none";
 }
 close $mf;
 return "none";
}


######## Raid Status ##########
    
sub raid_status
{   
    my $raid="";
    my $result; 
    my $fs=$_[0];
    # Data unless asked for Metadata: a RAID 5/6 pool keeps its metadata in
    # copies (RAID 1 or 1C3), and its level is that of its data.
    my $type=($_[1] // '') eq 'Metadata' ? 'Metadata' : 'Data';
    my @fs_df;
    my $dir;
    if ($fs eq "ROOT") {
     $dir="/";
    }
    else {
     $dir=$mount_dir."/".$fs;
    }
    @fs_df=grep { /$type/ } root_query('btrfs-df',$dir);
    # More than one when some of it was written while a disk was missing: its
    # level is the one with the most copies, whatever the order.
    my %rank; my $n=0; $rank{$_}=++$n foreach (qw(single RAID0 DUP RAID1 RAID5 RAID10 RAID6 RAID1C3 RAID1C4));
    foreach (@fs_df) {
        next unless (/^\s*$type, ([A-Za-z0-9]+):/);
        $raid=$1 if ($raid eq "" || ($rank{$1} // 0) > ($rank{$raid} // 0));
    }
    if ($raid eq "single") {
        $result="JBOD";
    }
    else {
        $result=$raid;
    }
    return $result;
}



######## current_lang ########
# The web interface is English only since 2.3.0 (use the browser's
# translation). A language set before then, in easynas.lang, is not used.
sub current_lang
{
    return $lang_default;
}


########## get_lang_text ###########

# The strings of one language, read from its files once and kept. They are
# not loaded with require: that runs a file once per process, and %TEXT kept
# whatever had been loaded last.
my %lang_strings;
sub lang_strings
{
    my ($lang)=@_;
    return $lang_strings{$lang} if $lang_strings{$lang};
    our %TEXT;
    local %TEXT=();
    opendir(my $dh,$lang_dir."/".$lang) or die "Error";
    my @files=sort grep { $_ ne "iso.txt" && $_ ne "." && $_ ne ".." } readdir($dh);
    closedir($dh);
    foreach my $file (@files)
    {
	do "$lang_dir/$lang/$file";
	die "$lang_dir/$lang/$file: $@" if $@;
    }
    # The language files are UTF-8 but are read as bytes (they have no "use
    # utf8"), and Mojolicious encodes what a page outputs as UTF-8, so every
    # letter outside ASCII went out encoded twice and showed as two or three
    # garbage characters. Decode each string once.
    my %text=%TEXT;
    foreach my $v (values %text) {
	utf8::decode($v) unless utf8::is_utf8($v);
    }
    return $lang_strings{$lang}=\%text;
}

# All the strings of the web interface (English).
sub get_lang_text
{
    return(%{ lang_strings(current_lang()) });
}

######### folder_access ######
# Who may open the volume $fs/$vol, as the root helper reads it (vol access):
# { list => 1 when it has an access list (the Shared folders page), else 0:
#           an owner, a group and permissions,
#   who  => [['user'|'group', name, 'rw'|'ro'|'no'], ...],
#   others => 'rw'|'ro'|'' (anyone at all) }; undef when it can't be read.
sub folder_access
{
 my ($fs,$vol)=@_;
 my ($ok,$out)=root_do('vol','access',$fs,$vol);
 return undef unless $ok && ($out // '') =~ /^(list|mode)$/m;
 my %a=(list => $1 eq 'list' ? 1 : 0, who => [], others => '', apps => []);
 for (split /\n/, $out) {
  push @{$a{who}}, [$1,$2,$3] if /^(user|group) (\S+) (rw|ro|no)$/;
  $a{others}=$1 if /^others (rw|ro)$/;
  push @{$a{apps}}, $1 if /^app (\w+)$/;
 }
 return \%a;
}

# Whether every user of the NAS can open the folder (<file system>/<folder>),
# and so a service whose account is one of "users" (DLNA, TFTP): 0 when not;
# 1 when they can, or when it can't be told.
sub users_can_read
{
 my ($k)=@_;
 my ($fs,$vol)=split m{/}, $k, 2;
 my $a=folder_access($fs,$vol) or return 1;
 return $a->{others} || (grep { $_->[0] eq 'group' && $_->[1] eq get_group_default() && $_->[2] ne 'no' } @{$a->{who}}) ? 1 : 0;
}

######### get_menu ###########
# The menu at the bottom of every page: the groups, each with its pages. A page
# is in the group its add-on names (<type>), so installing one adds it there,
# and a group with nothing installed is not in the menu. A <type> nobody knows
# goes under Services, so every page can be reached.
my @menu_groups = ([storage    => 'fa-hard-drive'], [sharing  => 'fa-folder'],
                   [realm      => 'fa-users'],      [multimedia => 'fa-film'],
                   [services   => 'fa-cubes'],      [utilities  => 'fa-toolbox'],
                   [system     => 'fa-sliders']);
# Which pages come first; the others follow by name.
my @menu_first   = qw(filesystem volume disk folders files samba nfs users groups directory settings addons network);

sub get_menu
{
 my %addons = get_addons();
 my %rank   = map { $menu_first[$_] => $_ } 0 .. $#menu_first;
 my %known  = map { $_->[0] => 1 } @menu_groups;
 my %pages;
 foreach my $a (values %addons) {
  next if $a->{type} eq '' || $a->{program} eq '' || $a->{enable} eq 'false';
  my $group = $known{$a->{type}} ? $a->{type} : 'services';
  push @{ $pages{$group} }, { name => $a->{description}, icon => $a->{icon}, program => $a->{program} };
 }
 return map {
  my ($id, $icon) = @$_;
  { id => $id, icon => $icon, pages => [ sort {
     ($rank{$a->{program}} // @menu_first) <=> ($rank{$b->{program}} // @menu_first)
       || $a->{name} cmp $b->{name} } @{ $pages{$id} } ] };
 } grep { $pages{$_->[0]} } @menu_groups;
}


######### user_pages #########
# The pages a NAS user (not an administrator) has in their menu: those of the
# add-ons open to them (<access>user</access>).
sub user_pages
{
 my %addons = get_addons();
 return map { { name => $_->{description}, icon => $_->{icon}, program => $_->{program} } }
        sort { $a->{name} cmp $b->{name} }
        grep { ($_->{access} // '') eq 'user' && ($_->{enable} // '') ne 'false' && ($_->{program} // '') ne '' } values %addons;
}

######### asset_url ###########
# The address of one of EasyNAS's own stylesheets or scripts, marked with the
# file's date and size, so a browser fetches it again after an update.
sub asset_url
{
 my ($c, $path) = @_;
 my $file = eval { $c->app->static->file($path =~ s{^/}{}r) } or return $path;
 return "$path?v=".sprintf('%x-%x', $file->mtime, $file->size);
}


######### get_addons  #########

sub get_addons
{
    my $file;
    my $line;
    my $type;
    my %addons;
    my $addons_by_type;
    my $addon_enable;
    my $addon_name;
    my $addon_description;
    my $addon_icon;
    my $addon_version;
    my $addon_author;
    my $addon_type;
    my $addon_config;
    my $addon_config2;
    my $addon_clients;
    my $addon_secrets;
    my $addon_service;
    my $addon_program;
    my $addon_access;
    my $addon_widget;

    # Serve from cache while the addon dir is unchanged (see %addons_cache).
    my $mtime = (stat($addons_dir))[9];
    if (defined $mtime && defined $addons_cache_mtime && $mtime == $addons_cache_mtime) {
        return %addons_cache;
    }

     opendir (DIR, $addons_dir) or die $!;
     while ($file = readdir(DIR))
     {
 	if (($file ne ".") && ($file ne ".."))
	{
	    $addon_enable="true";
	    $addon_name="";
	    $addon_description="";
            $addon_icon="";
            $addon_version="1.0";
            $addon_author="Author";
            $addon_type="";
            $addon_config="";
            $addon_config2="";
            $addon_clients="";
            $addon_secrets="";
            $addon_service="";
            $addon_program="";
            $addon_access="";
            $addon_widget="";
	    open(FR, "$addons_dir/$file") or die $!;
	    while ($line = <FR>)
	    {
		if ($line =~ /<name>/i)
		{
		    $addon_name = $line;
		    $addon_name =~ s|<.?name>||g;
		    $addon_name = substr($addon_name, 1);
		    chop($addon_name);
		}
		if ($line =~ /<description>/i)
		{
		    $addon_description = $line;
		    $addon_description =~ s|<.?description>||g;
		    $addon_description =~ s/^\s+|\s+$//g;
		}
		if ($line =~ /<icon>/i)
                {
                    $addon_icon = $line;
                    $addon_icon =~ s|<.?icon>||g;
                    $addon_icon =~ s/^\s+|\s+$//g;
                }

		if ($line =~ /<version>/i)
		{
		    $addon_version = $line;
		}
		if ($line =~ /<type>/i)
		{
		    $addon_type = $line;
		    $addon_type =~ s|<.?type>||g;
		    $addon_type = substr($addon_type, 1);
		    chop($addon_type);
		}
		if ($line =~ /<author>/i)
		{
		    $addon_author = $line;
		    $addon_author =~ s|<.?author>||g;
		    $addon_author = substr($addon_author, 1);
		    chop($addon_author);
		}
		if ($line =~ /<program>/i)
		{
		    $addon_program = $line;
		    $addon_program =~ s|<.?program>||g;
		    $addon_program = substr($addon_program, 1);
		    chop($addon_program);
		}
		if ($line =~ /<config>/i)
		{
		    $addon_config = $line;
		    $addon_config =~ s|<.?config>||g;
		    $addon_config = substr($addon_config, 1);
		    chop($addon_config);
		}
		if ($line =~ /<config2>/i)
		{
		    $addon_config2 = $line;
		    $addon_config2 =~ s|<.?config2>||g;
		    $addon_config2 = substr($addon_config2, 1);
		    chop($addon_config2);
		}
		if ($line =~ /<clients>/i)
		{
		    $addon_clients = $line;
		    $addon_clients =~ s|<.?clients>||g;
		    $addon_clients = substr($addon_clients, 1);
		    chop($addon_clients);
		}
		if ($line =~ /<secrets>/i)
		{
		    $addon_secrets = $line;
		    $addon_secrets =~ s|<.?secrets>||g;
		    $addon_secrets = substr($addon_secrets, 1);
		    chop($addon_secrets);
		}
		### systemd service files
		if ($line =~ /<service>/i)
		{
		    $addon_service = $line;
		    $addon_service =~ s|<.?service>||g;
		    $addon_service = substr($addon_service, 1);
		    chop($addon_service);
		}
		### who may open it: "user" = signed-in NAS users too (the file
		### manager); anything else, or nothing, = the administrator only
		if ($line =~ /<access>/i)
		{
		    $addon_access = $line;
		    $addon_access =~ s|<.?access>||g;
		    $addon_access =~ s/^\s+|\s+$//g;
		}
		### "yes": its page has something for Home (home_widget, see
		### docs/home-design.md)
		$addon_widget = $1 if ($line =~ m{<widget>\s*(\w+)\s*</widget>}i);
                if ($line =~ /<enable>/i)
		{
 		    $addon_enable = $line;
		    $addon_enable =~ s|<.?enable>||g;
                    $addon_enable = substr($addon_enable, 1);
                    chop($addon_enable);
 		}
	    }
	    ### push collected infos in %addons
   	     $addons{$addon_name}={enable=>$addon_enable, name=>$addon_name, description=>$addon_description, icon=>$addon_icon, version=>$addon_version, author=>$addon_author, type=>$addon_type, program=>$addon_program, config=>$addon_config, config2=>$addon_config2, clients=>$addon_clients, secrets=>$addon_secrets, service=>$addon_service, access=>$addon_access, widget=>$addon_widget};

	    close(FR);

	    ### Undefine variables for next run
	    undef($addon_name);
	    undef($addon_description);
	    undef($addon_icon);
	    undef($addon_version);
	    undef($addon_author);
	    undef($addon_type);
	    undef($addon_config);
	    undef($addon_config2);
	    undef($addon_clients);
	    undef($addon_secrets);
	    undef($addon_service);
	    undef($addon_program);
	    undef($addon_access);
	}
    }
 closedir(DIR);
 # Cache the parse, keyed on the dir mtime captured above.
 %addons_cache = %addons;
 $addons_cache_mtime = $mtime;
 return(%addons);
}


########## addons_info #########
sub addons_info
{
 my %addons;
 my $addon;
 my $fh;
 my $dom;
 my $package;
 my $name;
 my $group;
 my $version;
 my $status;
 my $desc;

 ### The catalog (regenerated by check_update.pl via `zypper search easynas`)
 ### only enumerates the available addon packages. Installed state and version
 ### are read straight from rpm -- always accurate and independent of whether
 ### an update check has run or of the zypper info text format.
 return(%addons) unless (-e $addons_file);
 open $fh, '<', $addons_file;
 binmode $fh; # drop all PerlIO layers possibly created by a use open pragma
 eval { $dom = XML::LibXML->load_xml(IO => $fh) };
 close($fh);
 return(%addons) if ($@ || !$dom);

 foreach $addon ($dom->findnodes('/stream/search-result/solvable-list/solvable')) {
  $package=$addon->findvalue('./@name');
  $package =~ s/^\s+|\s+$//g;
  next if ($package eq "" || $package eq "easynas");
  (undef,$group,$name)=split("-",$package);
  $desc=$addon->findvalue('./@summary');

  $version=`/usr/bin/rpm -q --qf '%{VERSION}-%{RELEASE}' $package 2>/dev/null`;
  if ($? == 0) {
   $status="up-to-date";
   $desc=`/usr/bin/rpm -q --qf '%{SUMMARY}' $package 2>/dev/null` if ($desc eq "");
  }
  else {
   $version="";
   $status="not installed";
  }

  $addons{$package}=[$name,$group,$desc,$status,$version];
 }

 return(%addons);
}

# "updating" while the add-on install/update queue runs (startup/addon-worker.sh
# writes it), else "". Read by the layout so every page shows a banner.
sub get_update_state
{
  open(my $fh, '<', "/run/easynas/update.status") or return "";   # addon-worker.sh's
  my $s = <$fh>;
  close $fh;
  chomp $s if defined $s;
  return $s // "";
}

######## update_progress ###########
# How far the add-on queue is, for the banner's bar: one percentage over all
# of it, so it only goes up. Each package counts the same; within the running
# one, zypper's step counters in update.log -- "Retrieving: ... (n/m)" is the
# first half, "(n/m) Installing:" the second. Only what that package's own run
# wrote is read (addon-worker.sh notes where it starts): the log is never
# emptied, and an older run's counters said 99%.
our $UPDATE_RUN = "/run/easynas";
our $UPDATE_LOG = "/var/log/easynas/update.log";
sub update_progress
{
  my %p = (state => get_update_state(), percent => 0, phase => "", step => 0, total => 0);
  return \%p if ($p{state} ne "updating");
  my ($running,$from,$done,$waiting,$part) = (0,undef,0,0,0);
  if (open(my $fh, '<', "$UPDATE_RUN/addonq.cur")) {
    my $l = <$fh>; close $fh;
    if (defined $l && $l =~ /^\w+\t[^\t\s]+(?:\t(\d+)\t(\d+))?$/) { ($running,$from,$done) = (1,$1,$2 // 0); }
  }
  if (open(my $fh, '<', "$UPDATE_RUN/addonq")) { $waiting = grep { /\S/ } <$fh>; close $fh; }
  $p{phase} = "preparing";
  if ($running && open(my $fh, '<', $UPDATE_LOG)) {
    seek($fh, $from, 0) if (defined $from && $from <= -s $fh);
    my $log = do { local $/; <$fh> } // "";
    close $fh;
    # An older worker (it runs the update that brings this one) doesn't say
    # where its output starts; zypper begins with this line.
    $log =~ s/.*^Loading repository data//ms unless (defined $from);
    my ($r_n,$r_m,$i_n,$i_m);
    # "Retrieving: name-1-1.noarch (EasyNAS) (1/3), 2 MiB"; older zyppers say
    # "Retrieving package name-1-1.noarch (1/3), 2 MiB".
    while ($log =~ /Retrieving(?: package)?:?\s+\S+\s+(?:\([^()\n]*\)\s+)?\(\s*(\d+)\/(\d+)\)/g) { ($r_n,$r_m)=($1,$2); }
    while ($log =~ /\(\s*(\d+)\/(\d+)\)\s+Installing:/g) { ($i_n,$i_m)=($1,$2); }
    if    ($i_m) { $part = 0.5 + $i_n / $i_m / 2; $p{phase} = "installing";  }
    elsif ($r_m) { $part = $r_n / $r_m / 2;       $p{phase} = "downloading"; }
  }
  $p{total} = $done + $running + $waiting;
  $p{step}  = $done + $running;
  $p{percent} = int(100 * ($done + $part) / $p{total}) if ($p{total});
  $p{percent} = 3  if ($p{percent} < 3);
  $p{percent} = 99 if ($p{percent} > 99);   # 100% only when it is over
  return \%p;
}

######## domain accounts ###########
# While this NAS is in an Active Directory domain (the Directory page), the
# domain users added on the Users page: the only ones EasyNAS
# uses (docs/identity-design.md section 0). The root helper keeps the list,
# by id (1000000 + the account's RID) and the name it had when added.
our $DIR_CONF  = '/etc/samba/easynas-directory.conf';        # (tests point these elsewhere)
our $DIR_ACCTS = '/etc/samba/easynas-directory-accounts';
my $DOMAIN_NAME_RE = qr/[A-Za-z0-9_][A-Za-z0-9_.-]{0,63}/;

sub directory_joined
{
  open(my $fh, '<', $DIR_CONF) or return 0;
  my $t = do { local $/; <$fh> } // '';
  close $fh;
  return $t =~ /^security = ads$/m ? 1 : 0;
}

# { user => { id => name }, group => { id => name } }: empty when not joined.
sub domain_accounts
{
  my %acc = (user => {});
  return \%acc unless directory_joined();
  open(my $fh, '<', $DIR_ACCTS) or return \%acc;
  while (<$fh>) { $acc{user}{$1 + 0} = $2 if /^user (\d{7,9}) ($DOMAIN_NAME_RE)$/ }
  close $fh;
  return \%acc;
}

# Who is a person, the one check for every page: the uid of a local NAS
# account (1000-60000, useradd's range) or of an added domain user; undef for
# anyone else (root, the service accounts, a domain account not added).
sub person_uid
{
  my ($name) = @_;
  return undef unless defined $name && $name =~ /^$DOMAIN_NAME_RE$/;
  return undef if $name eq 'easynas' || $name eq 'nobody';
  my @pw = getpwnam($name);
  return undef unless @pw;
  return $pw[2] if $pw[2] >= 1000 && $pw[2] <= 60000;
  return $pw[2] if $pw[2] >= 1000000 && exists domain_accounts()->{user}{$pw[2]};
  return undef;
}

# An account's groups, without the admin group (that shows as the
# Administrator flag). No shell: a domain name is passed as it is.
sub groups_of
{
  my ($name) = @_;
  open(my $fh, '-|', '/usr/bin/id', '-Gn', '--', $name) or return '';
  my $l = <$fh> // '';
  close $fh;
  return join(' ', grep { $_ ne $admin_group } split(' ', $l));
}

# While in a domain, winbind also answers an account's groups -- for a local
# account too, when the domain has a user of the same name ("use default
# domain"), and adds BUILTIN\users and the like from its own range
# (900000-999999). EasyNAS shows only its own groups, the local ones (gid up
# to 60000): domain groups are not used.
sub group_gid { my @g = getgrnam($_[0]); return @g ? $g[2] : undef }
sub nas_groups_only
{
  my ($groups) = @_;
  return join(' ', grep { (group_gid($_) // 0) <= 60000 } split(' ', $groups));
}

######## users_info ###########
# name => [uid, name, description, groups, administrator, kind]; kind is
# local, domain (an added domain user) or missing (added, but the domain no
# longer has it).
sub users_info
{
  my %users;
  my $joined = directory_joined();
  my $groups_of = sub { $joined ? nas_groups_only(groups_of($_[0])) : groups_of($_[0]) };
  # Human accounts are uid 1000-60000 (useradd's range); skip the service
  # and nobody accounts, and systemd's for a service's run (61184-65519,
  # such as the DLNA add-on's easynas-minidlna).
  foreach (`/usr/bin/getent passwd`)
    {
        my ($username,undef,$uid,undef,$desc) = split(/:/,$_);
        next unless defined $uid;
        next if ($username eq 'easynas' || $username eq 'nobody');
        utf8::decode($desc) if defined $desc;   # text, not bytes: "José"
        if (($uid >= 1000) && ($uid <= 60000))
        {
            $users{$username}=[$uid,$username,$desc,$groups_of->($username),is_nas_admin($username),'local'];
        }
    }
  my $dom = domain_accounts();
  foreach my $id (keys %{$dom->{user}})
    {
        my @pw = getpwuid($id);
        my $name = @pw && $pw[0] =~ /^$DOMAIN_NAME_RE$/ ? $pw[0] : $dom->{user}{$id};
        next if exists $users{$name};
        utf8::decode($pw[6]) if defined $pw[6];
        $users{$name} = @pw ? [$id,$name,$pw[6] // '',$groups_of->($name),is_nas_admin($name),'domain']
                            : [$id,$name,'','',is_nas_admin($name),'missing'];
    }
   return(%users);
}


######### groups_info ##########
sub groups_info
{
    my %groups;
    # Keep the "users" primary group (gid 100) plus the local range; skip the
    # easynas service group.
    foreach (`/usr/bin/getent group`)
    {
        my ($groupname,undef,$gid) = split(/:/,$_);
        next unless defined $gid;
        next if ($groupname eq 'easynas');
        if (($gid == 100) || (($gid >= 1000) && ($gid <= 60000)))
        {
           $groups{$groupname}=[$gid,$groupname,'local'];
        }
    }
  # [gid, name, kind]: kind is local (domain groups are not used: who may
  # open what is the NAS's groups' to say).
  return(%groups);
}


######## disk_list ########
# Every disk of the machine, name => type, by the name its pool and its device
# node have: sda, vda (a virtual machine's), nvme0n1, mmcblk0. From the kernel:
# smartctl --scan leaves out virtio and eMMC disks, and names an NVMe disk by
# its controller (nvme0), which cannot be formatted or put in a pool. A card
# reader with no card in it (size 0) is no disk.
my $sys_block = '/sys/block';
sub disk_list
{
    my (%scan, %disks);
    foreach (root_query('smart-scan'))
    {
        my ($dev,undef,$type)=split(" ",$_);
        $scan{$1}=$type // '' if (defined $dev && $dev =~ m{^/dev/([A-Za-z0-9]{2,32})$});
    }
    opendir(my $dh, $sys_block) or return %scan;
    foreach my $name (readdir $dh)
    {
        next unless ($name =~ /^(?:(?:[shv]|xv)d[a-z]+|nvme\d+n\d+|mmcblk\d+)$/);
        next unless disk_bytes($name);
        my ($controller) = $name =~ /^(nvme\d+)n/;
        $disks{$name} = $scan{$name} // $scan{$controller // ''}
                     // ($name =~ /^x?v/ ? 'virtio' : $name =~ /^mmc/ ? 'mmc' : $controller ? 'nvme' : '');
    }
    closedir $dh;
    return %disks;
}

# A disk's size in bytes, 0 when it isn't known.
sub disk_bytes
{
    my ($name)=@_;
    open(my $fh, '<', "$sys_block/$name/size") or return 0;
    my $sectors = <$fh> // '';
    close $fh;
    return $sectors =~ /^(\d+)/ ? $1 * 512 : 0;
}

# "[4.00TB]", as smartctl gives it (in powers of 1000).
sub disk_size_text
{
    my ($bytes)=@_;
    return "" unless $bytes;
    my @unit = qw(B KB MB GB TB PB);
    while ($bytes >= 1000 && @unit > 1) { $bytes /= 1000; shift @unit }
    return sprintf($bytes < 10 ? "[%.2f%s]" : $bytes < 100 ? "[%.1f%s]" : "[%.0f%s]", $bytes, $unit[0]);
}


#### disk_info ######

sub disk_info
{
    my %disks;
    my %list = disk_list();
    # The system disk holds /; a pool's disks are listed by btrfs.
    my ($root_src) = map { $_->[0] } grep { $_->[1] eq '/' } mount_table();
    $root_src //= '';
    my $pools = root_query('btrfs-show');

    foreach my $name (keys %list)
    {
        my $disk = "/dev/$name";
        my ($size,$model)=("","");
        foreach (root_query('smart-info',$disk))
        {
            $size = "[$1$2]" if (/^(?:User Capacity|Total NVM Capacity|Namespace \d+ Size\/Capacity):.*\[([\d.,]+)\s*(\w+)\]/);
            $model = $1      if (/^(?:Device Model|Model Number|Product):\s*(.*?)\s*$/);
        }
        $size = disk_size_text(disk_bytes($name)) if ($size eq "");
        # The disk itself or a partition of it: sda2, nvme0n1p3. Not sdaa.
        my $its = qr{\Q$disk\E(?:p?\d+)?(?![A-Za-z0-9])};
        my $status = $root_src =~ /^$its$/ ? "disk_system"
                   : $pools =~ $its        ? "disk_used"
                   :                         "disk_free";
        $disks{$name}=[$name,$list{$name},$size,$status,$model];
    }
    return(%disks);
}


######## disk_busy ########
# Is anything using the disk or a partition of it: mounted, swap, under RAID or
# LVM, in a mounted btrfs? What the root helper's disk_unused refuses to format.
sub disk_busy
{
    my ($name)=@_;
    my @its = ($name);
    if (opendir(my $dh, "$sys_block/$name")) { push @its, grep { /^\Q$name\Ep?\d+$/ } readdir $dh; closedir $dh; }
    my %its = map { ("/dev/$_" => 1) } @its;
    foreach my $list ("/proc/mounts", "/proc/swaps")
    {
        open(my $fh, '<', $list) or next;
        while (my $line = <$fh>) { my ($src) = split ' ', $line; return 1 if (defined $src && $its{$src}); }
        close $fh;
    }
    foreach my $one (@its)
    {
        return 1 if (grep { -e } glob("/sys/class/block/$one/holders/*"), glob("/sys/fs/btrfs/*/devices/$one"));
    }
    return 0;
}


########## health info ##########
# Per device: [disk_good | disk_bad | disk_unknown, btrfs's five counters].
# Unknown: smartctl has no verdict to give (a virtual disk, an eMMC, a USB
# adapter that hides it), which says nothing bad about the disk.
sub health_info
{
 my %health;
 my %list = disk_list();
 foreach my $name (keys %list)
    {
        my $disk = "/dev/$name";
        my $health="disk_unknown";
        # What startup/smart-check.pl read of it; until it has, ask the disk.
        my $s = smart_state($name);
        if (%$s) {
          $health = { good => "disk_good", wearing => "disk_warn", failing => "disk_bad" }->{$s->{state} // ""} // "disk_unknown";
        }
        else {
          foreach (root_query('smart-health',$disk))
          {
            next unless (/^(?:SMART overall-health .*result|SMART Health Status):\s*(.*)/);
            $health = $1 =~ /PASSED|OK/ ? "disk_good" : "disk_bad";
          }
        }
        $health{$disk}=[$health, device_errors($disk)];
     }

 return(%health);
}

# What startup/smart-check.pl last read of a disk ("sdb"): its SMART, its
# state (good, wearing, failing, unknown) and its last self-test; {} when it
# hasn't yet (the first minute after a start).
our $SMART_DIR = '/run/easynas-smart';
sub smart_state
{
 my ($name)=@_;
 return {} unless (defined $name && $name =~ /^[A-Za-z0-9]{2,32}$/);
 open(my $fh,'<',"$SMART_DIR/$name") or return {};
 my %h;
 while (my $l=<$fh>) { $h{$1}=$2 if ($l =~ /^(\w+)=(.*)$/) }
 close $fh;
 return \%h;
}

# The disk a device is on: /dev/sdb1 -> sdb, /dev/nvme0n1p2 -> nvme0n1.
sub disk_of
{
 my ($dev)=@_;
 return undef unless (defined $dev);
 $dev =~ s{^/dev/}{};
 return $dev =~ /^((?:[shv]|xv)d[a-z]+|nvme\d+n\d+|mmcblk\d+)/ ? $1 : undef;
}

# btrfs's error counters of a device in a pool (write, read, flush,
# corruption, generation); "NA" where there are none.
sub device_errors
{
 my ($dev)=@_;
 my %errs;
 foreach (root_query('device-stats',$dev))
    {
        $errs{$1}=$2 if (/\.(write_io|read_io|flush_io|corruption|generation)_errs\s+(\d+)/);
    }
 return map { $errs{$_} // "NA" } qw(write_io read_io flush_io corruption generation);
}




# A time as 2026-12-31, the same in every language.
sub iso_date { my @t=localtime($_[0]); return sprintf("%04d-%02d-%02d",$t[5]+1900,$t[4]+1,$t[3]); }

########## fs_check ##########
# A filesystem's regular check (scrub), by uuid, as startup/fs-check.pl notes
# it: {every => how often, time => when the last one that finished started (0:
# none yet), fixed => errors repaired, damaged => errors that could not be,
# files => the damaged files the kernel named}.
our $CHECKS_DIR = "/etc/easynas/checks";
sub fs_check
{
 my ($uuid)=@_;
 my %c=(every => "monthly", time => 0, fixed => 0, damaged => 0, files => []);
 return \%c unless (defined $uuid && $uuid =~ /^[0-9a-fA-F-]{36}$/);
 $uuid=lc $uuid;
 if (open(my $fh,'<',"$CHECKS_DIR/$uuid.every")) {
  my $e=<$fh>; close $fh;
  $c{every}=$1 if (defined $e && $e =~ /^(weekly|monthly|quarterly|never)$/);
 }
 if (open(my $fh,'<:encoding(UTF-8)',"$CHECKS_DIR/$uuid.last")) {
  while (my $l=<$fh>) {
   if    ($l =~ /^(time|fixed|damaged)=(\d+)$/) { $c{$1}=$2; }
   elsif ($l =~ /^file=(.+)$/)                   { push @{$c{files}},$1; }
  }
  close $fh;
 }
 return \%c;
}


########## vol_info ##########
sub vol_info
{
  my %fs=fs_info();
  my %volumes;
  my @vol_info;
  my @vols_info;
  my $id;
  my $du;
  my $vol;
  my $size;
  my $fs;

  foreach $fs (keys %fs)
  {
   if ($fs ne "ROOT") {
    next unless ($fs =~ /^[A-Za-z0-9_-]{1,64}$/);
    @vols_info = root_query('subvolumes',"$mount_dir/$fs");
    foreach (@vols_info)
    { 
      @vol_info=split(' ',$_);
      $vol=$vol_info[8];
      $id=$vol_info[1];
      # Not "@", nor what is kept under a name starting with a dot (the
      # snapshot a cloud backup runs from, in .easynas-cloudbackup): no
      # volume can be called that.
      if (defined $vol && $vol ne "@" && $vol !~ m{(?:^|/)\.}) {
       $du = root_query('du',$fs,$vol);
       ($size,undef) = split(" ",$du);
       $volumes{$fs."/".$vol}=[$id,$vol,$fs,$size];
      }
    }
   }
  }
 return(%volumes);
}


############ fs_devices ###########
# The disks of a file system, from `btrfs filesystem show` of it: for each
# {id, dev, size, used, missing}. btrfs lists one that is gone in several ways
# ("... path  MISSING", or only "*** Some devices missing" at the end); the
# kernel has their numbers while the file system is mounted. The id is "" when
# only "one is missing" is known.
our $SYS_BTRFS = '/sys/fs/btrfs';
sub fs_devices
{
 my @show=@_;
 my (%dev,$uuid,$total,$gone);
 foreach (@show) {
  $uuid=lc $1  if (/uuid:\s*([0-9a-fA-F-]{36})/);
  $total=$1    if (/Total devices\s+(\d+)/);
  $gone=1      if (/devices missing/i);
  next unless (/devid\s+(\d+)\s+size\s+(\S+)\s+used\s+(\S+)\s+path\s*(.*?)\s*$/);
  my ($id,$size,$used,$path)=($1,$2,$3,$4);
  my $missing = ($path =~ /missing/i || $path !~ m{^/dev/}) ? 1 : 0;
  $dev{$id}={ id => $id, size => $missing ? "" : $size, used => $missing ? "" : $used,
              dev => $missing ? "" : $path, missing => $missing };
 }
 if (defined $uuid) {
  foreach my $f (glob("$SYS_BTRFS/$uuid/devinfo/*/missing")) {
   my ($id)=$f =~ m{/(\d+)/missing$} or next;
   open(my $fh,'<',$f) or next;
   my $m=<$fh> // "";
   close $fh;
   $dev{$id}={ id => $id, size => "", used => "", dev => "", missing => 1 } if ($m =~ /^1/);
  }
 }
 my @dev=map { $dev{$_} } sort { $a <=> $b } keys %dev;
 my $lack=($total // 0) - @dev;
 $lack=1 if ($lack < 1 && $gone && !grep { $_->{missing} } @dev);
 push @dev, map { { id => "", size => "", used => "", dev => "", missing => 1 } } 1 .. $lack if ($lack > 0);
 return @dev;
}

# Was it mounted without one of its disks since they last all had their
# copies? (The root helper notes it: easynas-root fs mount-degraded.)
sub fs_note
{
 my ($uuid)=@_;
 return (defined $uuid && $uuid =~ /^[0-9a-fA-F-]{36}$/ && -e "$CHECKS_DIR/".lc($uuid).".degraded") ? 1 : 0;
}

# Is fs-redundancy.pl at work on it? (Its process, not only the note of it.)
sub fs_restoring
{
 my ($uuid)=@_;
 return 0 unless (defined $uuid && $uuid =~ /^[0-9a-fA-F-]{36}$/);
 open(my $fh,'<',"/run/easynas-redundancy-".lc($uuid)) or return 0;
 my ($pid)=(<$fh> // "") =~ /^(\d+)$/;
 close $fh;
 return (defined $pid && -d "/proc/$pid") ? 1 : 0;
}

# Is a disk being taken out of it? () when not, else (the disk, how much of what
# was on it is moved, in %): "" for what is not known. fs-redundancy.pl notes
# the disk and what was on it; the kernel says so also when it was started by
# hand. @show: `btrfs filesystem show` of it.
our ($RUN_DIR,$PROC_DIR) = ('/run','/proc');
sub fs_removing
{
 my ($uuid,@show)=@_;
 return () unless (defined $uuid && $uuid =~ /^[0-9a-fA-F-]{36}$/);
 $uuid=lc $uuid;
 my $line=sub { open(my $fh,'<',$_[0]) or return ""; my $l=<$fh> // ""; close $fh; return $l; };
 my ($pid,$dev,$was)=$line->("$RUN_DIR/easynas-remove-$uuid") =~ m{^(\d+) (/dev/[A-Za-z0-9]+|missing) (\d+)$};
 my $noted=(defined $pid && -d "$PROC_DIR/$pid") ? 1 : 0;
 return () unless ($noted || $line->("$SYS_BTRFS/$uuid/exclusive_operation") =~ /^device remove/);
 return ("","") unless ($noted);
 return ($dev,"") unless ($was);
 foreach my $d (fs_devices(@show)) {
  next unless ($d->{dev} eq $dev && $d->{used} =~ /^([\d.]+)\s*([KMGTPE]?)i?B?$/);
  my $pct=int(100*(1-$1*1024**index(" KMGTPE",$2 || " ")/$was));
  return ($dev,$pct < 0 ? 0 : $pct > 99 ? 99 : $pct);
 }
 return ($dev,"");
}


############ fs_info ###########
# What `btrfs filesystem show` lists, one entry for each file system: its
# label, uuid and lines, and whether it goes by its label here (named). Not
# when another one has the same label, unless this is the one that is mounted,
# nor without a label that can be a name.
sub fs_blocks
{
 my (@all,%uuids,%taken);
 foreach (root_query('btrfs-show')) {
  if (/^\s*Label:\s*(?:'(.*)'|none)\s+uuid:\s*(\S+)/) {
   my ($label,$uuid)=($1 // "",$2);
   push @all, { label => $label, uuid => $uuid, lines => [], named => 0 };
   $uuids{$label}{lc $uuid}=1;
  }
  push @{$all[-1]{lines}}, $_ if @all;
 }
 foreach my $f (@all) {
  next unless ($f->{label} =~ /^[A-Za-z0-9_-]{1,64}$/);
  my $alone=(keys %{$uuids{$f->{label}}} == 1);
  $f->{named}=1 if ($alone || (-e "$SYS_BTRFS/".lc($f->{uuid}) && !$taken{$f->{label}}++));
 }
 return @all;
}

# Those that need a name before they can be used: another one has it too, or
# they have none.
sub fs_nameless { return grep { !$_->{named} } fs_blocks(); }

sub fs_info
{
 my $fs;
 my $uuid;
 my $health;
 my $mounted;
 my $path;
 my $raid;
 my $size;
 my $used;
 my $free;
 my $percentage;
 my $devices;
 my $devcount;
 my $missing;
 my %filesystems;
 my %members;     # the devices of each, for their disks' SMART
 my $dir;
 my @filesystem_list = map { @{$_->{lines}} } grep { $_->{named} } fs_blocks();
 my @usage;
 foreach (@filesystem_list)
    {
	### List by LABEL ?
	if($_ =~ m/Label:/)
	{
	    (undef,$fs,undef,$uuid)=split(" ", $_);
	    chop($fs);
	    $fs = substr($fs, 1);
            $health = "good";
            $devcount = 0;
            $missing = 0;
            if ($fs eq "ROOT") {
             $dir="/";
            }
            else {
             $dir=$mount_dir."/".$fs;
            }
	}
       # btrfs also warns ("warning, device 2 is missing") before the list or
       # within it, not saying which file system it means: not part of any.
       next unless (defined $fs && /Label:|Total devices|devid|devices missing/);

       # A device is missing if btrfs says so, or if a devid line itself is
       # flagged "missing" (some versions list it that way instead).
       if (/devices missing|devid.*missing/i)
       {
        $missing = 1;
       }

       if ($_ =~ m/devid/)
       {
        $devcount++;
        (undef,undef,undef,undef,undef,undef,undef,$path) = split(' ',$_) if (m{path\s+/dev/\S+\s*$});
        push @{$members{$fs}}, $1 if (m{path\s+(/dev/\S+)\s*$});
       }


       if($_ =~ m/Total/)
       {
	(undef,undef,$devices,undef,undef,undef,undef) = split(' ',$_);
       } 

	if (mounted($fs) eq "Mounted")

        {
           $mounted="Mounted";
	   $raid=raid_status($fs);
	   @usage=root_query('btrfs-usage',$dir);
       foreach (@usage)
       {
        if($_ =~ m/Device size:/)
        {
         (undef,undef,$size) = split(' ',$_);
        }
        if($_ =~ m/Used:\s/)
        {
         (undef,$used) = split(' ',$_);
        }
        # "Free (estimated):   8.93GiB   (min: 4.47GiB)"
        $free=$1 if (/Free \(estimated\):\s*(\S+)/);
       }

   	}
        else
        {
           $mounted="UnMounted";
	   $raid='';
	   $size="";
	   $free=""; 
	   $used=""; 
        }
	
       if (parse_bytes($size) > 0) {
        $percentage=(int((parse_bytes($used))/(parse_bytes($size))*100));
       }
       else {
	$percentage=0;
       }
       # Degraded when a device is flagged missing, or fewer devices are present
       # than the filesystem expects (Total devices). Recomputed every line; the
       # last line of the fs block (with the full devid count) is what's stored.
       $health = ($missing || (defined $devices && $devices ne "" && $devcount < $devices))
                 ? "degraded" : "good";
       $filesystems{$fs}=[$uuid,$health,$size,$used,$free,$percentage,$devices,$path,$mounted,$raid,get_compress_status($fs)];
    }

 # Second pass -- refine health with the extra signals the appliance cares
 # about beyond a missing device:
 #   (0) the last check (scrub) found data it could not repair ("damaged"),
 #       until a later check finds none
 #   (1) any btrfs I/O/corruption error counter on a member disk ("disk_errors")
 #   (2) fewer disks than the RAID profile is meant to run on ("insufficient")
 #   and, before (1), all disks back after it ran without one ("one_copy"),
 #   and what its disks say of themselves (SMART): one failing ("disk_failing",
 #   before (1)), or wearing ("disk_wearing", after (1))
 # A missing device ("degraded", set above) is the most severe and wins over both.
 # Both checks need a mountpoint to probe, so unmounted volumes keep their
 # first-pass health.
 my %raid_min = ( RAID0=>2, RAID1=>2, RAID10=>4, RAID5=>3, RAID6=>4,
                  RAID1C3=>3, RAID1C4=>4 );        # JBOD/single/DUP default to 1
 foreach my $fs (keys %filesystems)
    {
     next if ($filesystems{$fs}[1] eq "degraded");     # already critical
     if (fs_check($filesystems{$fs}[0])->{damaged}) { $filesystems{$fs}[1] = "damaged"; next; }
     # All disks back after it was used without one: what it wrote meanwhile
     # lacks its second copy until restored (Restore the second copies). The
     # errors a disk gives then are its old copies: not a failing disk.
     if (fs_note($filesystems{$fs}[0])) { $filesystems{$fs}[1] = "one_copy"; next; }
     # What its disks say of themselves (SMART): one failing, or wearing.
     my %smart = map { ((smart_state(disk_of($_)) // {})->{state} // "") => 1 } @{$members{$fs} // []};
     if ($smart{failing}) { $filesystems{$fs}[1] = "disk_failing"; next; }
     if ($filesystems{$fs}[8] ne "Mounted") {          # need a mount to probe
       $filesystems{$fs}[1] = "disk_wearing" if ($smart{wearing});
       next;
     }
     my $d = ($fs eq "ROOT") ? "/" : $mount_dir."/".$fs;

     # (1) Disk errors: any non-zero *_errs counter across the member devices.
     my $err = 0;
     foreach (root_query('device-stats',$d))
        {
         if (/_errs\s+(\d+)/ && $1 > 0) { $err = 1; last; }
        }
     if ($err) { $filesystems{$fs}[1] = "disk_errors"; next; }
     if ($smart{wearing}) { $filesystems{$fs}[1] = "disk_wearing"; next; }

     # (2) Under-provisioned RAID: fewer disks than the profile expects. When
     # not degraded the present-device count equals Total devices ([6]).
     my $need = $raid_min{ $filesystems{$fs}[9] } // 1;
     my $have = $filesystems{$fs}[6];
     if (defined $have && $have ne "" && $have < $need)
        {
         $filesystems{$fs}[1] = "insufficient";
        }
    }
    return (%filesystems);
}


######## Share markers ########
# A shared volume records its share definition INSIDE itself
# (<vol>/.easynas/<type>.share) so shares survive an OS reinstall and travel
# with the data. rediscover_shares() rebuilds the live server config from the
# markers of the currently-mounted volumes -- no external backup needed.

sub write_share_marker
{
 my ($vol_path,$type,$content)=@_;
 return unless (-d $vol_path);
 open(my $fh,'|-','/usr/bin/sudo',$ROOT_HELPER,'share-marker','write',$vol_path,$type) or return;
 print $fh $content;
 close($fh);
}

sub remove_share_marker
{
 my ($vol_path,$type)=@_;
 system('/usr/bin/sudo',$ROOT_HELPER,'share-marker','remove',$vol_path,$type);
}

# What a volume's marker holds, '' when it has none.
sub share_marker
{
 my ($vol_path,$type)=@_;
 open(my $fh,'-|','/usr/bin/sudo',$ROOT_HELPER,'share-marker','read',$vol_path,$type) or return "";
 my $s=do { local $/; <$fh> } // "";
 close $fh;
 return $? == 0 ? $s : "";
}

# Samba: the lines a share of the volume at $path ("/mnt/<fs>/<volume>")
# needs to show the volume's snapshots to Windows as Previous Versions (with
# "shadow_copy2" in its vfs objects). They are where easynas-root snap keeps
# them, named as shadow_copy2 expects by default (@GMT-<UTC time>); the
# volume is the mount point (a subvolume has its own), so a file's old
# version is at <snapdir>/<snapshot>/<file>.
# And its size: samba-dfree gives the volume's size limit, when it has one,
# as the share's size and free space.
sub samba_shadow_lines
{
 my ($path)=@_;
 my ($top,$vol)=$path =~ m{^(.+)/([^/]+)$} or return '';
 return "shadow:snapdir = $top/.easynas-snapshots/$vol\nshadow:mountpoint = $path\n"
       ."dfree command = /easynas/startup/samba-dfree\n";
}

# smb.conf text with the shares of the volume at $path given the lines of
# samba_shadow_lines they don't have (shares saved before 2.2.0, or from
# their markers): Previous Versions, with shadow_copy2 in their vfs objects,
# and the size.
sub samba_previous_versions
{
 my ($conf,$path)=@_;
 return $conf unless defined $conf;
 $conf =~ s{^(#### ([A-Za-z0-9._-]+) ####\n.*?^comment = \2[ \t]*\n)}{
   my $b=$1;
   if ($b =~ /^path = \Q$path\E[ \t]*$/m) {
     if ($b !~ /^shadow:snapdir\b/m) {
       $b =~ s/^vfs objects? = recycle[ \t]*$/vfs objects = shadow_copy2 recycle/m
         or $b =~ s/^(comment = )/vfs objects = shadow_copy2\n$1/m;
     }
     my $lines=join '', grep { my ($k)=/^([^=]+?) =/; $b !~ /^\Q$k\E =/m } split /^/m, samba_shadow_lines($path);
     $b =~ s/^(comment = )/$lines$1/m;
   }
   $b;
 }gmse;
 return $conf;
}

# The quotas of the file system mounted at $mp: undef when they are off,
# else { <volume's subvolume id> => [bytes counted, limit in bytes or undef] }.
sub fs_quotas
{
 my ($mp)=@_;
 my (%q,$on);
 for (root_query('qgroups',$mp)) {
  next unless m{^0/(\d+)\s+(\d+)\s+\d+\s+(\d+|none)\s+(?:\d+|none)\b};
  $on=1;
  $q{$1}=[$2, $3 eq 'none' ? undef : $3];
 }
 return $on ? \%q : undef;
}
# Bytes as du -h shows them: 512K, 1.5G, 10T.
sub size_text
{
 my ($n)=@_;
 return format_bytes($n // 0, bs => 1024);
}

sub rediscover_shares
{
 my %vol=vol_info();
 my $mount_dir=get_mount_dir();
 my $v;
 my $path;
 my $content;
 my $name;
 foreach $v (keys %vol)
 {
  $path="$mount_dir/$v";

  ### Samba: the marker is the smb.conf section (#### name #### ... )
  # The markers are in the volume, which its users can write: the helper
  # adds only what a share section of EasyNAS's own may hold. It reads them
  # too: a volume only its owner may open is closed to the web interface.
  # They name the volume by the file system's name when it was shared: it may
  # have another one now.
  my ($in)=$v =~ m{([^/]+)$};
  my $now=sub { $_[0] =~ s{(?<![\w./-])\Q$mount_dir\E/[^/\s]+/\Q$in\E(?=[/\s,"']|$)}{$path}gmr };
  $content=$now->(share_marker($path,"smb"));
  if ($content ne "")
  {
   ($name)=$content =~ /^#### ([A-Za-z0-9._-]+) ####/;
   my $conf=root_read('/etc/samba/smb.conf');
   if ($name && defined $conf && $conf !~ /^#### \Q$name\E ####\s*$/m)
   {
    # (A marker written before 2.2.0: the share gets Previous Versions.)
    root_append('/etc/samba/smb.conf',samba_previous_versions($content,$path))
      or write_log("samba","WARNING","the share marker in $path was not taken: see the web server log");
   }
  }

  ### NFS: the marker is the /etc/exports line
  $content=$now->(share_marker($path,"nfs"));
  if ($content ne "")
  {
   ($content)=split(/\n/,$content);
   my $conf=root_read('/etc/exports');
   if ($content ne "" && defined $conf && index($conf,$content) < 0)
   {
    root_append('/etc/exports',"$content\n")
      or write_log("nfs","WARNING","the share marker in $path was not taken: see the web server log");
   }
  }
 }
 root_do('nfs','reexport');
 service_ctl('reload','smb.service') if get_service_status('smb.service');
}


########################### Main ############################

#check_env;

1;
