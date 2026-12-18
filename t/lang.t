#!/usr/bin/perl
# Tests for the web interface's strings: since 2.3.0 it is English only, so
# get_lang_text gives the English strings, even where a language was chosen
# before (easynas.lang) and that language's files are still on the disk.
#
# The real easynas.pm is used, with its language directory and setting
# pointed at a scratch copy.
#
# Run: prove -v t/lang.t      (needs Number::Bytes::Human, like the app)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;

BEGIN { eval { require Number::Bytes::Human; 1 } or plan skip_all => 'Number::Bytes::Human is not installed' }
use lib "$FindBin::Bin/../lib/EasyNAS/Controller";
use easynas;

my $d = tempdir(CLEANUP => 1);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub lang {
  my ($code, $iso, %t) = @_;
  mkdir "$d/lang/$code" or die "$code: $!";
  put("$d/lang/$code/iso.txt", $iso);
  put("$d/lang/$code/lang_$code.pl", join('', map { "\$TEXT{'$_'} = \"$t{$_}\";\n" } sort keys %t));
}
mkdir "$d/lang";
lang('en-en', 'English,flag_usa.png', hello => 'Hello', on_off => 'ON/OFF', dots => "Wait\xe2\x80\xa6");
# Left behind by a German language pack from before 2.3.0, and chosen then.
lang('de-de', 'Deutsch,flag_germany.png', hello => 'Hallo', umlaut => "Gr\xc3\xbc\xc3\x9fe");
put("$d/easynas.lang", "de-de\n");

$easynas::lang_dir  = "$d/lang";
$easynas::lang_conf = "$d/easynas.lang";

is easynas::current_lang(), 'en-en', 'English, though German was chosen before 2.3.0';
my %t = get_lang_text('x');
is $t{hello}, 'Hello', 'the English strings';
is $t{on_off}, 'ON/OFF', '...all of them';
is $t{umlaut}, undef, 'nothing from the German files still on the disk';
is $t{dots}, "Wait\x{2026}", 'letters outside ASCII are text, not bytes';

put("$d/easynas.lang", "../etc\n");
is easynas::current_lang(), 'en-en', 'a made-up setting changes nothing';
unlink "$d/easynas.lang";
is easynas::current_lang(), 'en-en', '...nor no setting at all';

%t = get_lang_text('x');
$t{hello} = 'changed';
is { get_lang_text('x') }->{hello}, 'Hello', 'a page changing its copy does not change the next page\'s';

done_testing;
