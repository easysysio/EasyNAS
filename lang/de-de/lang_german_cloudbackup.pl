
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
$TEXT{'cloudbackup'} = "Cloud-Sicherung";
$TEXT{'about_cloudbackup_long'} = "Volumes in Google Drive, Box oder Dropbox sichern. Die Kopie in der Cloud folgt dem NAS, nur in eine Richtung: Auf dem NAS geänderte oder gelöschte Dateien bleiben in der Cloud in datierten Versionen erhalten, so viele Tage wie gewählt. Nichts in der Cloud ändert je das NAS, außer einer Wiederherstellung, die Sie starten.";
$TEXT{'cloud_accounts'} = "Cloud-Konten";
$TEXT{'cloud_account'} = "Konto";
$TEXT{'cloud_connected_on'} = "Verbunden";
$TEXT{'cloud_own_key'} = "eigener App-Schlüssel";
$TEXT{'cloud_test'} = "Testen";
$TEXT{'cloud_remove'} = "Entfernen";
$TEXT{'cloud_account_delete_q'} = "Dieses Konto aus EasyNAS entfernen? Seine Sicherungen in der Cloud bleiben. Um den Zugriff ganz zu entziehen, entfernen Sie EasyNAS auch in den Kontoeinstellungen des Anbieters.";
$TEXT{'cloud_no_accounts'} = "Noch ist kein Cloud-Konto verbunden. Verbinden Sie eines, um dorthin zu sichern:";
$TEXT{'cloud_connect'} = "%s verbinden";
$TEXT{'cloud_advanced'} = "Erweitert: mit eigenem App-Schlüssel verbinden";
$TEXT{'cloud_own_key_help'} = "Nutzen Sie dies, wenn der Anbieter die Anmeldung ablehnt (etwa wenn Google meldet, die App habe ihr Anmeldelimit erreicht) oder wenn Sie einen eigenen Schlüssel bevorzugen. Legen Sie beim Anbieter einen Client vom Typ Desktop-App an (bei Google: Google Cloud Console, Google Drive API) und geben Sie dessen ID und Geheimnis ein.";
$TEXT{'cloud_provider'} = "Anbieter";
$TEXT{'cloud_client_id'} = "Client-ID";
$TEXT{'cloud_client_secret'} = "Client-Geheimnis";
$TEXT{'cloud_connect_own'} = "Mit diesem Schlüssel verbinden";
$TEXT{'cloud_auth_title'} = "%s wird verbunden";
$TEXT{'cloud_auth_step1'} = "Öffnen Sie die Anmeldeseite, melden Sie sich an und erlauben Sie EasyNAS den Zugriff.";
$TEXT{'cloud_auth_open'} = "Anmeldeseite öffnen";
$TEXT{'cloud_auth_step2'} = "Der Browser zeigt danach eine Fehlerseite, weil er 127.0.0.1 öffnen will (Ihren eigenen Computer). Das ist so gewollt.";
$TEXT{'cloud_auth_step3'} = "Kopieren Sie die ganze Adresse aus der Adressleiste dieser Seite und fügen Sie sie hier ein:";
$TEXT{'cloud_auth_finish'} = "Verbindung abschließen";
$TEXT{'cloud_auth_time'} = "Die Anmeldung wartet 15 Minuten.";
$TEXT{'cloud_cancel'} = "Abbrechen";
$TEXT{'cloud_auth_ended'} = "Die Anmeldung endete, bevor sie abgeschlossen war. Verbinden Sie das Konto erneut.";
$TEXT{'cloud_close'} = "Schließen";
$TEXT{'cloud_backups'} = "Sicherungen";
$TEXT{'cloud_volume'} = "Volume";
$TEXT{'cloud_schedule'} = "Wann";
$TEXT{'cloud_last'} = "Letzte Sicherung";
$TEXT{'cloud_next'} = "Nächste";
$TEXT{'cloud_encrypted'} = "Verschlüsselt";
$TEXT{'cloud_keep_days'} = "ältere Versionen %d Tage aufbewahrt";
$TEXT{'cloud_keep_forever'} = "ältere Versionen für immer aufbewahrt";
$TEXT{'cloud_never'} = "noch nicht";
$TEXT{'cloud_restore_into'} = "Wiederherstellung in";
$TEXT{'cloud_run'} = "Jetzt sichern";
$TEXT{'cloud_stop'} = "Anhalten";
$TEXT{'cloud_edit'} = "Ändern";
$TEXT{'cloud_restore'} = "Wiederherstellen";
$TEXT{'cloud_log'} = "Protokoll";
$TEXT{'cloud_delete_q'} = "Diese Sicherung entfernen? Ihre Kopie in der Cloud bleibt; löschen Sie sie dort, wenn Sie sie nicht mehr brauchen.";
$TEXT{'cloud_no_backups'} = "Es gibt noch keine Sicherungen.";
$TEXT{'cloud_no_volumes'} = "Es gibt noch kein Volume zum Sichern. Legen Sie zuerst eines an:";
$TEXT{'cloud_volumes_page'} = "Volumes";
$TEXT{'cloud_new_backup'} = "Neue Sicherung";
$TEXT{'cloud_to_account'} = "In das Konto";
$TEXT{'cloud_sched_daily'} = "Jeden Tag";
$TEXT{'cloud_sched_weekly'} = "Jede Woche";
$TEXT{'cloud_sched_manual'} = "Nur auf Anforderung";
$TEXT{'cloud_daily_at'} = "Jeden Tag um %s";
$TEXT{'cloud_weekly_at'} = "Jeden %s um %s";
$TEXT{'cloud_when_asked'} = "Auf Anforderung";
$TEXT{'cloud_day'} = "Tag";
$TEXT{'cloud_hour'} = "Uhrzeit";
$TEXT{'cloud_day_help'} = "Der Tag gilt nur für eine wöchentliche Sicherung. Eine Sicherung, die ausfiel, weil das NAS aus war, läuft, sobald es wieder an ist.";
$TEXT{'cloud_day_0'} = "Sonntag";
$TEXT{'cloud_day_1'} = "Montag";
$TEXT{'cloud_day_2'} = "Dienstag";
$TEXT{'cloud_day_3'} = "Mittwoch";
$TEXT{'cloud_day_4'} = "Donnerstag";
$TEXT{'cloud_day_5'} = "Freitag";
$TEXT{'cloud_day_6'} = "Samstag";
$TEXT{'cloud_keep'} = "Ältere Versionen aufbewahren (Tage)";
$TEXT{'cloud_keep_help'} = "Auf dem NAS geänderte oder gelöschte Dateien bleiben so viele Tage in der Cloud. 0 bewahrt sie für immer auf (sie belegen Platz im Konto).";
$TEXT{'cloud_bwlimit'} = "Upload-Grenze (Mbit/s)";
$TEXT{'cloud_bwlimit_help'} = "0 bedeutet keine Grenze. Eine Grenze lässt auf Ihrer Internetverbindung Platz für alles andere.";
$TEXT{'cloud_encrypt'} = "Sicherung verschlüsseln";
$TEXT{'cloud_encrypt_warning'} = "Dateien und ihre Namen werden auf dem NAS verschlüsselt, bevor sie hochgeladen werden, sodass der Anbieter sie nicht lesen kann. Ohne dieses Passwort kann niemand die Sicherung lesen, auch EasyNAS nicht. Schreiben Sie es auf und bewahren Sie es sicher auf, nicht beim NAS. Es lässt sich später nicht ändern.";
$TEXT{'cloud_password'} = "Verschlüsselungspasswort (mindestens 8 Zeichen)";
$TEXT{'cloud_password_again'} = "Dasselbe Passwort noch einmal";
$TEXT{'cloud_add'} = "Sicherung hinzufügen";
$TEXT{'cloud_save'} = "Speichern";
$TEXT{'cloud_back'} = "Zurück";
$TEXT{'cloud_restore_help'} = "Die Dateien kommen in ein neues Volume neben dem ursprünglichen, benannt nach ihm mit -restored und dem Datum. Auf dem NAS wird nichts überschrieben. Danach kopieren Sie, was Sie brauchen, und löschen das neue Volume auf der Seite Volumes.";
$TEXT{'cloud_restore_from'} = "Was wiederhergestellt wird";
$TEXT{'cloud_latest'} = "Die letzte Sicherung";
$TEXT{'cloud_version_of'} = "Bei der Sicherung vom %s geänderte oder gelöschte Dateien";
$TEXT{'cloud_versions_help'} = "Eine ältere Version enthält nur die Dateien, die eine Sicherung zu diesem Zeitpunkt ersetzt oder entfernt hat, so wie sie davor waren.";
$TEXT{'cloud_restore_start'} = "Wiederherstellen";
$TEXT{'cloud_log_backup'} = "Letzte Sicherung";
$TEXT{'cloud_log_restore'} = "Letzte Wiederherstellung";
$TEXT{'cloud_log_empty'} = "Noch nichts.";
$TEXT{'cloud_result_ok'} = "Fertig";
$TEXT{'cloud_result_failed'} = "Fehlgeschlagen";
$TEXT{'cloud_result_running'} = "Läuft";
$TEXT{'cloud_result_waiting'} = "Wartet";
$TEXT{'cloud_result_stopped'} = "Angehalten";
$TEXT{'cloud_result_interrupted'} = "Unterbrochen";
$TEXT{'cloud_interrupted'} = "Die Sicherung wurde vorzeitig beendet, wahrscheinlich weil das NAS neu gestartet wurde. Die nächste Sicherung macht dort weiter, wo diese aufgehört hat.";
$TEXT{'cloud_restore_interrupted'} = "Die Wiederherstellung wurde vorzeitig beendet, wahrscheinlich weil das NAS neu gestartet wurde. Löschen Sie das wiederhergestellte Volume und stellen Sie erneut wieder her.";
$TEXT{'cloud_bad_provider'} = "Wählen Sie einen Anbieter.";
$TEXT{'cloud_bad_key'} = "Client-ID oder Geheimnis stimmen nicht. Kopieren Sie sie erneut beim Anbieter.";
$TEXT{'cloud_auth_failed'} = "Das Konto konnte nicht verbunden werden.";
$TEXT{'cloud_auth_wrong'} = "Das ist nicht die Adresse, bei der Ihr Browser nach dem Erlauben des Zugriffs ankam. Kopieren Sie die ganze Adresse aus der Adressleiste, beginnend mit http://127.0.0.1.";
$TEXT{'cloud_connected'} = "%s ist verbunden. Sie können jetzt eine Sicherung dorthin hinzufügen.";
$TEXT{'cloud_bad_account'} = "Wählen Sie ein Konto aus der Liste.";
$TEXT{'cloud_account_in_use'} = "Eine Sicherung nutzt dieses Konto. Entfernen Sie zuerst die Sicherung.";
$TEXT{'cloud_account_del_failed'} = "Das Konto konnte nicht entfernt werden.";
$TEXT{'cloud_account_deleted'} = "Das Konto ist aus EasyNAS entfernt.";
$TEXT{'cloud_account_test_failed'} = "Das Konto antwortet nicht. Wenn das so bleibt, entfernen Sie es und verbinden Sie es erneut.";
$TEXT{'cloud_account_ok'} = "%s antwortet: %s von %s belegt, %s frei.";
$TEXT{'cloud_bad_volume'} = "Wählen Sie ein Volume aus der Liste.";
$TEXT{'cloud_bad_schedule'} = "Prüfen Sie, wann die Sicherung läuft, die Tage und die Grenze.";
$TEXT{'cloud_password_rules'} = "Das Verschlüsselungspasswort muss 8 bis 128 Zeichen haben.";
$TEXT{'cloud_password_mismatch'} = "Die beiden Passwörter stimmen nicht überein.";
$TEXT{'cloud_job_exists'} = "Dieses Volume wird bereits in dieses Konto gesichert.";
$TEXT{'cloud_job_add_failed'} = "Die Sicherung konnte nicht hinzugefügt werden.";
$TEXT{'cloud_job_added'} = "Die Sicherung ist hinzugefügt. Klicken Sie auf Jetzt sichern, um die erste Kopie sofort anzulegen.";
$TEXT{'cloud_job_added_enc'} = "Die verschlüsselte Sicherung ist hinzugefügt. Bewahren Sie das Passwort gut auf: Ohne es kann die Sicherung nicht gelesen werden. Klicken Sie auf Jetzt sichern, um die erste Kopie sofort anzulegen.";
$TEXT{'cloud_bad_job'} = "Diese Sicherung gibt es nicht.";
$TEXT{'cloud_job_set_failed'} = "Die Sicherung konnte nicht geändert werden.";
$TEXT{'cloud_job_saved'} = "Gespeichert.";
$TEXT{'cloud_deleted'} = "Die Sicherung ist entfernt. Ihre Kopie in der Cloud bleibt.";
$TEXT{'cloud_delete_failed'} = "Die Sicherung konnte nicht entfernt werden.";
$TEXT{'cloud_started'} = "Die Sicherung startet. Eine erste Sicherung kann Stunden oder Tage dauern, je nach Datenmenge und Verbindung.";
$TEXT{'cloud_run_failed'} = "Die Sicherung konnte nicht gestartet werden.";
$TEXT{'cloud_stopped'} = "Angehalten. Die nächste Sicherung macht dort weiter, wo diese aufhörte.";
$TEXT{'cloud_stop_failed'} = "Sie konnte nicht angehalten werden.";
$TEXT{'cloud_bad_version'} = "Wählen Sie aus der Liste, was wiederhergestellt wird.";
$TEXT{'cloud_restore_failed'} = "Die Wiederherstellung konnte nicht gestartet werden.";
$TEXT{'cloud_restore_started'} = "Die Wiederherstellung startet, in das neue Volume %s.";
$TEXT{'cloud_versions_failed'} = "Die älteren Versionen konnten nicht aufgelistet werden; die letzte Sicherung lässt sich trotzdem wiederherstellen.";
