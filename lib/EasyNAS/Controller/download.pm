package EasyNAS::Controller::Download;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::JSON qw(encode_json decode_json);
use MIME::Base64 qw(encode_base64);
use HTTP::Tiny;
use easynas;

# Download Station: aria2 (easynas-download.service) downloads links, torrents
# and magnet links into one volume. This page talks to aria2 over its own
# interface on this machine (127.0.0.1:6800, with the secret root made, which
# only the web interface can read), and its settings go through
# startup/download-helper.sh, which checks them again as root.

my $msg;
my $result;
my $addon = get_addon_info("download");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

our $SECRET = '/etc/easynas/download.secret';
our $RPC_URL = 'http://127.0.0.1:6800/jsonrpc';
our $MAX_TORRENT = 4 << 20;
my $GID_RE = qr/\A[0-9a-f]{16}\z/;
my $VOL_RE = qr{\A[A-Za-z0-9_][A-Za-z0-9_-]*/[A-Za-z0-9_][A-Za-z0-9_.-]*\z};
my @KEYS = qw(gid status totalLength completedLength uploadLength downloadSpeed uploadSpeed
              files bittorrent errorMessage seeder followedBy);

##### rpc #####
# aria2.<method>(@params): (its result) when it answered, else (undef, why).
# The tests put their own in its place.
our $rpc = sub {
 my ($method, @params) = @_;
 open(my $fh, '<', $SECRET) or return (undef, 'not running');
 my $secret = <$fh> // ''; close $fh;
 chomp $secret;
 my $res = HTTP::Tiny->new(timeout => 5)->post($RPC_URL, {
   headers => { 'Content-Type' => 'application/json' },
   content => encode_json({ jsonrpc => '2.0', id => 'easynas', method => "aria2.$method",
                            params => ["token:$secret", @params] }) });
 return (undef, 'not running') if $res->{status} == 599;
 my $j = eval { decode_json($res->{content}) } // {};
 return (undef, $j->{error}{message} // "HTTP $res->{status}") if $j->{error} || !$res->{success};
 return ($j->{result});
};
sub rpc { return $rpc->(@_) }

##### helper #####
# (exit status, what it said). LIST form, no shell.
our $helper = sub {
 my @args = @_;
 my $pid = open(my $fh, '-|') // return (1, 'cannot start the helper');
 if (!$pid) { open(STDERR, '>&', \*STDOUT); exec '/usr/bin/sudo', '/easynas/startup/download-helper.sh', @args; exit 127; }
 local $/; my $out = <$fh> // ''; close $fh;
 return ($? >> 8, $out);
};
sub settings {
 my ($rc, $out) = $helper->('status');
 my %s = map { /^(\w+)=(.*)$/ ? ($1 => $2) : () } split /\n/, $out;
 return \%s;
}

##### the list #####
sub human {
 my ($n) = @_;
 $n //= 0;
 my @u = ('B', 'KB', 'MB', 'GB', 'TB');
 my $i = 0;
 while ($n >= 1024 && $i < $#u) { $n /= 1024; $i++ }
 return $i ? sprintf('%.1f %s', $n, $u[$i]) : "$n B";
}
sub name_of {
 my ($d) = @_;
 my $bt = $d->{bittorrent} // {};
 return $bt->{info}{name} if ref $bt->{info} eq 'HASH' && defined $bt->{info}{name} && $bt->{info}{name} ne '';
 my $f = ($d->{files} // [])->[0] // {};
 return $1 if ($f->{path} // '') =~ m{([^/]+)\z};
 my $uri = (($f->{uris} // [])->[0] // {})->{uri} // '';
 return 'magnet: ' . ($uri =~ /dn=([^&]+)/ ? $1 =~ s/\+/ /gr =~ s/%([0-9A-Fa-f]{2})/chr hex $1/ger : 'getting its details')
   if $uri =~ /\Amagnet:/i;
 return $uri =~ m{([^/?#]+)(?:[?#].*)?\z} ? $1 : ($uri || $d->{gid});
}
# Each download, as the page shows it; undef when aria2 isn't answering.
sub downloads {
 my @all;
 my ($active, $why) = rpc('tellActive', \@KEYS);
 return undef unless defined $active;
 my ($waiting) = rpc('tellWaiting', 0, 1000, \@KEYS);
 my ($stopped) = rpc('tellStopped', 0, 1000, \@KEYS);
 for my $d (@$active, @{ $waiting // [] }, @{ $stopped // [] }) {
  next unless ref $d eq 'HASH' && ($d->{gid} // '') =~ $GID_RE;
  # Gone, or a magnet link's first step (its details), now followed by the
  # download itself.
  next if ($d->{status} // '') eq 'removed' || (($d->{status} // '') eq 'complete' && @{ $d->{followedBy} // [] });
  my ($total, $done) = ($d->{totalLength} // 0, $d->{completedLength} // 0);
  my $speed = $d->{downloadSpeed} // 0;
  my $state = $d->{status} // '';
  $state = 'seeding' if $state eq 'active' && ($d->{seeder} // '') eq 'true';
  push @all, { gid => $d->{gid}, name => name_of($d), state => $state,
               size => $total ? human($total) : '', percent => $total ? int(100 * $done / $total) : 0,
               down => $speed ? human($speed) . '/s' : '', up => ($d->{uploadSpeed} // 0) ? human($d->{uploadSpeed}) . '/s' : '',
               eta => ($speed && $total > $done) ? eta(($total - $done) / $speed) : '',
               error => $state eq 'error' ? ($d->{errorMessage} // '') : '' };
 }
 return \@all;
}
sub eta {
 my ($s) = @_;
 $s = int($s);
 return sprintf('%dd %dh', $s / 86400, ($s % 86400) / 3600) if $s >= 86400;
 return sprintf('%dh %02dm', $s / 3600, ($s % 3600) / 60) if $s >= 3600;
 return sprintf('%dm %02ds', $s / 60, $s % 60);
}

##### add #####
# Links one a line: http, https, ftp or magnet. And a .torrent file.
sub add ($self) {
 my @links = grep { length } map { s/\A\s+|\s+\z//gr } split /\n/, ($self->param('links') // '');
 my $upload = $self->req->upload('torrent');
 $upload = undef if $upload && !$upload->size;
 return fail($TEXT{'download_nothing'} || 'Give a link, or pick a .torrent file.') unless @links || $upload;
 for (@links) {
  return fail(($TEXT{'download_bad_link'} || 'Not a link it can download (http, https, FTP or magnet):') . ' ' . substr($_, 0, 80))
   unless length($_) <= 8192 && m{\A(?:(?:https?|ftp)://[^\s/?#]+[^\s]*|magnet:\?\S+)\z}i;
 }
 my $added = 0;
 for (@links) {
  my ($gid, $why) = rpc('addUri', [$_]);
  return fail(($TEXT{'download_not_added'} || 'Download Station did not take it:') . " $why") unless defined $gid;
  $added++;
 }
 if ($upload) {
  return fail($TEXT{'download_bad_torrent'} || 'That is not a .torrent file.')
   if $upload->size > $MAX_TORRENT || $upload->slurp !~ /\Ad\d+:/;
  my ($gid, $why) = rpc('addTorrent', encode_base64($upload->slurp, ''));
  return fail(($TEXT{'download_not_added'} || 'Download Station did not take it:') . " $why") unless defined $gid;
  $added++;
 }
 write_log($addon->{name}, "INFO", "added $added download" . ($added == 1 ? '' : 's'));
 ($result, $msg) = ('success', $added == 1 ? ($TEXT{'download_added'} || 'Added.') : ($TEXT{'download_added_n'} || 'Added:') . " $added");
 return 1;
}
sub fail { ($result, $msg) = ('fail', $_[0]); return 0 }

##### one download #####
sub task ($self, $action) {
 my $gid = $self->param('gid') // '';
 return fail($TEXT{'download_gone'} || 'That download is not in the list any more.') unless $gid =~ $GID_RE;
 my ($st) = rpc('tellStatus', $gid, ['status']);
 return fail($TEXT{'download_gone'} || 'That download is not in the list any more.') unless ref $st eq 'HASH';
 my $s = $st->{status} // '';
 my ($ok, $why);
 if    ($action eq 'pause')  { ($ok, $why) = rpc('pause', $gid) }
 elsif ($action eq 'resume') { ($ok, $why) = rpc('unpause', $gid) }
 elsif ($s =~ /\A(?:complete|error|removed)\z/) { ($ok, $why) = rpc('removeDownloadResult', $gid) }
 else                        { ($ok, $why) = rpc('forceRemove', $gid) }
 return fail(($TEXT{'download_not_done'} || 'Download Station could not do that:') . " $why") unless defined $ok;
 write_log($addon->{name}, "INFO", "$action $gid");
 return 1;
}

# Take what is finished or failed off the list; the files stay. To aria2 a
# torrent being shared is still active, though all of it is here: it is
# stopped first, or it would stay on the list.
sub clear_finished {
 my ($active, $why) = rpc('tellActive', \@KEYS);
 my ($waiting) = rpc('tellWaiting', 0, 1000, \@KEYS);
 my ($stopped) = rpc('tellStopped', 0, 1000, \@KEYS);
 my $no = ($TEXT{'download_not_done'} || 'Download Station could not do that:');
 return fail("$no $why") unless defined $active;
 my @shared = grep { ($_->{gid} // '') =~ $GID_RE } (
  (grep { ($_->{seeder} // '') eq 'true' } @$active),
  (grep { ref $_->{bittorrent} eq 'HASH' && ref $_->{bittorrent}{info} eq 'HASH' && ($_->{totalLength} // 0) > 0
          && $_->{completedLength} == $_->{totalLength} } @{ $waiting // [] }));
 my $n = @shared + grep { ($_->{status} // '') eq 'error' || (($_->{status} // '') eq 'complete' && !@{ $_->{followedBy} // [] }) } @{ $stopped // [] };
 for my $d (@shared) {
  my $ok;
  ($ok, $why) = rpc('forceRemove', $d->{gid});
  return fail("$no $why") unless defined $ok;
 }
 # aria2 stops them a moment later: wait for it, 2 seconds at most.
 my %going = map { ($_->{gid} => 1) } @shared;
 for (1 .. 20) {
  last unless %going;
  my ($now) = rpc('tellActive', ['gid']);
  last unless grep { $going{$_->{gid} // ''} } @{ $now // [] };
  select(undef, undef, undef, 0.1);
 }
 my $ok;
 ($ok, $why) = rpc('purgeDownloadResult');
 return fail("$no $why") unless defined $ok;
 write_log($addon->{name}, "INFO", "cleared $n finished") if $n;
 ($result, $msg) = ('success', $n ? ($TEXT{'download_cleared'} || 'Cleared from the list:') . " $n"
                                  : ($TEXT{'download_none_finished'} || 'Nothing on the list is finished.'));
 return 1;
}

##### settings #####
sub set_settings ($self) {
 my %p = map { ($_ => ($self->param($_) // '') =~ s/\A\s+|\s+\z//gr) } qw(volume max_active down_limit up_limit seed_ratio bt_port);
 return fail($TEXT{'download_pick_volume'} || 'Pick the folder to download to.') unless $p{volume} =~ $VOL_RE;
 return fail($TEXT{'download_bad_settings'} || 'Check the numbers: downloads at once 1 to 20, limits 0 or more (KB/s), seeding ratio 0 to 10, port 1024 to 65535.')
  unless $p{max_active} =~ /\A\d{1,2}\z/ && $p{max_active} >= 1 && $p{max_active} <= 20
      && $p{down_limit} =~ /\A\d{1,7}\z/ && $p{up_limit} =~ /\A\d{1,7}\z/
      && $p{down_limit} <= 1000000 && $p{up_limit} <= 1000000
      && $p{seed_ratio} =~ /\A(?:\d(?:\.\d)?|10(?:\.0)?)\z/
      && $p{bt_port} =~ /\A\d{4,5}\z/ && $p{bt_port} >= 1024 && $p{bt_port} <= 65535 && $p{bt_port} != 6800;
 my ($rc, $out) = $helper->('set', map { "$_=$p{$_}" } qw(volume max_active down_limit up_limit seed_ratio bt_port));
 if ($rc == 6) {
  return fail($TEXT{'download_on'} || 'Nothing was saved. Turn Download Station off first, with the switch at the top, to change its folder.');
 }
 if ($rc) {
  $out =~ s/\s+\z//;
  write_log($addon->{name}, "ERROR", "settings not saved: $out");
  return fail(($TEXT{'download_not_saved'} || 'The settings were not saved:') . " $out");
 }
 write_log($addon->{name}, "INFO", "settings saved: downloads go to $p{volume}");
 ($result, $msg) = ('success', $TEXT{'download_saved'} || 'Saved.');
 return 1;
}

##### view #####
# What Home shows of it (docs/home-design.md).
sub home_widget {
 my $list = get_service_status($service) ? downloads() : undef;
 return { big => $TEXT{home_dl_off} // 'Off', sub => $TEXT{home_dl_off_sub} // '' } unless defined $list;
 my @on   = grep { $_->{state} eq 'active' } @$list;
 my @wait = grep { $_->{state} =~ /^(?:waiting|paused)$/ } @$list;
 my @done = grep { $_->{state} =~ /^(?:complete|seeding)$/ } @$list;
 my @bad  = grep { $_->{state} eq 'error' } @$list;
 my %h = (level => @bad ? 'warn' : '',
          rows => [map { { name => $_->{name}, text => join(', ', grep { $_ ne '' } $_->{down}, $_->{eta}), percent => $_->{percent} } } @on]);
 $h{big} = @on ? sprintf($TEXT{home_dl_running}, scalar @on) : @wait ? sprintf($TEXT{home_dl_waiting}, scalar @wait) : $TEXT{home_dl_none};
 if (@on == 1) {
  $h{sub} = $on[0]{name} . ($on[0]{eta} ne '' ? ', ' . sprintf($TEXT{home_dl_left}, $on[0]{eta}) : '');
  $h{percent} = $on[0]{percent};
 }
 else {
  $h{sub} = join ', ', (@bad ? sprintf($TEXT{home_dl_failed}, scalar @bad) : ()), (@done ? sprintf($TEXT{home_dl_done}, scalar @done) : ());
 }
 return \%h;
}

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
        return;
  }
  my $action=$self->param('action') // "";
  $msg="";
  $result="";

  # The page's script asks for the list every few seconds.
  if ($action eq 'status') {
   my $list = downloads();
   return $self->render(json => { running => defined $list ? 1 : 0, downloads => $list // [] });
  }

  if ($action eq 'downloadon') {
   my $vol = settings()->{volume} // '';
   # Saved again first: the volume's group may have changed since.
   my ($rc, $out) = $vol =~ $VOL_RE ? $helper->('set', "volume=$vol") : (1, '');
   if ($vol eq '') {
    fail($TEXT{'download_pick_volume_first'} || 'Pick the folder to download to first (Settings).');
   } elsif ($rc) {
    fail(($TEXT{'download_not_started'} || 'Download Station was not started:') . ' ' . ($out =~ s/\s+\z//r));
   } elsif (service_ctl('start', $service)) {
    service_ctl('enable', $service);
    write_log($addon->{name}, "INFO", "Download Station started");
   } else {
    fail($TEXT{'download_start_failed'} || 'Download Station did not start. Check on the Shared folders page that everyone can open its folder.');
   }
  }
  elsif ($action eq 'downloadoff') {
   service_ctl('stop', $service);
   service_ctl('disable', $service);
   write_log($addon->{name}, "INFO", "Download Station stopped");
  }
  elsif ($action eq 'add')         { add($self) }
  elsif ($action =~ /\A(pause|resume|remove)\z/) { task($self, $1) }
  elsif ($action eq 'pauseall')    { rpc('pauseAll') }
  elsif ($action eq 'resumeall')   { rpc('unpauseAll') }
  elsif ($action eq 'clear')       { clear_finished() }
  elsif ($action eq 'setsettings') { set_settings($self) }

  my %vol = vol_info();
  my $s = settings();
  my $list = get_service_status($service) ? downloads() : undef;
  $self->stash(addon => $addon, TEXT => \%TEXT,
               service_active => get_service_status($service),
               running => defined $list ? 1 : 0,
               downloads => $list // [],
               cfg => $s,
               volumes => [sort keys %vol],
               open_tab => $action eq 'setsettings' && $result eq 'fail' ? 'settings' : '',
               result => $result, msg => $msg);
  $self->render(template => 'easynas/download');
}

1;
