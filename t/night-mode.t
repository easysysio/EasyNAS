#!/usr/bin/perl
# Night mode: each page frame (the administration's, a NAS user's, the
# sign-in page) loads the dark stylesheet and sets it before anything is
# drawn; the two with a menu have the moon/sun button, with its script; and
# every rule in the stylesheet is under html.easynas-dark, so without it
# nothing changes.
#
# Run: prove -v t/night-mode.t      (core Perl)
use strict;
use warnings;
use Test::More;
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
sub slurp { open(my $fh, '<:encoding(UTF-8)', $_[0]) or die "$_[0]: $!"; local $/; return scalar <$fh> }

for my $l (qw(default user login)) {
  my $s = slurp("$root/templates/layouts/$l.html.ep");
  my ($head) = $s =~ m{<head>(.*?)</head>}s or die "$l: no <head>";
  like $head, qr{<link href="<%= easynas::asset_url\(\$self, '/css/easynas-dark\.css'\) %>" rel="stylesheet">}, "$l: the dark stylesheet";
  like $head, qr{easynas-theme=\(\\w\+\)/\.exec\(document\.cookie\) \|\| \[0, localStorage\.getItem\('easynas-theme'\)\]\)\[1\] === 'dark'\) document\.documentElement\.classList\.add\('easynas-dark'\)},
    '...set in <head>, before the page is drawn';
  next if $l eq 'login';
  like $s, qr{id="easynas-theme"[^\n]*data-dark="<%= \(\$TEXT->\{'theme_dark'\}[^\n]*data-light="<%= \(\$TEXT->\{'theme_light'\}}, '...the button, with both labels';
  like $s, qr{<script src="<%= easynas::asset_url\(\$self, '/js/easynas-theme\.js'\) %>"></script>}, '...and its script';
}

my $js = slurp("$root/public/js/easynas-theme.js");
like $js, qr{getElementById\('easynas-theme'\)}, 'the script: the button';
like $js, qr{document\.cookie = 'easynas-theme=' \+ \(dark\(\) \? 'dark' : 'light'\)}, '...keeps the choice, by the name the pages read, for every port';

my $css = slurp("$root/public/css/easynas-dark.css");
$css =~ s{/\*.*?\*/}{}gs;
my @bad;
for my $rule ($css =~ /([^{}]+)\{[^}]*\}/g) {
  for my $sel (split /,/, $rule) {
    $sel =~ s/^\s+|\s+$//g;
    next if $sel eq '' || $sel =~ /^#easynas-theme\b/;   # the button itself
    push @bad, $sel unless $sel =~ /^html\.easynas-dark\b/;
  }
}
is "@bad", '', 'every rule of the stylesheet is for night mode alone';

for my $f (glob "$root/lang/*/lang_*_easynas.pl") {
  my $s = slurp($f);
  like $s, qr/^\$TEXT\{'theme_dark'\} = "[^"]+";$/m, (split m{/}, $f)[-1] . ': the button\'s labels';
  like $s, qr/^\$TEXT\{'theme_light'\} = "[^"]+";$/m;
}

done_testing;
