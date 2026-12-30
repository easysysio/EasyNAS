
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

#### lxc ####
$TEXT{'virtualization'} = "Virtualization";
$TEXT{'home_lxc_none'} = "None running";
$TEXT{'home_lxc_none_sub'} = "No container is running.";
$TEXT{'home_lxc_1'} = "1 running";
$TEXT{'home_lxc'} = "%d running";
$TEXT{'home_lxc_cpu'} = "%s CPU";
$TEXT{'lxc_on_off'} = "ON/OFF";
$TEXT{'lxc_settings'} = "Settings";
$TEXT{'lxc_name'} = "Name";
$TEXT{'lxc_state'} = "State";
$TEXT{'lxc_ip'} = "IP";
$TEXT{'lxc_action'} = "Action";
$TEXT{'lxc_create'} = "Create new System";
$TEXT{'lxc_start'} = "Start";
$TEXT{'lxc_stop'} = "Stop";
$TEXT{'lxc_terminal'} = "Terminal";
$TEXT{'lxc_none'} = "No containers.";
$TEXT{'lxc_delete'} = "Delete";
$TEXT{'lxc_delete_confirm'} = "Delete this container and everything in it? This cannot be undone.";
$TEXT{'lxc_deleted'} = "Container deleted.";
$TEXT{'lxc_dismiss'} = "Dismiss";
$TEXT{'lxc_autostart'} = "Start at boot";
$TEXT{'lxc_autostart_on'} = "Start at boot";
$TEXT{'lxc_autostart_off'} = "Don't start at boot";
$TEXT{'lxc_state_creating'} = "Creating...";
$TEXT{'lxc_state_failed'} = "Creating it failed (see /var/log/easynas/lxc.log)";
$TEXT{'lxc_image'} = "Image";
$TEXT{'lxc_image_help'} = "Downloaded from images.linuxcontainers.org for this machine";
$TEXT{'lxc_no_images'} = "Couldn't get the list of images from images.linuxcontainers.org. Is the appliance online?";
$TEXT{'lxc_network'} = "Network";
$TEXT{'lxc_network_nat'} = "Private";
$TEXT{'lxc_network_nat_help'} = "an address on a private network inside the NAS (10.0.3.x). It reaches the internet; other devices on your network cannot reach it.";
$TEXT{'lxc_network_lan'} = "Your network";
$TEXT{'lxc_network_lan_help'} = "its own address from your router, like another computer on the network. Other devices can reach it; the NAS itself cannot.";
$TEXT{'lxc_create_button'} = "Create";
$TEXT{'lxc_cancel'} = "Cancel";
$TEXT{'lxc_save'} = "Save";
$TEXT{'lxc_creating'} = "Downloading the image and creating the container. This takes a few minutes; the list updates by itself.";
$TEXT{'lxc_bad_name'} = "A name has letters, digits, '.', '_' and '-', and starts with a letter or digit.";
$TEXT{'lxc_exists'} = "There is already a container with that name.";
$TEXT{'lxc_bad_image'} = "Pick an image from the list.";
$TEXT{'lxc_failed'} = "That did not work. See /var/log/easynas/lxc.log.";
$TEXT{'lxc_start_failed'} = "The container didn't start. The reason is in /var/log/easynas/lxc.log.";
$TEXT{'lxc_terminal_connecting'} = "Connecting...";
$TEXT{'lxc_terminal_connected'} = "Connected to";
$TEXT{'lxc_terminal_closed'} = "The session ended. Reload the page to open a new one.";
$TEXT{'lxc_terminal_noxterm'} = "Couldn't load the terminal from cdn.jsdelivr.net. This browser needs internet access for it.";
$TEXT{'lxc_storage'} = "Container storage";
$TEXT{'lxc_storage_help'} = "Containers are kept in a folder so they survive firmware updates, which wipe the system disk. Choosing another folder moves all containers there: they must be stopped, and fit in it.";
$TEXT{'lxc_storage_stop'} = "Stop these containers first: %s";
$TEXT{'lxc_storage_full'} = "Nothing was moved. There is not enough free space in that folder for the containers.";
$TEXT{'lxc_storage_running'} = "Nothing was moved. Stop every container first.";
$TEXT{'lxc_move'} = "Move them there";
$TEXT{'lxc_volume_help'} = "Containers are kept in this folder (under lxc), so they survive firmware updates, which wipe the system disk. This container and every one after it go here.";
$TEXT{'lxc_volume_set_help'} = "Every container is kept in this folder. To move them all to another one, use Change on the containers page.";
$TEXT{'lxc_no_vol_create'} = "Containers are kept in a folder of the NAS, and there is none yet.";
$TEXT{'lxc_create_vol'} = "Create a folder first";
$TEXT{'lxc_pick_on_create'} = "Containers are kept in a folder, picked when you create the first one.";
$TEXT{'lxc_volume'} = "Folder";
$TEXT{'lxc_no_vol'} = "No folders available. Create a folder first.";
$TEXT{'lxc_bad_vol'} = "Pick a folder.";
$TEXT{'lxc_storage_away'} = "Nothing was moved. The containers are kept on %s, and its file system is not mounted, so they can't be copied. Mount it on the File System page first.";
$TEXT{'lxc_detach'} = "Detach the folder";
$TEXT{'lxc_detach_help'} = "There are no containers. Detach %s to use the folder for something else, or to delete it or its file system.";
$TEXT{'lxc_detach_not_empty'} = "There are still containers. Delete them, or move them to another folder.";
$TEXT{'lxc_detached'} = "The folder is detached. You choose one again when you create a container.";
$TEXT{'lxc_storage_saved'} = "The containers are in %s.";
$TEXT{'lxc_storage_failed'} = "Container storage was not changed. Stop every container first; see /var/log/easynas/lxc.log.";
$TEXT{'lxc_volume_unsafe'} = "Only administrators may write in the containers' folder. On the Shared folders page, open it and choose Only administrators. It is not shared then, so a folder just for containers is best.";
$TEXT{'lxc_internal_warning'} = "Containers are kept on the system disk, which a firmware update wipes.";
$TEXT{'lxc_choose_volume'} = "Keep them in a folder";
$TEXT{'lxc_kept_on'} = "Containers are kept on";
$TEXT{'lxc_change'} = "Change";
