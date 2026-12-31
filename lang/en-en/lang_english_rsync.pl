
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
# This file is part of @MYNAME_UC@ (c) created by @PROJECT_AUTHOR@ 2012-@YEAR@
#
# Homepage    : http://www.easynas.org
#
#########################################################################

#### SVR_RSYNCD ####
$TEXT{'rsyncd'} = "RSYNC";
$TEXT{'rsyncd_settings'} = "Settings";
$TEXT{'rsyncd_shared_vol'} = "Shared folders";
$TEXT{'rsyncd_not_installed'} = "RSYNC not installed";
$TEXT{'rsyncd_user_not_null'} = "User or Password missing";
$TEXT{'rsyncd_username'} = "Username";
$TEXT{'rsyncd_password'} = "Password";
$TEXT{'rsyncd_save'} = "Save";
$TEXT{'rsyncd_reset'} = "Reset";
$TEXT{'rsyncd_add'} = "Add RSYNC Share";
$TEXT{'rsyncd_exists'} = "Share name already exists";
$TEXT{'rsyncd_missing_name'} = "Missing rsync share name";
$TEXT{'rsyncd_vol'} = "Folder";
$TEXT{'rsyncd_share_name'} = "Share Name";
$TEXT{'rsyncd_path'} = "Path";
$TEXT{'rsyncd_actions'} = "Actions";
$TEXT{'rsyncd_delete'} = "Delete";
$TEXT{'rsyncd_delete_share'} = "Delete Share ?";
$TEXT{'rsyncd_cred'} = "Credential";
$TEXT{'rsyncd_help'} = "
Rsyncd service will allow you to sync from a remote system any of the folders available on EasyNAS via Rsync deamon.<br><br>
ON / OFF:  Start or stop the Rsyncd service<br>
Password:  A share can ask for one. The user name is then the share's own name<br>
Uses the access of:  The NAS user whose folders the share can open<br>
Shared Folders: view and delete the folders that have Rsyncd share";
$TEXT{'rsyncd_failed'} = "The rsync share could not be saved.";

$TEXT{'rsyncd_readonly'} = "Read only";
$TEXT{'rsyncd_saved'} = "The rsync share is saved.";
$TEXT{'rsyncd_yes'} = "Yes";
$TEXT{'rsyncd_none'} = "No password";
$TEXT{'rsyncd_ask'} = "Ask for a password";
$TEXT{'rsyncd_ask_help'} = "Without it, every device in your network can open this share. The user name to connect with is the share's name.";
$TEXT{'rsyncd_password_help'} = "8 characters or more. It is only for this share: don't use the password of a NAS user.";
$TEXT{'rsyncd_password_keep'} = "Leave it empty to keep the password it has.";
$TEXT{'rsyncd_password_needed'} = "Type a password for this share, or untick \"Ask for a password\".";
$TEXT{'rsyncd_password_bad'} = "The password must have 8 to 128 characters.";
$TEXT{'rsyncd_user_needs_password'} = "To use a NAS user's access, the share must ask for a password. Without one, everyone in the network would have that access.";
$TEXT{'rsyncd_as'} = "Uses the access of";
$TEXT{'rsyncd_nobody'} = "Nobody in particular";
$TEXT{'rsyncd_as_help'} = "Choose a NAS user who can open the folder. The files copied to it belong to that user. With \"Nobody in particular\", rsync can't open the folders made on the Shared folders page.";
$TEXT{'rsyncd_closed'} = "rsync can't open this folder. In the settings, choose a NAS user who can.";
