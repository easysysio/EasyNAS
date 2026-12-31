#!/usr/bin/perl
# Every file the app ships (addons, lib, templates, lang, startup, script,
# public) is in some package's %files in easynas.spec, and every file %files
# names is there. rpmbuild stops at an
# installed file no %files lists -- this catches it before a build does (that
# is how lxc_terminal.html.ep stopped build #106).
#
# Run: prove -v t/spec-files.t      (core Perl only)
use strict;
use warnings;
use Test::More;
use File::Find;
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');

# The %files entries under /easynas, as patterns (rpm globs: * and ?; a
# directory entry covers what is under it unless it is %dir).
open(my $spec, '<', "$root/easynas.spec") or die "easynas.spec: $!";
my (@pat, @listed, $in_files);
while (<$spec>) {
  # A section starts: %files, or another (%package, %post, %changelog...).
  if (/^%(files|package|description|prep|build|install|check|clean|changelog|pre|post|preun|postun|pretrans|posttrans|trigger\w*)\b/) {
    $in_files = ($1 eq 'files');
    next;
  }
  next unless $in_files;
  chomp;
  my $dir = s/^%dir\s+//;
  s/^%(?:config|attr|ghost|verify)(?:\([^)]*\))?\s+//;
  next unless m{^(/easynas/\S+)};
  my $entry = $1;                                  # (the next match resets $1)
  push @listed, $entry unless $entry =~ /[*?]/;
  my $re = join '', map { $_ eq '*' ? '[^/]*' : $_ eq '?' ? '[^/]' : quotemeta } split /([*?])/, $entry;
  push @pat, $dir ? qr{^$re$} : qr{^$re(?:/.*)?$};
}
close $spec;
is system('grep', '-qE', '^Subsystem\ssftp\sinternal-sftp$', "$root/easynas.spec"), 0, "SFTP is sshd's own: no program to look for";
ok @pat > 50, 'read the %files entries';

my @missing;
find({ no_chdir => 1, wanted => sub {
  return unless -f $_;
  (my $rel = $_) =~ s{^\Q$root\E/}{};
  return if $rel =~ m{(^|/)\.};                    # dotfiles
  my $path = "/easynas/$rel";
  push @missing, $rel unless grep { $path =~ $_ } @pat;
} }, grep { -d } map { "$root/$_" } qw(addons lib templates lang startup script public));

is_deeply \@missing, [], 'every shipped file is in a package';

# The other way: every file %files names exists, or %install makes it. rpmbuild
# stops at a listed file that is missing -- build #252 stopped at language.pm,
# deleted with the language packs but still listed.
my %made = map { $_ => 1 } (`grep -oE '%\{buildroot\}/easynas/[^ ]+' $root/easynas.spec` =~ m{/easynas/(\S+)}g);
my @gone = grep { (my $rel = $_) =~ s{^/easynas/}{}; !-e "$root/$rel" && !$made{$rel} } @listed;
is_deeply \@gone, [], 'every file a package lists is there';

# Every test is in the build's lists: seven were not, for months.
SKIP: {
  open(my $yml, '<', "$root/.github/workflows/build-rpm.yml") or skip 'no workflow here', 1;
  my %run = map { $_ => 1 } do { local $/; <$yml> } =~ m{\b(t/[\w-]+\.t)\b}g;
  $run{'t/basic.t'} = 1;                           # needs the whole app and its system
  is_deeply [grep { !$run{$_} } map { s{^\Q$root\E/}{}r } glob("$root/t/*.t")], [], 'the build runs every test';
}
done_testing;
