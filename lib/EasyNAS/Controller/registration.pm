package EasyNAS::Controller::Registration;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::IOLoop;
use easynas;

# About's Register button (public/js/easynas-register.js;
# docs/registration-design.md). POST /registration/start gets a code from the
# portal, POST /registration/check asks whether the user confirmed it. The
# portal may take its time to answer, so that is waited for in a process of its
# own: the web interface goes on meanwhile.
sub ask ($self) {
  my $what = $self->stash('what') eq 'start' ? 'start' : 'check';
  $self->render_later;
  $self->inactivity_timeout(60);
  Mojo::IOLoop->subprocess->run_p(sub { my ($ok, $out) = root_do('register', $what); return ($ok, $? >> 8, $out) })->then(sub ($ok, $status, $out) {
    if (!$ok) {
      write_log("easynas","ERROR","registration: $out");
      return $self->render(json => {ok => 0, why => $status == 3 ? 'unreachable' : $status == 4 ? 'often' : 'failed'});
    }
    if ($what eq 'check') {
      my ($state) = $out =~ /\A(none|waiting|expired|registered|ended)\z/;
      write_log("easynas","INFO","this NAS is registered") if ($state // '') eq 'registered';
      return $self->render(json => $state ? {ok => 1, state => $state} : {ok => 0, why => 'failed'});
    }
    my ($code, $seconds, $url) = $out =~ m{\A([0-9A-Z]{4}-[0-9A-Z]{4}) ([0-9]{1,5}) (https://[A-Za-z0-9./?=-]+)\z};
    return $self->render(json => $code ? {ok => 1, code => $code, seconds => $seconds + 0, url => $url} : {ok => 0, why => 'failed'});
  })->catch(sub ($err) {
    write_log("easynas","ERROR","registration: $err");
    $self->render(json => {ok => 0, why => 'failed'}) unless $self->res->code;
  });
  return;
}

1;
