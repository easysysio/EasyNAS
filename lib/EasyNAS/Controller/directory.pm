package EasyNAS::Controller::Directory;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use easynas;

# The Directory page: join this NAS to an Active Directory domain, see how it
# stands, and leave it (docs/identity-design.md section 0). The work is the
# root helper's ("directory check|join|leave|status"); this page only asks.
# Joining makes the domain's accounts available; EasyNAS uses only the ones
# added on the Users page.

our $NET = '/usr/bin/net';     # Samba's tool: the Samba add-on brings it (tests point it elsewhere)
our $HOSTNAME_FILE = '/etc/hostname';
my $addon = get_addon_info("directory");
my %TEXT = get_lang_text($addon->{'name'});

my $REALM_RE = qr/[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+/;
my $ADMIN_RE = qr/[A-Za-z0-9][A-Za-z0-9._-]{0,63}/;
sub ipv4 { my ($a) = @_; return defined $a && $a =~ /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/ && !grep { $_ > 255 } ($1, $2, $3, $4) }
sub trim { my ($s) = @_; $s //= ''; $s =~ s/^\s+|\s+$//g; return $s }

# key=value lines, as the root helper prints them; problem= lines as a list
sub answers {
  my ($out) = @_;
  my (%h, @problems);
  for (split /\n/, $out // '') {
    next unless /^([a-z_]+)=(.*)$/;
    if ($1 eq 'problem') { push @problems, $2 } else { $h{$1} = $2 }
  }
  return (\%h, \@problems);
}
# what the helper said, without its name in front
sub said { my ($out) = @_; $out //= ''; $out =~ s/^easynas-root: //mg; return trim($out) }

sub host_name {
  open(my $fh, '<', $HOSTNAME_FILE) or return '';
  my ($h) = (<$fh> // '') =~ /^\s*([^\s.]+)/;
  close $fh;
  return $h // '';
}

sub view ($self) {
  if (!($self->session('is_auth'))) {
    $self->redirect_to('login');
  }
  my $action = $self->param('action') // '';
  my $post = ($self->req->method eq "POST");
  my ($result, $msg, @problems) = ('', '');
  my %form = (dc => trim($self->param('dc')), realm => trim($self->param('realm')),
              admin => trim($self->param('admin')) || 'Administrator');
  my %u = users_info();
  my @local = sort grep { ($u{$_}[5] // 'local') eq 'local' } keys %u;

##### join #####
  if ($post && $action eq 'join') {
    my $pass = $self->param('password') // '';
    if (!ipv4($form{dc})) {
      ($result, $msg) = ('fail', $TEXT{'dir_bad_dc'});
    } elsif ($form{realm} !~ /^$REALM_RE$/ || length($form{realm}) > 253) {
      ($result, $msg) = ('fail', $TEXT{'dir_bad_realm'});
    } elsif ($form{admin} !~ /^$ADMIN_RE$/) {
      ($result, $msg) = ('fail', $TEXT{'dir_bad_admin'});
    } elsif ($pass eq '' || $pass =~ /[\r\n\0]/) {
      ($result, $msg) = ('fail', $TEXT{'dir_no_password'});
    } elsif (@local && !$self->param('understood')) {
      ($result, $msg) = ('fail', $TEXT{'dir_not_understood'});
    } else {
      my ($ok, $out) = root_do('directory', 'check', $form{dc}, $form{realm});
      my ($h, $p) = answers($out);
      if (!$ok) {
        @problems = @$p;
        ($result, $msg) = ('fail', @problems ? $TEXT{'dir_problems'} : said($out));
      } else {
        my ($done, $jout) = root_feed_do(Mojo::Util::encode('UTF-8', $pass) . "\n", 'directory', 'join', $form{dc}, $form{realm}, $form{admin});
        if ($done) {
          ($result, $msg) = ('success', sprintf($TEXT{'dir_joined'}, uc $form{realm}));
          write_log("directory", "INFO", "joined the domain " . uc($form{realm}) . " as $form{admin}");
        } else {
          ($result, $msg) = ('fail', $TEXT{'dir_join_failed'} . ' ' . said($jout));
          write_log("directory", "ERROR", "joining " . uc($form{realm}) . " failed: " . said($jout));
        }
      }
    }
  }

##### leave #####
  if ($post && $action eq 'leave') {
    my ($done, $out);
    if ($self->param('local_only')) {
      ($done, $out) = root_do('directory', 'leave', '-');
    } elsif ($form{admin} !~ /^$ADMIN_RE$/) {
      ($result, $msg) = ('fail', $TEXT{'dir_bad_admin'});
    } elsif (($self->param('password') // '') eq '' || $self->param('password') =~ /[\r\n\0]/) {
      ($result, $msg) = ('fail', $TEXT{'dir_no_password'});
    } else {
      ($done, $out) = root_feed_do(Mojo::Util::encode('UTF-8', $self->param('password')) . "\n", 'directory', 'leave', $form{admin});
    }
    if (defined $done) {
      if ($done) {
        ($result, $msg) = ('success', $TEXT{'dir_left'});
        write_log("directory", "INFO", "left the domain" . ($self->param('local_only') ? " (this NAS's settings only)" : ""));
      } else {
        ($result, $msg) = ('fail', $TEXT{'dir_leave_failed'} . ' ' . said($out));
        write_log("directory", "ERROR", "leaving the domain failed: " . said($out));
      }
    }
  }

##### the page #####
  my ($sok, $sout) = root_do('directory', 'status');
  my ($status) = answers($sout);
  $self->stash(addon => $addon, TEXT => \%TEXT, result => $result, msg => $msg,
               problems => \@problems, dir_status => $status, form => \%form,
               samba => (-x $NET ? 1 : 0), local_users => \@local, host => uc(host_name()));
  $self->render(template => 'easynas/directory');
}

1;
