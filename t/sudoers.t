#!/usr/bin/perl
# The sudoers rule the package ships (easynas.spec) lets the web interface and
# the console menu -- the "easynas" user -- run the root helpers and nothing
# else. This holds it to that: no ALL, no SETENV, no wildcards, only helpers
# that are in the package and executable, and (where visudo exists) valid.
#
# Run: prove -v t/sudoers.t      (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
my $spec = do { open(my $fh, '<', "$root/easynas.spec") or die "easynas.spec: $!"; local $/; <$fh> };
my ($rule) = $spec =~ m{cat > %\{buildroot\}/etc/sudoers\.d/easynas << 'EOF'\n(.*?)\nEOF\n}s
  or BAIL_OUT('no sudoers rule in easynas.spec');

my @lines = grep { /\S/ && !/^\s*#/ } split /\n/, $rule;
is scalar(@lines), 1, 'one rule';
my ($user, $hosts, $runas, $tags, $cmds) = $lines[0] =~ /^(\S+)\s+(\S+)\s*=\s*\((\w+)\)\s+((?:\w+:\s*)+)(.*)$/
  or BAIL_OUT("cannot read the rule: $lines[0]");
is $user, 'easynas', 'for the web interface\'s user';
is $runas, 'root', 'as root';
like $tags, qr/^NOPASSWD:\s*$/, 'without a password, and no other tag (no SETENV, no NOEXEC changes)';

my @cmd = split /\s*,\s*/, $cmds;
ok @cmd, 'with commands';
ok !grep({ $_ eq 'ALL' || /\bALL\b/ } @cmd), 'no ALL';
ok !grep({ /[*?\[\]!\\]/ } @cmd), 'no wildcards or negation';
ok !grep({ /\s/ } @cmd), 'no arguments listed: the helpers check what they are given';
ok !grep({ m{^/easynas/startup/[A-Za-z0-9_.-]+$} ? 0 : 1 } @cmd), 'each is a script in /easynas/startup';
for my $c (@cmd) {
  (my $rel = $c) =~ s{^/easynas/}{};
  ok -f "$root/$rel" && -x "$root/$rel", "$c is in the package and executable";
}
is_deeply [sort @cmd], [sort qw(/easynas/startup/easynas-root /easynas/startup/jellyfin-helper.sh /easynas/startup/lxc-helper.sh /easynas/startup/mariadb-storage.sh /easynas/startup/cloudbackup-helper.sh /easynas/startup/download-helper.sh /easynas/startup/antivirus-helper.pl)],
  'exactly the root helper, the LXC, Jellyfin, Cloud Backup, Download Station and Antivirus helpers and the MariaDB storage helper (what t/sudo-calls.t counts as helpers)';

# The helpers must not be in sudoers by a way around themselves.
unlike $rule, qr/SETENV|NOEXEC|ALL\s*$/m, 'no SETENV, nothing allowing all';

SKIP: {
  my ($visudo) = grep { -x $_ } map { "$_/visudo" } qw(/usr/sbin /usr/bin /sbin /bin);
  skip 'no visudo here', 1 unless $visudo;
  my $d = tempdir(CLEANUP => 1);
  open(my $o, '>', "$d/easynas") or die $!; print $o "$rule\n"; close $o;
  chmod 0440, "$d/easynas";
  my $out = `$visudo -c -f $d/easynas 2>&1`;
  my $ok = $? == 0 || $out =~ /parsed OK/;
  ok $ok, 'visudo accepts it' or diag $out;
}

done_testing;
