
# @FILE@
# Version 1.0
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
# Homepage    : @PROJECT_URL@
# Sourceforge : @PROJECT_SF_URL@
#
#########################################################################

##### MariaDB #####
$TEXT{'mariadb'} = "MariaDB";
$TEXT{'mariadb_not_installed'} = "MariaDB not installed";
$TEXT{'mariadb_version'} = "Version";
$TEXT{'mariadb_port'} = "Port";
$TEXT{'mariadb_databases'} = "Databases";
$TEXT{'mariadb_database'} = "Database";
$TEXT{'mariadb_root_pw'} = "Root Password";
$TEXT{'mariadb_new_db'} = "New database name";
$TEXT{'mariadb_create'} = "Create";
$TEXT{'mariadb_no_db'} = "No databases yet.";
$TEXT{'mariadb_not_running'} = "Start the MariaDB service to manage databases.";
$TEXT{'mariadb_delete_confirm'} = "Delete this database? All its data will be lost.";
$TEXT{'mariadb_db_created'} = "Database created.";
$TEXT{'mariadb_db_deleted'} = "Database deleted.";
$TEXT{'mariadb_db_failed'} = "The database operation failed.";
$TEXT{'mariadb_bad_dbname'} = "Invalid database name (use A-Z a-z 0-9 _ , max 64).";
$TEXT{'mariadb_root_pw_help'} = "Set the MariaDB root password used by database clients. Local appliance management keeps working regardless.";
$TEXT{'mariadb_new_pw'} = "New password";
$TEXT{'mariadb_confirm_pw'} = "Confirm password";
$TEXT{'mariadb_set_pw'} = "Set password";
$TEXT{'mariadb_pw_changed'} = "Root password changed.";
$TEXT{'mariadb_pw_failed'} = "Failed to change the root password.";
$TEXT{'mariadb_pw_empty'} = "The password cannot be empty.";
$TEXT{'mariadb_pw_mismatch'} = "The passwords do not match.";
$TEXT{'mariadb_pw_invalid'} = "The password contains invalid characters.";
$TEXT{'mariadb_storage'} = "Storage";
$TEXT{'mariadb_storage_help'} = "The databases are kept in a folder: one of their own, mariadb, which EasyNAS makes on the file system you choose, or one of yours. Choosing another place moves them there: MariaDB must be off, and they must fit. A folder of their own is made without copy-on-write, as openSUSE does for its own databases: it keeps the database files fast.";
$TEXT{'mariadb_current_storage'} = "Current location";
$TEXT{'mariadb_not_chosen'} = "Not chosen yet";
$TEXT{'mariadb_pick_volume'} = "Choose a file system for the databases on the Storage tab. MariaDB starts once it has one.";
$TEXT{'mariadb_on_system_disk'} = "The databases are on the system disk, which a firmware update wipes. Choose a file system for them on the Storage tab.";
$TEXT{'mariadb_save'} = "Save";
$TEXT{'mariadb_storage_confirm'} = "Move the databases now?";
$TEXT{'mariadb_storage_saved'} = "The databases are on %s.";
$TEXT{'mariadb_storage_moved'} = "The databases were moved to %s. You can turn MariaDB on again.";
$TEXT{'mariadb_turn_off'} = "MariaDB is on. Turn it off first, with the switch at the top.";
$TEXT{'mariadb_storage_on'} = "Nothing was moved. Turn MariaDB off first, with the switch at the top.";
$TEXT{'mariadb_storage_full'} = "Nothing was moved. There is not enough free space there for the databases.";
$TEXT{'mariadb_storage_failed'} = "The databases could not be moved. The reason is in the system log (journalctl -u easynas).";
$TEXT{'mariadb_bad_vol'} = "Please choose a file system or a folder.";
$TEXT{'mariadb_old_away'} = "Nothing was moved. The databases are on %s, and its file system is not mounted, so they can't be copied. Mount it on the File System page first.";
$TEXT{'mariadb_fs_not_mounted'} = "The file system %s is not mounted.";
$TEXT{'mariadb_fs_not_root'} = "The file system %s must belong to root, and no one else may write in it, or someone could swap the databases' folder. To fix it, as root: chown root:root %s; chmod 755 %s";
$TEXT{'mariadb_move'} = "Move them there";
$TEXT{'mariadb_filesystems_page'} = "File System";
$TEXT{'mariadb_no_fs'} = "There is no file system for them yet. Make one first:";
$TEXT{'mariadb_location'} = "Keep them on";
$TEXT{'mariadb_group_own'} = "A folder of their own, made on";
$TEXT{'mariadb_group_vols'} = "One of your folders";
$TEXT{'mariadb_nowhere'} = "There is nowhere else to move them yet. Make another folder or file system first:";
$TEXT{'mariadb_volumes_page'} = "Shared folders";
$TEXT{'mariadb_vol_not_root'} = "The folder %s must belong to root, and no one else may write in it, or someone could swap the databases' directory. On the Shared folders page, open it and choose Only administrators.";
