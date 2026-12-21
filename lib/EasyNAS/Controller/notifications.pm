package EasyNAS::Controller::Notifications;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# The bell's "clear" (POST /notifications, id=<one> or id=all): the alert or
# message is gone from the bell. Then back to the page it was cleared on.
sub clear ($self) {
  notification_clear($self->param('id'));
  my $back = $self->param('back') // '/';
  $back = '/' unless $back =~ m{\A/[A-Za-z0-9_-]*(?:/[A-Za-z0-9_-]+)*\z};
  $self->redirect_to($back);
}

1;
