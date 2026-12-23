package EasyNAS::Controller::Notice;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# The box the layout shows until an administrator agrees (POST /notice):
# a NAS is no backup, and EasyNAS comes without warranty. Agreed, it goes
# back to the page it was shown on -- or, on a new NAS, from Home to the setup
# wizard: signing in goes there, but one who was signed in already (the NAS
# restarted, or the connection was lost, before agreeing) comes by Home.
sub agree ($self) {
  my $agreed = ($self->param('agree') // '') eq '1' ? notice_agree($self->session('user')) : 0;
  my $back = $self->param('back') // '/';
  $back = '/' unless $back =~ m{\A/[A-Za-z0-9_-]*(?:/[A-Za-z0-9_-]+)*\z};
  $back = '/wizard' if $agreed && $back eq '/' && setup_needed();
  $self->redirect_to($back);
}

1;
