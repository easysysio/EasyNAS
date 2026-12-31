#! /usr/bin/perl -w 
#========================================================================
# check_update.sh
#
# EasyNAS is free software: You can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2021
#
# Homepage    : https://easynas.org
#
#########################################################################

use lib '.';
use XML::LibXML;

# Runs as root (cron).

##### Declaration ####
my $addons="/etc/easynas/addons/easynas.addons";
my $log_file="/var/log/easynas/easynas.log";
my $package;
my $dom;
my $fh;
my $timestamp=localtime();

###### write log ######
# easynas.log is the web interface's (easynas's): append without following a
# link it may have left there.
use Fcntl qw(O_WRONLY O_APPEND O_CREAT O_NOFOLLOW);
 if (sysopen($fh, $log_file, O_WRONLY|O_APPEND|O_CREAT|O_NOFOLLOW, 0644)) {
  print $fh $timestamp." [SYSTEM] Checking EasyNAS updates\n";
  close $fh;
 }

##### Statistics ######
# To the portal (docs/registration-design.md), unless they are turned off
# (Settings; the web interface makes stats.off). What is sent is what
# docs/privacy.md says: change them together.
# All external calls are bounded by timeouts so a slow or unreachable endpoint
# can never hang the update check.
my $arc=`/usr/bin/uname -m`;
chop($arc);
# Only an ID and a version get into the command below.
my ($nas)=`/usr/bin/cat /etc/easynas/nas.id 2>/dev/null` =~ /^([0-9a-f-]{36})$/;
my ($version)=`/usr/bin/cat /etc/ImageVersion 2>/dev/null` =~ /^EasyNAS-([0-9A-Za-z.-]+)$/;
if ($nas && $version && ! -e "/etc/easynas/stats.off") {
 `curl -s --proto =https --connect-timeout 5 --max-time 10 https://my.easynas.org/api/1/statistics -d "nas=$nas&arch=$arc&version=$version"`;
}

####### Refresh Repo #######
# EasyNAS ships two channel repos -- EasyNAS (stable) and EasyNAS_Beta
# (testing) -- with only the active channel enabled. Query updates from
# whichever is enabled instead of hardcoding the stable alias, so the check
# also works on testing images (where EasyNAS is disabled).
my $root="/easynas/startup/easynas-root";
# A NAS updated from an early 1.99 package has lost both: stable again.
`$root zypper restore-repo`;
my $repo="EasyNAS";
foreach (`/usr/bin/zypper --quiet lr -E 2>/dev/null`) {
  if (/\bEasyNAS_Beta\b/) { $repo="EasyNAS_Beta"; last; }
}
`/usr/bin/zypper --quiet --gpg-auto-import-keys refresh`;
# The root helper writes the lists: when zypper fails (another one is running,
# no network) they stay as they were.
`$root zypper addon-list`;
`$root zypper update-list`;

####### Registration #######
# Whether this NAS is still registered: only if it is (or a code was confirmed
# since). docs/registration-design.md
`$root register refresh`;

####### Jellyfin #######
# It doesn't come as a package: whether its image has a newer version.
`/easynas/startup/jellyfin-helper.sh check 2>&1`;

####### Core (firmware) image update #######
# Fetch the channel's per-arch core-image manifest (version/date/file/sha256)
# into addons/easynas.core, for the core-update page to come (docs/core-update-design.md).
my $channel = ($repo eq "EasyNAS_Beta") ? "testing" : "stable";
# Fetch with --fail to a temp file and only replace easynas.core on success, so
# a missing manifest (e.g. an empty channel -> HTTP 404) or an offline check
# can't overwrite the previous manifest with a 404 body or an empty file.
my $core_tmp="/etc/easynas/addons/easynas.core.new";
# curl writes the file itself (-o) rather than via a pipe, so $core_rc reflects
# curl's own exit status -- a piped 'tee' would always exit 0 and mask --fail.
# The Raspberry Pi image is its own flavour, with its own manifest
# (latest.rpi.aarch64); latest.aarch64 is the generic UEFI arm64 board image.
my $flavour="";
if (open(my $mfh, '<', '/proc/device-tree/model')) {
  my $model = <$mfh> // "";
  close $mfh;
  $flavour = "rpi." if $model =~ /Raspberry Pi/;
}
my $core_rc=system("curl -fs --connect-timeout 5 --max-time 15 -o $core_tmp "
                  ."https://repo.easysys.io/easynas/$channel/RAW/latest.$flavour$arc");
if ($core_rc == 0 && -s $core_tmp) {
  `/bin/mv $core_tmp /etc/easynas/addons/easynas.core`;
} else {
  `/bin/rm -f $core_tmp`;
}

if (-e $addons) {
  open my $fh, '<', $addons;
  binmode $fh; # drop all PerlIO layers possibly created by a use open pragma
  $dom = XML::LibXML->load_xml(IO => $fh);
  foreach $addon ($dom->findnodes('/stream/search-result/solvable-list/solvable')) {
    $package=$addon->findvalue('./@name');
    $package =~ s/^\s+//;
    if ($package =~ /^easynas[A-Za-z0-9._+-]*$/)
    {
     `$root zypper info $package`;
    }
  }
}

exit;
