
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

$TEXT{'mariadb'} = "MariaDB";
$TEXT{'mariadb_on_off'} = "开/关";
$TEXT{'mariadb_version'} = "版本";
$TEXT{'mariadb_port'} = "端口";
$TEXT{'mariadb_databases'} = "数据库";
$TEXT{'mariadb_database'} = "数据库";
$TEXT{'mariadb_root_pw'} = "root 密码";
$TEXT{'mariadb_new_db'} = "新数据库名称";
$TEXT{'mariadb_create'} = "创建";
$TEXT{'mariadb_no_db'} = "还没有数据库。";
$TEXT{'mariadb_not_running'} = "请启动 MariaDB 服务以管理数据库。";
$TEXT{'mariadb_delete_confirm'} = "删除此数据库？其中所有数据都将丢失。";
$TEXT{'mariadb_db_created'} = "数据库已创建。";
$TEXT{'mariadb_db_deleted'} = "数据库已删除。";
$TEXT{'mariadb_db_failed'} = "数据库操作失败。";
$TEXT{'mariadb_bad_dbname'} = "数据库名称无效（仅限 A-Z a-z 0-9 _，最多 64 个字符）。";
$TEXT{'mariadb_root_pw_help'} = "设置数据库客户端使用的 MariaDB root 密码。设备本地管理不受影响。";
$TEXT{'mariadb_new_pw'} = "新密码";
$TEXT{'mariadb_confirm_pw'} = "确认密码";
$TEXT{'mariadb_set_pw'} = "设置密码";
$TEXT{'mariadb_pw_changed'} = "root 密码已更改。";
$TEXT{'mariadb_pw_failed'} = "无法更改 root 密码。";
$TEXT{'mariadb_pw_empty'} = "密码不能为空。";
$TEXT{'mariadb_pw_mismatch'} = "两次输入的密码不一致。";
$TEXT{'mariadb_pw_invalid'} = "密码包含无效字符。";
$TEXT{'mariadb_storage'} = "存储";
$TEXT{'mariadb_storage_help'} = "数据库保存在一个卷上：可以是它们自己的卷 mariadb（由 EasyNAS 在您选择的文件系统上创建），也可以是您的某个卷。选择另一个位置会把它们移过去。它们自己的卷创建时不使用写时复制（openSUSE 对自己的数据库也是这样做的），这样数据库文件保持快速。";
$TEXT{'mariadb_current_storage'} = "当前位置";
$TEXT{'mariadb_not_chosen'} = "尚未选择";
$TEXT{'mariadb_pick_volume'} = "请在“存储”选项卡中为数据库选择一个文件系统。有了之后 MariaDB 才会启动。";
$TEXT{'mariadb_on_system_disk'} = "数据库位于系统盘上，固件更新会将其清除。请在“存储”选项卡中为它们选择一个文件系统。";
$TEXT{'mariadb_save'} = "保存";
$TEXT{'mariadb_storage_confirm'} = "现在迁移数据库吗？服务将重新启动。";
$TEXT{'mariadb_storage_saved'} = "数据库位于 %s。";
$TEXT{'mariadb_storage_failed'} = "无法移动数据库。原因见系统日志（journalctl -u easynas）。";
$TEXT{'mariadb_bad_vol'} = "请选择一个文件系统或卷。";
$TEXT{'mariadb_fs_not_mounted'} = "文件系统 %s 未挂载。";
$TEXT{'mariadb_fs_not_root'} = "文件系统 %s 必须属于 root，且其他人不能写入，否则有人可能替换数据库的卷。修复方法（以 root 身份）：chown root:root %s; chmod 755 %s";
$TEXT{'mariadb_move'} = "移到那里";
$TEXT{'mariadb_filesystems_page'} = "文件系统";
$TEXT{'mariadb_no_fs'} = "还没有可用的文件系统。请先创建一个：";
$TEXT{'mariadb_location'} = "保存在";
$TEXT{'mariadb_group_own'} = "它们自己的卷，创建于";
$TEXT{'mariadb_group_vols'} = "您的某个卷";
$TEXT{'mariadb_nowhere'} = "目前没有其他可以移动到的位置。请先创建另一个卷或文件系统：";
$TEXT{'mariadb_volumes_page'} = "卷";
$TEXT{'mariadb_vol_not_root'} = "卷 %s 必须属于 root，且其他人不得写入，否则有人可能替换数据库的目录。修复方法（以 root 身份）：chown root:root %s; chmod 755 %s";
