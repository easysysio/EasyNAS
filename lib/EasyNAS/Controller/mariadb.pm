package EasyNAS::Controller::Mariadb;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;


my $msg;
my $result;
my $addon = get_addon_info("mariadb");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

# System schemas the UI never lists or lets you drop.
my %system_db = map { $_ => 1 } qw(mysql information_schema performance_schema sys);

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
  }
  my $action=$self->param('action');
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

##### mariadbon #####
 # Only once the databases have a volume: MariaDB is not started on the
 # system disk.
 if (defined($action) && $action eq "mariadbon") {
  if (storage_vol() eq "") {
   $result="fail"; $msg=$TEXT{'mariadb_pick_volume'};
  } else {
   service_ctl('start',$service);
   service_ctl('enable',$service);
   write_log($addon->{"name"},"INFO","MariaDB Service started");
  }
 }

#### mariadboff #####
 if (defined($action) && $action eq "mariadboff") {
  service_ctl('stop',$service);
  service_ctl('disable',$service);
  write_log($addon->{"name"},"INFO","MariaDB Service stopped");
 }

##### create database #####
 if (defined($action) && $action eq "createdb") {
  createdb($self);
 }

##### delete database #####
 if (defined($action) && $action eq "deletedb") {
  deletedb($self);
 }

##### set root password #####
 if (defined($action) && $action eq "setrootpw") {
  setrootpw($self);
 }

##### set storage location #####
 if (defined($action) && $action eq "setstorage") {
  setstorage($self);
 }

##### menu ######
  my $mount_dir = get_mount_dir();
  my $active = get_service_status($service);
  # Server version straight from the client; empty when unavailable so the
  # template can hide the line.
  my $dbver=`/usr/bin/mariadb --version 2>/dev/null`;
  chomp $dbver;
  $dbver = ($dbver =~ /\b([0-9]+\.[0-9]+\.[0-9]+)-MariaDB/i || $dbver =~ /Distrib ([0-9.]+)/i) ? $1 : "";
  # User databases (system schemas filtered out); only queryable when running.
  my @databases;
  if ($active) {
   foreach (root_query('databases')) {   # its output only: warnings are not names
    chomp;
    push @databases, $_ unless ($_ eq "" || $system_db{$_});
   }
  }
  my $storage_vol=storage_vol();
  # Where the databases can be kept: a volume of their own on a filesystem
  # (made by mariadb-storage.sh), or a volume of the admin's.
  my %fs = fs_info();
  my %vol = vol_info();
  $self->stash(service_active => $active,
	       dbver => $dbver,
	       databases => \@databases,
	       filesystems => [sort grep { /^[A-Za-z0-9_-]+$/ && $_ ne "ROOT" && $_ ne "BOOT" } keys %fs],
	       volumes => [sort grep { m{^([A-Za-z0-9_-]+)/[A-Za-z0-9_][A-Za-z0-9_.-]*$} && $1 ne "ROOT" && $1 ne "BOOT" } keys %vol],
	       storage_vol => $storage_vol,
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/mariadb');
}


##### storage_vol #####
# The volume the databases are on, "<filesystem>/<volume>": our fstab bind line
# names <mount>/<fs>/<subvol>/mariadb -> /var/lib/mysql. Empty when none has
# been chosen.
sub storage_vol {
 my $mount_dir=get_mount_dir();
 foreach (`/bin/cat /etc/fstab 2>/dev/null`) {
  if (m{^(\S+)/mariadb\s+/var/lib/mysql\s.*easynas-mariadb-storage}) {
   my $p=$1; $p =~ s{^\Q$mount_dir\E/}{}; return $p;
  }
 }
 return "";
}

##### setstorage #####
# Put MariaDB's data on "<filesystem>", a volume of their own there that
# mariadb-storage.sh makes (<filesystem>/mariadb), or on "<filesystem>/<volume>",
# one of the admin's; the script then migrates, bind-mounts and persists.
# The first time, that turns MariaDB on; later it must be off for the move, and
# stays off. Here we just validate and dispatch, and say why it was refused.
sub setstorage($self) {
 my $to=$self->param("to") // "";
 my ($fs,$vol) = $to =~ m{^([A-Za-z0-9_][A-Za-z0-9_-]*)(?:/([A-Za-z0-9_][A-Za-z0-9_.-]*))?$};
 if (!defined $fs || $fs eq "ROOT" || $fs eq "BOOT") {
  $result="fail"; $msg=$TEXT{'mariadb_bad_vol'}; return;
 }
 my $mnt=get_mount_dir();
 my $first=storage_vol() eq "";
 # LIST form: no shell parsing of user data.
 my $rc=system("/usr/bin/sudo","/easynas/startup/mariadb-storage.sh",
               defined $vol ? "$mnt/$fs/$vol" : $fs);
 $rc = $rc == -1 ? 1 : $rc >> 8;
 if ($rc==0) {
  service_ctl('enable',$service) if $first;   # the script started it
  my $now=storage_vol();
  write_log($addon->{"name"},"INFO","MariaDB storage set to $now");
  $result="success"; $msg=sprintf($TEXT{$first ? 'mariadb_storage_saved' : 'mariadb_storage_moved'}, $now);
 } elsif ($rc==3) {
  my $at="$mnt/$fs";
  $result="fail"; $msg=sprintf($TEXT{'mariadb_fs_not_root'}, $fs, $at, $at);
 } elsif ($rc==4) {
  $result="fail"; $msg=sprintf($TEXT{'mariadb_fs_not_mounted'}, $fs);
 } elsif ($rc==6) {
  $result="fail"; $msg=sprintf($TEXT{'mariadb_old_away'}, storage_vol());
 } elsif ($rc==8) {
  $result="fail"; $msg=$TEXT{'mariadb_storage_on'};
 } elsif ($rc==7) {
  $result="fail"; $msg=$TEXT{'mariadb_storage_full'};
 } elsif ($rc==5 && defined $vol) {
  $result="fail"; $msg=sprintf($TEXT{'mariadb_vol_not_root'}, "$fs/$vol");
 } else {
  $result="fail"; $msg=$TEXT{'mariadb_storage_failed'};
 }
}


##### SQL #####
# Databases and the root password go through the root helper (startup/
# easynas-root "mysql ..."), which writes the SQL itself: the mysql client
# also runs shell commands, so a page never talks to it directly.


##### createdb #####
sub createdb($self) {
 my $name=$self->param("dbname");
 if (!get_service_status($service)) {
  $result="fail"; $msg=$TEXT{'mariadb_not_running'}; return;
 }
 # The name becomes a backtick-quoted identifier; whitelist so it can carry no
 # quoting or SQL of its own.
 if (!defined $name || $name !~ /^[A-Za-z0-9_]{1,64}$/) {
  $result="fail"; $msg=$TEXT{'mariadb_bad_dbname'}; return;
 }
 if ($system_db{$name}) {
  $result="fail"; $msg=$TEXT{'mariadb_bad_dbname'}; return;
 }
 if ((root_do('mysql','create',$name))[0]) {
  write_log($addon->{"name"},"INFO","Database $name created");
  $result="success"; $msg=$TEXT{'mariadb_db_created'};
 } else {
  $result="fail"; $msg=$TEXT{'mariadb_db_failed'};
 }
}

##### deletedb #####
sub deletedb($self) {
 my $name=$self->param("dbname");
 if (!get_service_status($service)) {
  $result="fail"; $msg=$TEXT{'mariadb_not_running'}; return;
 }
 if (!defined $name || $name !~ /^[A-Za-z0-9_]{1,64}$/ || $system_db{$name}) {
  $result="fail"; $msg=$TEXT{'mariadb_bad_dbname'}; return;
 }
 if ((root_do('mysql','drop',$name))[0]) {
  write_log($addon->{"name"},"INFO","Database $name deleted");
  $result="success"; $msg=$TEXT{'mariadb_db_deleted'};
 } else {
  $result="fail"; $msg=$TEXT{'mariadb_db_failed'};
 }
}

##### setrootpw #####
# Set the MariaDB root@localhost password while KEEPING unix_socket auth, so the
# appliance's own `sudo mysql` management keeps working and the password is what
# TCP/native-password clients use. The password is SQL-escaped and reaches mysql
# only on stdin, to the root helper.
sub setrootpw($self) {
 my $p1=$self->param("password1");
 my $p2=$self->param("password2");
 if (!get_service_status($service)) {
  $result="fail"; $msg=$TEXT{'mariadb_not_running'}; return;
 }
 if (!defined $p1 || $p1 eq "") {
  $result="fail"; $msg=$TEXT{'mariadb_pw_empty'}; return;
 }
 if ($p1 ne $p2) {
  $result="fail"; $msg=$TEXT{'mariadb_pw_mismatch'}; return;
 }
 # Reject control characters / newlines (they can't be a real password and would
 # split the stdin statement); the helper escapes everything else.
 if ($p1 =~ /[\x00-\x1f]/) {
  $result="fail"; $msg=$TEXT{'mariadb_pw_invalid'}; return;
 }
 # The root helper writes the statement (ALTER USER ... VIA unix_socket OR
 # mysql_native_password); the password reaches it on stdin.
 if (root_feed(Mojo::Util::encode('UTF-8',$p1)."\n",'mysql','root-password')) {
  write_log($addon->{"name"},"INFO","MariaDB root password changed");
  $result="success"; $msg=$TEXT{'mariadb_pw_changed'};
 } else {
  $result="fail"; $msg=$TEXT{'mariadb_pw_failed'};
 }
}

1;
