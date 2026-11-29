#!/usr/bin/perl
# Tests for the UI language: get_lang_text gives the strings of the language
# in use every time -- also going back to one used before (English after
# German) -- and refresh_text fills a page's already-loaded %TEXT again.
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
lang('en-en', 'English,gb', hello => 'Hello', only_en => 'English only', on_off => 'ON/OFF');
lang('de-de', 'Deutsch,de', hello => 'Hallo', on_off => 'An / Aus', umlaut => "Gr\xc3\xbc\xc3\x9fe");
lang('pl-pl', 'Polski,pl', hello => 'Czesc', on_off => "W\xc5\x81/WY\xc5\x81");

$easynas::lang_dir  = "$d/lang";
$easynas::lang_conf = "$d/easynas.lang";

sub text_in {
  my ($code) = @_;
  set_current_lang($code);
  return { get_lang_text('x') };
}

is text_in('en-en')->{hello}, 'Hello', 'English to start with';
is text_in('de-de')->{hello}, 'Hallo', 'German';
is text_in('en-en')->{hello}, 'Hello', 'back to English: English, not German';
is text_in('pl-pl')->{hello}, 'Czesc', 'Polish';
is text_in('de-de')->{hello}, 'Hallo', 'German again, after Polish';
is text_in('en-en')->{on_off}, 'ON/OFF', 'English again';

my $t = text_in('pl-pl');
is $t->{only_en}, 'English only', 'a string not translated falls back to English';
is $t->{on_off}, "W\x{141}/WY\x{141}", 'letters outside ASCII are text, not bytes';
$t = text_in('de-de');
is $t->{umlaut}, "Gr\x{fc}\x{df}e", '...in German too';
is text_in('en-en')->{umlaut}, undef, 'a German string does not stay behind in English';

set_current_lang('no-no');
is easynas::current_lang(), 'en-en', 'a language there is no directory for: English';
set_current_lang('../etc');
is easynas::current_lang(), 'en-en', '...and a made-up code is not taken';

# A page's %TEXT, filled once when its controller was loaded.
my %page = get_lang_text('x');
my $ref = \%page;
set_current_lang('de-de');
refresh_text($ref);
is $page{hello}, 'Hallo', 'refresh_text: the page now has German...';
is $ref, \%page, '...in the same hash the controller holds';
set_current_lang('en-en');
refresh_text($ref, $ref);
is $page{hello}, 'Hello', '...and English again';
is $page{umlaut}, undef, '...with nothing left of German';
refresh_text(undef, 'text', []);
pass 'refresh_text ignores what is not a hash';

done_testing;
