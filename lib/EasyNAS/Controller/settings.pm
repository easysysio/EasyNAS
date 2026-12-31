package EasyNAS::Controller::Settings;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::DOM;
use easynas;
use Mojo::Util ();


my $msg;
my $result;
my $addon = get_addon_info("settings");
my %TEXT=get_lang_text($addon->{'name'});

# The web interface's own files (easynas makes its files in /etc/easynas, see
# startup/firstboot.sh): written directly, no root needed. t/web.t points
# them elsewhere.
our $CONF_DIR = "/etc/easynas";

# The two EasyNAS update channels. Exactly one is configured at a time, under
# these aliases: addons.pm, check_update.pl and addon-worker.sh
# all pick the active channel by looking for the EasyNAS_Beta alias, and the
# image (KIWI) bakes in the same ones. The addresses are for showing: the root
# helper has its own copy and adds a repository by alias only (easynas-root
# zypper addrepo), so a page cannot add one of its own.
my %CHANNEL = (
  stable  => { alias => 'EasyNAS',      url => 'https://repo.easysys.io/easynas/stable/RPMS/' },
  testing => { alias => 'EasyNAS_Beta', url => 'https://repo.easysys.io/easynas/testing/RPMS/' },
);

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action'); 
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

######### changesettings #########
  if ($action eq "changesettings") {
   changesettings($self);
  }

######### setdate #########
  if (defined $action && $action eq "setdate") {
   setdate($self);
  }

######### setntp #########
  if (defined $action && $action eq "setntp" && $self->req->method eq "POST") {
   setntp($self);
  }

######### upload_crt #########
  if (defined $action && $action eq "upload_crt") {
   upload_crt($self);
  }

######### setchannel #########
  # POST only: the session cookie is SameSite=Lax, so another site can make a
  # browser GET this page signed in, but not POST to it.
  if (defined $action && $action eq "setchannel" && $self->req->method eq "POST") {
   setchannel($self);
  }

######### setmail / mailtest #########
  # The Notifications tab's form: saved by both buttons; the second also
  # sends a test email with it. POST only.
  my $open_tab='';
  if (defined $action && ($action eq "setmail" || $action eq "mailtest") && $self->req->method eq "POST") {
   $open_tab='tabs-mail';
   setmail($self) and $action eq "mailtest" and mailtest($self);
  }

######### setbackground #########
  # The Appearance tab. POST only.
  if (defined $action && $action eq "setbackground" && $self->req->method eq "POST") {
   $open_tab='tabs-look';
   setbackground($self);
  }

######### setstats #########
  # Statistics, on the first tab. POST only.
  if (defined $action && $action eq "setstats" && $self->req->method eq "POST") {
   setstats($self);
  }

##### menu ######
  my $hostname=`/bin/hostname`;
  # Current date/time to seed the Date/Time tab inputs.
  my $today=`/bin/date +%Y-%m-%d`; chomp $today;
  my $now=`/bin/date +%H:%M`;      chomp $now;
  # Active TLS cert summary (issuer + validity) for the Certificate tab.
  my $cert_info=`/usr/bin/openssl x509 -in $CONF_DIR/easynas.cert -noout -issuer -dates 2>/dev/null`;
  # Port lives in the persistent config layer (/etc/easynas/easynas.conf),
  # not the read-only systemd unit. Fall back to the default if unset.
  my $str=`/usr/bin/grep '^EASYNAS_PORT=' $CONF_DIR/easynas.conf 2>/dev/null`;
  (my $port) = $str =~ /(\d+)/;
  $port = 1443 unless $port;
  # Upgrade-snapshot retention = snapper's NUMBER_LIMIT on the root config
  # (how many pre/post upgrade snapshots to keep before old ones are cleaned).
  # Empty when snapper isn't present (e.g. an ext4 build).
  my $snapshots="";
  my $sc=root_query('snapper-config') // '';
  if ($sc =~ /^NUMBER_LIMIT\s*\|\s*(\S+)/m) { $snapshots=$1; }
  my @repos=repo_list();
  my (undef, $ntp_out)=root_do('system','ntp','status');
  my %ntp=map { /^([a-z]+)=(.*)$/ ? ($1 => $2) : () } split /\n/, ($ntp_out // '');
  $self->stash(hostname => $hostname,
	       ntp => \%ntp,
	       repos => \@repos,
	       channel => active_channel(@repos),
	       channels => \%CHANNEL,
	       port => $port,
	       snapshots => $snapshots,
	       today => $today,
	       now => $now,
	       cert_info => $cert_info,
	       mail => (notify_settings() // {}),
	       open_tab => $open_tab,
	       stats => stats_on(),
	       background => background(),
	       backgrounds => \@easynas::BACKGROUNDS,
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/settings');

}

######## repositories ########
# Every configured zypper repository, as { alias, name, url, enabled }, from
# zypper's XML so nothing depends on its column layout or language.
sub repo_list {
 my ($rc,$xml)=zypper_run("repos");
 return $rc == 0 ? parse_repos($xml) : ();
}

sub parse_repos {
 my ($xml)=@_;
 my @repos;
 Mojo::DOM->new->xml(1)->parse($xml // '')->find('repo')->each(sub {
  my $r=shift;
  push @repos, { alias   => $r->attr('alias') // '',
                 name    => $r->attr('name')  // $r->attr('alias') // '',
                 url     => $r->at('url') ? $r->at('url')->text : '',
                 enabled => ($r->attr('enabled') // '') eq '1' ? 1 : 0 };
 });
 return @repos;
}

# "testing" when the testing channel's repo is enabled, else "stable" (the
# same rule the update code uses).
sub active_channel {
 my @repos=@_;
 foreach my $r (@repos) {
  return 'testing' if $r->{enabled} && $r->{alias} eq $CHANNEL{testing}{alias};
 }
 return 'stable';
}

######## setchannel ########
# Switch the appliance between the stable and testing channels. The new
# channel's repo is added and refreshed FIRST and the old one removed only once
# that worked, so an unreachable repo leaves the appliance on its old channel
# instead of on none. Installed packages are not touched: moving from testing
# to stable keeps the (newer) testing versions until stable catches up.
sub setchannel($self) {
 my $want=$self->param("channel") // '';
 unless (exists $CHANNEL{$want}) {
  $result="fail";
  $msg=$TEXT{'settings_channel_bad'} || "Unknown update channel.";
  return;
 }
 my @repos=repo_list();
 my $have=active_channel(@repos);
 # "stable" is also the answer when neither channel is there (or it is
 # disabled): then choosing it puts it back. No list at all says nothing.
 my $lost=@repos && !grep { $_->{enabled} && $_->{alias} eq $CHANNEL{$have}{alias} } @repos;
 if ($want eq $have && !$lost) {
  $result="success";
  $msg=$TEXT{'settings_channel_same'} || "The appliance is already on this channel.";
  return;
 }
 if (get_update_state() eq "updating") {
  $result="fail";
  $msg=$TEXT{'settings_channel_busy'} || "An update is running; change the channel when it has finished.";
  return;
 }
 my $new=$CHANNEL{$want};
 my $old=$CHANNEL{$want eq 'stable' ? 'testing' : 'stable'};
 my $rc;

 my $out;
 # zypper's own words, logged in full and shown with the message.
 my $why = sub ($step, $out) {
  write_log("settings","ERROR","update channel $have -> $want: zypper $step failed: ".($out =~ s/\s+/ /gr));
  my $r = zypper_reason($out);
  return $r ne '' ? " (zypper: $r)" : '';
 };

 # A stale repo under the new alias (e.g. disabled by hand) would make addrepo
 # fail; clear it first. Fails harmlessly when there is none.
 zypper_run("removerepo",$new->{alias});
 ($rc,$out)=zypper_run("addrepo",$new->{alias});
 if ($rc != 0) {
  $result="fail";
  # zypper exits 7 when another zypper (an add-on install, an update) holds
  # its lock.
  $msg=(($rc >> 8) == 7)
     ? ($TEXT{'settings_channel_locked'} || "The package manager is busy (an add-on install or update is running). Try again when it has finished.")
     : ($TEXT{'settings_channel_failed'} || "Could not change the update channel.").$why->("addrepo",$out);
  return;
 }
 ($rc,$out)=zypper_run("refresh",$new->{alias});
 if ($rc != 0) {
  zypper_run("removerepo",$new->{alias});
  $result="fail";
  $msg=($TEXT{'settings_channel_unreachable'} || "The channel's repository could not be reached; the update channel was not changed.").$why->("refresh",$out);
  return;
 }
 zypper_run("removerepo",$old->{alias});

 # Rebuild the add-on catalog, the pending-update list and the core-image
 # manifest for the new channel. Several network round trips, so in its own
 # transient unit rather than holding up this page.
 root_do("addons","check");
 write_log("settings","INFO","update channel changed from $have to $want");
 $result="success";
 $msg=$TEXT{'settings_channel_changed'} || "Update channel changed. Checking it for updates in the background.";
 return;
}

######## upload_crt ########
# Replace the appliance's TLS certificate (and optionally its key) with an
# uploaded PEM, then restart so the daemon serves it. The daemon reads
# /etc/easynas/easynas.{cert,key} (see the service's -l https://...?cert=&key=).
# The public key of a PEM certificate ('x509') or private key ('pkey') file,
# or '' when openssl can't read it as one.
sub public_key {
 my ($kind,$file)=@_;
 my @cmd=$kind eq 'x509' ? ('x509','-in',$file,'-noout','-pubkey') : ('pkey','-in',$file,'-pubout');
 open(my $fh,'-|','/usr/bin/openssl',@cmd) or return '';
 my $pub=do { local $/; <$fh> } // '';
 close $fh;
 return $? == 0 && $pub =~ /BEGIN PUBLIC KEY/ ? $pub : '';
}

# Replace the contents of $file with $data (it keeps its owner), mode $mode.
sub put_conf_file {
 my ($file,$data,$mode)=@_;
 open(my $fh,'>',$file) or return 0;
 chmod $mode, $fh;
 my $ok=(print $fh $data);
 return close($fh) && $ok;
}

sub upload_crt($self) {
 my $cert_dir=$CONF_DIR;
 my $cert_up=$self->req->upload('cert');
 my $key_up =$self->req->upload('key');
 unless (defined $cert_up && $cert_up->size > 0) {
  $result="fail";
  $msg=$TEXT{'no_cert'} || "No certificate file was provided.";
  return;
 }
 # Check the pair before it replaces the one in use: the web interface
 # restarts on it, and a certificate its key doesn't match would keep it
 # from starting. The key is the uploaded one, or the current one.
 require File::Temp;
 my $tmp=File::Temp->newdir;
 $cert_up->move_to("$tmp/cert");
 my $has_key=(defined $key_up && $key_up->size > 0);
 $key_up->move_to("$tmp/key") if $has_key;
 my $cert_pub=public_key('x509',"$tmp/cert");
 my $key_pub=public_key('pkey',$has_key ? "$tmp/key" : "$cert_dir/easynas.key");
 if ($cert_pub eq '' || ($has_key && $key_pub eq '')) {
  $result="fail";
  $msg=$TEXT{'settings_cert_bad'} || "That is not a PEM certificate and key.";
  return;
 }
 if ($cert_pub ne $key_pub) {
  $result="fail";
  $msg=$TEXT{'settings_cert_mismatch'} || "The certificate does not match the key.";
  return;
 }
 my $slurp=sub { open(my $fh,'<',$_[0]) or return undef; local $/; my $d=<$fh>; close $fh; $d };
 if (($has_key && !put_conf_file("$cert_dir/easynas.key",$slurp->("$tmp/key"),0600))
     || !put_conf_file("$cert_dir/easynas.cert",$slurp->("$tmp/cert"),0644)) {
  $result="fail";
  $msg=$TEXT{'settings_cert_failed'} || "The certificate could not be saved.";
  return;
 }
 write_log("settings","INFO","TLS certificate was uploaded");
 $result="success";
 $msg=$TEXT{'settings_cert_uploaded'} || "Certificate uploaded. Restarting to apply it...";
 # Restart so the daemon picks up the new cert/key.
 service_ctl('restart-later','easynas.service');
 return;
}

######## setdate ########
# Manually set the system date/time (a fallback when NTP isn't in use). Inputs
# are shape-checked here and checked again by the root helper.
sub setdate($self) {
 my $date=$self->param("date");   # YYYY-MM-DD
 my $time=$self->param("time");   # HH:MM
 unless (defined $date && $date =~ /^\d{4}-\d{2}-\d{2}$/
      && defined $time && $time =~ /^\d{2}:\d{2}$/) {
  $result="fail";
  $msg=$TEXT{'error_updating_date'} || "Invalid date or time.";
  return;
 }
 # The helper checks it is a real date and sets the hardware clock too.
 my ($ok)=root_do('system','date',$date,$time);
 if (!$ok) {
  $result="fail";
  $msg=$TEXT{'error_updating_date'} || "Failed to set the date/time.";
  return;
 }
 write_log("settings","INFO","date/time was changed");
 $result="success";
 $msg=$TEXT{'settings_date_set'} || "Date and time updated.";
 return;
}

######## setntp ########
# Set the clock automatically (NTP, through chrony) or not. The servers are
# up to three names or addresses; none means openSUSE's own pool.
sub setntp($self) {
 if (!$self->param("ntp")) {
  my ($ok)=root_do('system','ntp','off');
  ($result,$msg)=$ok ? ("success",$TEXT{'settings_ntp_off'}) : ("fail",$TEXT{'settings_ntp_failed'});
  write_log("settings",$ok ? "INFO" : "ERROR","the clock is set by hand".($ok ? "" : ": failed"));
  return;
 }
 my @servers=grep { $_ ne '' } split /[\s,]+/, ($self->param("servers") // '');
 if (@servers > 3 || grep { !/^[A-Za-z0-9](?:[A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$/ } @servers) {
  ($result,$msg)=("fail",$TEXT{'settings_ntp_bad'});
  return;
 }
 my ($ok,$out)=root_do('system','ntp','on',@servers);
 if (!$ok) {
  ($result,$msg)=("fail",$TEXT{'settings_ntp_failed'});
  write_log("settings","ERROR","NTP could not be turned on: ".(($out // '') =~ s/\s+/ /gr));
  return;
 }
 write_log("settings","INFO","the clock is set automatically from ".(@servers ? "@servers" : "openSUSE's pool"));
 ($result,$msg)=("success",$TEXT{'settings_ntp_on'});
 return;
}

######## setmail #######
# Where alerts (and, if asked for, messages) are emailed: no address, no
# email. The password field left empty keeps the one saved; without a user
# name there is none.
my $EMAIL_RE = qr/\A[^\s<>,;"\\@]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+\z/;
sub setmail($self) {
 my %c=map { my $v=$self->param($_) // ''; $v =~ s/\A\s+|\s+\z//g; ($_ => $v) } qw(to from server port security user password);
 $c{messages}=$self->param("messages") ? 1 : 0;
 $c{security}='starttls' unless $c{security} =~ /\A(?:starttls|ssl|none)\z/;
 my $bad=sub { ($result,$msg)=("fail",$_[0]); return 0 };
 return $bad->($TEXT{'settings_mail_bad_to'} || 'The address to send to is not an email address.')
  if $c{to} ne '' && $c{to} !~ $EMAIL_RE;
 return $bad->($TEXT{'settings_mail_bad_from'} || 'The sender is not an email address.')
  if $c{from} ne '' && $c{from} !~ $EMAIL_RE;
 return $bad->($TEXT{'settings_mail_no_server'} || 'Give the mail server that sends the email (such as smtp.gmail.com).')
  if $c{to} ne '' && $c{server} eq '';
 return $bad->($TEXT{'settings_mail_bad_server'} || 'The mail server is a name such as smtp.gmail.com, or an address.')
  if $c{server} ne '' && $c{server} !~ /\A(?:[A-Za-z0-9](?:[A-Za-z0-9.-]{0,251}[A-Za-z0-9])?|\[[0-9A-Fa-f:.]{2,45}\])\z/;
 return $bad->($TEXT{'settings_mail_bad_port'} || 'The port is a number from 1 to 65535, or empty for the usual one.')
  if $c{port} ne '' && !($c{port} =~ /\A\d{1,5}\z/ && $c{port} >= 1 && $c{port} <= 65535);
 return $bad->($TEXT{'settings_mail_bad_user'} || 'The user name and password are one line each, of at most 254 characters.')
  if grep { length($_) > 254 || /[\x00-\x1f\x7f]/ } @c{qw(user password)};
 $c{password}=Mojo::Util::encode('UTF-8',$c{password});     # as mail servers expect it
 my $old=notify_settings();
 $c{password}=$old->{password} // '' if $c{password} eq '' && $c{user} ne '';
 $c{password}='' if $c{user} eq '';
 if (!notify_save(\%c)) {
  write_log("settings","ERROR","the email settings could not be saved");
  return $bad->($TEXT{'settings_mail_not_saved'} || 'The email settings could not be saved.');
 }
 write_log("settings","INFO",$c{to} ne '' ? "alerts are emailed to $c{to} through $c{server}".($c{messages} ? ", messages too" : "") : "alerts are not emailed");
 ($result,$msg)=("success",$c{to} ne '' ? ($TEXT{'settings_mail_saved'} || 'Saved: alerts will be emailed.') : ($TEXT{'settings_mail_off'} || 'Saved: no email (alerts are on the bell only).'));
 return 1;
}

######## the background ########
sub setbackground($self) {
 my $n=$self->param("background") // '';
 if (background_save($n)) {
  write_log("settings","INFO","the background is now $n");
  ($result,$msg)=("success",$TEXT{'settings_background_saved'});
 } else {
  write_log("settings","ERROR","the background could not be saved");
  ($result,$msg)=("fail",$TEXT{'settings_background_not_saved'});
 }
}

sub setstats($self) {
 my $on=($self->param("stats") // '') eq '1' ? 1 : 0;
 if (stats_save($on)) {
  write_log("settings","INFO","statistics are now ".($on ? "on" : "off"));
  ($result,$msg)=("success",$TEXT{$on ? 'settings_stats_on' : 'settings_stats_off'});
 } else {
  write_log("settings","ERROR","the statistics setting could not be saved");
  ($result,$msg)=("fail",$TEXT{'settings_failed'});
 }
}

sub mailtest($self) {
 if ((notify_settings()->{to} // '') eq '') {
  ($result,$msg)=("fail",$TEXT{'settings_mail_test_no_to'} || 'Give an address to send to first.');
  return;
 }
 my ($ok,$why)=notify_mail_test();
 write_log("settings",$ok ? "INFO" : "ERROR","test email".($ok ? " sent" : " not sent: $why"));
 ($result,$msg)=$ok ? ("success",$TEXT{'settings_mail_test_sent'} || 'A test email was sent. Look for it in the inbox (or the spam folder).')
                    : ("fail",($TEXT{'settings_mail_test_failed'} || 'The test email was not sent:')." $why");
 return;
}

# The ports of EasyNAS's own add-ons: kept for one that is installed, also
# while it is turned off.
my %ADDON_PORT = (2049 => ['nfs','NFS'], 3260 => ['iscsi','iSCSI'], 3306 => ['mariadb','MariaDB'],
                  6800 => ['download','Download Station'], 6881 => ['download','Download Station'],
                  8096 => ['jellyfin','Jellyfin'], 8200 => ['dlna','DLNA'], 8443 => ['phpmyadmin','phpMyAdmin']);

# Why the web interface can't have this port; '' when it can. Tried by opening
# it, on IPv4 and IPv6: only "in use" says no.
sub port_taken {
 my ($port)=@_;
 my ($name,$label)=@{$ADDON_PORT{$port} // []};
 my %installed=get_addons();
 return sprintf($TEXT{'settings_port_of_addon'},$port,$label) if $name && $installed{$name};
 require IO::Socket::IP;
 for my $any ('0.0.0.0','::') {
  next if IO::Socket::IP->new(Listen => 1, LocalHost => $any, LocalPort => $port, ReuseAddr => 1, ($any eq '::' ? (V6Only => 1) : ()));
  return sprintf($TEXT{'settings_port_in_use'},$port) if $!{EADDRINUSE};
 }
 return '';
}

######## changesettings #######
sub changesettings($self) {
 my $port=$self->param("port");
 my $hostname=$self->param("hostname");
 my $rc;
 unless (defined $port && $port =~ /^\d{4,5}$/ && $port >= 1025 && $port <= 65535) {
  $result="fail";
  $msg=$TEXT{'settings_bad_port'};
  return;
 }
 my ($now)=(`/usr/bin/grep '^EASYNAS_PORT=' $CONF_DIR/easynas.conf 2>/dev/null` // '') =~ /(\d+)/;
 if ($port != ($now // 1443) && (my $why=port_taken($port))) {
  $result="fail";
  $msg=$why;
  return;
 }
 unless (defined $hostname && length($hostname) <= 253
         && $hostname =~ /^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*$/) {
  $result="fail";
  $msg=$TEXT{'settings_bad_hostname'} || "A host name has letters, digits and '-', in parts split by '.'.";
  return;
 }
 # Upgrade-snapshot retention: set snapper's NUMBER_LIMIT (and make sure the
 # number-cleanup algorithm is on so old snapshots are actually removed).
 my $snapshots=$self->param("snapshots");
 if (defined $snapshots && $snapshots =~ /^\d+$/ && $snapshots >= 1 && $snapshots <= 100) {
  root_do('system','snapshots',$snapshots+0);
 }
 # /etc/hostname, /etc/hosts and the running system's name
 $rc=system("/usr/bin/sudo","/easynas/startup/easynas-root","hostname",$hostname);
 # Persist the port to the config layer. systemd holds the listening socket
 # (easynas.socket), so web-port.sh copies the port into its drop-in and
 # restarts the web interface: only the app on the same port (connections
 # wait meanwhile), the socket too on a new one. In its own transient unit so
 # it outlives this process, which it restarts.
 unless (put_conf_file("$CONF_DIR/easynas.conf","EASYNAS_PORT=$port\n",0644)) {
  $result="fail";
  $msg=$TEXT{'settings_failed'} || "The settings could not be saved.";
  return;
 }
 # Once the answer is out, or the restart takes it along.
 $self->tx->on(finish => sub { root_do('system','web-port') });
 $result="success";
 $self->stash(port_saved => 1);
 $msg=$TEXT{'settings_saved'};
 return;
}
  

1;
