package EasyNAS::Controller::Dashboard;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use XML::LibXML;
use easynas;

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

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $username=$self->session('user');
  my $action=$self->param('action');

  # Live-stats endpoint for the dashboard poll: only CPU + memory (skip the
  # expensive disk/fs/vol enumeration), returned as JSON.
  if (defined $action && $action eq "stats") {
    my %cpu    = cpu_info();
    my %memory = memory_info();
    $self->render(json => { cpu => \%cpu, memory => \%memory });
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
