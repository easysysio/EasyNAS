package EasyNAS::Controller::Notifications;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# The page the bell is on, to go back to: only one of this site.
sub back ($self) {
  my $back = $self->param('back') // '/';
  return $back =~ m{\A/[A-Za-z0-9_-]*(?:/[A-Za-z0-9_-]+)*\z} ? $back : '/';
}

# The bell by itself (GET /notifications), which every open page asks for again
# and again. That is nobody using the NAS, so it must not keep the session
# alive: without this stash value Mojolicious sends no new session cookie.
sub show ($self) {
  my %TEXT = get_lang_text('easynas');
  my @bell = notifications();
  my $html = $self->render_to_string(template => 'layouts/bell', TEXT => \%TEXT, bell => \@bell, here => $self->back);
  delete $self->stash->{'mojo.session'};
  $self->render(text => $html);
}

# The bell's "clear" (POST /notifications, id=<one> or id=all): the alert or
# message is gone from the bell. Then back to the page it was cleared on.
sub clear ($self) {
  notification_clear($self->param('id'));
  $self->redirect_to($self->back);
}

1;
