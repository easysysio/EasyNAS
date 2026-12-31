package EasyNAS::Controller::Dashboard;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::JSON qw(from_json to_json);
use Mojo::Loader qw(load_class);
use Mojo::Util qw(camelize);
use Number::Bytes::Human qw(parse_bytes);
use Time::HiRes ();
use POSIX ();
use easynas;

# Home: one line that says how the NAS is, widgets, and the favourite apps
# (docs/home-design.md). The page comes at once, empty; its script
# (js/easynas-home.js) then asks for each part by itself:
#   ?action=stats               CPU, memory, network counters (every 3 s)
#   ?action=status&part=health  the line on top, with Storage and Disks
#   ?action=status&part=<name>  one other widget
# What each administrator chose to see is saved by POST /home.

# The kernel's network interfaces and connections (the tests point these
# elsewhere).
our $NET = '/sys/class/net';
our $PROC_NET = '/proc/net';

# Where the Cloud Backup add-on notes how each backup last went (its
# <job>.status files hold no secrets; the tests point this elsewhere).
our $CLOUD_STATE = '/var/lib/easynas/cloudbackup';
our $AV_COUNT = '/var/lib/easynas/antivirus.count';   # infected files found (antivirus-helper.pl)

our $APPS = 7;       # how many favourite apps fit in the row
my $FULL  = 90;      # % used: nearly full (as startup/notify.pl)

# EasyNAS's own widgets, in the standard order: [name, where it leads]. Those
# in %SPARE are not shown until they are added in "Edit Home" (System is CPU
# and Memory in one).
my @WIDGETS = (['storage', '/filesystem'], ['network', '/network'], ['disks', '/disk'], ['cpu', ''],
               ['memory', ''], ['people', ''], ['messages', '#bell'], ['system', '']);
my %SPARE = (system => 1);

##### the widgets and the apps there are #####
# Those of EasyNAS and of the add-ons that have one: { name => {name, title,
# href, addon} }, and their standard order (the add-ons' in the first line).
sub widgets {
  my ($addons, $TEXT) = @_;
  my %w = map { $_->[0] => { name => $_->[0], title => $TEXT->{"widget_$_->[0]"} // $_->[0], href => $_->[1] } } @WIDGETS;
  my @extra;
  for my $a (sort { $a->{name} cmp $b->{name} } values %$addons) {
    next unless ($a->{widget} // '') eq 'yes' && $a->{enable} ne 'false' && $a->{program} =~ /\A[a-z][a-z0-9_]*\z/ && !$w{$a->{program}};
    $w{$a->{program}} = { name => $a->{program}, title => $TEXT->{$a->{description}} // $a->{name}, href => "/$a->{program}", addon => 1 };
    push @extra, $a->{program};
  }
  my @order = map { $_->[0] } @WIDGETS;
  splice(@order, 2, 0, @extra);
  return (\%w, \@order);
}

# The apps a favourite can be: those of Media, Services and Utilities
# in the menu, and a few more.
sub apps {
  my ($addons, $TEXT) = @_;
  my %type = map { $_->{program} => $_->{type} } values %$addons;
  my @all;
  my %new = app_updates();
  my %first = (cloudbackup => 0, files => 1, iscsi => 3, rsyncd => 4);   # these are apps too
  for my $g (get_menu()) {
    for my $p (@{ $g->{pages} }) {
      next unless $g->{id} =~ /\A(?:multimedia|services|utilities)\z/ || exists $first{$p->{program}};
      my $kind = $p->{program} =~ /\A(?:download|cloudbackup)\z/ ? $p->{program}
               : ($type{$p->{program}} // '') =~ /\A(multimedia|services|utilities)\z/ ? $1 : 'files';
      push @all, { name => $p->{program}, update => $new{$p->{program}}, icon => $p->{icon}, kind => $kind,
                   title => $TEXT->{"tab_$p->{program}"} // $TEXT->{$p->{name}} // $p->{name} };
    }
  }
  return sort { ($first{$a->{name}} // 2) <=> ($first{$b->{name}} // 2) } @all;
}

##### what this administrator sees #####
# The widgets and apps in their order, each with "on" (and a widget with
# "size"). One that is in neither of the saved lists is new since then: a
# widget is shown last (but a spare one). An app is there only once this
# administrator put it there: the menu has them all.
sub layout {
  my ($saved, $w, $order, $apps) = @_;
  $saved //= {};
  my %app = map { $_->{name} => $_ } @$apps;
  my $list = sub { my ($k) = @_; ref $saved->{$k} eq 'ARRAY' ? @{ $saved->{$k} } : () };
  my (@widgets, %seen);
  for my $e ($list->('widgets')) {
    my ($n, $size) = ref $e eq 'ARRAY' ? @$e : ();
    next unless defined $n && $w->{$n} && !$seen{$n}++;
    push @widgets, { %{ $w->{$n} }, on => 1, size => ($size // '') eq 'wide' ? 'wide' : 'small' };
  }
  my %hidden = map { $_ => 1 } grep { defined && !ref } $list->('hidden');
  push @widgets, map { +{ %{ $w->{$_} }, on => $hidden{$_} || $SPARE{$_} ? 0 : 1, size => 'small' } } grep { !$seen{$_}++ } @$order;

  my (@row, %have);
  for my $n (grep { defined && !ref } $list->('favourites')) { push @row, $app{$n} if $app{$n} && !$have{$n}++ }
  splice(@row, $APPS) if @row > $APPS;
  my %on = map { $_->{name} => 1 } @row;
  my @shown = map { +{ %$_, on => 1 } } @row;
  my @rest  = map { +{ %$_, on => 0 } } grep { !$on{$_->{name}} } @$apps;
  return (\@widgets, [@shown, @rest]);
}

# POST /home: layout=<JSON, as home_layout gives it>, or reset=1. Only names
# there are, are kept.
sub save ($self) {
  my $user = $self->session('user');
  return $self->render(json => { ok => home_layout_save($user, undef) }) if $self->param('reset');
  my $in = eval { from_json($self->param('layout') // '') };
  return $self->render(json => { ok => 0 }, status => 400) unless ref $in eq 'HASH';
  my %addons = get_addons();
  my ($w) = widgets(\%addons, {});
  my %app = map { $_->{name} => 1 } apps(\%addons, {});
  my $list = sub { my ($k) = @_; ref $in->{$k} eq 'ARRAY' ? @{ $in->{$k} } : () };
  my %seen;
  my $names = sub { my ($k, $of) = @_; [grep { defined && !ref && $of->{$_} && !$seen{$_}++ } $list->($k)] };
  my %l;
  $l{widgets} = [map { [$_->[0], ($_->[1] // '') eq 'wide' ? 'wide' : 'small'] }
                 grep { ref eq 'ARRAY' && defined $_->[0] && $w->{$_->[0]} && !$seen{$_->[0]}++ } $list->('widgets')];
  $l{hidden}  = $names->('hidden', $w);
  %seen = ();
  $l{favourites} = $names->('favourites', \%app);
  splice(@{ $l{favourites} }, $APPS) if @{ $l{favourites} } > $APPS;
  $self->render(json => { ok => home_layout_save($user, \%l) });
}

##### the parts #####
# Each widget is { big, sub, percent, level ('', warn, bad), rows [{name,
# text, percent, level}] }, words as they are shown; the rows when it is wide.
sub part {
  my ($name, $addons, $TEXT) = @_;
  return health($addons, $TEXT) if $name eq 'health';
  return { widgets => { people => people($TEXT) } }     if $name eq 'people';
  return { widgets => { messages => messages($TEXT) } } if $name eq 'messages';
  my ($w) = widgets($addons, $TEXT);
  return undef unless $w->{$name} && $w->{$name}{addon};
  my $class = 'EasyNAS::Controller::' . camelize($name);
  my $why = load_class($class);
  my $f = $why ? undef : $class->can('home_widget');
  my $h = $f ? eval { $f->() } : undef;
  if (ref $h ne 'HASH') {
    write_log('easynas', 'ERROR', "the $name widget: " . (ref $why ? $why : $why ? "no $class" : $@ || 'it gave nothing'));
    $h = { big => $TEXT->{home_part_failed} };
  }
  return { widgets => { $name => $h } };
}

sub size_of {
  my ($n) = @_;
  my @u = ('B', 'KB', 'MB', 'GB', 'TB', 'PB');
  my $i = 0;
  while ($n >= 1024 && $i < $#u) { $n /= 1024; $i++ }
  return ($i && $n < 100 ? sprintf('%.1f', $n) =~ s/\.0\z//r : sprintf('%.0f', $n)) . " $u[$i]";
}

# "%d% used": sprintf would take the lone % for the start of another.
sub percent_text { my ($t, $n) = @_; return $t =~ s/%d/$n/r }

# How many disks may fail before files on the mounted file system are lost:
# the least of what its data and its own records are kept as. (An empty
# "single" is left over from when it was made.)
my %MAY_FAIL = (RAID1 => 1, RAID10 => 1, RAID5 => 1, RAID6 => 2, RAID1C3 => 2, RAID1C4 => 3);
sub may_fail {
  my ($dir) = @_;
  my $least;
  for (root_query('btrfs-df', $dir)) {
    next unless /^\s*(?:Data|Metadata|System), ([A-Za-z0-9]+):.*\bused=([\d.]+)/ && $2 > 0;
    my $n = $MAY_FAIL{$1} // 0;
    $least = $n if !defined $least || $n < $least;
  }
  return $least;
}

# The line on top: what is wrong, the worst first, or that nothing is. With
# the Storage and Disks widgets, which are about the same things.
my %WARN = map { $_ => 1 } qw(one_copy insufficient disk_wearing);
sub health {
  my ($addons, $TEXT) = @_;
  my %fs = fs_info();
  my @names = sort { lc $a cmp lc $b } grep { $_ ne 'ROOT' } keys %fs;
  my (@wrong, @rows, $safe, $unsafe);
  my ($free, $total, $used, $level) = (0, 0, 0, '');
  # Those the NAS mounts by itself when it starts.
  my %auto = map { m{^\s*LABEL=(\S+)\s+\S+\s+\S+\s+(\S+)} && $2 !~ /(?:^|,)noauto(?:,|$)/ ? ($1 => 1) : () } root_lines('/etc/fstab');
  for my $n (($fs{ROOT} ? 'ROOT' : ()), @names) {
    my ($uuid, $state, $size, $in_use, $left, $percent, undef, undef, $mounted) = @{ $fs{$n} };
    my $called = $n eq 'ROOT' ? $TEXT->{home_system_fs} : $n;
    my $url = "/filesystem?action=settingsmenu&fs=$n";
    my $is = $mounted eq 'Mounted';
    my $of = $state eq 'good' ? '' : $WARN{$state} ? 'warn' : 'bad';
    if ($of) {
      push @wrong, { level => $of, url => $url, text => $TEXT->{"home_fs_${state}_text"} // '',
                     title => sprintf($TEXT->{"home_fs_$state"} // "%s: $state", $called) };
    }
    # (One without a disk is not mounted either: said already.)
    if (!$is && $auto{$n} && $n ne 'ROOT' && $state ne 'degraded') {
      push @wrong, { level => 'bad', url => '/filesystem', title => sprintf($TEXT->{home_fs_unmounted}, $called), text => $TEXT->{home_fs_unmounted_text} };
      $of = 'bad';
    }
    if ($is && $percent >= $FULL) {
      push @wrong, { level => 'warn', url => $url, title => sprintf($TEXT->{home_fs_full}, $called), text => percent_text($TEXT->{home_fs_full_text}, $percent) };
      $of ||= 'warn';
    }
    next if $n eq 'ROOT';
    $level = $of if $of eq 'bad' || ($of && !$level);
    if (!$is) { push @rows, { name => $n, text => $TEXT->{home_not_mounted}, level => $of }; next }
    my ($f, $s, $u) = map { parse_bytes($_ || 0) || 0 } $left, $size, $in_use;
    $free += $f; $total += $s; $used += $u;
    push @rows, { name => $n, percent => $percent, level => $of, text => sprintf($TEXT->{home_free}, size_of($f)) };
    my $may = may_fail(get_mount_dir() . "/$n");
    next unless defined $may;
    $safe = $may if !defined $safe || $may < $safe;
    $unsafe //= $n if !$may;
  }
  my %same;
  for (grep { $_->{label} =~ /^[A-Za-z0-9_-]{1,64}$/ && !$same{$_->{label}}++ } fs_nameless()) {
    push @wrong, { level => 'warn', url => '/filesystem', title => sprintf($TEXT->{home_fs_same_name}, $_->{label}), text => $TEXT->{home_fs_same_name_text} };
  }
  my %w;
  my $percent = $total ? int(100 * $used / $total) : 0;
  $w{storage} = !@names ? { big => $TEXT->{home_no_storage} }
              : !$total ? { big => ucfirst $TEXT->{home_not_mounted}, level => $level, rows => \@rows }
              : { big => sprintf($TEXT->{home_free}, size_of($free)), sub => percent_text($TEXT->{home_used}, $percent),
                  percent => $percent, level => $level, rows => \@rows };

  ($w{disks}, my @failing) = disks($TEXT);
  # A failing disk of a file system was said above, unless that one has worse.
  if (@failing && !grep { $_->[1] eq 'disk_failing' } values %fs) {
    push @wrong, { level => 'bad', url => '/disk', title => sprintf($TEXT->{home_disk_failing}, join(', ', @failing)), text => $TEXT->{home_disk_failing_text} };
  }
  if ($addons->{antivirus} && open(my $av, '<', $AV_COUNT)) {
    my $n = <$av> // '';
    push @wrong, { level => 'warn', url => '/antivirus', title => $TEXT->{home_av_bad}, text => $TEXT->{home_av_bad_text} } if $n =~ /\A[1-9]/;
  }
  if ($addons->{cloudbackup} && cloud_failed()) {
    push @wrong, { level => 'warn', url => '/cloudbackup', title => $TEXT->{home_cloud_bad}, text => $TEXT->{home_cloud_bad_text} };
  }

  my @bad = grep { $_->{level} eq 'bad' } @wrong;
  @wrong = (@bad, grep { $_->{level} ne 'bad' } @wrong);
  my %state = (level => @bad ? 'bad' : @wrong ? 'warn' : 'ok', problems => []);
  if (@wrong == 1)  { @state{qw(title text url)} = @{ $wrong[0] }{qw(title text url)}; $state{see} = $TEXT->{home_see} }
  elsif (@wrong)    { @state{qw(title text problems)} = (sprintf($TEXT->{home_problems}, scalar @wrong), '', \@wrong) }
  elsif (!@names)   { @state{qw(level title text url see)} = ('info', @$TEXT{qw(home_new home_new_text)}, '/wizard', $TEXT->{home_new_see}) }
  else {
    $state{title} = $TEXT->{home_ok};
    $state{text} = !defined $safe ? '' : $safe ? $TEXT->{"home_safe_$safe"} : sprintf($TEXT->{home_safe_0}, $unsafe);
  }
  return { state => \%state, widgets => \%w };
}

# The disks by what they say of themselves (SMART, as startup/smart-check.pl
# last read it: no disk is woken for this); then the names of those failing.
sub disks {
  my ($TEXT) = @_;
  my %list = easynas::disk_list();
  my %n = (good => 0, wearing => 0, failing => 0, unknown => 0);
  my (@rows, @failing);
  for my $d (sort keys %list) {
    my $s = (smart_state($d) // {})->{state} // '';
    $s = 'unknown' unless $s =~ /\A(?:good|wearing|failing)\z/;
    $n{$s}++;
    push @failing, $d if $s eq 'failing';
    push @rows, { name => $d, text => $TEXT->{"home_disk_is_$s"}, level => { failing => 'bad', wearing => 'warn' }->{$s} // '' };
  }
  my $count = @rows == 1 ? $TEXT->{home_disk_1} : sprintf($TEXT->{home_disks}, scalar @rows);
  my %h = $n{failing} ? (big => sprintf($TEXT->{home_disks_failing}, $n{failing}), sub => $count, level => 'bad')
        : $n{wearing} ? (big => sprintf($TEXT->{home_disks_wearing}, $n{wearing}), sub => $count, level => 'warn')
        : !$n{good}   ? (big => $count, sub => @rows ? $TEXT->{home_disks_silent} : '')
        : (big => $TEXT->{home_disks_good}, sub => $n{unknown} ? "$count, " . sprintf($TEXT->{home_disks_unknown}, $n{unknown}) : $count);
  # Not "all healthy" while some say nothing.
  $h{big} = sprintf($TEXT->{home_disks_some}, $n{good}) if $n{good} && $n{unknown} && !$n{failing} && !$n{wearing};
  return ({ %h, rows => \@rows }, @failing);
}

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

# Who is connected: the computers with a connection to a service that gives
# out files, by address, from the kernel's list of connections. (Their users'
# names would take root.)
my %SERVICE = (445 => 'Samba', 139 => 'Samba', 2049 => 'NFS', 22 => 'SSH', 21 => 'FTP', 873 => 'rsync',
               3260 => 'iSCSI', 8096 => 'Jellyfin', 8200 => 'DLNA', 3306 => 'MariaDB');
sub people {
  my ($TEXT) = @_;
  my %who;
  for my $f (qw(tcp tcp6)) {
    open(my $fh, '<', "$PROC_NET/$f") or next;
    while (<$fh>) {
      my ($port, $addr, $state) = /^\s*\d+:\s+[0-9A-F]+:([0-9A-F]{4})\s+([0-9A-F]+):[0-9A-F]{4}\s+([0-9A-F]{2})\s/ or next;
      next unless $state eq '01';                       # established
      my $service = $SERVICE{hex $port} or next;
      my $ip = address($addr) // next;
      next if $ip =~ /\A127\./ || $ip eq '::1';
      $who{$ip}{$service} = 1;
    }
    close $fh;
  }
  my @rows = map { +{ name => $_, text => join(', ', sort keys %{ $who{$_} }) } } sort keys %who;
  return { big => $TEXT->{home_people_0}, sub => $TEXT->{home_people_0_sub}, rows => [] } unless @rows;
  my @first = map { "$_->{name} ($_->{text})" } @rows[0 .. ($#rows > 1 ? 1 : $#rows)];
  return { big => @rows == 1 ? $TEXT->{home_people_1} : sprintf($TEXT->{home_people}, scalar @rows),
           sub => join(', ', @first, @rows > 2 ? '...' : ()), rows => \@rows };
}

# An address as /proc/net/tcp and tcp6 write it: 32 bits at a time, as the
# machine keeps them. An IPv4 one on an IPv6 socket is shown as IPv4.
sub address {
  my ($hex) = @_;
  my $b = join '', map { pack('L', hex) } $hex =~ /(.{8})/g;
  $b = substr($b, 12) if length $b == 16 && substr($b, 0, 12) eq ("\0" x 10) . "\xff\xff";
  return join '.', unpack('C4', $b) if length $b == 4;
  return undef unless length $b == 16;
  my $ip = join ':', map { sprintf '%x', $_ } unpack('n8', $b);
  # The longest run of zeros is left out.
  my ($zeros) = sort { length $b <=> length $a } $ip =~ /((?:(?<![0-9a-f])0(?::|\z)){2,})/g;
  $ip =~ s/(?:\A|:)\Q$zeros\E/::/ if defined $zeros;
  return $ip;
}

# The bell's alerts and messages.
sub messages {
  my ($TEXT) = @_;
  my @n = notifications();
  my $alerts = grep { $_->{level} eq 'alert' } @n;
  my @rows = map { +{ name => $_->{title}, text => POSIX::strftime('%Y-%m-%d %H:%M', localtime $_->{time}),
                      level => $_->{level} eq 'alert' ? 'bad' : '' } } @n[0 .. ($#n > 4 ? 4 : $#n)];
  return { big => $alerts == 0 ? $TEXT->{home_alerts_0} : $alerts == 1 ? $TEXT->{home_alerts_1} : sprintf($TEXT->{home_alerts}, $alerts),
           sub => @n ? $n[0]{title} : $TEXT->{home_messages_0}, level => $alerts ? 'bad' : '', rows => \@rows };
}

# The byte counters of the network connections that carry the NAS's traffic,
# for the Network widget: { name => {rx, tx, speed} }. A port in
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

##### view #####
sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
        return;
  }
  my $action = $self->param('action') // '';

  # CPU, memory and the network byte counters (the page works out the speeds).
  if ($action eq 'stats') {
    my %cpu    = cpu_info();
    my %memory = memory_info();
    $self->render(json => { cpu => \%cpu, memory => \%memory,
                            net => net_counters(), time => Time::HiRes::time() });
    return;
  }

  my $addon = get_addon_info("dashboard");
  my %addons = get_addons();
  my %TEXT=get_lang_text($addon->{'name'});

  if ($action eq 'status') {
    my $part = part($self->param('part') // '', \%addons, \%TEXT);
    return $self->render(json => $part // {}, status => $part ? 200 : 404);
  }

  my ($w, $order) = widgets(\%addons, \%TEXT);
  my ($widgets, $apps) = layout(home_layout($self->session('user')), $w, $order, [apps(\%addons, \%TEXT)]);
  # What the script says.
  my %say = map { $_ => $TEXT{"home_$_"} } qw(all_there apps_full hide before after wide small not_saved reset_ask no_answer no_answer_text
    see part_failed busy memory_used cpu memory swap load cores memory_big memory_free cpu_graph memory_graph net_waiting net_none net_in net_out net_graph net_ago net_now);
  $self->render(template => 'easynas/dashboard',
		addon => $addon,
		TEXT =>\%TEXT,
		widgets => $widgets,
		apps => $apps,
		say_json => to_json({ %say, max_apps => $APPS }),
		update_count => get_update_count());
}

1;
