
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

$TEXT{'iscsi'} = "iSCSI";
$TEXT{'iscsi_on_off'} = "开/关";
$TEXT{'iscsi_target'} = "iSCSI 目标名称";
$TEXT{'iscsi_targets'} = "iSCSI 目标";
$TEXT{'iscsi_size'} = "磁盘大小";
$TEXT{'iscsi_actions'} = "操作";
$TEXT{'iscsi_vol'} = "卷";
$TEXT{'iscsi_save'} = "保存";
$TEXT{'iscsi_reset'} = "重置";
$TEXT{'iscsi_failed_delete'} = "删除 iSCSI 目标失败";
$TEXT{'iscsi_failed_create_lun'} = "创建 iSCSI LUN 失败";
$TEXT{'iscsi_service_off'} = "iSCSI 服务已关闭，因此未添加目标。请先开启该服务，然后重新添加目标。";
$TEXT{'iscsi_volume_unsafe'} = "卷 %s 必须属于 root，且其他人不得写入，否则有人可能替换其中的磁盘文件。请为 iSCSI 选择它自己的卷，或修复（以 root 身份）：chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_unsafe'} = "文件系统 %s 必须属于 root，且其他人不得写入，否则有人可能替换其中的磁盘文件。修复方法（以 root 身份）：chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_not_mounted'} = "文件系统 %s 未挂载。";
$TEXT{'iscsi_group_own'} = "它自己的卷（iscsi），创建于";
$TEXT{'iscsi_group_vols'} = "您的某个卷";
$TEXT{'iscsi_bad_input'} = "目标参数无效。";
$TEXT{'iscsi_disk'} = "后备存储";
$TEXT{'iscsi_delete'} = "删除该目标？连接到它的计算机将被断开。";
$TEXT{'iscsi_add'} = "添加目标";
$TEXT{'iscsi_disk_name'} = "磁盘文件名";
$TEXT{'iscsi_acl'} = "允许的发起端 IP（留空表示全部）";
$TEXT{'iscsi_nocow'} = "不使用写时复制（虚拟机磁盘更快）";
$TEXT{'iscsi_nocow_help'} = "Btrfs 通常把修改写到新位置，这会拖慢一直被原地改写的磁盘文件。关闭后磁盘更快，但 Btrfs 不再检查此文件是否损坏，也不会用第二份副本修复它，并且不再压缩它。卷的快照仍然可用。";
