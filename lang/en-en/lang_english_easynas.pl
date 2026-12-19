
# lang_english_easynas.pl
# Version 1.2.0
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
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2022
#
# Homepage    : https://easynas.org
#
#########################################################################


$TEXT{'easynas'} = "EasyNAS";
$TEXT{'yariv'} = "Yariv Hakim";
$TEXT{'please_wait'} = "Please Wait....";
$TEXT{'not_authorized'} = "You are not authorize to use this function";
$TEXT{'edit'} = "Edit";
$TEXT{'delete'} = "Delete";
$TEXT{'about'} = "About";
$TEXT{'theme_dark'} = "Night mode";
$TEXT{'theme_light'} = "Day mode";
$TEXT{'save'} = "Save";
$TEXT{'reset'} = "Reset";
$TEXT{'create'} = "Create";
$TEXT{'add'} = "Add";
$TEXT{'easynas_url'} = "https://easynas.org";
$TEXT{'running'} = "Running on";
$TEXT{'close'} = "Close";

#### Types ####
$TEXT{'storage'} = "Storage";
$TEXT{'system'} = "System";
$TEXT{'sharing'} = "File Sharing";
$TEXT{'services'} = "Services";
$TEXT{'multimedia'} = "Multimedia";
$TEXT{'realm'} = "Realm";


#####   Login #####
$TEXT{'login'} = "Login";
$TEXT{'login_to_easynas'} = "Login to EasyNAS";
$TEXT{'login_username'} = "User Name";
$TEXT{'login_password'} = "Password";
$TEXT{'login_locked'} = "Too many failed sign-in attempts. Try again in %d minute(s).";
$TEXT{'login_remember_me'} = "Remember me";

######  Dashboard ######
$TEXT{'dashboard'} = "Dashboard";
$TEXT{'dashboard_view_details'} = "View Details";
$TEXT{'dashboard_update_available'} = "Updates are available for EasyNAS and its add-ons.";
$TEXT{'dashboard_update_here'} = "Open Add-ons";
$TEXT{'dashboard_drives'} = "Drives";
$TEXT{'dashboard_filesystems'} = "File Systems";
$TEXT{'dashboard_users'} = "Users";
$TEXT{'dashboard_volumes'} = "Volumes";
$TEXT{'dashboard_disk'} = "Disk";
$TEXT{'dashboard_filesystem'} = "File System";
$TEXT{'dashboard_failed'} = "Failed";
$TEXT{'dashboard_used'} = "Used";
$TEXT{'dashboard_system'} = "System";
$TEXT{'dashboard_free'} = "Free";
$TEXT{'dashboard_good'} = "Good";
$TEXT{'dashboard_degreded'} = "Degraded";
$TEXT{'dashboard_update_available'} = "New updates available";
$TEXT{'dashboard_click_here'} = " click here to update";
$TEXT{'dashboard_cpu'} = "CPU";
$TEXT{'dashboard_cores'} = "cores";
$TEXT{'dashboard_load'} = "Load";
$TEXT{'dashboard_memory'} = "Memory";
$TEXT{'dashboard_memory_available'} = "Available";
$TEXT{'dashboard_swap'} = "Swap";

#### Search ####
$TEXT{'search'} = "Search";

#### System Info ####
$TEXT{'sysinfo'} = "System Info";
$TEXT{'cpu'} = "CPU";
$TEXT{'vendor'} = "Vendor";
$TEXT{'model'} = "Model";
$TEXT{'cache_size'} = "Cache Size";
$TEXT{'speed'} = "Speed";
$TEXT{'os'} = "OS";
$TEXT{'architecture'} = "Architecture";
$TEXT{'firmware'} = "Firmware";
$TEXT{'filesystem'} = "File System";
$TEXT{'memory'} = "Memory";
$TEXT{'total_memory'} = "Total Memory";
$TEXT{'free_memory'} = "Free Memory";
$TEXT{'total_swap_memory'} = "Total Swap Memory";
$TEXT{'free_swap_memory'} = "Free Swap Memory";

#### Settings ####
$TEXT{'settings'} = "Settings"; 
$TEXT{'settings_date_time'} = "Date / Time";
$TEXT{'settings_date'} = "Date";
$TEXT{'settings_time'} = "Time";
$TEXT{'settings_date_help'} = "Manual set is for when NTP is not in use; NTP will otherwise re-sync the clock.";
$TEXT{'settings_date_set'} = "Date and time updated.";
$TEXT{'settings_cert'} = "Certificate";
$TEXT{'settings_cert_current'} = "Current certificate";
$TEXT{'settings_cert_file'} = "Certificate (PEM)";
$TEXT{'settings_key_file'} = "Private key (PEM, optional)";
$TEXT{'settings_cert_help'} = "Upload a matching certificate and key. The web server restarts to apply them.";
$TEXT{'settings_cert_uploaded'} = "Certificate uploaded. Restarting to apply it...";
$TEXT{'no_cert'} = "No certificate file was provided.";
$TEXT{'settings_repo'} = "Repository";
$TEXT{'settings_channel'} = "Update channel";
$TEXT{'settings_channel_stable'} = "Stable";
$TEXT{'settings_channel_stable_help'} = "tested releases; recommended";
$TEXT{'settings_channel_testing'} = "Testing";
$TEXT{'settings_channel_testing_help'} = "preview builds with the newest changes; may have bugs";
$TEXT{'settings_channel_help'} = "Where EasyNAS and its add-ons are updated from. Changing the channel installs nothing; updates from the new channel show up under Add-ons. Going back to Stable keeps the newer testing versions until Stable catches up.";
$TEXT{'settings_channel_testing_confirm'} = "Testing builds are previews and may have bugs. Switch this appliance to the testing channel?";
$TEXT{'settings_channel_changed'} = "Update channel changed. Checking it for updates in the background.";
$TEXT{'settings_channel_same'} = "The appliance is already on this channel.";
$TEXT{'settings_channel_bad'} = "Unknown update channel.";
$TEXT{'settings_channel_busy'} = "An update is running; change the channel when it has finished.";
$TEXT{'settings_channel_locked'} = "The package manager is busy (an add-on install or update is running). Try again when it has finished.";
$TEXT{'settings_channel_failed'} = "Could not change the update channel.";
$TEXT{'settings_channel_unreachable'} = "The channel's repository could not be reached; the update channel was not changed.";
$TEXT{'settings_repos'} = "Configured repositories";
$TEXT{'settings_repo_name'} = "Name";
$TEXT{'settings_repo_url'} = "URL";
$TEXT{'settings_repo_enabled'} = "Enabled";
$TEXT{'settings_repos_none'} = "No repositories found.";
$TEXT{'settings_hostname'} = "Hostname";
$TEXT{'settings_port'} = "Port";
$TEXT{'settings_save'} = "Save";
$TEXT{'settings_reset'} = "Reset";
$TEXT{'settings_bad_port'} = "Bad System Port";
$TEXT{'settings_bad_hostname'} = "A host name has letters, digits and '-', in parts split by '.'.";
$TEXT{'settings_failed'} = "The settings could not be saved.";
$TEXT{'settings_cert_bad'} = "The certificate or key file is not valid.";
$TEXT{'settings_cert_mismatch'} = "The certificate does not match the key.";
$TEXT{'settings_cert_failed'} = "The certificate could not be saved.";
$TEXT{'settings_saved'} = "New Settings were saved. Restart might be required for the settings to take effect.";

$TEXT{'change_settings_in_progress'} = "Change Settings in Progress....";
$TEXT{'cert_details'} = "Certificate Details";
$TEXT{'no_cert'} = "No Certificate found";
$TEXT{'bad_cert'} = "Bad Certificate";
$TEXT{'upload'} = "Upload";
$TEXT{'error_updating_date'} = "Error updating Date / Time";
$TEXT{'error_settings_demo'} = "Can not change settings in a demo site";
$TEXT{'enabled'} = "Enabled";
$TEXT{'disabled'} = "Disabled";
$TEXT{'enable'} = "Enable";
$TEXT{'disable'} = "Disable";

#### User Profile ####
$TEXT{'user_profile'} = "User Profile";
$TEXT{'sign_out'} = "Sign out";
$TEXT{'profile_change_password'} = "Change password";
$TEXT{'profile_current'} = "Current password";
$TEXT{'profile_new'} = "New password";
$TEXT{'profile_retype'} = "Retype the new password";
$TEXT{'profile_shares_note'} = "This is also your password for the file shares (Samba, SSH, FTP).";
$TEXT{'profile_empty'} = "Enter a new password.";
$TEXT{'profile_mismatch'} = "The new passwords don't match.";
$TEXT{'profile_wrong_current'} = "The current password is not right.";
$TEXT{'profile_failed'} = "The password could not be changed.";
$TEXT{'profile_changed'} = "Your password has been changed.";
$TEXT{'profile_changed_shares'} = "Your password has been changed. It is your password for the file shares (Samba, SSH, FTP) too.";


#### Backup ####
$TEXT{'backup_restore'} = "Backup & Restore";
$TEXT{'backup'} = "Backup";
$TEXT{'restore'} = "Restore";
$TEXT{'file_name'} = "File Name";
$TEXT{'backup_failed'} = "Backup Failed";
$TEXT{'backup_completed'} = "Backup completed successfully";
$TEXT{'restore_failed'} = "Restore Failed";
$TEXT{'testore_completed'} = "Restore Completed";

#### Network settings ####
$TEXT{'network_setting'} = "Network Settings";
$TEXT{'network_interface'} = "Interface";
$TEXT{'network_type'} = "Type";
$TEXT{'network_state'} = "State";
$TEXT{'network_speed'} = "Speed";
$TEXT{'network_connection_type'} = "Connection Type";
$TEXT{'network_ip'} = "IP Address";
$TEXT{'network_subnet'} = "Subnet Mask";
$TEXT{'network_gateway'} = "Gateway";
$TEXT{'network_dns1'} = "Primary DNS";
$TEXT{'network_dns2'} = "Secondary DNS";
$TEXT{'network_domain'} = "Domain";
$TEXT{'network_actions'} = "Actions";
$TEXT{'network_edit'} = "Edit";
$TEXT{'network_static'} = "Static";
$TEXT{'network_dhcp'} = "DHCP";
$TEXT{'network_saved'} = "IP address changed";
$TEXT{'network_failed_to_save'}="Failed to change IP settings";
$TEXT{'network_moving'} = "The address of EasyNAS is changing. This page will open at the new one in a few seconds:";
$TEXT{'network_moving_sign_in'} = "Your browser may warn about the certificate again, and you will have to sign in again.";
$TEXT{'network_moving_dhcp'} = "EasyNAS is getting its address by DHCP. If this page does not come back, the address is a new one: the console menu of EasyNAS shows it.";
$TEXT{'network_manager_down'}="Network Manager is down";
$TEXT{'network_settings_can_not_change'}="Network settings can not be changed";
$TEXT{'network_click_here_to_activate'} = "Click here to activate";

$TEXT{'error_ip_demo'} = "Can't change IP in a demo site";
$TEXT{'network_restart'} = "Restart EasyNAS server for the changes to take place.";


#### Scheduler ##########
$TEXT{'scheduler'} = "Scheduler";
$TEXT{'snapshots'} = "Snapshots";
$TEXT{'syncs'} = "Remote Syncs";
$TEXT{'scrubs'} = "File Systems Scrub";
$TEXT{'powers'} = "Power Control";
$TEXT{'create_sc'} = "Create Schedule";
$TEXT{'schedule_snapshot'} = "Schedule Snapshot";
$TEXT{'schedule_sync'} = "Schedule Remote Sync";
$TEXT{'schedule_scrub'} = "Schedule Scrub";
$TEXT{'schedule_power'} = "Schedule Power Control";
$TEXT{'no_vol_selected'} = "No Volume was selected";
$TEXT{'sc_exists'} = "Schedule name already exists";
$TEXT{'control_type'} = "Control Type";
$TEXT{'error_restarting_sc'} = "Error restarting scheduler";
$TEXT{'delete_sc'} = "Delete Schedule";
$TEXT{'error_deleting_sc'} = "Error deleting scheduler";
$TEXT{'update_sc'} = "Update Schedule"; 
$TEXT{'sc_name'} = "Schedule Name";
$TEXT{'remote_system'} = "Remote System";
$TEXT{'time'} = "Time";
$TEXT{'date'} = "Date";
$TEXT{'day_of_week'} = "Day of week";
$TEXT{'sc'} = "SCHEDULE";
$TEXT{'scs'} = "Schedules";
$TEXT{'sc_name'} = "Name";
$TEXT{'sc_task'} = "Task";
$TEXT{'vol_name'} = "Volume Name";
$TEXT{'fs_name'} = "File System Name";
$TEXT{'fs_delete'} = "Delete File System";
$TEXT{'weekday'} = "WeekDay";
$TEXT{'delete_sc?'} = "Are you sure you want to delete the schedule ?";

### NETWORK ###
$TEXT{'network_settings'} = "Network Settings";
$TEXT{'network_interfaces'} = "Network Interface";
$TEXT{'interface'} = "Interface";
$TEXT{'state'} = "State";
$TEXT{'broadcast'} = "Broadcast";
$TEXT{'net_mask'} = "Mask";
$TEXT{'hardware_mac'} = "MAC-Address";
$TEXT{'dhcp'} = "DHCP";
$TEXT{'static'} = "Static";
$TEXT{'ip_address'} = "IP-Address";
$TEXT{'subnet_mask'} = "Subnet Mask";
$TEXT{'gateway'} = "Gateway";
$TEXT{'domain'} = "Domain";
$TEXT{'pri_dns'} = "Primary DNS";
$TEXT{'sec_dns'} = "Secondary DNS";
$TEXT{'state_up'} = "Up";
$TEXT{'state_down'} = "Down";
$TEXT{'error_ip_demo'} = "Can't change IP in a demo site";
$TEXT{'network_restart'} = "Restart EasyNAS server for the changes to take place.";

#### Realm ####
$TEXT{'computers'} = "Computers";
$TEXT{'computers_manager'} = "Computers Manager";


#### Monitor ####
$TEXT{'cpu'} = "CPU";
$TEXT{'memory'} = "Memory";
$TEXT{'disk_io'} = "Disk IO";
$TEXT{'network_band'} = "Network Bandwitdh";


#### Power Managment ####
$TEXT{'power_management'} = "Power Management";
$TEXT{'shutdown_restart'} = "Shutdown / Restart";
$TEXT{'power_restart'} = "Restart";
$TEXT{'power_shutdown'} = "Shut Down";
$TEXT{'power_restarting'} = "The appliance is restarting...";
$TEXT{'power_shuttingdown'} = "The appliance is shutting down...";
$TEXT{'power_restart_confirm'} = "Restart the appliance now?";
$TEXT{'power_shutdown_confirm'} = "Shut down the appliance now?";
$TEXT{'error_restart_demo'} = "Can't Restart in a demo site";
$TEXT{'restart_system'} = "Restarting System......";
$TEXT{'error_shutdown_demo'} = "Can't Shutdown in a demo site";
$TEXT{'shutdown_system'} = "Shuting Down System.....";
$TEXT{'execute_immediately'} = "Execute system Restart/Shutdown immediately.";
$TEXT{'restart'} = "Restart";
$TEXT{'shutdown'} = "Shutdown";
$TEXT{'close_service'} = "Closing Services.....";
$TEXT{'close_fs'} = "Unmounting File Systems.....";
$TEXT{'restart_are_u_sure'} = "Are you sure you want to restart ?";
$TEXT{'restart_help'} = "You are about to Restart EasyNAS<br>
                         Please save all your files and close open services<br><br>
			 Press Restart when ready";
$TEXT{'shutdown_help'} = "You are about to Shutdown EasyNAS<br>
                         Please save all your files and close open services<br><br>
                         Press Shutdown when ready";

#### Firmware ####
$TEXT{'firmware'} = "Firmware";
$TEXT{'firmware_name'} = "Name"; 
$TEXT{'firmware_desc'} = "Description"; 
$TEXT{'firmware_new'} = "New Version";
$TEXT{'firmware_current'} = "Current Version";
$TEXT{'firmware_actions'} = "Actions";
$TEXT{'firmware_update_r_u_sure'} = "Are you sure you want to update ?";
$TEXT{'firmware_update'} = "Update";
$TEXT{'firmware_update_available'} = "New updates available";
$TEXT{'firmware_here'} = " click here to update";
$TEXT{'firmware_refresh'} = "Refresh";
$TEXT{'firmware_refreshed'} = "Repositories refreshed";
$TEXT{'firmware_noupdate'} = "No Updates Available";
$TEXT{'firmware_update_success'} = "Update Finished Successfully";
$TEXT{'firmware_update_failed'} = "Update Failed";
$TEXT{'firmware_updating'} = "System update running in the background...";
$TEXT{'firmware_phase_down'} = "downloading";
$TEXT{'firmware_phase_inst'} = "installing";
$TEXT{'firmware_phase_prep'} = "preparing";

#### Addons #####
$TEXT{'addons'} = "Addons";
$TEXT{'addons_sharing'} = "File Sharing";
$TEXT{'addons_storage'} = "Storage&Backup";
$TEXT{'addons_multimedia'} = "Multimedia";
$TEXT{'addons_services'} = "Services";
# Addon grid category labels, keyed by package group code (easynas-<group>-*).
$TEXT{'addons_fs'}  = "File Sharing";
$TEXT{'addons_mm'}  = "Multimedia";
$TEXT{'addons_srv'} = "Service";
$TEXT{'addons_stg'} = "Storage";
$TEXT{'addons_easynas'} = "EasyNAS";
$TEXT{'addons_lang'} = "Language";
$TEXT{'addons_other'} = "Other Apps";
$TEXT{'addons_name'} = "Addon Name";
$TEXT{'addons_version'} = "Version";
$TEXT{'addons_update'} = "Update";
$TEXT{'addons_delete'} = "Delete";
$TEXT{'addons_status'} = "Status";
$TEXT{'addons_desc'} = "Description";
$TEXT{'addons_actions'} = "Actions";
$TEXT{'addons_install'} = "Install";
$TEXT{'addons_delete'} = "Delete";
$TEXT{'addons_update'} = "Update";
$TEXT{'addons_install?'} = "Install Addon ?";
$TEXT{'addons_update?'} = "Update Addon ?";
$TEXT{'addons_delete?'} = "Delete Addon ?";
$TEXT{'addons_info'} = "Information";
$TEXT{'addons_installed'} = "Addon installed successfully";
$TEXT{'addons_not_installed'} = "Error installing addon";
$TEXT{'addons_notinst'} = "not installed";
$TEXT{'addons_deleted'} = "Addon deleted successfully";
$TEXT{'addons_not_deleted'} = "Error deleting Addon";
$TEXT{'addons_updated'} = "Addon updated successfully";
$TEXT{'addons_not_updated'} = "Error updating addon";
$TEXT{'addons_close'} = "Close";
$TEXT{'addons_details'} = "Details";
$TEXT{'addons_q_waiting'} = "Waiting";
$TEXT{'addons_q_installing'} = "Installing";
$TEXT{'addons_q_updating'} = "Updating";
$TEXT{'addons_q_done'} = "Done";
$TEXT{'addons_q_failed'} = "Failed";
$TEXT{'addons_check'} = "Check for updates";
$TEXT{'addons_checking'} = "Checking for updates";
$TEXT{'addons_checked'} = "Checked for updates.";
$TEXT{'addons_check_failed'} = "Could not check the update channel for updates.";
$TEXT{'addons_check_locked'} = "The package manager is busy. Check again when the running install or update has finished.";
$TEXT{'addons_unavail_arm'} = "Not available on ARM";
$TEXT{'addons_unavail_arm_tip'} = "No ARM build is available upstream.";
$TEXT{'addons_version'} = "Version";
$TEXT{'addons_nodesc'} = "No description available.";


$TEXT{'firmware_upgrade'} = "Firmware Upgrade";
$TEXT{'lang'} = "Language";
$TEXT{'other_apps'} = "Other Apps";
$TEXT{'component'} = "Component";
$TEXT{'author'} = "Author";
$TEXT{'version'}="Version";
$TEXT{'current_version'}="Current Version";
$TEXT{'new_version'}="New Version";
$TEXT{'package_name'} = "Package Name";
$TEXT{'update'} = "Update";
$TEXT{'refresh'} = "Refresh";
$TEXT{'refresh_failed'} = "Refresh Failed";
$TEXT{'installed_version'} = "Installed Version";
$TEXT{'current_version'} = "Current Version";
$TEXT{'install_addon'} = "Install Addon";
$TEXT{'uninstall_addon'} = "UnInstall Addon";
$TEXT{'upgrade_addon'} = "Upgrade Addon";
$TEXT{'check_for_update'} = "Check for Update";
$TEXT{'cheking_firmware_availble'} = "Checking for available firmware: ";
$TEXT{'latest_firmware'} = "Your system is already in the latest firmware available";
$TEXT{'download_latest_version_here'} = "Download latest version from <a href=https://repo.easysys.io/easynas target=New_Page>here</a>";
$TEXT{'upgrade_in_progress'} = "Upgrade In progress.........";
$TEXT{'downloading_firmware'} = "Downloading firmware.......";
$TEXT{'installing_new_firmware'} = "Installing new firmware......";
$TEXT{'firmware_upgraded'}="Firmware Upgraded";
$TEXT{'error_upgrading'}="Error Upgrading, please try again later";
$TEXT{'error_connecting'}="Error Connecting to EasyNAS repository, please try again later";
$TEXT{'failed_to_refresh_repo'}="Failed to refresh EasyNAS repository. Try again later";
$TEXT{'failed_to_install_addon'} = "Failed to install addon";
$TEXT{'refresh_repo'}="Refresh Repository";
$TEXT{'failed_to_delete_addon'} = "Failed to delete addon";
$TEXT{'install_addon?'} = "Install Addon ?";
$TEXT{'update_addon?'} = "Update Addon ?";
$TEXT{'delete_addon?'} = "Delete Addon ?";
$TEXT{'update_all'} = "Update All";
$TEXT{'firmware_refreshed'} = "Repositories refreshed";
$TEXT{'firmware_not_refreshed'} = "Error Refreshing Repositories";

#### Disk ####
$TEXT{'disk_manager'} = "Disk Manager";
$TEXT{'disk'} = "Disk";
$TEXT{'disk_size'} = "Size";
$TEXT{'disk_status'} = "Status";
$TEXT{'disk_type'} = "Type";
$TEXT{'disk_health'} = "Health";
$TEXT{'disk_model'} = "Model";
$TEXT{'disk_serial'} = "Serial";
$TEXT{'disk_firmware'} = "Firmware";
$TEXT{'disk_actions'} = "Actions";
$TEXT{'disk_free'} = "Free";
$TEXT{'disk_used'} = "Used";
$TEXT{'disk_system'} = "System";
$TEXT{'disk_bad'} = "Bad";
$TEXT{'disk_good'} = "Good";
$TEXT{'disk_unknown'} = "Unknown";
$TEXT{'disk_warn'} = "Wearing";
$TEXT{'disk_failing'} = "Disk failing";
$TEXT{'disk_wearing'} = "Disk wearing";
$TEXT{'fs_health_disk_failing'} = "A disk of it says it is failing (SMART). Replace it soon: see the disks below.";
$TEXT{'fs_health_disk_wearing'} = "A disk of it has had to move or give up sectors (SMART). Keep an eye on it: see the disks below.";
$TEXT{'disk_smart'} = "What the disk says of itself (SMART)";
$TEXT{'disk_smart_later'} = "Not read yet: it is, a minute after the NAS starts, and every hour.";
$TEXT{'disk_smart_none'} = "This disk has no SMART, or it could not be read. Virtual disks have none.";
$TEXT{'disk_smart_good'} = "Nothing wrong was found.";
$TEXT{'disk_smart_wearing'} = "It has had to move or give up sectors. Some disks live long with a few; if the number grows, replace it.";
$TEXT{'disk_smart_failing'} = "It says it is failing. Replace it soon, and make sure there is a backup.";
$TEXT{'disk_verdict'} = "Its verdict";
$TEXT{'disk_passed'} = "Passed";
$TEXT{'disk_failed'} = "Failed";
$TEXT{'disk_reallocated'} = "Sectors moved away";
$TEXT{'disk_pending'} = "Sectors waiting to be moved";
$TEXT{'disk_uncorrectable'} = "Sectors it cannot read";
$TEXT{'disk_media_errors'} = "Media errors";
$TEXT{'disk_selftest'} = "Last self-test";
$TEXT{'disk_selftest_running'} = "Running";
$TEXT{'disk_selftest_left'} = "left";
$TEXT{'disk_selftest_none'} = "None yet";
$TEXT{'disk_selftest_started'} = "Last started";
$TEXT{'disk_smart_read'} = "Read";
$TEXT{'disk_selftest_weekly'} = "The disk tests itself once a week: a short test of about two minutes, inside the disk, that does not slow the shares.";
$TEXT{'disk_btrfs_errors'} = "Errors btrfs counted";
$TEXT{'disk_format'} = "Format";
$TEXT{'disk_format_are_u_sure'} = "Format this disk? Everything on it will be erased.";
$TEXT{'disk_settings'} = "Settings";
$TEXT{'disk_format_success'} = "Disk Formatted Successfully";
$TEXT{'disk_format_failed'} = "Disk Format Failed";
$TEXT{'disk_write_io_errs'} = "Write IO Errors";
$TEXT{'disk_read_io_errs'} = "Read IO Errors";
$TEXT{'disk_flush_io_errs'} = "Flush IO Errors";
$TEXT{'disk_corruption_errs'} = "Corruptions Errors";
$TEXT{'disk_generation_errs'} = "Generation Errors";
$TEXT{'disk_clean_errs'} = "Clean Errors";
$TEXT{'disk_clean_errs_success'} = "Errors Cleaned";
$TEXT{'disk_clean_errs_failed'} = "Errors Failed to Clean";
$TEXT{'disk_close'} = "Close";

#### File System ####
$TEXT{'fs'} = "File System";
$TEXT{'fs_create'} = "Create File System";
$TEXT{'fs_name'} = "File System Name";
$TEXT{'fs_raid_level'} = "Raid Level";
$TEXT{'fs_compression'} = "Compression";
$TEXT{'fs_ssd_optimization'} = "SSD Optimization";
$TEXT{'fs_auto_defrag'} = "Auto Defrag";
$TEXT{'fs_auto_mount'} = "Audo Mount";
$TEXT{'fs_add'} = "Add Filesystem";
$TEXT{'fs_reset'} = "Reset";
$TEXT{'fs_used'} = "Used";
$TEXT{'fs_status'} = "Status";
$TEXT{'fs_drives'} = "Drives";
$TEXT{'fs_health'} = "Health";
$TEXT{'fs_readonly'} = "Read Only";
$TEXT{'fs_read&write'} = "Read & Write";
$TEXT{'fs_filesystem_contain_vol'} = "File System Contain Volumes";
$TEXT{'fs_failed_changing_label'} = "File System label could not be changed";
$TEXT{'fs_invalid_name'} = "Invalid name: use only letters, digits, dash and underscore";
$TEXT{'fs_busy'} = "File System is still in use (open files). Close them or restart the sharing services, then try again";
$TEXT{'fs_name_changed'} = "File System name was changed";
$TEXT{'fs_umount_first'} = "Filesystem need to be unmounted before changing the name";
$TEXT{'fs_failed_formating_disk'} = "Failed Formating Disks";
$TEXT{'fs_failed_creating_dir'} = "Failed Creating Directory";
$TEXT{'fs_failed_mounting'} = "Failed Mounting Filesystem";
$TEXT{'fs_mounted'} = "File System Mounted";
$TEXT{'fs_size'} = "Size";
$TEXT{'fs_better'} = "Better";
$TEXT{'fs_faster'} = "Faster";
$TEXT{'fs_optimized'} = "Optimized";
$TEXT{'fs_none'} = "None";
$TEXT{'fs_mount'} = "Mount";
$TEXT{'fs_unmount'} = "Unmount";
$TEXT{'fs_delete?'} = "Delete Filesystem ?";
$TEXT{'fs_change_settings'} = "Change Settings";

$TEXT{'cancel'} = "Cancel";
$TEXT{'resume'} = "Resume";
$TEXT{'snapshot'} = "Snapshot";
$TEXT{'filesystems'} = "File Systems";
$TEXT{'fs_manager'} = "File System Manager";
$TEXT{'better'} = "Better";
$TEXT{'faster'} = "Faster";
$TEXT{'none'} = "None";
$TEXT{'health'} = "Health";
$TEXT{'logs'} = "Logs";
$TEXT{'good'} = "Good";
$TEXT{'degraded'} = "Degraded";
$TEXT{'disk_errors'} = "Disk errors";
$TEXT{'insufficient'} = "Insufficient disks";
$TEXT{'damaged'} = "Damaged data";
$TEXT{'one_copy'} = "Copies missing";
$TEXT{'fs_checked'} = "Checked";
$TEXT{'fs_not_checked'} = "Not checked yet";
$TEXT{'fs_check'} = "Health check";
$TEXT{'fs_check_about'} = "A check reads everything on the disks and compares it with its checksums, to find data that went bad before you need it. What has a good copy (RAID 1, 10, 5 or 6) is repaired.";
$TEXT{'fs_check_last'} = "Last check";
$TEXT{'fs_check_damaged'} = "Some data is damaged and could not be repaired. Delete the files below or restore them from a backup, then check again.";
$TEXT{'fs_check_nofiles'} = "Which files is not known: the system log did not name any.";
$TEXT{'fs_check_fixed'} = "Errors were found and repaired. If it happens again, a disk may be failing.";
$TEXT{'fs_check_ok'} = "No errors.";
$TEXT{'fs_check_every'} = "Check by itself";
$TEXT{'fs_check_weekly'} = "Every week";
$TEXT{'fs_check_monthly'} = "Every month";
$TEXT{'fs_check_quarterly'} = "Every three months";
$TEXT{'fs_check_never'} = "Never";
$TEXT{'fs_check_when'} = "It starts at 2:00 at night, or when the NAS is next on. It can take hours on big disks; the filesystem can be used meanwhile.";
$TEXT{'fs_check_now'} = "Check now";
$TEXT{'fs_check_saved'} = "Saved.";
$TEXT{'fs_check_not_saved'} = "Could not save how often to check the filesystem.";
$TEXT{'remove_hd'} = "Remove HD";
$TEXT{'replace_hd'} = "Replace HD";
$TEXT{'source_hd'} = "Source HD";
$TEXT{'target_hd'} = "Target HD";
$TEXT{'failed_to_remove_hd'} = "Failed to remove HD";
$TEXT{'fs_hd_removed'} = "HD removed successfully";
$TEXT{'fs_hd_added'} = "HD added successfully";
$TEXT{'fs_hd_replaced'} = "HD replaced successfully";
$TEXT{'fs_failed_to_replace'} = "Failed to replace HD";
$TEXT{'add_hd'} = "Add HD";
$TEXT{'failed_to_add_HD'} = "Failed to add HD";
$TEXT{'repair_hd'} = "Repair HD";
$TEXT{'fs_need_to_be_unmounted'} = "File System need to be unmounted";
$TEXT{'fs_need_to_be_mounted'} = "File System need to be mounted";
$TEXT{'check&repair_hd'} = "Check & Repair HD";
$TEXT{'create_fs'} = "Create File System";
$TEXT{'fs_deleted'} = "File System Deleted Successfully";
$TEXT{'no_disks_were_selected'} = "No Disks were selected";
$TEXT{'no_fs_name_was_entered'} = "No File System name was entered";
$TEXT{'reserved_fs'} = "ROOT is a reserved name";
$TEXT{'raid_0_require_two'} = "Raid 0 requires at least two drives";
$TEXT{'raid_1_require_two'} = "Raid 1 requires at least two drives";
$TEXT{'raid_10_require_four'} = "Raid 10 requires at least four drives";
$TEXT{'raid_5_require_three'} = "Raid 5 requires at least three drives";
$TEXT{'raid_6_require_four'} = "Raid 6 requires at least four drives";
$TEXT{'raid_the_same'} = "Raid level is the same, no action required.";
$TEXT{'raid_require_force'} = "Moving between Raid level will reduce integrity, you must force this change.";
$TEXT{'raid_converting'} = "Converting the filesystem to the new Raid level in the background. This can take a while.";
$TEXT{'fs_not_mounted'} = "The filesystem must be mounted for this action.";
$TEXT{'fs_balancing'} = "Balancing the filesystem in the background.";
$TEXT{'fs_scrubbing'} = "Scrub started; the filesystem is being verified.";
$TEXT{'fs_repairing'} = "Repair started: a scrub rebuilds bad blocks from redundancy.";
$TEXT{'fs_removing_disk'} = "Removing the disk in the background; its data is being migrated.";
$TEXT{'fs_disk_added'} = "Disk added. Run Balance to spread data across it.";
$TEXT{'fs_failed_adding_disk'} = "Failed to add the disk.";
$TEXT{'fs_replacing_disk'} = "Replacing the disk in the background.";
$TEXT{'fs_missing_off'} = "A disk of this file system is missing, so it is not mounted. Check the cables and the power of the disk, then restart the NAS. If the disk is dead, mount the file system without it, then replace it.";
$TEXT{'fs_missing_on'} = "A disk of this file system is missing. It works without it, but the failure of another disk can lose everything on it.";
$TEXT{'fs_degraded?'} = "Mount it without the missing disk? Until it is replaced, the failure of another disk can lose everything on it.";
$TEXT{'fs_mount_degraded'} = "Mount without the missing disk";
$TEXT{'fs_degraded_failed'} = "The file system could not be mounted without that disk. Only RAID 1, 10, 5 and 6 can do without one.";
$TEXT{'fs_replace_missing'} = "Replace the missing disk";
$TEXT{'fs_missing_replace'} = "A disk is missing. Put in a new one, at least as big, and replace the missing one with it. The file system can be used meanwhile.";
$TEXT{'fs_missing_first'} = "A disk of this file system is missing. Replace it first.";
$TEXT{'fs_missing_disk'} = "The missing disk";
$TEXT{'fs_disk_gone'} = "Not there";
$TEXT{'fs_disk_missing'} = "Missing";
$TEXT{'fs_replace'} = "Replace";
$TEXT{'fs_replace_failed'} = "Could not replace the disk. The new one must be at least as big as the old one.";
$TEXT{'fs_drop'} = "Go on without it";
$TEXT{'fs_drop?'} = "Go on with one disk less? Its data is copied again from the others, which takes a while.";
$TEXT{'fs_back'} = "All disks are there again. What was written while one was missing has one copy only.";
$TEXT{'fs_restore'} = "Restore the second copies";
$TEXT{'fs_restoring'} = "Restoring the second copies in the background.";
$TEXT{'fs_free'} = "Free";
$TEXT{'fs_is_mounted'} = "Mounted";
$TEXT{'fs_not_mounted_now'} = "Not mounted";
$TEXT{'fs_health_good'} = "Nothing wrong was found.";
$TEXT{'fs_health_degraded'} = "A disk is missing. See the disks below.";
$TEXT{'fs_health_damaged'} = "The last check found data it could not repair. See Health check.";
$TEXT{'fs_health_disk_errors'} = "A disk gave errors, also when a check repaired them. See its health on the Disk page.";
$TEXT{'fs_health_insufficient'} = "Fewer disks than the RAID level should have.";
$TEXT{'fs_health_one_copy'} = "All disks are there again. What was written while one was missing has one copy only. Restore the second copies.";
$TEXT{'fs_add_disk'} = "Add Hard Disk";
$TEXT{'fs_replace_disk'} = "Replace Hard Disk";
$TEXT{'fs_replace_from'} = "Disk to replace";
$TEXT{'fs_select_disk'} = "Select a free disk";
$TEXT{'fs_apply'} = "Apply";
$TEXT{'failed_creating_directory'} = "Failed creating a directory.";
$TEXT{'failed_creating_fs'} = "Failed creating a file system.";
$TEXT{'failed_mounting_fs'} = "Failed mounting a file system.";
$TEXT{'mount_fs'} = "Mount File System";
$TEXT{'unmount_fs'} = "Unmount File System";
$TEXT{'fs_failed_unmounting_fs'} = "Failed unmounting a file system.";
$TEXT{'no_free_disk'} = "No Free Disks Available";
$TEXT{'raid_profile'} = "Raid Profile";
$TEXT{'compression'} = "Compression";
$TEXT{'disks'} = "Disks";
$TEXT{'ssd_optimization'} = "SSD Optimization";
$TEXT{'auto_mount'} = "Auto Mount";
$TEXT{'auto_defrag'} = "Auto Defrag";
$TEXT{'mount_option'} = "Mount Options";
$TEXT{'file_system_name'} = "File System Name";
$TEXT{'fs_raidlevel'} = "Raid Level";
$TEXT{'raid_profile'} = "Raid Profile";
$TEXT{'force_raid_change'} = "Force Raid Change";
$TEXT{'change_raid'} = "Change Raid";
$TEXT{'fs_change_name'} = "Change Name";
$TEXT{'fs_mount_options'} = "Mount Options";
$TEXT{'fs_disks'} = "Disks";
$TEXT{'number'} = "Number";
$TEXT{'disk'} = "Disk";
$TEXT{'total_size'} = "Total Size";
$TEXT{'status'} = "Status";
$TEXT{'remove_hd?'} = "Are you sure you want to remove the hardisk ?";
$TEXT{'repair_hd?'} = "Are you sure you want to repair the hardisk ?";
$TEXT{'check_repair_complete'} = "Check & Repair completed";
$TEXT{'add_hd'} = "Add Hard Disk";
$TEXT{'no_free_disks_available'} = "No Free Disks Available";
$TEXT{'drives'} = "Drives";
$TEXT{'fs_limit'} = "File System Quota Limit";
$TEXT{'0_no_limit'} = "(Enter 0 for no limits)";
$TEXT{'failed_limit'} = "Failed limiting quota on filesystem";
$TEXT{'filesystem_contain_vol'} = "File System Contain Volumes";
$TEXT{'filesystem_not_changed'} = "File System name was not changed";
$TEXT{'fs_created'} = "File System successfully Created";

$TEXT{'fs_jbod_info'} = "JBOD, which stands for just a bunch of disks, is a type of multilevel configuration for disks. It refers to a collection of disks in an array combined as one logical volume.";
$TEXT{'fs_raid0_info'} = "RAID 0 (also known as a stripe set or striped volume) splits data evenly across two or more disks, without parity information, redundancy, or fault tolerance. Since RAID 0 provides no fault tolerance or redundancy, the failure of one drive will cause the entire array to fail, due to data being striped across all disks.";
$TEXT{'fs_raid1_info'} = "RAID 1 consists of an exact copy (or mirror) of a set of data on two or more disks; a classic RAID 1 mirrored pair contains two disks. This configuration offers no parity, striping, or spanning of disk space across multiple disks";
$TEXT{'fs_raid5_info'} = "RAID 5 consists of block-level striping with distributed parity. Parity information is distributed among the drives. It requires that all drives but one be present to operate. Upon failure of a single drive, subsequent reads can be calculated from the distributed parity such that no data is lost.RAID 5 requires at least three disks.";
$TEXT{'fs_raid6_info'} = "RAID 6 extends RAID 5 by adding another parity block; thus, it uses block-level striping with two parity blocks distributed across all member disks.";
$TEXT{'fs_raid56_warning'} = "Btrfs RAID 5 and 6 are still considered unstable by its developers: a power cut while writing can damage the files being written. For data you can't lose, choose RAID 1 or 10, use a UPS, and keep a backup.";
$TEXT{'fs_meta_unsafe'} = "Its metadata, where Btrfs keeps track of its files, is in %s too. Btrfs's developers advise keeping it in %s, so that a power cut while writing cannot damage the whole file system. It is small, so this is quick, and your files stay where they are.";
$TEXT{'fs_meta_fix'} = "Move the metadata to %s";
$TEXT{'fs_meta_moving'} = "Moving its metadata to %s in the background.";
$TEXT{'fs_raid10_info'} = "RAID 10 combines mirroring and striping: data is striped across mirrored pairs. It tolerates a single drive failure per mirror and requires at least four drives.";

#### Volumes ####
$TEXT{'vol_manager'} = "Volume Manager";
$TEXT{'vol_create'} = "Create Volume";
$TEXT{'vol_name'} = "Volume Name";
$TEXT{'vol_filesystem'} = "File System";
$TEXT{'vol_user_owner'} = "User Owner";
$TEXT{'vol_group_owner'} = "Group Owner";
$TEXT{'vol_no_vol_name'} = "No Volume name was entered";
$TEXT{'vol_no_fs_selected'} = "No File System was selected";
$TEXT{'vol_created'} = "Volume Created Successfully";
$TEXT{'vol_id'} = "ID";
$TEXT{'vol_size'} = "Size";
$TEXT{'vol_fs'} = "File System";
$TEXT{'vol_actions'} = "Actions";
$TEXT{'vol_delete'} = "Delete Volume";
$TEXT{'vol_delete?'} = "Are you sure you want to delete the volume ? Its snapshots are deleted with it.";
$TEXT{'vol_faild_to_delete'} = "Failed to delete volume";
$TEXT{'vol_deleted'} = "Volume Deleted Successfully";
$TEXT{'vol_settings'} = "Settings";
$TEXT{'vol_permission'} = "Volume Permission";
$TEXT{'vol_user'} = "User";
$TEXT{'vol_group'} = "Group";
$TEXT{'vol_others'} = "Others";
$TEXT{'vol_readonly'} = "Read Only";
$TEXT{'vol_read&write'} = "Read & Write";
$TEXT{'vol_deny'} = "Deny";
$TEXT{'vol_reset'} = "Reset";
$TEXT{'vol_save'} = "Save";
$TEXT{'vol_saved'} = "Volume Saved Successfully";
$TEXT{'vol_no_fs'} = "No Available File System";

$TEXT{'failed_to_change_owner'} = "Failed to change owner";
$TEXT{'failed_to_change_permission'} = "Failed to change permission";
$TEXT{'group_owner'} = "Group Owner";
$TEXT{'user_permission'} = "User Permission";
$TEXT{'group_permission'} = "Group Permission";
$TEXT{'others_permission'} = "Others Permissions";
$TEXT{'vols'} = "Volumes";
$TEXT{'vol'} = "Volume";
$TEXT{'id'} = "ID";
$TEXT{'vol_name'} = "Volume Name";
$TEXT{'size'} = "Size";
$TEXT{'delete_vol?'} = "Are you sure you want to delete the volume ?";
$TEXT{'no_schedule_name'} = "No schedule name was entered.";
$TEXT{'failed_add_vol'} = "Failed adding a volume.";
$TEXT{'group_created'} = "Group created successfully";
$TEXT{'group_deleted'} = "Group deleted successfully";


#### Sync ####
$TEXT{'sync'} = "Sync Volumes";
$TEXT{'hostname'} = "Host name";
$TEXT{'rdir'} = "Remote Directory";
$TEXT{'password'} = "Password";
$TEXT{'sync_option'} = "Sync Option";
$TEXT{'sync_complete'} = "Sync Completed";
$TEXT{'failed_to_sync'} = "Failed to Sync";
$TEXT{'sync_could_not_connect'} = "Could not connect to RSync server";
$TEXT{'sync_bad_user_password'} = "Failed to Sync - Bad username or password";
$TEXT{'no_hostname'} = "Hostname was not enterd";
$TEXT{'no_rdir'} = "Remote dir was not enterd";
$TEXT{'no_vol'} = "Volume was not selected";

#### Users ####
$TEXT{'users_manager'} = "Users Manager";
$TEXT{'users_create'} = "Create User";
$TEXT{'users_id'} = "ID";
$TEXT{'users_name'} = "User Name";
$TEXT{'users_desc'} = "Description";
$TEXT{'users_groups'} = "Groups";
$TEXT{'users_actions'} = "Actions";
$TEXT{'users_password'} = "Password";
$TEXT{'users_password_retype'} = "Password Retype";
$TEXT{'users_created'} = "User created successfully";
$TEXT{'users_deleted'} = "User deleted successfully";
$TEXT{'users_add'} = "Add User";
$TEXT{'users_reset'} = "Reset";
$TEXT{'users_delete'} = "Delete User";
$TEXT{'users_settings'} = "Settings";
$TEXT{'users_change_password'} = "Change Password";
$TEXT{'users_passwords_do_no_match'}="Passwords do not match";
$TEXT{'users_password_must_exist'} = "Password must exist";
$TEXT{'users_user_must_exist'} = "User must exist";
$TEXT{'users_failed_to_add_user'} = "Failed to add user";
$TEXT{'users_failed_to_add_samba_user'} = "Failed to add Samba User";
$TEXT{'users_failed_to_add_samba_user'} = "Failed to add Samba User";
$TEXT{'users_failed_to_delete_user'} = "Failed to delete user";
$TEXT{'users_delete?'} = "Are you sure you want to delete the user ?";
$TEXT{'users_delete_self'} = "You can't delete the account you are signed in with.";
$TEXT{'users_unadmin_self'} = "You can't take away the Administrator rights of the account you are signed in with.";
$TEXT{'users_change_password'} = "Change Password";
$TEXT{'users_save_password'} = "Save Password";
$TEXT{'users_password_changed'} = "Password Changed Successfully";
$TEXT{'users_save'} = "Save";
$TEXT{'users_settings_failed_to_save'} = "Settings failed to be saved";
$TEXT{'users_settings_saved'} = "Settings Saved Successfully";
$TEXT{'users_admin'} = "Administrator";
$TEXT{'users_admin_help'} = "Can sign in to this web interface with this account and change every setting, like the admin account.";
$TEXT{'users_bad_name'} = "A user name starts with a letter or '_' and uses only letters, digits, '.', '_' and '-' (32 at most).";
$TEXT{'users_failed_to_change_password'} = "Failed to change the password";
$TEXT{'users_failed_to_delete_samba_user'} = "Failed to delete the Samba user";


#### Groups ####
$TEXT{'groups_manager'} = "Groups Manager";
$TEXT{'groups_create'} = "Create Group";
$TEXT{'groups_failed_to_add'} = "Failed to add the group";
$TEXT{'group_delete'} = "Delete Group";
$TEXT{'group'} = "Group";
$TEXT{'groups'} = "Groups";
$TEXT{'group_can_not_delete'} = "can't be deleted";
$TEXT{'groups_failed_to_delete'} = "Failed to delete the group";
$TEXT{'group_name'} = "Group Name";
$TEXT{'access_permission'} = "Access Permission";
$TEXT{'groups_settings'} = "Groups Settings";
$TEXT{'groups_id'} = "Group ID";
$TEXT{'groups_name'} = "Group Name";
$TEXT{'groups_actions'} = "Actions";
$TEXT{'groups_delete?'} = "Are you sure you want to delete the group ?";
$TEXT{'groups_add'} = "Add Group";
$TEXT{'groups_reset'} = "Reset";
$TEXT{'groups_deleted'} = "Group Deleted Successfully";
$TEXT{'groups_added'} = "Group Added Successfully";



#### Security ####
$TEXT{'security'} = "Security";
$TEXT{'access_control'} = "Access Control";
$TEXT{'security_help'} = "";
$TEXT{'enter_ip_or_network'} = "Enter the IP address or network from with the connections to this server will be allowed or rejected";
$TEXT{'error_security_demo'} = "Can't change ACL in a demo site";

#### Addon descriptions (addons grid (i) + each addon's page) ####
$TEXT{'about_easynas'} = "The EasyNAS core: web interface, storage management and the update system.";
$TEXT{'about_samba'} = "Windows-compatible file sharing (SMB/CIFS): share volumes with Windows, macOS and Linux clients.";
$TEXT{'about_nfs'} = "NFS exports for Linux/UNIX clients: share volumes over the network file system.";
$TEXT{'about_afp'} = "Apple Filing Protocol (netatalk): share volumes with older macOS clients and Time Machine backups.";
$TEXT{'about_files'} = "Web file manager: browse the volumes in the browser, upload and download files and whole folders, preview pictures and text, copy, move, rename and delete. NAS users sign in with their own account and act with its permissions.";
$TEXT{'about_ftp'} = "FTP file transfer (pure-ftpd): users sign in with their EasyNAS accounts and reach the volumes.";
$TEXT{'about_ssh'} = "Secure shell access to the appliance, including SFTP file transfer.";
$TEXT{'about_rsyncd'} = "rsync daemon: expose volumes as rsync modules for fast remote synchronization and backups.";
$TEXT{'about_tftp'} = "TFTP server: serve one volume over trivial FTP, e.g. for PXE boot images and network devices.";
$TEXT{'about_dlna'} = "DLNA/UPnP media server (minidlna): stream music, photos and videos to TVs and media players.";
$TEXT{'about_jellyfin'} = "Jellyfin media server: films, series, music and photos in the browser and on TVs and phones.";
$TEXT{'about_iscsi'} = "iSCSI target: publish disk images stored on a volume as block devices (LUNs) to iSCSI initiators.";
$TEXT{'about_radius'} = "FreeRADIUS server: central authentication for network devices such as Wi-Fi access points and switches.";
$TEXT{'about_lxc'} = "Linux containers (LXC): run lightweight containers on the appliance with a web terminal.";
$TEXT{'about_mariadb'} = "MariaDB database server for applications that need SQL storage.";
$TEXT{'about_phpmyadmin'} = "Manage the MariaDB databases in the browser with phpMyAdmin.";
$TEXT{'about_german'} = "German translation pack for the EasyNAS interface.";
$TEXT{'about_polish'} = "Polish translation pack for the EasyNAS interface.";
$TEXT{'about_chinese'} = "Simplified Chinese translation pack for the EasyNAS interface.";
$TEXT{'about_portuguese'} = "Brazilian Portuguese translation pack for the EasyNAS interface.";

#### Setup wizard ####
$TEXT{'wizard'} = "Setup wizard";
$TEXT{'wizard_title'} = "Setup wizard";
$TEXT{'wizard_step_user'} = "User";
$TEXT{'wizard_step_fs'} = "Filesystem";
$TEXT{'wizard_step_vol'} = "Volume";
$TEXT{'wizard_step_share'} = "Share";
$TEXT{'wizard_step_done'} = "Done";
$TEXT{'wizard_back'} = "Back";
$TEXT{'wizard_skip'} = "Skip";
$TEXT{'wizard_exit'} = "Close the wizard";
$TEXT{'wizard_finish'} = "Finish";
$TEXT{'wizard_skipped'} = "Skipped";
$TEXT{'wizard_use_this'} = "Use it";
$TEXT{'wizard_user_intro'} = "First, the account that will use the share. Its name and password are what you sign in with from your computer.";
$TEXT{'notice_title'} = "Before you go on";
$TEXT{'notice_text'} = "EasyNAS does its best to keep your files safe, but a NAS is not a backup. Disks, power, software and people can all fail, and RAID copies a deletion or a mistake to every disk at once. Keep a copy of what you can't lose somewhere else.";
$TEXT{'notice_warranty'} = "EasyNAS is free software under the GNU General Public License version 3, and comes without any warranty. Its authors are not liable for any loss of data.";
$TEXT{'notice_agree'} = "I understand and agree";
$TEXT{'wizard_user_help'} = "A regular user: it reaches its shares, not this web interface. You can make it an administrator later on the Users page.";
$TEXT{'wizard_user_create'} = "Create the user";
$TEXT{'wizard_user_chosen'} = "User: %s";
$TEXT{'wizard_or_existing_user'} = "Or use an existing user:";
$TEXT{'wizard_pick_user'} = "Pick a user from the list.";
$TEXT{'wizard_fs_intro'} = "Next, a filesystem: the disks your files will be stored on.";
$TEXT{'wizard_fs_disks'} = "Disks";
$TEXT{'wizard_fs_raid_help'} = "One disk is used as it is. Two or more are mirrored: every file is kept on two disks, so one can fail without losing anything (you get about half the total space).";
$TEXT{'wizard_fs_name'} = "Filesystem name";
$TEXT{'wizard_fs_erase'} = "Erase everything on the selected disks";
$TEXT{'wizard_fs_create'} = "Erase the disks and create the filesystem";
$TEXT{'wizard_fs_chosen'} = "Filesystem: %s";
$TEXT{'wizard_confirm_erase'} = "Tick the box to confirm the selected disks may be erased.";
$TEXT{'wizard_disk_not_free'} = "A selected disk is in use. Pick from the free disks shown.";
$TEXT{'wizard_no_disks'} = "There are no free disks: every disk is the system's or already in a filesystem. Add a disk, or use an existing filesystem.";
$TEXT{'wizard_or_existing_fs'} = "Or use an existing filesystem:";
$TEXT{'wizard_pick_fs'} = "Pick a filesystem from the list.";
$TEXT{'wizard_vol_intro'} = "Then a volume: a folder on the filesystem to keep the shared files in.";
$TEXT{'wizard_vol_name'} = "Volume name";
$TEXT{'wizard_vol_fs'} = "On filesystem";
$TEXT{'wizard_vol_access'} = "Who can use it";
$TEXT{'wizard_vol_all'} = "All users";
$TEXT{'wizard_vol_only'} = "Only %s";
$TEXT{'wizard_vol_create'} = "Create the volume";
$TEXT{'wizard_vol_chosen'} = "Volume: %s";
$TEXT{'wizard_no_fs'} = "There is no filesystem yet. Go back a step to create one.";
$TEXT{'wizard_or_existing_vol'} = "Or use an existing volume:";
$TEXT{'wizard_pick_vol'} = "Pick a volume from the list.";
$TEXT{'wizard_share_intro'} = "Last, share the volume on the network (Samba), so Windows, macOS and Linux computers can open it.";
$TEXT{'wizard_share_name'} = "Share name";
$TEXT{'wizard_share_vol'} = "Volume";
$TEXT{'wizard_share_help'} = "The share is read and write, and asks for a user name and password. Samba is started and set to start at boot.";
$TEXT{'wizard_share_create'} = "Share it";
$TEXT{'wizard_samba_missing'} = "Sharing needs the Samba add-on, which isn't installed, or is too old for the wizard. Install or update it on the Add-ons page, then come back here.";
$TEXT{'wizard_open_addons'} = "Open Add-ons";
$TEXT{'wizard_no_vol'} = "There is no volume yet. Go back a step to create one.";
$TEXT{'wizard_done_intro'} = "That's it. Here is what was set up:";
$TEXT{'wizard_connect'} = "To open the share from a computer:";
$TEXT{'wizard_connect_as'} = "Sign in as %s with its password.";
$TEXT{'vol_bad_name'} = "A volume name has letters, digits, '.', '_' and '-', and starts with a letter, digit or '_'.";
$TEXT{'vol_bad_owner'} = "The owner must be an existing user and group.";
$TEXT{'vol_not_created'} = "The volume was not created. Is the filesystem mounted, and is the name free?";

$TEXT{'fs_op_running'} = "A background operation is running on this filesystem; settings are locked until it finishes";
$TEXT{'fs_op_ctl_failed'} = "Could not start the conversion.";
$TEXT{'fs_no_op'} = "No operation is running on this filesystem.";
$TEXT{'fs_op_no_pause'} = "This operation can only be stopped, not paused.";
$TEXT{'fs_op_ctl_done'} = "Done.";
$TEXT{'vol_not_saved'} = "The volume's owner and permissions were not changed.";
$TEXT{'addons_none'} = "No add-ons installed.";
$TEXT{'addons_updates'} = "Updates";
$TEXT{'addons_update_all_confirm'} = "Update all add-ons now?";
$TEXT{'addons_updating_all'} = "Updating all";
$TEXT{'addons_update_all'} = "Update all";
$TEXT{'addons_updating_one'} = "Updating";
$TEXT{'addons_open'} = "Open";
$TEXT{'addons_delete_confirm'} = "Remove this add-on?";
$TEXT{'addons_installing'} = "Installing";
$TEXT{'fs_pause'} = "Pause";
$TEXT{'fs_stop'} = "Stop";
$TEXT{'fs_paused'} = "paused";
$TEXT{'fs_op_working'} = "working...";
$TEXT{'fs_op_locked'} = "The filesystem settings are locked until this operation finishes.";
$TEXT{'logs_title'} = "Logs";
$TEXT{'logs_file'} = "Log";
$TEXT{'logs_lines'} = "Lines";
$TEXT{'logs_refresh'} = "Refresh";
$TEXT{'logs_empty'} = "Log is empty.";
$TEXT{'settings_snapshots'} = "Upgrade snapshots to keep";
$TEXT{'settings_snapshots_na'} = "not available (no snapshots)";
$TEXT{'settings_snapshots_help'} = "How many pre/post upgrade snapshots to retain before old ones are removed.";

#### Translated where English was written in the pages (2.1.1) ####
$TEXT{'logout'} = "Log out";
$TEXT{'help'} = "Help";
$TEXT{'toggle_nav'} = "Toggle navigation";
$TEXT{'power_restart_q'} = "Restart the appliance now? Services stop and filesystems unmount cleanly during the reboot.";
$TEXT{'power_shutdown_q'} = "Shut the appliance down now? Services stop and filesystems unmount cleanly during shutdown.";
$TEXT{'fs_state_mounted'} = "Mounted";
$TEXT{'fs_state_unmounted'} = "Not mounted";
$TEXT{'fs_progress'} = "Progress";
$TEXT{'fs_balance'} = "Balance";
$TEXT{'fs_remove_hd'} = "Remove the disk";
$TEXT{'fs_repair_hd'} = "Repair the disk";
$TEXT{'fs_remove_hd?'} = "Remove this disk from the file system? Its data is moved to the other disks first.";
$TEXT{'fs_repair_hd?'} = "Repair this disk? A scrub rebuilds damaged blocks from the other copies.";
$TEXT{'fs_op_balance'} = "Balance";
$TEXT{'fs_op_scrub'} = "Check";
$TEXT{'fs_op_replace'} = "Replace";
$TEXT{'fs_op_restore'} = "Restoring copies";
$TEXT{'fs_settings_system'} = "The system's file system has no settings to change here.";
$TEXT{'fs_stop_op?'} = "Stop this operation?";
$TEXT{'fs_bad_raid'} = "Invalid RAID level.";
$TEXT{'fs_bad_disk'} = "Invalid disk.";
$TEXT{'fs_unmounted_ok'} = "File system unmounted";
$TEXT{'login_bad'} = "Wrong user name or password";
$TEXT{'login_no_admin'} = "The administrator account is not set up yet. Finish the first-boot setup on the console.";

#### Cloud Backup (2.2.0) ####
$TEXT{'about_cloudbackup'} = "Cloud backup: back up volumes to Google Drive, Box or Dropbox, with older versions kept and optional encryption.";
$TEXT{'dashboard_cloud_failed'} = "A cloud backup failed.";
$TEXT{'dashboard_cloud_open'} = "Open Cloud Backup";

#### Scheduled snapshots (2.2.0) ####
$TEXT{'vol_snapshots'} = "Snapshots";
$TEXT{'vol_snap_about'} = "A snapshot keeps the volume as it was at that moment, read-only, and takes no space until its files change. On the volume's Samba shares, Windows shows them in a file's or folder's Properties, under Previous Versions, where the old version can be opened or restored. A snapshot is no backup: it is on the same disks.";
$TEXT{'vol_snap_schedule_on'} = "Take snapshots on a schedule";
$TEXT{'vol_snap_hourly'} = "Hourly snapshots to keep";
$TEXT{'vol_snap_daily'} = "Daily snapshots to keep";
$TEXT{'vol_snap_weekly'} = "Weekly snapshots to keep";
$TEXT{'vol_snap_keep_help'} = "Every hour, a snapshot is taken when one is due, and those no longer kept are deleted: the newest of each of the last hours, days and weeks given. 0 keeps none of that kind.";
$TEXT{'vol_snap_none'} = "No snapshots yet.";
$TEXT{'vol_snap_time'} = "Taken";
$TEXT{'vol_snap_copy'} = "Copy to a new volume";
$TEXT{'vol_snap_copy?'} = "Make a new volume from this snapshot? It takes no space until its files change.";
$TEXT{'vol_snap_rollback'} = "Roll back";
$TEXT{'vol_snap_rollback?'} = "Roll the volume back to this snapshot? Its files return to how they were then. What it holds now is kept as a snapshot taken by hand. Computers connected to its shares are disconnected for a moment.";
$TEXT{'vol_snap_rolled_back'} = "%s is back to how it was on %s. What it held before is kept as a snapshot taken by hand.";
$TEXT{'vol_snap_rollback_failed'} = "%s could not be rolled back. Its files were not changed.";
$TEXT{'vol_snap_rollback_busy'} = "%s is in use (%s), so it was not rolled back. Stop what uses it, then try again.";
$TEXT{'vol_snap_delete'} = "Delete";
$TEXT{'vol_snap_delete?'} = "Delete this snapshot? This cannot be undone.";
$TEXT{'vol_snap_saved'} = "The snapshot schedule is saved.";
$TEXT{'vol_snap_off'} = "No more snapshots are taken. Those there stay until you delete them.";
$TEXT{'vol_snap_failed'} = "The snapshot schedule was not saved.";
$TEXT{'vol_snap_bad'} = "Hourly snapshots to keep: 0 to 168; daily: 0 to 366; weekly: 0 to 260.";
$TEXT{'vol_snap_deleted'} = "The snapshot is deleted.";
$TEXT{'vol_snap_delete_failed'} = "The snapshot was not deleted.";
$TEXT{'vol_snap_copied'} = "The snapshot is now the volume %s.";
$TEXT{'vol_snap_take'} = "Take a snapshot now";
$TEXT{'vol_snap_take_help'} = "A snapshot taken by hand stays until you delete it: the schedule doesn't count it, or delete it.";
$TEXT{'vol_snap_taken'} = "Snapshot of %s taken.";
$TEXT{'vol_snap_take_failed'} = "The snapshot of %s could not be taken.";
$TEXT{'vol_snap_manual'} = "by hand";
$TEXT{'vol_snap_copy_failed'} = "No volume was made from the snapshot. Is there a volume of that name already?";

#### Quotas: volume size limits (2.2.0) ####
$TEXT{'fs_quota'} = "Quotas";
$TEXT{'fs_quota_about'} = "With quotas on, the space each volume takes is counted, so a volume can be given a size limit (on its settings page, under Volumes). The space its snapshots keep counts toward it.";
$TEXT{'fs_quota_is_on'} = "Quotas are on.";
$TEXT{'fs_quota_is_off'} = "Quotas are off.";
$TEXT{'fs_quota_on_help'} = "Files that are on the file system already when quotas are turned on are not counted: a volume's count, and its limit, cover only what is written or changed from then on. A file system made with EasyNAS 2.2 or later has them on from the start.";
$TEXT{'fs_quota_off_help'} = "Turning them off removes every volume's size limit. When they are turned on again, the counting starts from zero.";
$TEXT{'fs_quota_off?'} = "Turn quotas off? Every size limit is removed, and when they are turned on again the counting starts from zero.";
$TEXT{'fs_quota_turn_on'} = "Turn quotas on";
$TEXT{'fs_quota_turn_off'} = "Turn quotas off";
$TEXT{'fs_quota_failed'} = "Quotas were not changed. The system log has more.";
$TEXT{'fs_quota_on_done'} = "Quotas are on. Volumes can now be given a size limit.";
$TEXT{'fs_quota_off_done'} = "Quotas are off.";
$TEXT{'vol_limit'} = "Size limit";
$TEXT{'vol_limit_needs_quota'} = "Size limits need quotas on the file system %s:";
$TEXT{'vol_limit_none_ph'} = "No limit";
$TEXT{'vol_limit_counted'} = "Counted now: %s.";
$TEXT{'vol_limit_help'} = "When the volume reaches its limit, nothing more can be written to it. Leave the box empty for no limit. If quotas were turned on when the file system held files already, those are not counted.";
$TEXT{'vol_limit_create_help'} = "When the volume reaches it, nothing more can be written to it. Leave it empty for no limit; it can be set later on the volume's settings page.";
$TEXT{'vol_limit_bad'} = "The size limit should be a number above 0, such as 500 or 1.5.";
$TEXT{'vol_limit_failed'} = "The size limit was not saved.";
$TEXT{'vol_limit_none'} = "The volume has no size limit now.";
$TEXT{'vol_limit_saved'} = "The size limit is saved.";
$TEXT{'vol_limit_of'} = "%s of %s";

# The Directory page (Active Directory)
$TEXT{'directory_manager'} = "Active Directory";
$TEXT{'dir_about'} = "Join this NAS to an Active Directory domain. Its users and groups can then use EasyNAS once you add them on the Users and Groups pages; the domain checks their passwords.";
$TEXT{'dir_domain'} = "Domain";
$TEXT{'dir_dc'} = "Domain controller";
$TEXT{'dir_connection'} = "Connection";
$TEXT{'dir_trust_ok'} = "Working";
$TEXT{'dir_trust_failed'} = "Not working: the domain controller does not answer, or no longer trusts this NAS";
$TEXT{'dir_add_accounts'} = "Add the domain's users and groups on the Users and Groups pages. Only the ones you add can sign in or use the shares.";
$TEXT{'dir_leave'} = "Leave the domain";
$TEXT{'dir_local_only'} = "Only remove the settings from this NAS (the domain controller is gone). No password is needed.";
$TEXT{'dir_needs_samba'} = "Joining a domain needs the Samba add-on. Install it on the Add-ons page first.";
$TEXT{'dir_dc_address'} = "Domain controller's address";
$TEXT{'dir_domain_name'} = "Domain name";
$TEXT{'dir_admin'} = "Domain administrator";
$TEXT{'dir_password'} = "Password";
$TEXT{'dir_checks'} = "Before joining, EasyNAS checks that the domain controller answers, that the domain name is right, that this NAS's name has 15 characters or fewer, and that its clock is within 5 minutes of the controller's. The password is used only for the join and is not kept.";
$TEXT{'dir_local_warning'} = "Once joined, the NAS's own users connect to shares with %s\\ in front of their name, for example on Windows and macOS. These users are affected:";
$TEXT{'dir_understood'} = "I understand";
$TEXT{'dir_join'} = "Join the domain";
$TEXT{'dir_bad_dc'} = "The domain controller's address should be an IPv4 address, such as 192.168.1.10.";
$TEXT{'dir_bad_realm'} = "The domain name should look like example.lan.";
$TEXT{'dir_bad_admin'} = "The administrator's name has letters, digits, dots, dashes or underscores only.";
$TEXT{'dir_no_password'} = "Enter the domain administrator's password.";
$TEXT{'dir_not_understood'} = "Tick \"I understand\" to confirm how the NAS's own users connect after the join.";
$TEXT{'dir_problems'} = "This NAS can't join the domain yet:";
$TEXT{'dir_joined'} = "This NAS is now a member of %s. Add the domain's users and groups on the Users and Groups pages.";
$TEXT{'dir_join_failed'} = "The join failed.";
$TEXT{'dir_left'} = "This NAS has left the domain.";
$TEXT{'dir_leave_failed'} = "Leaving the domain failed.";

# Settings > Date/Time: the clock set automatically (NTP)
$TEXT{'settings_ntp'} = "Set the clock automatically (NTP)";
$TEXT{'settings_ntp_servers'} = "Time servers";
$TEXT{'settings_ntp_help'} = "Up to three names or addresses, separated by spaces. Leave it empty for openSUSE's public time servers. When the clock is not set automatically, set the date and time by hand below.";
$TEXT{'settings_ntp_synced'} = "In sync";
$TEXT{'settings_ntp_source'} = "with %s";
$TEXT{'settings_ntp_not_synced'} = "Set automatically, not in sync yet";
$TEXT{'settings_ntp_manual'} = "Set by hand";
$TEXT{'settings_ntp_domain'} = "The clock follows the domain controller, since a domain refuses a member whose clock is more than 5 minutes off. It goes back to openSUSE's servers when the NAS leaves the domain.";
$TEXT{'settings_ntp_on'} = "The clock is set automatically now.";
$TEXT{'settings_ntp_off'} = "The clock is set by hand now.";
$TEXT{'settings_ntp_bad'} = "Up to three time servers, each a name like time.example.com or an address like 192.168.1.10.";
$TEXT{'settings_ntp_failed'} = "The time setting was not changed.";
