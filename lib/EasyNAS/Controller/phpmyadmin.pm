package EasyNAS::Controller::Phpmyadmin;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# phpMyAdmin, on its own web server and port (easynas-phpmyadmin.service,
# /easynas/phpmyadmin/): this page only turns it on and off, links to it and
# updates it. Signing in there is with a MariaDB account.

my $msg;
my $result;
my $addon = get_addon_info("phpmyadmin");
my $service = ($addon->{service});
my %TEXT=get_lang_text($addon->{'name'});

our $PORT = 8443;                       # phpmyadmin/nginx.conf listens on it
my $PACKAGE = 'easynas-srv-phpmyadmin';

sub view ($self) {
  if (!($self->session('is_auth'))) {
        $self->redirect_to('login');
        return;
  }
  my $action=$self->param('action') // "";
  $msg="";
  $result="";
  $self->stash(addon => $addon,
                TEXT =>\%TEXT);

 if ($action eq "pmaon") {
  if (service_ctl('start',$service)) {
   service_ctl('enable',$service);
   write_log($addon->{"name"},"INFO","phpMyAdmin started");
  } else {
   $result="fail"; $msg=$TEXT{'phpmyadmin_start_failed'};
  }
 }
 elsif ($action eq "pmaoff") {
  service_ctl('stop',$service);
  service_ctl('disable',$service);
  write_log($addon->{"name"},"INFO","phpMyAdmin stopped");
 }
 elsif ($action eq "update") {
  # Through the add-ons queue, which updates phpMyAdmin and its web server
  # with the add-on (startup/addon-worker.sh).
  my ($ok)=root_do('addons','enqueue','update',$PACKAGE);
  ($ok)=root_do('addons','start') if $ok;
  if ($ok) {
   write_log($addon->{"name"},"INFO","phpMyAdmin update queued");
   $result="success"; $msg=$TEXT{'phpmyadmin_update_started'};
  } else {
   $result="fail"; $msg=$TEXT{'phpmyadmin_update_failed'};
  }
 }

  # The address the browser used for EasyNAS, with phpMyAdmin's port.
  my $host=$self->req->url->to_abs->host // "";
  $host="[$host]" if $host =~ /:/ && $host !~ /^\[/;

  $self->stash(service_active => get_service_status($service),
	       mariadb_active => get_service_status('mariadb.service'),
	       url => "https://$host:$PORT/",
	       result => $result,
	       msg => $msg);
  $self->render(template => 'easynas/phpmyadmin');
}

1;
