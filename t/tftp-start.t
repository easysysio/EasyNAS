#!/usr/bin/perl
# startup/tftp-start.sh: how in.tftpd is started for the folder it is to serve.
# A folder open to everyone: as it always was. One open only to the NAS's users
# (an access list): as easynas-tftp, one of them, and with uploads refused,
# since TFTP asks for no password.
#
# Run: prove -v t/tftp-start.t      (core Perl)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;

my $d = tempdir(CLEANUP => 1);
my $start = "$FindBin::Bin/../startup/tftp-start.sh";
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh; chmod 0755, $f }
put("$d/tftpd", "#!/bin/sh\necho \"\$*\"\n");
# (setpriv: the account can read a folder that has "users-can" in its name)
put("$d/setpriv", "#!/bin/sh\necho \"\$*\" >> $d/asked\nfor a; do :; done\ncase \"\$a\" in *users-can*) exit 0 ;; esac\nexit 1\n");
@ENV{qw(EASYNAS_TFTPD EASYNAS_SETPRIV)} = ("$d/tftpd", "$d/setpriv");
sub started { my ($dir, $user) = @_; local @ENV{qw(TFTP_DIRECTORY TFTP_USER)} = ($dir, $user); my $o = `"$start" 2>&1`; chomp $o; return ($? >> 8, $o) }

mkdir "$d/$_" for qw(open users-can private);
chmod 0755, "$d/open"; chmod 0770, "$d/users-can"; chmod 0700, "$d/private";
my ($rc, $o) = started("$d/open", 'root');
is $o, "--secure -u root $d/open", 'open to everyone: as before, only files everyone can read';
ok !-e "$d/asked", '...whatever the account could read';
($rc, $o) = started("$d/users-can", 'root');
like $o, qr{^--secure --permissive --map-file (\S+) -u easynas-tftp \Q$d/users-can\E$}, 'open to the NAS\'s users: as one of them';
my ($map) = $o =~ /--map-file (\S+)/;
open(my $a, '<', "$d/asked") or die; my $asked = do { local $/; <$a> };
like $asked, qr{^--reuid=easynas-tftp --regid=users --clear-groups test -r }, '...asked as that account, with the rights it will have';
open(my $m, '<', $map) or die "$map: $!";
is_deeply [grep { !/^#/ } <$m>], ["aP\t.\n"], '...every upload is refused (a: abort, P: only for puts, any name)';
($rc, $o) = started("$d/private", 'root');
is $o, "--secure -u root $d/private", 'one the account can\'t read: as before, never permissive';
($rc, $o) = started('', 'root');
ok $rc == 64 && $o =~ /no folder/, 'no folder picked: not started';
done_testing;
