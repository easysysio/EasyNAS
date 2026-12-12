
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

$TEXT{'virtualization'} = "虚拟化";
$TEXT{'lxc_name'} = "名称";
$TEXT{'lxc_state'} = "状态";
$TEXT{'lxc_ip'} = "IP";
$TEXT{'lxc_action'} = "操作";
$TEXT{'lxc_create'} = "创建新系统";
$TEXT{'lxc_start'} = "启动";
$TEXT{'lxc_stop'} = "停止";
$TEXT{'lxc_terminal'} = "终端";
$TEXT{'lxc_none'} = "没有容器。";
$TEXT{'lxc_delete'} = "删除";
$TEXT{'lxc_delete_confirm'} = "删除此容器及其中的所有内容？此操作无法撤销。";
$TEXT{'lxc_deleted'} = "容器已删除。";
$TEXT{'lxc_dismiss'} = "忽略";
$TEXT{'lxc_autostart'} = "开机启动";
$TEXT{'lxc_autostart_on'} = "开机启动";
$TEXT{'lxc_autostart_off'} = "开机时不启动";
$TEXT{'lxc_state_creating'} = "正在创建...";
$TEXT{'lxc_state_failed'} = "创建失败（见 /var/log/easynas/lxc.log）";
$TEXT{'lxc_image'} = "镜像";
$TEXT{'lxc_image_help'} = "从 images.linuxcontainers.org 下载适用于本机的版本";
$TEXT{'lxc_no_images'} = "无法从 images.linuxcontainers.org 获取镜像列表。设备是否已联网？";
$TEXT{'lxc_network'} = "网络";
$TEXT{'lxc_network_nat'} = "私有";
$TEXT{'lxc_network_nat_help'} = "NAS 内部私有网络中的地址（10.0.3.x）。容器可以访问互联网；局域网中的其他设备无法访问它。";
$TEXT{'lxc_network_lan'} = "您的网络";
$TEXT{'lxc_network_lan_help'} = "由路由器分配独立地址，如同网络中的另一台电脑。其他设备可以访问它；NAS 本身无法访问。";
$TEXT{'lxc_create_button'} = "创建";
$TEXT{'lxc_cancel'} = "取消";
$TEXT{'lxc_save'} = "保存";
$TEXT{'lxc_creating'} = "正在下载镜像并创建容器。需要几分钟；列表会自动刷新。";
$TEXT{'lxc_bad_name'} = "名称由字母、数字、'.'、'_' 和 '-' 组成，以字母或数字开头。";
$TEXT{'lxc_exists'} = "已存在同名容器。";
$TEXT{'lxc_bad_image'} = "请从列表中选择镜像。";
$TEXT{'lxc_failed'} = "操作失败。请查看 /var/log/easynas/lxc.log。";
$TEXT{'lxc_start_failed'} = "容器未能启动。原因见 /var/log/easynas/lxc.log。";
$TEXT{'lxc_terminal_connecting'} = "正在连接...";
$TEXT{'lxc_terminal_connected'} = "已连接到";
$TEXT{'lxc_terminal_closed'} = "会话已结束。刷新页面可打开新会话。";
$TEXT{'lxc_terminal_noxterm'} = "无法从 cdn.jsdelivr.net 加载终端。此浏览器需要能访问互联网。";
$TEXT{'lxc_storage'} = "容器存储";
$TEXT{'lxc_storage_help'} = "容器保存在卷上，固件更新清除系统盘时不会丢失。现有容器会被复制过去；请先全部停止。";
$TEXT{'lxc_volume_help'} = "容器保存在卷上（lxc 文件夹中），固件更新清除系统盘时不会丢失。此容器及之后的所有容器都存放在这里。";
$TEXT{'lxc_volume_set_help'} = "所有容器都保存在此卷上。如需整体迁移，请使用容器页面上的“更改”。";
$TEXT{'lxc_no_vol_create'} = "容器保存在卷上，目前还没有卷。";
$TEXT{'lxc_create_vol'} = "请先创建卷";
$TEXT{'lxc_pick_on_create'} = "容器保存在卷上，创建第一个容器时选择。";
$TEXT{'lxc_volume'} = "卷";
$TEXT{'lxc_no_vol'} = "没有可用的卷。请先创建卷。";
$TEXT{'lxc_bad_vol'} = "请选择卷。";
$TEXT{'lxc_storage_saved'} = "容器存储已更改。";
$TEXT{'lxc_storage_failed'} = "容器存储未更改。请先停止所有容器；参见 /var/log/easynas/lxc.log。";
$TEXT{'lxc_volume_unsafe'} = "容器所在的卷必须属于 root，且其他任何人都不能写入。请在“卷”页面打开该卷的设置，将所有者设为 root，并将组和其他用户设为只读。该卷上的共享会因此变为只读，所以最好为容器单独使用一个卷。";
$TEXT{'lxc_internal_warning'} = "容器位于系统盘上，固件更新会清除该盘。";
$TEXT{'lxc_choose_volume'} = "改存到卷上";
$TEXT{'lxc_kept_on'} = "容器保存于";
$TEXT{'lxc_change'} = "更改";
