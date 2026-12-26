#!/usr/bin/perl
# Every <service> an add-on names must be a unit that exists: one this package
# ships (easynas.spec writes it and lists it under the add-on's %files) or one
# the distro's own package for that daemon ships. Four add-ons (DLNA, FTP,
# iSCSI, TFTP) named units nothing shipped, so their on/off switch started
# nothing. Also: each shipped unit runs the add-on's own config, and starts
# something that is a full path.
#
# Run: prove -v t/units.t      (core Perl)
use strict;
use warnings;
use Test::More;
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
sub slurp { open(my $fh, '<', $_[0]) or die "$_[0]: $!"; local $/; <$fh> }
my $spec = slurp("$root/easynas.spec");

# Units the distro's packages provide (the add-on Requires: the package).
my %distro = map { $_ => 1 } qw(smb.service mariadb.service lxc.service nfs-server.service NetworkManager.service);

# Units this spec writes: name => text.
my %shipped;
while ($spec =~ m{cat > %\{buildroot\}/usr/lib/systemd/system/(\S+) << 'EOF'\n(.*?)\nEOF\n}sg) { $shipped{$1} = $2 }
ok scalar(keys %shipped) >= 8, 'the spec ships its units (' . scalar(keys %shipped) . ')';

# Units listed in %files.
my %listed = map { $_ => 1 } $spec =~ m{^/usr/lib/systemd/system/(\S+)$}mg;

my %config_of;   # unit => the add-on's <config> path
for my $f (sort glob("$root/addons/*.easynas")) {
  my $x = slurp($f);
  my ($name) = $x =~ m{<name>\s*([^<\s]+)\s*</name>} or next;
  my ($svc)  = $x =~ m{<service>\s*([^<\s]*)\s*</service>};
  next unless defined $svc && length $svc;
  $svc .= '.service' unless $svc =~ /\.(service|socket|timer)$/;
  ok $shipped{$svc} || $distro{$svc}, "$name: $svc is shipped or the distro's";
  if ($shipped{$svc}) {
    ok $listed{$svc}, "$name: $svc is in a %files list";
    my ($conf) = $x =~ m{<config>\s*([^<\s]+)\s*</config>};
    $config_of{$svc} = $conf;
  }
}

# The shape of the units the add-ons start (and tftp's socket).
for my $u (sort grep { exists $config_of{$_} || $_ eq 'easynas-tftp.socket' } keys %shipped) {
  my $t = $shipped{$u};
  like $t, qr/^\[(?:Unit|Socket)\]$/m, "$u has sections";
  if ($u =~ /^(.*)\.timer$/) {
    like $t, qr/^\[Timer\]\n(?:.*\n)*?OnCalendar=\S+/m, "$u has a [Timer] with a calendar";
    ok $shipped{"$1.service"} && $listed{"$1.service"}, "...and starts $1.service, which is shipped";
  } elsif ($u =~ /\.service$/) {
    like $t, qr{^\[Service\]$}m, "$u has a [Service]";
    my @start = $t =~ m{^ExecStart=(.*)$}mg;
    is scalar(@start), 1, "$u has one ExecStart";
    like $start[0], qr{^-?/\S+}, "$u starts a full path" if @start;
  } else {
    like $t, qr/^Listen\w+=/m, "$u listens";
  }
  ok $listed{$u}, "$u is listed in %files";
  my $conf = $config_of{$u};
  like $t, qr/\Q$conf\E/, "$u uses its add-on's config ($conf)" if $conf && $u =~ /^easynas-(?:minidlna|pure-ftpd|tftp)\.service$/;
}
like $shipped{'easynas-tgtd.service'}, qr{/etc/easynas/tgt/targets\.conf}, 'tgtd loads the targets the iSCSI page saves';
like $shipped{'easynas-tgtd.service'}, qr{^ExecStartPre=/easynas/startup/easynas-root iscsi check$}m,
  '...and not while a saved target\'s file could be swapped for a link';
unlike $shipped{'easynas-tgtd.service'}, qr/^ConditionPathExists=/m, '...and starts before there are any';
like $shipped{'easynas-tftp.service'}, qr{^ExecStart=/easynas/startup/tftp-start\.sh$}m, 'tftp starts as its folder asks (t/tftp-start.t)';
like $spec, qr{^%pre fs-tftp\n.*useradd -r -g users .*easynas-tftp}m, '...as one of the NAS\'s users';
like $shipped{'easynas-minidlna.service'}, qr/^DynamicUser=yes\n(?:.*\n)*?SupplementaryGroups=users\n/m, 'minidlna is one of them too: it can read the folders open to all of them';
like $shipped{'easynas-tftp.service'}, qr/^Requires=easynas-tftp\.socket$/m, '...from its socket';
like $shipped{'easynas-minidlna.service'}, qr/ -S\b/, 'minidlna stays in the foreground';
unlike $shipped{'easynas-pure-ftpd.service'}, qr/ -B\b/, 'pure-ftpd stays in the foreground';
like $spec, qr/^Daemonize\s+no$/m, '...as its config says';

# The oldest add-ons the core works with are a version of their own: tied to the
# core's, a testing core would refuse every add-on of the stable channel.
my @oldest = $spec =~ m{^Conflicts:\s+easynas-\S+ < (.*)$}mg;
ok scalar(@oldest), 'the core names the oldest add-ons it works with';
is_deeply [grep { !/^\d+(?:\.\d+)+$/ } @oldest], [], '...by a fixed version';

# The seeded configs are written by the add-on's own %post.
for my $pair (['mm-dlna', '/etc/easynas/minidlna'], ['fs-ftp', '/etc/easynas/pure-ftpd.conf'], ['stg-iscsi', '/etc/easynas/tgt/targets.conf']) {
  my ($pkg, $file) = @$pair;
  my ($post) = $spec =~ m{^%post $pkg\n(.*?)(?=^%preun|^%package|\z)}ms;
  ok defined $post && index($post, $file) >= 0, "%post $pkg seeds $file";
  like $post, qr{conf-perms\.sh}, "...after conf-perms.sh makes the directory root's" if defined $post;
}

# Removing an add-on turns its service off: many of them are the distro's units,
# whose package stays installed, so they would go on running with no page left
# to stop them.
my %core = map { $_ => 1 } qw(network);   # the core's own pages
for my $f (sort glob("$root/addons/*.easynas")) {
  my $x = slurp($f);
  my ($name) = $x =~ m{<name>\s*([^<\s]+)\s*</name>} or next;
  my ($svc)  = $x =~ m{<service>\s*([^<\s]+)\s*</service>} or next;
  next if $core{$name};
  (my $file = $f) =~ s{.*/}{};
  my ($pkg) = $spec =~ m{^%files (\S+)\n(?:(?!%files|%package).*\n)*?/easynas/addons/\Q$file\E$}m;
  ok defined $pkg, "$name is in an add-on's %files" or next;
  my ($preun) = $spec =~ m{^%preun \Q$pkg\E\n(.*?)(?=^%(?:files|package|post|pre)\b|^####|\z)}ms;
  ok defined $preun, "%preun $pkg" or next;
  my ($last) = $preun =~ /^if \[ "\$1" = 0 \] ; then\n(.*?)^fi$/ms;
  ok defined $last, '...on its final removal only, not on an update' or next;
  my $off = $last =~ m{^\s*/usr/bin/systemctl disable --now (?:\S+ )*?\Q$svc\E\s}m
         || $last =~ m{^\s*/easynas/startup/download-helper\.sh reset\b}m;   # which does it
  ok $off, "...stops $svc, and keeps it off";
}

done_testing;
