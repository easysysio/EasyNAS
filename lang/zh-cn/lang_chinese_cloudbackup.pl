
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

##### Cloud Backup #####
$TEXT{'cloudbackup'} = "云备份";
$TEXT{'about_cloudbackup_long'} = "将卷备份到 Google Drive、Box 或 Dropbox。云端副本单向跟随 NAS：在 NAS 上被修改或删除的文件会以带日期的版本保留在云端，保留天数由您决定。除了您发起的恢复，云端的任何内容都不会改动 NAS。";
$TEXT{'cloud_accounts'} = "云账户";
$TEXT{'cloud_account'} = "账户";
$TEXT{'cloud_connected_on'} = "连接时间";
$TEXT{'cloud_own_key'} = "自有应用密钥";
$TEXT{'cloud_test'} = "测试";
$TEXT{'cloud_remove'} = "移除";
$TEXT{'cloud_account_delete_q'} = "从 EasyNAS 移除此账户吗？它在云端的备份会保留。要彻底撤销访问，请同时在服务商的账户设置中移除 EasyNAS。";
$TEXT{'cloud_no_accounts'} = "尚未连接云账户。请先连接一个，才能备份到那里：";
$TEXT{'cloud_connect'} = "连接 %s";
$TEXT{'cloud_advanced'} = "高级：使用您自己的应用密钥连接";
$TEXT{'cloud_own_key_help'} = "当服务商拒绝登录（例如 Google 提示该应用已达到登录次数上限），或您希望使用自己的密钥时使用。在服务商处创建一个桌面应用类型的客户端（Google：Google Cloud 控制台，Google Drive API），然后填入其 ID 和密钥。";
$TEXT{'cloud_provider'} = "服务商";
$TEXT{'cloud_client_id'} = "客户端 ID";
$TEXT{'cloud_client_secret'} = "客户端密钥";
$TEXT{'cloud_connect_own'} = "使用此密钥连接";
$TEXT{'cloud_auth_title'} = "正在连接 %s";
$TEXT{'cloud_auth_step1'} = "打开登录页面，登录并允许 EasyNAS 访问。";
$TEXT{'cloud_auth_open'} = "打开登录页面";
$TEXT{'cloud_auth_step2'} = "随后浏览器会显示错误页面，因为它尝试打开 127.0.0.1（您自己的电脑）。这是正常的。";
$TEXT{'cloud_auth_step3'} = "从该页面的地址栏复制完整地址，并粘贴到这里：";
$TEXT{'cloud_auth_finish'} = "完成连接";
$TEXT{'cloud_auth_time'} = "登录会等待 15 分钟。";
$TEXT{'cloud_cancel'} = "取消";
$TEXT{'cloud_auth_ended'} = "登录在完成之前已结束。请重新连接账户。";
$TEXT{'cloud_close'} = "关闭";
$TEXT{'cloud_backups'} = "备份";
$TEXT{'cloud_volume'} = "卷";
$TEXT{'cloud_schedule'} = "时间";
$TEXT{'cloud_last'} = "上次备份";
$TEXT{'cloud_next'} = "下次";
$TEXT{'cloud_encrypted'} = "已加密";
$TEXT{'cloud_keep_days'} = "旧版本保留 %d 天";
$TEXT{'cloud_keep_forever'} = "旧版本永久保留";
$TEXT{'cloud_never'} = "尚未备份";
$TEXT{'cloud_restore_into'} = "恢复到";
$TEXT{'cloud_run'} = "立即备份";
$TEXT{'cloud_stop'} = "停止";
$TEXT{'cloud_edit'} = "修改";
$TEXT{'cloud_restore'} = "恢复";
$TEXT{'cloud_log'} = "日志";
$TEXT{'cloud_delete_q'} = "移除此备份吗？它在云端的副本会保留；如不再需要，请在云端删除。";
$TEXT{'cloud_no_backups'} = "还没有备份。";
$TEXT{'cloud_no_volumes'} = "还没有可备份的卷。请先创建一个：";
$TEXT{'cloud_volumes_page'} = "卷";
$TEXT{'cloud_new_backup'} = "新建备份";
$TEXT{'cloud_to_account'} = "备份到账户";
$TEXT{'cloud_sched_daily'} = "每天";
$TEXT{'cloud_sched_weekly'} = "每周";
$TEXT{'cloud_sched_manual'} = "仅在我要求时";
$TEXT{'cloud_daily_at'} = "每天 %s";
$TEXT{'cloud_weekly_at'} = "每%s %s";
$TEXT{'cloud_when_asked'} = "手动";
$TEXT{'cloud_day'} = "星期";
$TEXT{'cloud_hour'} = "时间";
$TEXT{'cloud_day_help'} = "星期只对每周备份有效。NAS 关机期间错过的备份会在开机后运行。";
$TEXT{'cloud_day_0'} = "星期日";
$TEXT{'cloud_day_1'} = "星期一";
$TEXT{'cloud_day_2'} = "星期二";
$TEXT{'cloud_day_3'} = "星期三";
$TEXT{'cloud_day_4'} = "星期四";
$TEXT{'cloud_day_5'} = "星期五";
$TEXT{'cloud_day_6'} = "星期六";
$TEXT{'cloud_keep'} = "旧版本保留天数";
$TEXT{'cloud_keep_help'} = "在 NAS 上被修改或删除的文件会在云端保留这么多天。0 表示永久保留（会占用账户空间）。";
$TEXT{'cloud_bwlimit'} = "上传限速（Mbit/s）";
$TEXT{'cloud_bwlimit_help'} = "0 表示不限速。限速可为您的网络连接上的其他用途留出带宽。";
$TEXT{'cloud_encrypt'} = "加密备份";
$TEXT{'cloud_encrypt_warning'} = "文件及其名称会在上传前于 NAS 上加密，服务商无法读取。没有此密码，任何人都无法读取备份，包括 EasyNAS。请把它记下来并妥善保管在 NAS 以外的地方。之后无法更改。";
$TEXT{'cloud_password'} = "加密密码（至少 8 个字符）";
$TEXT{'cloud_password_again'} = "再次输入密码";
$TEXT{'cloud_add'} = "添加备份";
$TEXT{'cloud_save'} = "保存";
$TEXT{'cloud_back'} = "返回";
$TEXT{'cloud_restore_help'} = "文件会恢复到原卷旁边的一个新卷中，名称为原卷名加上 -restored 和日期。NAS 上的任何内容都不会被覆盖。完成后，复制您需要的内容，然后在“卷”页面删除新卷。";
$TEXT{'cloud_restore_from'} = "恢复内容";
$TEXT{'cloud_latest'} = "最新备份";
$TEXT{'cloud_version_of'} = "%s 那次备份时被修改或删除的文件";
$TEXT{'cloud_versions_help'} = "旧版本只包含当时那次备份所替换或删除的文件，保持它们之前的样子。";
$TEXT{'cloud_restore_start'} = "恢复";
$TEXT{'cloud_log_backup'} = "上次备份";
$TEXT{'cloud_log_restore'} = "上次恢复";
$TEXT{'cloud_log_empty'} = "暂无内容。";
$TEXT{'cloud_result_ok'} = "完成";
$TEXT{'cloud_result_failed'} = "失败";
$TEXT{'cloud_result_running'} = "进行中";
$TEXT{'cloud_result_waiting'} = "等待中";
$TEXT{'cloud_result_stopped'} = "已停止";
$TEXT{'cloud_result_interrupted'} = "已中断";
$TEXT{'cloud_interrupted'} = "备份未完成就停止了，很可能是因为 NAS 重新启动。下一次备份会从中断处继续。";
$TEXT{'cloud_restore_interrupted'} = "恢复未完成就停止了，很可能是因为 NAS 重新启动。请删除恢复出的卷，然后重新恢复。";
$TEXT{'cloud_bad_provider'} = "请选择服务商。";
$TEXT{'cloud_bad_key'} = "客户端 ID 或密钥不正确。请从服务商处重新复制。";
$TEXT{'cloud_auth_failed'} = "无法连接该账户。";
$TEXT{'cloud_auth_wrong'} = "这不是您允许访问后浏览器停留的地址。请从地址栏复制完整地址，以 http://127.0.0.1 开头。";
$TEXT{'cloud_connected'} = "%s 已连接。现在可以向其添加备份。";
$TEXT{'cloud_bad_account'} = "请从列表中选择账户。";
$TEXT{'cloud_account_in_use'} = "有备份正在使用此账户。请先移除该备份。";
$TEXT{'cloud_account_del_failed'} = "无法移除该账户。";
$TEXT{'cloud_account_deleted'} = "已从 EasyNAS 移除该账户。";
$TEXT{'cloud_account_test_failed'} = "该账户没有响应。如果持续如此，请移除后重新连接。";
$TEXT{'cloud_account_ok'} = "%s 有响应：已用 %s，共 %s，可用 %s。";
$TEXT{'cloud_bad_volume'} = "请从列表中选择卷。";
$TEXT{'cloud_bad_schedule'} = "请检查备份时间、天数和限速。";
$TEXT{'cloud_password_rules'} = "加密密码必须为 8 到 128 个字符。";
$TEXT{'cloud_password_mismatch'} = "两次输入的密码不一致。";
$TEXT{'cloud_job_exists'} = "此卷已经备份到该账户。";
$TEXT{'cloud_job_add_failed'} = "无法添加备份。";
$TEXT{'cloud_job_added'} = "备份已添加。点击“立即备份”可马上生成第一份副本。";
$TEXT{'cloud_job_added_enc'} = "加密备份已添加。请妥善保管密码：没有它就无法读取备份。点击“立即备份”可马上生成第一份副本。";
$TEXT{'cloud_bad_job'} = "没有这个备份。";
$TEXT{'cloud_job_set_failed'} = "无法修改备份。";
$TEXT{'cloud_job_saved'} = "已保存。";
$TEXT{'cloud_deleted'} = "备份已移除。它在云端的副本会保留。";
$TEXT{'cloud_delete_failed'} = "无法移除备份。";
$TEXT{'cloud_started'} = "备份正在开始。首次备份可能需要数小时甚至数天，取决于数据量和网络连接。";
$TEXT{'cloud_run_failed'} = "无法启动备份。";
$TEXT{'cloud_stopped'} = "已停止。下次备份会从此处继续。";
$TEXT{'cloud_stop_failed'} = "无法停止。";
$TEXT{'cloud_bad_version'} = "请从列表中选择要恢复的内容。";
$TEXT{'cloud_restore_failed'} = "无法启动恢复。";
$TEXT{'cloud_restore_started'} = "恢复正在开始，目标为新卷 %s。";
$TEXT{'cloud_versions_failed'} = "无法列出旧版本；仍可恢复最新备份。";
