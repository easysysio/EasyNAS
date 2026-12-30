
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
$TEXT{'home_cloud_none'} = "Not set up";
$TEXT{'home_cloud_none_sub'} = "No folder is backed up to the cloud.";
$TEXT{'home_cloud_ok'} = "Up to date";
$TEXT{'home_cloud_running'} = "Backing up";
$TEXT{'home_cloud_failed'} = "Failed";
$TEXT{'home_cloud_never'} = "Not run yet";
$TEXT{'home_cloud_yesterday'} = "yesterday %s";
$TEXT{'home_cloud_today'} = "today %s";
$TEXT{'home_cloud_tomorrow'} = "tomorrow %s";
$TEXT{'home_cloud_last'} = "Last: %s.";
$TEXT{'home_cloud_next'} = "Next: %s.";
$TEXT{'cloudbackup'} = "Cloud Backup";
$TEXT{'about_cloudbackup_long'} = "Back up shared folders to Google Drive, Box or Dropbox. The cloud copy follows the NAS, one way: files changed or deleted on the NAS are kept in the cloud, in dated versions, for the days you choose. Nothing in the cloud ever changes the NAS, except a restore you start.";
$TEXT{'cloud_accounts'} = "Cloud accounts";
$TEXT{'cloud_account'} = "Account";
$TEXT{'cloud_connected_on'} = "Connected";
$TEXT{'cloud_own_key'} = "own app key";
$TEXT{'cloud_test'} = "Test";
$TEXT{'cloud_remove'} = "Remove";
$TEXT{'cloud_account_delete_q'} = "Remove this account from EasyNAS? Its backups in the cloud stay. To withdraw access completely, also remove EasyNAS in the account settings of the provider.";
$TEXT{'cloud_no_accounts'} = "No cloud account is connected yet. Connect one to back up to it:";
$TEXT{'cloud_connect'} = "Connect %s";
$TEXT{'cloud_advanced'} = "Advanced: connect with your own app key";
$TEXT{'cloud_own_key_help'} = "Use this if the provider refuses the sign-in (for example, Google says the app has reached its sign-in limit), or if you prefer your own key. Create a Desktop app client with the provider (for Google: Google Cloud console, Google Drive API) and enter its ID and secret.";
$TEXT{'cloud_provider'} = "Provider";
$TEXT{'cloud_client_id'} = "Client ID";
$TEXT{'cloud_client_secret'} = "Client secret";
$TEXT{'cloud_connect_own'} = "Connect with this key";
$TEXT{'cloud_auth_title'} = "Connecting %s";
$TEXT{'cloud_auth_step1'} = "Open the sign-in page, sign in, and allow EasyNAS access.";
$TEXT{'cloud_auth_open'} = "Open the sign-in page";
$TEXT{'cloud_auth_step2'} = "Your browser then shows an error page, because it tries to open 127.0.0.1 (your own computer). That is expected.";
$TEXT{'cloud_auth_step3'} = "Copy the whole address from the address bar of that page and paste it here:";
$TEXT{'cloud_auth_finish'} = "Finish connecting";
$TEXT{'cloud_auth_time'} = "The sign-in waits for 15 minutes.";
$TEXT{'cloud_cancel'} = "Cancel";
$TEXT{'cloud_auth_ended'} = "The sign-in ended before it was finished. Connect the account again.";
$TEXT{'cloud_close'} = "Close";
$TEXT{'cloud_backups'} = "Backups";
$TEXT{'cloud_volume'} = "Folder";
$TEXT{'cloud_schedule'} = "When";
$TEXT{'cloud_last'} = "Last backup";
$TEXT{'cloud_next'} = "Next";
$TEXT{'cloud_encrypted'} = "Encrypted";
$TEXT{'cloud_keep_days'} = "older versions kept %d days";
$TEXT{'cloud_keep_forever'} = "older versions kept for ever";
$TEXT{'cloud_never'} = "not yet";
$TEXT{'cloud_restore_into'} = "Restore into";
$TEXT{'cloud_run'} = "Back up now";
$TEXT{'cloud_stop'} = "Stop";
$TEXT{'cloud_edit'} = "Change";
$TEXT{'cloud_restore'} = "Restore";
$TEXT{'cloud_log'} = "Log";
$TEXT{'cloud_delete_q'} = "Remove this backup? Its copy in the cloud stays; delete it there if you no longer want it.";
$TEXT{'cloud_no_backups'} = "There are no backups yet.";
$TEXT{'cloud_no_volumes'} = "There is no shared folder to back up yet. Create one first:";
$TEXT{'cloud_volumes_page'} = "Shared folders";
$TEXT{'cloud_new_backup'} = "New backup";
$TEXT{'cloud_to_account'} = "To the account";
$TEXT{'cloud_sched_daily'} = "Every day";
$TEXT{'cloud_sched_weekly'} = "Every week";
$TEXT{'cloud_sched_manual'} = "Only when I ask";
$TEXT{'cloud_daily_at'} = "Every day at %s";
$TEXT{'cloud_weekly_at'} = "Every %s at %s";
$TEXT{'cloud_when_asked'} = "When asked";
$TEXT{'cloud_day'} = "Day";
$TEXT{'cloud_hour'} = "Time";
$TEXT{'cloud_day_help'} = "The day counts only for a weekly backup. A backup missed while the NAS was off runs when it is back.";
$TEXT{'cloud_day_0'} = "Sunday";
$TEXT{'cloud_day_1'} = "Monday";
$TEXT{'cloud_day_2'} = "Tuesday";
$TEXT{'cloud_day_3'} = "Wednesday";
$TEXT{'cloud_day_4'} = "Thursday";
$TEXT{'cloud_day_5'} = "Friday";
$TEXT{'cloud_day_6'} = "Saturday";
$TEXT{'cloud_keep'} = "Keep older versions for (days)";
$TEXT{'cloud_keep_help'} = "Files changed or deleted on the NAS are kept in the cloud for this many days. 0 keeps them for ever (they use space in the account).";
$TEXT{'cloud_bwlimit'} = "Upload limit (Mbit/s)";
$TEXT{'cloud_bwlimit_help'} = "0 means no limit. A limit leaves room on your internet connection for everything else.";
$TEXT{'cloud_encrypt'} = "Encrypt the backup";
$TEXT{'cloud_encrypt_warning'} = "Files and their names are encrypted on the NAS before they are uploaded, so the provider cannot read them. Without this password the backup cannot be read by anyone, EasyNAS included. Write it down and keep it somewhere safe, away from the NAS. It cannot be changed later.";
$TEXT{'cloud_password'} = "Encryption password (8 characters or more)";
$TEXT{'cloud_password_again'} = "The same password again";
$TEXT{'cloud_add'} = "Add the backup";
$TEXT{'cloud_save'} = "Save";
$TEXT{'cloud_back'} = "Back";
$TEXT{'cloud_restore_help'} = "The files come back into a new folder next to the original one, named after it with -restored and the date. Nothing on the NAS is overwritten. When it is done, copy what you need, then delete the new folder on the Shared folders page.";
$TEXT{'cloud_restore_from'} = "What to restore";
$TEXT{'cloud_latest'} = "The latest backup";
$TEXT{'cloud_version_of'} = "Files changed or deleted at the backup of %s";
$TEXT{'cloud_versions_help'} = "An older version holds only the files that a backup at that time replaced or removed, as they were before it.";
$TEXT{'cloud_restore_start'} = "Restore";
$TEXT{'cloud_log_backup'} = "Last backup";
$TEXT{'cloud_log_restore'} = "Last restore";
$TEXT{'cloud_log_empty'} = "Nothing yet.";
$TEXT{'cloud_result_ok'} = "Done";
$TEXT{'cloud_result_failed'} = "Failed";
$TEXT{'cloud_result_running'} = "Running";
$TEXT{'cloud_result_waiting'} = "Waiting";
$TEXT{'cloud_result_stopped'} = "Stopped";
$TEXT{'cloud_result_interrupted'} = "Interrupted";
$TEXT{'cloud_interrupted'} = "It stopped before it was done, most likely because the NAS restarted. The next backup continues where it stopped.";
$TEXT{'cloud_restore_interrupted'} = "It stopped before it was done, most likely because the NAS restarted. Delete the restored folder and restore again.";
$TEXT{'cloud_bad_provider'} = "Pick a provider.";
$TEXT{'cloud_bad_key'} = "The client ID or secret is not right. Copy them again from the provider.";
$TEXT{'cloud_auth_failed'} = "The account could not be connected.";
$TEXT{'cloud_auth_wrong'} = "That is not the address your browser ended at after you allowed access. Copy the whole address from the address bar, starting with http://127.0.0.1.";
$TEXT{'cloud_connected'} = "%s is connected. You can now add a backup to it.";
$TEXT{'cloud_bad_account'} = "Pick an account from the list.";
$TEXT{'cloud_account_in_use'} = "A backup uses this account. Remove the backup first.";
$TEXT{'cloud_account_del_failed'} = "The account could not be removed.";
$TEXT{'cloud_account_deleted'} = "The account is removed from EasyNAS.";
$TEXT{'cloud_account_test_failed'} = "The account does not answer. If it keeps failing, remove it and connect it again.";
$TEXT{'cloud_account_ok'} = "%s answers: %s used of %s, %s free.";
$TEXT{'cloud_bad_volume'} = "Pick a folder from the list.";
$TEXT{'cloud_bad_schedule'} = "Check when the backup runs, the days and the limit.";
$TEXT{'cloud_password_rules'} = "The encryption password must have 8 to 128 characters.";
$TEXT{'cloud_password_mismatch'} = "The two passwords are not the same.";
$TEXT{'cloud_job_exists'} = "This folder is backed up to this account already.";
$TEXT{'cloud_job_add_failed'} = "The backup could not be added.";
$TEXT{'cloud_job_added'} = "The backup is added. Click Back up now to make the first copy right away.";
$TEXT{'cloud_job_found'} = "The backup is added. The account already has an earlier backup of this folder, and the next one would replace it with what the folder holds now. So it runs only when you ask: restore what you need first, then choose its schedule with Edit.";
$TEXT{'cloud_job_added_enc'} = "The encrypted backup is added. Keep the password safe: without it the backup cannot be read. Click Back up now to make the first copy right away.";
$TEXT{'cloud_bad_job'} = "There is no such backup.";
$TEXT{'cloud_job_set_failed'} = "The backup could not be changed.";
$TEXT{'cloud_job_saved'} = "Saved.";
$TEXT{'cloud_deleted'} = "The backup is removed. Its copy in the cloud stays.";
$TEXT{'cloud_delete_failed'} = "The backup could not be removed.";
$TEXT{'cloud_started'} = "The backup is starting. A first backup can take hours or days, depending on how much there is and on the connection.";
$TEXT{'cloud_run_failed'} = "The backup could not be started.";
$TEXT{'cloud_stopped'} = "Stopped. The next backup continues where this one stopped.";
$TEXT{'cloud_stop_failed'} = "It could not be stopped.";
$TEXT{'cloud_bad_version'} = "Pick what to restore from the list.";
$TEXT{'cloud_restore_failed'} = "The restore could not be started.";
$TEXT{'cloud_restore_started'} = "The restore is starting, into the new folder %s.";
$TEXT{'cloud_versions_failed'} = "The older versions could not be listed; you can still restore the latest backup.";
