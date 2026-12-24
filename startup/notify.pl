#!/usr/bin/perl
#========================================================================
# notify.pl -- alerts and messages for the administrator: on the bell at the
# top of every page, and by email when an address is set (Settings >
# Notifications).
#
#   alert    something is wrong and needs the administrator: a check found
#            errors it could not repair, a disk is missing, failing or gives
#            errors, a file system is nearly full, a cloud backup failed.
#   message  something finished or is worth knowing: a check, a backup, a
#            disk back, updates to install, a download (Download Station).
#
#   notify.pl watch
#       Run every 5 minutes by easynas-notify.timer, as root. Looks at what the
#       other jobs leave behind and posts what changed since it last looked
#       (its state in /var/lib/easynas/notify.state). The first time it looks
#       it only takes note of what is there: nothing old is posted as new.
#   notify.pl add alert|message <key> <title> [<text>]
#       Post one. An uncleared one with the same key is replaced.
#   notify.pl mail-test
#       Run by the web interface (as easynas): send a test email with the
#       settings saved. Prints what the mail server said when it fails.
#
# /var/lib/easynas/notices (root:easynas 0770): one file a notice, which the
# web interface lists and, when the administrator clears it, deletes:
#   time=<epoch>  level=alert|message  key=<what it is about>  title=  text=
# /etc/easynas/notify.conf (the web interface's, 0600): to, from, server,
# port, security (starttls|ssl|none), user, password, messages (1: messages
# are emailed too; alerts always are).
#
# This file is part of EasyNAS (c) created by Yariv Hakim
#========================================================================
use strict;
use warnings;
use POSIX qw(strftime);
use MIME::Base64 qw(encode_base64);

$ENV{PATH} = '/usr/sbin:/usr/bin:/sbin:/bin' unless defined $ENV{EASYNAS_BIN_DIR};
$ENV{LC_ALL} = 'C';

# t/notify.t points these elsewhere.
my $BIN     = defined $ENV{EASYNAS_BIN_DIR} ? "$ENV{EASYNAS_BIN_DIR}/" : '';
my $PREFIX  = $ENV{EASYNAS_ROOT_PREFIX} // '';
my $NOW     = $ENV{EASYNAS_NOW} // time;
my $NOTICES = "$PREFIX/var/lib/easynas/notices";
my $STATE   = "$PREFIX/var/lib/easynas/notify.state";
my $CONF    = "$PREFIX/etc/easynas/notify.conf";
my $CHECKS  = "$PREFIX/etc/easynas/checks";
my $SMART   = "$PREFIX/run/easynas-smart";
my $BACKUPS = "$PREFIX/var/lib/easynas/cloudbackup";
my $JOBS    = "$PREFIX/etc/easynas/cloudbackup/jobs";
my $UPDATES = "$PREFIX/etc/easynas/addons/easynas.updates";
my $DL_SECRET = "$PREFIX/etc/easynas/download.secret";
my $DL_URL  = $ENV{EASYNAS_ARIA2_URL} // 'http://127.0.0.1:6800/jsonrpc';
my $FULL    = 90;    # % used: nearly full
my $ROOMY   = 85;    # % used: no longer (so it doesn't come and go)

my $KEY_RE = qr/[A-Za-z0-9._:-]{1,80}/;
sub usage { print STDERR "usage: notify.pl watch | add alert|message <key> <title> [<text>] | mail-test\n"; exit 2 }

sub read_file { my ($f) = @_; open(my $fh, '<', $f) or return ''; local $/; my $s = <$fh>; close $fh; return $s // '' }
sub kv {            # a key=value file, as a hash (the last of a key wins)
  my ($f) = @_;
  my %h;
  for (split /\n/, read_file($f)) { $h{$1} = $2 if /^([A-Za-z0-9_.:-]+)=(.*)$/ }
  return \%h;
}
sub one_line { my ($s) = @_; $s //= ''; $s =~ s/[\x00-\x1f\x7f]+/ /g; $s =~ s/^\s+|\s+$//g; return substr($s, 0, 1000) }
sub write_atomic {  # $file with $text, mode $mode, group $gid if given
  my ($file, $text, $mode, $gid) = @_;
  my $tmp = "$file.tmp$$";
  open(my $fh, '>', $tmp) or return 0;
  print $fh $text;
  close $fh or return 0;
  chmod $mode, $tmp;
  chown 0, $gid, $tmp if defined $gid && $> == 0;
  return rename($tmp, $file);
}
sub output {        # a program's output, no shell
  my ($prog, @args) = @_;
  my $pid = open(my $fh, '-|') // return '';
  if (!$pid) { open(STDERR, '>', '/dev/null'); no warnings 'exec'; exec { "$BIN$prog" } $prog, @args; POSIX::_exit(127) }
  local $/;
  my $s = <$fh>;
  close $fh;
  return $s // '';
}
sub host { my $h = one_line(read_file("$PREFIX/etc/hostname")); $h = (POSIX::uname())[1] if $h eq ''; return $h }

########## the notices ##########

sub notices_dir {
  # The web interface (easynas) reads in there: /var/lib/easynas has to let
  # it pass (Cloud Backup made it 0700 before 2.2.2).
  (my $parent = $NOTICES) =~ s{/[^/]+$}{};
  mkdir $parent, 0755 unless -d $parent;
  my $mode = (stat $parent)[2] // 0;
  chmod(($mode & 07777) | 0755, $parent) if $> == 0 && ($mode & 0005) != 0005 && !-l $parent;
  return 1 if -d $NOTICES;
  mkdir $NOTICES or return 0;
  my $gid = getgrnam('easynas');
  chown 0, $gid, $NOTICES if defined $gid && $> == 0;
  chmod 0770, $NOTICES;
  return 1;
}

# Post a notice, and email it when that is set up. An uncleared one with the
# same key goes (this one is newer).
sub post {
  my ($level, $key, $title, $text) = @_;
  notices_dir() or return 0;
  ($title, $text) = (one_line($title), one_line($text));
  if (opendir(my $dh, $NOTICES)) {
    for my $f (grep { /^\d+-[0-9a-f]+\.notice$/ } readdir $dh) {
      unlink "$NOTICES/$f" if (kv("$NOTICES/$f")->{key} // '') eq $key;
    }
    closedir $dh;
  }
  # (a name of its own: several can be posted in the same second)
  my $name;
  do { $name = sprintf('%d-%x.notice', $NOW, int(rand(2**32))) } while -e "$NOTICES/$name";
  my $gid = getgrnam('easynas');
  write_atomic("$NOTICES/$name", "time=$NOW\nlevel=$level\nkey=$key\ntitle=$title\ntext=$text\n", 0640, $gid) or return 0;
  print scalar(localtime($NOW)), " notify: $level: $title\n";
  my $c = kv($CONF);
  if (($c->{to} // '') ne '' && ($level eq 'alert' || ($c->{messages} // '') eq '1')) {
    my $err = send_mail($c, ($level eq 'alert' ? 'Alert' : 'Message') . ": $title",
      "$title\n\n$text\n\n" . strftime('%Y-%m-%d %H:%M', localtime $NOW) . "\n");
    print STDERR "notify: the email was not sent: $err\n" if defined $err;
  }
  return 1;
}

########## email ##########

# Send one email through the server set in the settings: undef when it was
# sent, else what went wrong.
sub send_mail {
  my ($c, $subject, $body) = @_;
  require Net::SMTP;
  my $server = $c->{server} // '';
  return 'no mail server is set' unless $server =~ /^[A-Za-z0-9.-]{1,253}$|^\[[0-9a-fA-F:.]+\]$/;
  my $sec = $c->{security} // 'starttls';
  my $port = ($c->{port} // '') =~ /^\d{1,5}$/ ? $c->{port} : ($sec eq 'ssl' ? 465 : 587);
  my ($to, $from) = ($c->{to} // '', $c->{from} // '');
  my $ADDR = qr/[^\s<>,;"\\]+@[A-Za-z0-9.-]+/;
  return 'the address to send to is not an email address' unless $to =~ /^$ADDR$/;
  $from = $c->{user} // '' unless $from =~ /^$ADDR$/;
  $from = 'easynas@' . (host() =~ s/[^A-Za-z0-9.-]//gr) unless $from =~ /^$ADDR$/;
  my $smtp = Net::SMTP->new($server, Port => $port, Timeout => 20, Hello => (host() =~ s/[^A-Za-z0-9.-]//gr || 'easynas'),
                            ($sec eq 'ssl' ? (SSL => 1) : ()))
    or return "could not reach $server:$port" . ($@ ? " ($@)" : '');
  my $fail = sub { my $m = one_line($smtp->message // ''); $smtp->quit; return $_[0] . ($m ne '' ? ": $m" : '') };
  if ($sec eq 'starttls') { $smtp->starttls or return $fail->('the server did not start TLS') }
  my ($user, $pass) = ($c->{user} // '', $c->{password} // '');
  if ($user ne '') {
    # AUTH PLAIN, then LOGIN (no Authen::SASL needed)
    my $ok = $smtp->command('AUTH', 'PLAIN', encode_base64("\0$user\0$pass", ''))->response == 2;
    if (!$ok) {
      $ok = $smtp->command('AUTH', 'LOGIN')->response == 3
         && $smtp->command(encode_base64($user, ''))->response == 3
         && $smtp->command(encode_base64($pass, ''))->response == 2;
    }
    return $fail->('the server refused the user name or password') unless $ok;
  }
  $smtp->mail($from) or return $fail->("the server refused the sender $from");
  $smtp->to($to) or return $fail->("the server refused the address $to");
  my $h = host();
  my $date = strftime('%a, %d %b %Y %H:%M:%S %z', localtime $NOW);
  (my $msgid = "$NOW." . int(rand(1e9)) . "\@$h") =~ s/[^A-Za-z0-9.@-]//g;
  $body =~ s/\r?\n/\r\n/g;
  $body =~ s/^\./../mg;
  $smtp->data or return $fail->('the server did not take the email');
  $smtp->datasend("From: EasyNAS $h <$from>\r\nTo: $to\r\nSubject: [EasyNAS $h] $subject\r\nDate: $date\r\n"
                . "Message-ID: <$msgid>\r\nMIME-Version: 1.0\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n$body");
  $smtp->dataend or return $fail->('the server did not take the email');
  $smtp->quit;
  return undef;
}

########## what to watch ##########

# The data file systems: uuid => [name, mount point], from what is mounted
# under /mnt.
sub file_systems {
  my %fs;
  for (split /\n/, output('findmnt', '-rn', '-t', 'btrfs', '-o', 'UUID,TARGET')) {
    my ($uuid, $target) = split / /, $_, 2;
    next unless defined $target && $uuid =~ /^[0-9a-f-]{36}$/;
    $target =~ s/\\x([0-9a-f]{2})/chr hex $1/ge;
    next unless $target =~ m{^/mnt/([^/]+)$};
    $fs{$uuid} //= [$1, $target];
  }
  return \%fs;
}
sub fs_name { my ($fs, $uuid) = @_; return $fs->{$uuid} ? $fs->{$uuid}[0] : "a file system ($uuid)" }

# Download Station (aria2, on this machine): the downloads that finished or
# failed, and the torrents that finished and are being shared. undef when it
# isn't there or doesn't answer.
sub downloads_done {
  my $secret = read_file($DL_SECRET);
  return undef unless $secret =~ /^([A-Za-z0-9]{32})$/m;
  my $token = "token:$1";
  require HTTP::Tiny;
  require JSON::PP;
  my $call = sub {
    my $res = HTTP::Tiny->new(timeout => 5)->post($DL_URL, { headers => { 'Content-Type' => 'application/json' },
      content => JSON::PP::encode_json({ jsonrpc => '2.0', id => 'notify', method => "aria2.$_[0]", params => [$token, @_[1 .. $#_]] }) });
    my $j = $res->{success} ? eval { JSON::PP::decode_json($res->{content}) } : undef;
    return ref $j eq 'HASH' && ref $j->{result} eq 'ARRAY' ? $j->{result} : undef;
  };
  my @keys = qw(gid status files bittorrent errorMessage seeder followedBy dir);
  my $stopped = $call->('tellStopped', 0, 1000, \@keys) // return undef;
  my $active = $call->('tellActive', \@keys) // [];
  my @done;
  for my $d (@$stopped, grep { ($_->{seeder} // '') eq 'true' } @$active) {
    next unless ref $d eq 'HASH' && ($d->{gid} // '') =~ /^([0-9a-f]{16})$/;
    my $gid = $1;
    my $s = $d->{status} // '';
    $s = 'complete' if $s eq 'active';
    # A magnet link's first step (getting the torrent) is followed by the
    # download itself, which is the one to tell of.
    next unless $s eq 'complete' || $s eq 'error';
    next if $s eq 'complete' && @{ $d->{followedBy} // [] };
    my $bt = ref $d->{bittorrent} eq 'HASH' ? $d->{bittorrent} : {};
    my $file = (ref $d->{files} eq 'ARRAY' ? $d->{files}[0] : undef) // {};
    my $path = $file->{path} // '';
    my $uri = ((ref $file->{uris} eq 'ARRAY' ? $file->{uris}[0] : undef) // {})->{uri} // '';
    my $name = (ref $bt->{info} eq 'HASH' && ($bt->{info}{name} // '') ne '') ? $bt->{info}{name}
             : $path =~ m{([^/]+)$} ? $1 : $uri =~ m{^\w+://[^?#]*/([^/?#]+)} ? $1 : "download $gid";
    (my $where = $d->{dir} // '') =~ s{^/mnt/}{};
    push @done, { gid => $gid, state => $s, name => one_line($name), where => one_line($where),
                  error => one_line($d->{errorMessage} // '') };
  }
  return \@done;
}

sub watch {
  notices_dir();
  my $first = !-e $STATE;
  my $old = kv($STATE);
  my %new;
  my @post;   # [level, key, title, text], posted after the state is kept
  my $fs = file_systems();

  # The regular checks (scrubs): each one that finished since.
  for my $f (sort glob("$CHECKS/*.last")) {
    my ($uuid) = $f =~ m{/([0-9a-f-]{36})\.last$} or next;
    my $l = read_file($f);
    my ($time) = $l =~ /^time=(\d+)$/m or next;
    $new{"check.$uuid"} = $time;
    next if $first || ($old->{"check.$uuid"} // 0) >= $time;
    my ($fixed) = $l =~ /^fixed=(\d+)$/m;
    my ($damaged) = $l =~ /^damaged=(\d+)$/m;
    my @files = $l =~ /^file=(.+)$/mg;
    my $name = fs_name($fs, $uuid);
    if ($damaged) {
      push @post, ['alert', "check.$uuid", "The check of $name found errors it could not repair",
        "$damaged error(s) had no good copy to repair from." . (@files ? ' Damaged: ' . join(', ', @files[0 .. ($#files < 4 ? $#files : 4)]) . (@files > 5 ? ', ...' : '') . '.' : '')
        . ' Restore those files from a backup; see the File Systems page.'];
    } else {
      push @post, ['message', "check.$uuid", "The check of $name finished",
        $fixed ? "$fixed error(s) were found and repaired from the second copies." : 'No errors were found.'];
    }
  }

  # A file system without one of its disks, and its return.
  my %degraded = map { m{/([0-9a-f-]{36})\.degraded$} ? ($1 => 1) : () } glob("$CHECKS/*.degraded");
  for my $uuid (sort keys %degraded) {
    $new{"degraded.$uuid"} = 1;
    next if $old->{"degraded.$uuid"};
    push @post, ['alert', "disks.$uuid", fs_name($fs, $uuid) . ' is missing a disk',
      'It runs without one of its disks. Put the disk back or replace it on the File Systems page.'];
  }
  for my $k (sort grep { /^degraded\./ } keys %$old) {
    my ($uuid) = $k =~ /^degraded\.(.+)$/;
    push @post, ['message', "disks.$uuid", fs_name($fs, $uuid) . ' has all its disks again', 'Its second copies are being restored.']
      unless $degraded{$uuid};
  }

  # Disk errors btrfs counted (read, write, flush, corruption, generation), and
  # how full each one is.
  for my $uuid (sort keys %$fs) {
    my ($name, $mnt) = @{$fs->{$uuid}};
    my (%dev, $total);
    for (split /\n/, output('btrfs', 'device', 'stats', $mnt)) {
      next unless /^\[(.+)\]\.(\w+?)(?:_io)?_errs\s+(\d+)$/;
      $total += $3;
      $dev{$1}{$2} = $3 if $3;
    }
    if (defined $total) {
      $new{"errors.$uuid"} = $total;
      if ($total > ($old->{"errors.$uuid"} // 0)) {
        push @post, ['alert', "errors.$uuid", "$name has disk errors",
          join('; ', map { my $d = $_; "$d: " . join(', ', map { "$_ $dev{$d}{$_}" } sort keys %{$dev{$d}}) } sort keys %dev)
          . '. See the disks\' health on the File Systems page.'];
      }
    }
    my ($size, $avail) = split ' ', output('findmnt', '-rnb', '-o', 'SIZE,AVAIL', $mnt);
    if (defined $avail && $size =~ /^\d+$/ && $avail =~ /^\d+$/ && $size > 0) {
      my $used = int(100 * ($size - $avail) / $size);
      my $was = $old->{"full.$uuid"} // 0;
      $new{"full.$uuid"} = ($used >= $FULL || ($was && $used >= $ROOMY)) ? 1 : 0;
      push @post, ['alert', "full.$uuid", "$name is nearly full", "$used% of it is used. Make room, or add a disk on the File Systems page."]
        if $new{"full.$uuid"} && !$was;
    }
  }

  # What each disk says of its own health.
  my %rank = (good => 0, unknown => 0, wearing => 1, failing => 2);
  for my $f (sort glob("$SMART/*")) {
    my ($disk) = $f =~ m{/([A-Za-z0-9_-]+)$} or next;
    my $s = kv($f);
    my $id = ($s->{serial} // '') =~ /^([A-Za-z0-9_.-]{1,64})$/ ? $1 : $disk;
    my $r = $rank{$s->{state} // 'unknown'} // 0;
    $new{"smart.$id"} = $r;
    next if $r <= ($old->{"smart.$id"} // 0);
    my $what = one_line(join(' ', grep { defined && $_ ne '' } $s->{model}, ($s->{serial} ? "($s->{serial})" : undef)));
    push @post, $r == 2
      ? ['alert', "smart.$id", "Disk $disk is failing", "$what says it is failing. Replace it soon; see Disks > Health."]
      : ['alert', "smart.$id", "Disk $disk is wearing", "$what has sectors it could not read or had to move. Keep an eye on it; see Disks > Health."];
  }

  # Cloud backups: each run that ended since.
  for my $f (sort glob("$BACKUPS/*.status")) {
    my ($job) = $f =~ m{/([A-Za-z0-9_-]+)\.status$} or next;
    my $s = kv($f);
    my $end = ($s->{end} // '') =~ /^(\d+)$/ ? $1 : next;
    $new{"backup.$job"} = $end;
    next if $first || ($old->{"backup.$job"} // 0) >= $end;
    my $vol = one_line(kv("$JOBS/$job.conf")->{volume} // '') || "job $job";
    my $r = $s->{result} // '';
    if ($r eq 'ok') {
      push @post, ['message', "backup.$job", "The cloud backup of $vol finished", ($s->{sent} ? "Sent: " . one_line($s->{sent}) . '.' : '')];
    } elsif ($r eq 'failed') {
      push @post, ['alert', "backup.$job", "The cloud backup of $vol failed", one_line($s->{error} // '') . ' See the Cloud Backup page.'];
    }
  }

  # Download Station: each download that finished or failed since. Not
  # answering (off, or restarting): what was seen is kept.
  my $dl = downloads_done();
  if ($dl) {
    for my $d (@$dl) {
      $new{"dl.$d->{gid}"} = 1;
      next if $first || $old->{"dl.$d->{gid}"};
      push @post, $d->{state} eq 'complete'
        ? ['message', "download.$d->{gid}", "Downloaded: $d->{name}", $d->{where} ne '' ? "It is in $d->{where}." : '']
        : ['alert', "download.$d->{gid}", "A download failed: $d->{name}", ($d->{error} ne '' ? "$d->{error}. " : '') . 'See the Download Station page.'];
    }
  } else {
    $new{$_} = $old->{$_} for grep { /^dl\./ } keys %$old;
  }

  # Updates to install.
  my $list = read_file($UPDATES);
  my $n = () = $list =~ /<update /g;
  $new{updates} = $n;
  my $news = 0;   # a package, or a version of it, not seen the last time
  for ($list =~ /<update ([^>]*)>/g) {
    my ($p) = /\bname="([A-Za-z0-9_.-]+)"/ or next;
    my ($v) = /\bedition="([^"]*)"/;
    $new{"update.$p"} = $v // '';
    $news = 1 if ($old->{"update.$p"} // "\0") ne ($v // '');
  }
  push @post, ['message', 'updates', 'Updates are available', "$n update(s) for EasyNAS and its add-ons. Install them on the Add-ons page."]
    if !$first && $news;

  # The state first: a notice is not posted twice if this stops half-way.
  write_atomic($STATE, join('', map { "$_=$new{$_}\n" } sort keys %new), 0600) or die "notify: cannot write $STATE: $!\n";
  post(@$_) for @post;
}

########## main ##########

my $cmd = shift(@ARGV) // '';
if ($cmd eq 'watch') { usage() if @ARGV; watch(); exit 0 }
if ($cmd eq 'add') {
  my ($level, $key, $title, $text) = @ARGV;
  usage() unless @ARGV >= 3 && @ARGV <= 4 && $level =~ /^(?:alert|message)$/ && $key =~ /^$KEY_RE$/ && $title =~ /\S/;
  exit(post($level, $key, $title, $text // '') ? 0 : 1);
}
if ($cmd eq 'mail-test') {
  usage() if @ARGV;
  my $err = send_mail(kv($CONF), 'Test', "This is a test email from EasyNAS on " . host() . ".\n\n"
    . "Alerts will come to this address" . ((kv($CONF)->{messages} // '') eq '1' ? ', and messages too' : '') . ".\n");
  if (defined $err) { print "$err\n"; exit 1 }
  print "sent\n";
  exit 0;
}
usage();
