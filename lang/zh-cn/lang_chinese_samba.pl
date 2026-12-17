
# @FILE@
# Version @PROJECT_VERSION@
#
# @MYNAME_UC@ is free software: You can redistribute it and/or modify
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

#### SVR_SAMBA ####
$TEXT{'samba'} = "SAMBA";
$TEXT{'samba_smb'} = "SMB";
$TEXT{'samba_nmb'} = "NMB";
$TEXT{'samba_workgroup'} = "工作组名";
$TEXT{'samba_netbios'} = "NetBios 名";
$TEXT{'samba_not_null'} = "Samba 设置不能为空";
$TEXT{'samba_name'} = "共享名";
$TEXT{'samba_vol'} = "卷名";
$TEXT{'samba_path'} = "路径";
$TEXT{'samba_on_off'} = "开 / 关";
$TEXT{'samba_settings'} = "设置";
$TEXT{'samba_delete'} = "删除";
$TEXT{'samba_shared_vol'} = "共享卷";
$TEXT{'samba_delete_share'} = "删除共享吗？";
$TEXT{'samba_add_smb'} = "增加共享";
$TEXT{'samba_share_name'} = "共享名";
$TEXT{'samba_readonly'} = "只读";
$TEXT{'samba_allow_guest'} = "允许来宾";
$TEXT{'samba_browsable'} = "可浏览";
$TEXT{'samba_recycle'} = "回收";
$TEXT{'samba_timemachine'} = "Time Machine（Mac 备份）";
$TEXT{'samba_timemachine_help'} = "Mac 可以使用 Time Machine 备份到此共享。在 Mac 上，先在访达中连接一次（前往、连接服务器、smb://<NAS 名称>/<共享>），然后在 Time Machine 设置中选择它。为卷设置大小限制可防止备份占满磁盘。此类共享的回收站处于关闭状态。";
$TEXT{'samba_save'} = "保存";
$TEXT{'samba_reset'} = "重置";
$TEXT{'samba_not_installed'} = "Samba 未安装";
$TEXT{'samba_missing_name'} = "共享名未输入"; 
$TEXT{'samba_share_exists'} = "共享名已经存在"; 
$TEXT{'samba_help'} = "
The SAMBA service allows you to share volumes with windows systems.<br>
The NMB service will allow to share the system name with windows computers.<br><br>
ON / OFF:<br>
SMB - start or stop the SAMBA service<br>
NMB - start or stop the NMB service<br><br>
Settings:<br>
WorkGroup Name - the windows network name.<br>
Netbios Name - the EasyNAS name in the windows network<br><br>
Shared Volumes:<br>
view and delete the volumes that have SAMBA share";

$TEXT{'samba_edit_smb'} = "编辑 Samba 共享";
$TEXT{'samba_edit'} = "编辑";
$TEXT{'samba_share_edited'} = "共享已更新。";
$TEXT{'samba_bad_name'} = "共享名由字母、数字、'.'、'_' 和 '-' 组成；请从列表中选择卷。";
$TEXT{'samba_share_added'} = "共享已添加。";
$TEXT{'samba_share_failed'} = "无法保存共享。";
$TEXT{'samba_owner'} = "所有者";
$TEXT{'samba_owner_note'} = "访问权限取决于卷的所有者组：请在卷设置中修改，然后重新保存共享。";
