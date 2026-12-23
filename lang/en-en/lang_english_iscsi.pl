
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
# Homepage    : https://www.easynas.org
#
#########################################################################

#### iSCSI ####
$TEXT{'iscsi'} = "iSCSI";
$TEXT{'iscsi_on_off'} = "ON/OFF";
$TEXT{'iscsi_settings'} = "Settings";
$TEXT{'iscsi_tid'} = "Target ID";
$TEXT{'iscsi_target'} = "iSCSI Target Name";
$TEXT{'iscsi_name'} = "iSCSI Disk Name";
$TEXT{'iscsi_state'} = "State";
$TEXT{'iscsi_targets'} = "iSCSI Targets";
$TEXT{'iscsi_disks'} = "iSCSI Disks";
$TEXT{'iscsi_size'} = "Disk Size";
$TEXT{'iscsi_init'} = "iSCSI Initiator IP";
$TEXT{'iscsi_vol_name'} = "Folder Name";
$TEXT{'iscsi_path'} = "Path";
$TEXT{'iscsi_actions'}= "Actions";
$TEXT{'iscsi_add_disk'} = "Add iSCSI Disk";
$TEXT{'iscsi_delete?'} = "Delet Target ?";
$TEXT{'iscsi_vol'} = "Folder";
$TEXT{'iscsi_save'} = "Save";
$TEXT{'iscsi_reset'} = "Reset";
$TEXT{'iscsi_failed_delete'} = "iSCSI target delete failed";
$TEXT{'iscsi_failed_create_disk'} = "iSCSI disk create failed";
$TEXT{'iscsi_failed_create_lun'} = "iSCSI LUN create failed";
$TEXT{'iscsi_service_off'} = "The iSCSI service is off, so the target was not added. Turn the service on, then add the target again.";
$TEXT{'iscsi_volume_unsafe'} = "The folder %s must belong to root, and no one else may write in it, or someone could swap its disk files. Choose a folder of its own for iSCSI. On the Shared folders page, or open this one and choose Only administrators.";
$TEXT{'iscsi_fs_unsafe'} = "The file system %s must belong to root, and no one else may write in it, or someone could swap its disk files. To fix it, as root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_not_mounted'} = "The file system %s is not mounted.";
$TEXT{'iscsi_group_own'} = "A folder of its own (iscsi), made on";
$TEXT{'iscsi_group_vols'} = "One of your folders";
$TEXT{'iscsi_created'} = "iSCSI disk created";
$TEXT{'iscsi_failed_save'} = "iSCSI config failed to save";
$TEXT{'iscsi_saved'} = "iSCSI config saved";
$TEXT{'iscsi_lun'} = "LUN";
$TEXT{'iscsi_online'} = "Online";
$TEXT{'iscsi_started'} = "iSCSI service started";
$TEXT{'iscsi_stopped'} = "iSCSI service stopped";
$TEXT{'iscsi_not_installed'} = "iSCSI not installed";
$TEXT{'iscsi_deleted'} = "iSCSI share was deleted";

$TEXT{'iscsi_bad_input'} = "Invalid target parameters.";
$TEXT{'iscsi_disk'} = "Backing store";
$TEXT{'iscsi_delete'} = "Delete target? Computers connected to it are disconnected.";
$TEXT{'iscsi_add'} = "Add Target";
$TEXT{'iscsi_disk_name'} = "Disk file name";
$TEXT{'iscsi_acl'} = "Allowed initiator IP (empty = all)";
$TEXT{'iscsi_nocow'} = "No copy-on-write (faster for virtual machine disks)";
$TEXT{'iscsi_nocow_help'} = "Btrfs normally writes changes to a new place, which slows down a disk file that is rewritten in place all the time. Without it, the disk is faster, but Btrfs no longer checks this file for damage nor repairs it from a second copy, and does not compress it. Snapshots of the folder still work.";
