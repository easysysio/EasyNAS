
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
$TEXT{'mariadb_on_off'} = "ON/OFF";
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
$TEXT{'mariadb_storage_help'} = "The databases are kept on one of your volumes. Choosing another one moves them there.";
$TEXT{'mariadb_current_storage'} = "Current location";
$TEXT{'mariadb_not_chosen'} = "Not chosen yet";
$TEXT{'mariadb_pick_volume'} = "Choose a volume for the databases on the Storage tab. MariaDB starts once it has one.";
$TEXT{'mariadb_on_system_disk'} = "The databases are on the system disk, which a firmware update wipes. Choose a volume for them on the Storage tab.";
$TEXT{'mariadb_volumes_page'} = "Volumes";
$TEXT{'mariadb_volume'} = "Volume";
$TEXT{'mariadb_no_vol'} = "No volumes available. Create a volume first.";
$TEXT{'mariadb_save'} = "Save";
$TEXT{'mariadb_storage_confirm'} = "Move the database now? The service will restart.";
$TEXT{'mariadb_storage_saved'} = "Storage location updated.";
$TEXT{'mariadb_storage_failed'} = "Failed to change the storage location. The volume must belong to root and not be writable by others (Volumes page: owner root, mode 755).";
$TEXT{'mariadb_bad_vol'} = "Please choose a valid storage location.";
