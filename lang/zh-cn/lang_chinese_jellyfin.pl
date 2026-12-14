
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

##### Jellyfin #####
$TEXT{'jellyfin'} = "Jellyfin";
$TEXT{'jellyfin_open'} = "打开 Jellyfin";
$TEXT{'jellyfin_first_use'} = "首次使用时，请立即打开并创建管理员账户：在此之前，您网络中的任何人都可以创建。当它询问媒体位置时，您的卷位于";
$TEXT{'jellyfin_version'} = "版本";
$TEXT{'jellyfin_port'} = "端口";
$TEXT{'jellyfin_volume'} = "Jellyfin 的存放位置";
$TEXT{'jellyfin_volume_help'} = "EasyNAS 会在此文件系统上为 Jellyfin 创建一个卷，用于存放媒体库和程序本身（约 2 GB）。您自己的卷保持不变。";
$TEXT{'jellyfin_no_fs'} = "Jellyfin 需要存放在您的文件系统上，但目前还没有文件系统。请先创建一个：";
$TEXT{'jellyfin_bad_fs'} = "请从列表中选择一个文件系统。";
$TEXT{'jellyfin_on_volume'} = "媒体库和程序位于卷";
$TEXT{'jellyfin_move_help'} = "您可以将它移动到另一个文件系统。媒体库会一起移动，旧卷会保留一份副本。";
$TEXT{'jellyfin_media'} = "媒体所在的卷";
$TEXT{'jellyfin_media_help'} = "Jellyfin 只能读取这些卷，不能修改。文件必须允许所有人或该卷的组读取。";
$TEXT{'jellyfin_save'} = "保存";
$TEXT{'jellyfin_install'} = "下载并启用";
$TEXT{'jellyfin_move'} = "移动";
$TEXT{'jellyfin_retry'} = "重试";
$TEXT{'jellyfin_update'} = "更新 Jellyfin";
$TEXT{'jellyfin_update_help'} = "下载最新的 Jellyfin 12。更新 EasyNAS 不会更新它。正在播放的内容会短暂中断。";
$TEXT{'jellyfin_update_failed'} = "无法开始更新。可能仍有其他下载正在进行。";
$TEXT{'jellyfin_downloading'} = "正在下载 Jellyfin。这需要几分钟，完成后此页面会显示。";
$TEXT{'jellyfin_moving'} = "正在将 Jellyfin 移动到另一个卷。完成后此页面会显示。";
$TEXT{'jellyfin_job_failed'} = "上次下载或移动失败。原因记录在";
$TEXT{'jellyfin_unreadable'} = "Jellyfin 无法读取以下卷。请在“卷”页面允许组或其他人读取：";
$TEXT{'jellyfin_no_vol'} = "还没有可供播放的卷。请创建一个，然后返回此页：";
$TEXT{'jellyfin_volumes_page'} = "卷";
$TEXT{'jellyfin_start_failed'} = "无法启动 Jellyfin。";
$TEXT{'jellyfin_bad_owner'} = "Jellyfin 的卷必须属于 root，且其他人不得有写入权限。请在“卷”页面设置，然后重试。";
$TEXT{'jellyfin_bad_vol'} = "请从列表中选择一个卷。";
$TEXT{'jellyfin_media_failed'} = "无法保存媒体卷。可能仍有下载正在进行。";
$TEXT{'jellyfin_media_saved'} = "媒体卷已保存。";
$TEXT{'jellyfin_install_failed'} = "无法开始下载。";
