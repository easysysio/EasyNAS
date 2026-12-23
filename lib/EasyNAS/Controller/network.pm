package EasyNAS::Controller::Network;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::IOLoop;
use Mojo::Util qw(encode);
use easynas;


my $msg;
my $result;
my $addon   = get_addon_info("network");
my %TEXT=get_lang_text($addon->{'name'});
my $service = ($addon->{service});

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action'); 
  $msg="";
  $result=""; 
  $self->stash(addon => $addon, 
	       TEXT =>\%TEXT);

  ### activate ###
  if (defined $action && $action eq "activate") {
   service_ctl('start',$service);
   service_ctl('enable',$service);
   write_log($addon->{"name"},"INFO","$addon->{\"description\"} Service started");
  }


  #### Wi-Fi #####
  # These wait for the wireless card (a search takes seconds, joining a
  # network up to a minute or two), so they run beside the web interface.
  if (defined $action && $action eq "status") { return wifi_list($self) }
  if (defined $action && $action eq "wifi")   { return wifi_connect($self) }
  if (defined $action && $action eq "forget") { return wifi_forget($self) }

  #### save #####
  if (defined $action && $action eq "save") {
  save($self);
  }

   ##### edit #####
  if (defined $action && $action eq "editmenu") {
   my $interface=$self->param("interface");
   my %networks=networks_info();
   # The browser came in on this interface's own address: changing it cuts the
   # page off before the answer, so the page follows the NAS by itself.
   my $address=($networks{$interface // ""} // [])->[4] // "";
   (my $reached=$self->tx->local_address // "") =~ s/^::ffff://i;
   $self->stash(networks => \%networks,
	        interface => $interface,
	        wifi => (($networks{$interface // ""} // [])->[1] // "") eq "wifi" ? 1 : 0,
	        here => ($address ne "" && $address eq $reached) ? $address : "");
   $self->render(template => 'easynas/network_edit');
   return;
  }

  return menu($self);
}

##### menu ######
sub menu($self) {
  my $service_active=get_service_status($service);
  my %networks=networks_info();
  $self->stash(service_active => $service_active,
	       networks => \%networks,
	       result => $result,
      	       msg => $msg );
  $self->render(template => 'easynas/network'); 
}

##### Wi-Fi ######

# A root helper's command that takes a while: $then gets (done, what it said).
sub wifi_run ($self, $run, $then) {
  $self->render_later;
  $self->inactivity_timeout(180);
  Mojo::IOLoop->subprocess->run_p(sub { my @r = $run->(); return @r })->then(sub (@r) { $then->(@r) })
   ->catch(sub ($err) {
     write_log("network","ERROR","Wi-Fi: $err");
     $self->reply->exception($err) unless $self->res->code;
   });
  return;
}

# The networks this card hears, as JSON.
sub wifi_list ($self) {
  my $interface=$self->param("interface") // "";
  return wifi_run($self, sub { root_do('wifi','list',$interface) }, sub ($ok, $out) {
    write_log("network","ERROR","$interface: Wi-Fi networks not listed: $out") unless $ok;
    my @networks;
    foreach (split /\n/, $ok ? $out : "") {
      my ($used,$signal,$security,$ssid,$ghz)=split /\t/;
      next unless ($ssid // "") =~ /^(?:[0-9a-f]{2})+$/i;
      push @networks, { ssid => $ssid, name => text_of(pack('H*',$ssid)), signal => $signal+0,
                        security => $security, ghz => $ghz, used => $used eq "*" ? 1 : 0 };
    }
    $self->render(json => { ok => $ok ? 1 : 0, networks => \@networks });
  });
}

# Join the network picked from the list (its name in hex, as the list gave
# it), or a hidden one by the name typed in.
sub wifi_connect ($self) {
  my $interface=$self->param("interface") // "";
  my $hidden=($self->param("hidden") // "") eq "1";
  my $ssid=$hidden ? unpack('H*',encode('UTF-8',$self->param("name") // "")) : ($self->param("ssid") // "");
  my $security=$self->param("security") // "";
  my $password=encode('UTF-8',$self->param("password") // "");
  my $name=$ssid =~ /^(?:[0-9a-f]{2})+$/i ? text_of(pack('H*',$ssid)) : "";
  my $fail=sub ($why) {
    $result="fail";
    $msg=$TEXT{$why};
    menu($self);
  };
  return $fail->('wifi_bad_name') unless $name ne "" && length($ssid) <= 64;
  my $needs=$security eq "wpa" || $security eq "sae";
  return $fail->('wifi_bad_password') if $needs && ($password eq "" || $password =~ /[^\x20-\x7e]/);
  # The password goes to the helper on its stdin: never in a command line,
  # where others on the NAS could see it, nor in the log.
  return wifi_run($self, sub {
    return root_feed_status($password, 'wifi','connect',$interface,$ssid,$security,$hidden ? 'hidden' : ());
  }, sub ($ok, $status, $out) {
    if ($ok) {
      write_log("network","INFO","$interface: on the Wi-Fi network ".encode('UTF-8',$name));
      $result="success";
      $msg=$TEXT{'wifi_connected'}." ".$name;
      return menu($self);
    }
    write_log("network","ERROR","$interface: Wi-Fi network ".encode('UTF-8',$name)." not joined: $out");
    $fail->($status == 2 ? 'wifi_bad_password' : $status == 3 ? 'wifi_wrong_password' : $status == 4 ? 'wifi_not_found' : 'wifi_failed');
  });
}

sub wifi_forget ($self) {
  my $interface=$self->param("interface") // "";
  return wifi_run($self, sub { root_do('wifi','forget',$interface) }, sub ($ok, $out) {
    write_log("network",$ok ? "INFO" : "ERROR",$ok ? "$interface: Wi-Fi network forgotten" : "$interface: Wi-Fi network not forgotten: $out");
    $result=$ok ? "success" : "fail";
    $msg=$TEXT{$ok ? 'wifi_forgotten' : 'wifi_forget_failed'};
    menu($self);
  });
}

##### save ######
sub save($self) {
  my $interface=$self->param("interface");
  my $network=$self->param("network");
  my $ip=$self->param("ip");
  my $subnet=$self->param("subnet");
  my $gateway=$self->param("gateway");
  my $dns1=$self->param("dns1");
  my $dns2=$self->param("dns2");
  my $domain=$self->param("domain");
  my $rc;

  # The root helper checks every value (an interface that exists, IPv4
  # addresses, a prefix length) before NetworkManager sees it.
  my ($ok,$out);
  if (($network // "") eq "auto") {
   ($ok,$out)=root_do('net',$interface // "",'auto');
   write_log("network","ERROR","$interface: DHCP not set: $out") unless $ok;
   if (!$ok) {
    $result="fail";
    $msg=$TEXT{'network_failed_to_save'};
   }
   else {
    $result="success";
    $msg=$TEXT{'network_saved'};
   }
  }
  else {
   my @v=map { (defined $_ && $_ ne "") ? $_ : "-" } ($gateway,$dns1,$dns2);
   ($ok,$out)=root_do('net',$interface // "",'manual',$ip // "",$subnet // "",@v);
   write_log("network","ERROR","$interface: address not set: $out") unless $ok;
   if (!$ok) {
    $result="fail";
    $msg=$TEXT{'network_failed_to_save'};
   }
   else {
    $result="success";
    $msg=$TEXT{'network_saved'};
   }
  }
  return;
}

1;
