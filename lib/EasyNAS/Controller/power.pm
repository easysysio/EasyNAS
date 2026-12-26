package EasyNAS::Controller::Power;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::JSON qw(to_json);
use Mojo::Util qw(b64_encode);
use easynas;

# Restart and Shutdown, asked for in the menu under the account's button. The
# page that follows (power.html.ep) waits for the NAS to be back. It is all in
# one piece, with its look and pictures in it: the NAS is already stopping, so
# the browser can't get another file from it.

my $addon = get_addon_info("power");
my %TEXT=get_lang_text($addon->{'name'});

# Another one at every start: how the page knows that the NAS did restart.
our $BOOT_ID = '/proc/sys/kernel/random/boot_id';
sub boot_id {
  open(my $fh, '<', $BOOT_ID) or return '';
  my $id = <$fh> // '';
  close $fh;
  return $id =~ /\A([0-9a-f-]{36})\Z/ ? $1 : '';
}

# The chosen background's picture, by day or by night, as part of the page
# ('' for the rings, which are drawn).
sub picture ($self, $when) {
  my $file = $self->app->static->file("images/backgrounds/" . background() . "-$when.svg") or return '';
  return 'data:image/svg+xml;base64,' . b64_encode($file->slurp, '');
}

sub view ($self) {
  my $action=$self->param('action') // '';
  return $self->render(json => { boot => boot_id() }) if $action eq 'status';
  # There is nothing to see here otherwise: a reload of the page leads Home.
  return $self->redirect_to('/') unless $action eq 'reboot' || $action eq 'shutdown';

  # Delegate to startup/power.sh (shared with the console menu): it stops every
  # installed service, then reboots or powers off. Run detached so this response
  # returns before the box goes down. $action is one of the two fixed strings
  # above, so the value reaching the shell is always "reboot" or "shutdown".
  write_log("power","INFO","$action requested from the web UI");
  my $boot = boot_id();
  system("/usr/bin/nohup /easynas/startup/power.sh $action >/dev/null 2>&1 &");
  my %say = map { $_ => [ @TEXT{"power_${action}_$_", "power_${action}_${_}_text"} ] } qw(stopping gone back slow);
  $self->render(template => 'easynas/power', TEXT => \%TEXT, action => $action, say => \%say,
                day => $self->picture('day'), night => $self->picture('night'),
                script => to_json({ boot => $boot, say => \%say }));
}


1;
