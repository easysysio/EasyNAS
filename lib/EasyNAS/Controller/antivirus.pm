package EasyNAS::Controller::Antivirus;
use lib '/easynas/lib/EasyNAS/Controller';
use Mojo::Base 'Mojolicious::Controller', -signatures;
use Mojo::Util qw(decode);
use POSIX qw(strftime);
use easynas;

# Antivirus: ClamAV looks for malware in the shared folders. Everything is
# done, and checked, by startup/antivirus-helper.pl as root; this page shows
# what it says and passes on what the administrator decides.

my $addon = get_addon_info("antivirus");
my %TEXT = get_lang_text($addon->{'name'});

my $SHOWN = 500;       # files in a list

##### helper #####
# (exit status, what it said). LIST form, no shell. The tests put their own.
our $helper = sub {
 my @args = @_;
 my $pid = open(my $fh, '-|') // return (1, 'cannot start the helper');
 if (!$pid) { open(STDERR, '>&', \*STDOUT); exec '/usr/bin/sudo', '/easynas/startup/antivirus-helper.pl', @args; exit 127; }
 local $/; my $out = <$fh> // ''; close $fh;
 return ($? >> 8, $out);
};

# A path as the helper gives it (%XX), to be read by people.
sub path_text {
 my $p = $_[0] =~ s/%([0-9A-F]{2})/chr hex $1/ger;
 $p = decode('UTF-8', $p) // $p;
 return $p =~ s/[\x00-\x1f\x7f]/?/gr;
}
sub human {
 my $n = ($_[0] // '') =~ /\A(\d+)\z/ ? $1 : 0;
 my @u = ('B', 'KB', 'MB', 'GB', 'TB');
 my $i = 0;
 while ($n >= 1024 && $i < $#u) { $n /= 1024; $i++ }
 return $i ? sprintf('%.1f %s', $n, $u[$i]) : "$n B";
}
sub when_text { my $t = $_[0] // ''; return $t =~ /\A[1-9]\d{0,11}\z/ ? strftime('%Y-%m-%d %H:%M', localtime $t) : '' }

##### status #####
sub status {
 my ($rc, $out) = $helper->('status');
 my %s = (ok => $rc == 0 ? 1 : 0, folders => [], found => [], kept => [], trusted => [], memory => {}, scan => {}, update => {}, signatures => {},
          settings => { all => 1, folders => {}, schedule => 'never', day => 0, hour => 2 });
 for my $l (split /\n/, $out) {
  my ($k, $v) = $l =~ /\A(\w+)=(.*)\z/ or next;
  my @f = split /\t/, $v, -1;
  if    ($k eq 'memory')     { @{$s{memory}}{qw(all free need)} = @f }
  elsif ($k eq 'signatures') { $s{signatures} = { from => $f[0], version => $f[1] } }
  elsif ($k eq 'update')     { $s{update} = { result => $f[0], when => $f[1], error => $f[2] } }
  elsif ($k eq 'settings')   { $s{settings} = { all => $f[0] eq 'all' ? 1 : 0, folders => { map { $_ => 1 } $f[0] eq 'all' ? () : split(/,/, $f[0]) },
                                                schedule => $f[1], day => $f[2], hour => $f[3] } }
  elsif ($k eq 'folder')     { push @{ $s{folders} }, $f[0] }
  elsif ($k eq 'scan')       { @{ $s{scan} }{qw(result start end files bytes found big unread now error)} = @f }
  elsif ($k eq 'found')      { push @{ $s{found} }, { id => $f[0], when => $f[1], what => $f[2], size => $f[3], path => path_text($f[4]) } }
  elsif ($k eq 'kept')       { push @{ $s{kept} }, { fs => $f[0], id => $f[1], when => $f[2], what => $f[3], size => $f[4], path => path_text($f[5]) } }
  elsif ($k eq 'trusted')    { push @{ $s{trusted} }, { sha => $f[0], when => $f[1], what => $f[2], path => path_text($f[3]) } }
 }
 $s{busy} = ($s{scan}{result} // '') =~ /\A(?:updating|loading|running)\z/ ? 1 : 0;
 return \%s;
}

##### home_widget #####
# What Home shows of it (docs/home-design.md).
sub home_widget {
 my $s = status();
 my $scan = $s->{scan};
 my $r = $scan->{result} // '';
 my $n = @{ $s->{found} };
 my $last = when_text($scan->{end});
 my $sub = $s->{busy} ? sprintf($TEXT{home_av_files}, $scan->{files} || 0) : $last ne '' ? sprintf($TEXT{home_av_last}, $last) : $TEXT{home_av_never_sub};
 return { big => sprintf($n == 1 ? $TEXT{home_av_one} : $TEXT{home_av_found}, $n), sub => $sub, level => 'warn' } if $n;
 return { big => $TEXT{home_av_running}, sub => $sub } if $s->{busy};
 return { big => $TEXT{home_av_failed}, sub => $sub, level => 'warn' } if $r =~ /\A(?:failed|interrupted)\z/;
 return { big => $r eq 'ok' ? $TEXT{home_av_none} : $TEXT{home_av_never}, sub => $sub };
}

##### what went wrong #####
sub why {
 my ($rc, $out) = @_;
 return $TEXT{'av_no_memory'} || 'There is not enough free memory to scan now. Turn off something that uses a lot of it, such as a container, and try again.' if $rc == 6;
 return $TEXT{'av_changed'} || 'A file was changed or deleted since the scan, so it was not moved. Scan again to see how things are now.' if $rc == 7;
 return $TEXT{'av_folder_gone'} || 'The folder this file was in is not there any more. Make it again, then restore the file.' if $rc == 8;
 return $TEXT{'av_exists'} || 'There is a file with that name in the folder now. Rename or move that one, then restore this file.' if $rc == 9;
 return ($TEXT{'av_not_done'} || 'That could not be done:') . ' ' . (decode('UTF-8', $out) // $out) =~ s/\s+/ /gr;
}

##### settings #####
sub set_settings ($self) {
 my $which = 'all';
 if (($self->param('which') // '') eq 'some') {
  my @f = grep { m{\A[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+\z} } @{ $self->every_param('folder') };
  return (undef, $TEXT{'av_pick_folder'} || 'Pick at least one folder to scan, or all of them.') unless @f;
  $which = join ',', @f;
 }
 return $helper->('set', $which, map { $self->param($_) // '' } qw(schedule day hour));
}

# "Scanning pool/docs: 120 files, 1.2 GB"
sub progress_text {
 my ($scan) = @_;
 my $r = $scan->{result} // '';
 return $TEXT{'av_updating'} || 'Getting the newest virus signatures...' if $r eq 'updating';
 return $TEXT{'av_loading'} || 'Starting the scanner. This can take a few minutes...' if $r eq 'loading';
 return sprintf($TEXT{'av_scanning'} || 'Scanning %s: %d files (%s) so far, %d infected.', $scan->{now} // '', $scan->{files} || 0, human($scan->{bytes}), $scan->{found} || 0);
}

##### view #####
sub view ($self) {
 unless ($self->session('is_auth')) { $self->redirect_to('login'); return }
 my $action = $self->param('action') // '';
 # The page's script asks for this every few seconds while a scan runs.
 if ($action eq 'status') {
  my $s = status();
  return $self->render(json => { busy => $s->{busy}, text => $s->{busy} ? progress_text($s->{scan}) : '' });
 }
 my @ids = @{ $self->every_param('id') };
 my ($rc, $out, $said, $tab);

 if    ($action eq 'scan')        { ($rc, $out) = $helper->('scan') }
 elsif ($action eq 'stop')        { ($rc, $out) = $helper->('stop') }
 elsif ($action eq 'update')      { ($rc, $out) = $helper->('update') }
 elsif ($action =~ /\A(quarantine|trust)\z/) {
  if (@ids) { ($rc, $out) = $helper->($action, @ids) }
  else      { $out = $TEXT{'av_pick_file'} || 'Tick the files first.' }
  $said = $action eq 'trust' ? ($TEXT{'av_trust_done'} || 'Those files will not be reported again unless they change.')
                             : ($TEXT{'av_quarantine_done'} || 'Moved to quarantine. Nobody can open the files there.');
 }
 elsif ($action eq 'untrust')     { ($rc, $out) = $helper->('untrust', $self->param('sha') // ''); $tab = 'quarantine' }
 elsif ($action eq 'restore')     { ($rc, $out) = $helper->('restore', $self->param('fs') // '', $ids[0] // ''); $tab = 'quarantine';
                                    $said = $TEXT{'av_restore_done'} || 'The file is back in its folder, and will not be reported again unless it changes.' }
 elsif ($action eq 'delete')      { ($rc, $out) = $helper->('delete', $self->param('fs') // '', @ids); $tab = 'quarantine';
                                    $said = $TEXT{'av_delete_done'} || 'Deleted.' }
 elsif ($action eq 'setsettings') { ($rc, $out) = set_settings($self); $tab = 'settings'; $said = $TEXT{'av_saved'} || 'Saved.' }

 my ($result, $msg) = ('', '');
 if (defined $rc && $rc == 0) { ($result, $msg) = ('success', $said) if defined $said }
 elsif (defined $rc)  { ($result, $msg) = ('fail', why($rc, $out)) }
 elsif (defined $out) { ($result, $msg) = ('fail', $out) }
 write_log($addon->{name}, $result eq 'fail' ? 'ERROR' : 'INFO', $action . ($result eq 'fail' ? ": $msg" : '')) if defined $rc;

 my $s = status();
 ($result, $msg) = ('fail', $TEXT{'av_no_status'} || 'Antivirus could not be read. See its log.') if !$s->{ok} && $result eq '';
 for my $l (@$s{qw(found kept trusted)}) { $_->{date} = when_text($_->{when}), $_->{size} = human($_->{size}) for @$l }
 my %more = map { $_ => @{ $s->{$_} } > $SHOWN ? @{ $s->{$_} } - $SHOWN : 0 } qw(found kept trusted);
 splice(@{ $s->{$_} }, $SHOWN) for grep { $more{$_} } keys %more;
 $self->stash(addon => $addon, TEXT => \%TEXT, s => $s, more => \%more, result => $result, msg => $msg, open_tab => $tab // 'scan', progress => $s->{busy} ? progress_text($s->{scan}) : '',
              started => when_text($s->{scan}{start}), ended => when_text($s->{scan}{end}), scanned => human($s->{scan}{bytes}),
              signatures_from => when_text($s->{signatures}{from}), signatures_old => time - ($s->{signatures}{from} // time) > 7 * 86400 ? 1 : 0);
 $self->render(template => 'easynas/antivirus');
}

1;
