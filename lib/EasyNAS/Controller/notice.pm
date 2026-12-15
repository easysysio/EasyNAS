package EasyNAS::Controller::Notice;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# The box the layout shows until an administrator agrees (POST /notice):
# a NAS is no backup, and EasyNAS comes without warranty. Agreed, it goes
# back to the page it was shown on.
sub agree ($self) {
  if (($self->param('agree') // '') eq '1') {
    notice_agree($self->session('user'));
  }
  my $back = $self->param('back') // '/';
  $back = '/' unless $back =~ m{\A/[A-Za-z0-9_-]*(?:/[A-Za-z0-9_-]+)*\z};
  $self->redirect_to($back);
}

1;
