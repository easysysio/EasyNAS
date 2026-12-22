package EasyNAS::Controller::Dashboard;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use XML::LibXML;
use Time::HiRes ();
use easynas;

# The kernel's network interfaces (the tests point this elsewhere).
our $NET = '/sys/class/net';

# Where the Cloud Backup add-on notes how each backup last went (its
# <job>.status files hold no secrets; the tests point this elsewhere).
our $CLOUD_STATE = '/var/lib/easynas/cloudbackup';

# How many cloud backups failed the last time they ran.
sub cloud_failed {
  my $n = 0;
  opendir(my $dh, $CLOUD_STATE) or return 0;
  for my $f (grep { /^job[1-9][0-9]{0,2}\.status$/ } readdir $dh) {
    open(my $fh, '<', "$CLOUD_STATE/$f") or next;
    while (<$fh>) { if (/^result=failed$/) { $n++; last } }
    close $fh;
  }
  closedir $dh;
  return $n;
}

# The byte counters of the network connections that carry the NAS's traffic,
# for the Dashboard's Network panel: { name => {rx, tx, speed} }. A port in
# a bond or bridge is left out (the bond or bridge counts its traffic), and
# so is what is only virtual (lo, containers' cables, tunnels), except a bond
# and a bridge with a real port. Only connections that are up are listed.
sub net_counters {
  my %net;
  opendir(my $dh, $NET) or return \%net;
  for my $if (sort readdir $dh) {
    next unless $if =~ /^[A-Za-z0-9_][A-Za-z0-9_.:-]{0,14}$/ && $if ne 'lo';
    my $d = "$NET/$if";
    next if -e "$d/master";
    my $real = -e "$d/device" || -d "$d/bonding";
    if (!$real && -d "$d/brif" && opendir(my $bh, "$d/brif")) {
      $real = grep { !/^\./ && -e "$NET/$_/device" } readdir $bh;
      closedir $bh;
    }
    next unless $real;
    my $state = _first_line("$d/operstate");
    next unless $state eq 'up' || $state eq 'unknown';
    my ($rx, $tx) = map { _first_line("$d/statistics/${_}_bytes") } qw(rx tx);
    next unless $rx =~ /^\d+$/ && $tx =~ /^\d+$/;
    my $speed = _first_line("$d/speed");
    $net{$if} = { rx => $rx + 0, tx => $tx + 0, speed => ($speed =~ /^\d+$/ && $speed > 0 ? $speed + 0 : 0) };
  }
  closedir $dh;
  return \%net;
}

sub _first_line {
  my ($f) = @_;
  open(my $fh, '<', $f) or return '';
  my $l = <$fh>;
  close $fh;
  $l //= '';
  chomp $l;
  return $l;
}

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $username=$self->session('user');
  my $action=$self->param('action');

  # Live-stats endpoint for the dashboard poll: CPU, memory and the network
  # byte counters (the page works out the speeds; skip the expensive
  # disk/fs/vol enumeration), returned as JSON.
  if (defined $action && $action eq "stats") {
    my %cpu    = cpu_info();
    my %memory = memory_info();
    $self->render(json => { cpu => \%cpu, memory => \%memory,
                            net => net_counters(), time => Time::HiRes::time() });
    return;
  }

  my $addon = get_addon_info("dashboard");
  my %addons = get_addons();
  my %TEXT=get_lang_text($addon->{'name'});
  my %fs = fs_info();
  my %disks  = disk_info();
  my %vol    = vol_info();
  my %users  = users_info();
  my %cpu    = cpu_info();
  my %memory = memory_info();
  my $updates= get_update_file();
  my $missing_update;
  my $dom;
  
  if ($username eq "admin") {
   if (-e $updates) {
    eval {  $dom = XML::LibXML->load_xml(location => $updates) };
    if (! $@) {
     if ($dom->findnodes('/stream/update-status/update-list/update')) {
	$missing_update=1;
     }
     else {
	$missing_update=0;
     }	
    }
   }
  }
  
  $self->render(template => 'easynas/dashboard', 
		addon => $addon,
		TEXT =>\%TEXT,
		missing_update => $missing_update,
		update_count => get_update_count(),
		addons =>\%addons,
		cloud_failed => ($addons{cloudbackup} ? cloud_failed() : 0),
		filesystems => \%fs,
		disks => \%disks,
		cpu => \%cpu,
		memory => \%memory,
		fs_number => scalar(keys %fs ),
		disk_number => scalar(keys %disks),
		vol_number => scalar(keys %vol),
		user_number => scalar(keys %users));
}

1;
