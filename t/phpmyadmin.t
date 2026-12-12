# Tests for the phpMyAdmin add-on outside its page: the config the %post writes,
# the certificate copy, and that the two servers' configs, the units and the
# page agree with each other.
#
# Run: prove -v t/phpmyadmin.t      (core Perl and a POSIX shell)
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Basename qw(dirname);

my $root = abs_path(dirname(__FILE__) . '/..');
my $d = tempdir(CLEANUP => 1);
sub put { my ($f, $s) = @_; open my $fh, '>', $f or die "$f: $!"; print $fh $s; close $fh }
sub slurp { my ($f) = @_; open my $fh, '<', $f or return ''; local $/; my $s = <$fh>; close $fh; $s // '' }
sub mode { (stat $_[0])[2] & 07777 }
my $group = getgrgid((split ' ', $()[0]);
$ENV{EASYNAS_PMA_GROUP} = $group;

# ---- setup.sh: phpMyAdmin's config
my $conf = "$d/etc/phpMyAdmin/config.inc.php";
$ENV{EASYNAS_PMA_CONFIG} = $conf;
sub setup { system('/bin/sh', "$root/phpmyadmin/setup.sh"); return $? >> 8 }
mkdir "$d/etc"; mkdir "$d/etc/phpMyAdmin";
put($conf, "<?php // the distro's\n");
is setup(), 0, 'setup runs';
my $c = slurp($conf);
like $c, qr/\A<\?php\n/, 'a PHP file';
like $c, qr/^\$cfg\['blowfish_secret'\] = '[A-Za-z0-9]{32}';$/m, '...with a 32-character secret';
like $c, qr/\['auth_type'\] = 'cookie';/, '...sign-in with an account';
like $c, qr/\['AllowNoPassword'\] = false;/, '...never without a password';
like $c, qr{\$cfg\['TempDir'\] = '/var/lib/easynas-phpmyadmin/tmp';}, '...its own temp directory';
unlike $c, qr/\\\$/, 'the shell\'s escapes are gone';
is mode($conf), 0640, 'readable by its group, not the world';
is slurp("$conf.distro"), "<?php // the distro's\n", 'the distro\'s file is kept';
my $first = $c;
is setup(), 0, 'setup again';
is slurp($conf), $first, '...leaves it: the same secret';
is slurp("$conf.distro"), "<?php // the distro's\n", '...and the kept file';
unlink $conf, "$conf.distro";
is setup(), 0, 'with no config at all';
isnt slurp($conf), $first, '...a new secret';

# ---- tls.sh: the certificate and key, to where the web server reads them
mkdir "$d/conf";
put("$d/conf/easynas.cert", "CERT\n");
put("$d/conf/easynas.key", "KEY\n");
@ENV{qw(EASYNAS_CONF_DIR EASYNAS_PMA_TLS EASYNAS_PMA_READAS)} = ("$d/conf", "$d/run/tls", '');
mkdir "$d/run";
sub tls { system('/bin/sh', "$root/phpmyadmin/tls.sh"); return $? >> 8 }
is tls(), 0, 'tls runs';
is slurp("$d/run/tls/tls.cert"), "CERT\n", 'the certificate';
is slurp("$d/run/tls/tls.key"), "KEY\n", '...and the key';
is mode("$d/run/tls/tls.key"), 0640, '...for the group only';
put("$d/conf/easynas.key", '');
isnt tls(), 0, 'an empty key: fails';
is slurp("$d/run/tls/tls.key"), "KEY\n", '...and the one in place stays';
like slurp("$root/phpmyadmin/tls.sh"), qr/setpriv --reuid=easynas/, 'on the appliance the files are read as easynas';

# ---- the parts agree
my $nginx = slurp("$root/phpmyadmin/nginx.conf");
my $fpm   = slurp("$root/phpmyadmin/php-fpm.conf");
my $spec  = slurp("$root/easynas.spec");
my $page  = slurp("$root/lib/EasyNAS/Controller/phpmyadmin.pm");
my ($sock) = $fpm =~ /^listen = (\S+)$/m;
like $nginx, qr/fastcgi_pass unix:\Q$sock\E;/, 'nginx talks to php-fpm\'s socket';
my ($port) = $page =~ /\$PORT = (\d+);/;
like $nginx, qr/listen $port ssl;/, 'the page links to the port nginx listens on';
like $nginx, qr/\Qssl_certificate_key \/run\/easynas-phpmyadmin-tls\/tls.key;\E/, 'nginx reads the copy';
like slurp("$root/phpmyadmin/tls.sh"), qr{/run/easynas-phpmyadmin-tls\}}, '...that tls.sh writes';
my ($web) = $spec =~ m{easynas-phpmyadmin\.service << 'EOF'\n(.*?)\nEOF\n}s;
my ($php) = $spec =~ m{easynas-phpmyadmin-fpm\.service << 'EOF'\n(.*?)\nEOF\n}s;
for ([$web, 'the web server'], [$php, 'php-fpm']) {
  like $_->[0], qr/^User=easynas-pma$/m, "$_->[1] is not root, nor the web interface's user";
}
like $web, qr/^Requires=easynas-phpmyadmin-fpm\.service$/m, 'starting the one starts the other';
like $php, qr/^PartOf=easynas-phpmyadmin\.service$/m, '...and stopping it stops it';
like $web, qr{^ExecStartPre=\+/easynas/phpmyadmin/tls\.sh$}m, 'the certificate is copied first, as root';
like $spec, qr{^/easynas/phpmyadmin$}m, 'the add-on ships the directory';
like slurp("$root/startup/addon-worker.sh"), qr/easynas-srv-phpmyadmin \] && extra="phpMyAdmin nginx php8-fpm"/,
     'updating the add-on updates phpMyAdmin and what serves it';
ok -x "$root/phpmyadmin/$_", "$_ can be run" for qw(setup.sh tls.sh);

done_testing;
