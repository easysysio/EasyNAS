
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
$TEXT{'mariadb_on_off'} = "EIN/AUS";
$TEXT{'mariadb_version'} = "Version";
$TEXT{'mariadb_port'} = "Port";
$TEXT{'mariadb_databases'} = "Datenbanken";
$TEXT{'mariadb_database'} = "Datenbank";
$TEXT{'mariadb_root_pw'} = "Root-Passwort";
$TEXT{'mariadb_new_db'} = "Name der neuen Datenbank";
$TEXT{'mariadb_create'} = "Anlegen";
$TEXT{'mariadb_no_db'} = "Noch keine Datenbanken.";
$TEXT{'mariadb_not_running'} = "Starten Sie den MariaDB-Dienst, um Datenbanken zu verwalten.";
$TEXT{'mariadb_delete_confirm'} = "Diese Datenbank löschen? Alle ihre Daten gehen verloren.";
$TEXT{'mariadb_db_created'} = "Datenbank angelegt.";
$TEXT{'mariadb_db_deleted'} = "Datenbank gelöscht.";
$TEXT{'mariadb_db_failed'} = "Die Datenbankoperation ist fehlgeschlagen.";
$TEXT{'mariadb_bad_dbname'} = "Ungültiger Datenbankname (A-Z a-z 0-9 _ , höchstens 64).";
$TEXT{'mariadb_root_pw_help'} = "Das MariaDB-Root-Passwort für Datenbankclients festlegen. Die lokale Verwaltung durch das Gerät funktioniert weiterhin.";
$TEXT{'mariadb_new_pw'} = "Neues Passwort";
$TEXT{'mariadb_confirm_pw'} = "Passwort bestätigen";
$TEXT{'mariadb_set_pw'} = "Passwort festlegen";
$TEXT{'mariadb_pw_changed'} = "Root-Passwort geändert.";
$TEXT{'mariadb_pw_failed'} = "Das Root-Passwort konnte nicht geändert werden.";
$TEXT{'mariadb_pw_empty'} = "Das Passwort darf nicht leer sein.";
$TEXT{'mariadb_pw_mismatch'} = "Die Passwörter stimmen nicht überein.";
$TEXT{'mariadb_pw_invalid'} = "Das Passwort enthält ungültige Zeichen.";
$TEXT{'mariadb_storage'} = "Speicher";
$TEXT{'mariadb_storage_help'} = "Die Datenbanken liegen auf einem Volume: einem eigenen, mariadb, das EasyNAS auf dem gewählten Dateisystem anlegt, oder einem Ihrer Volumes. Wählen Sie einen anderen Ort, werden sie dorthin verschoben. Ein eigenes Volume wird ohne Copy-on-Write angelegt, wie openSUSE es für seine eigenen Datenbanken tut: So bleiben die Datenbankdateien schnell.";
$TEXT{'mariadb_current_storage'} = "Aktueller Speicherort";
$TEXT{'mariadb_not_chosen'} = "Noch nicht gewählt";
$TEXT{'mariadb_pick_volume'} = "Wählen Sie im Reiter Speicher ein Dateisystem für die Datenbanken. MariaDB startet, sobald es eines hat.";
$TEXT{'mariadb_on_system_disk'} = "Die Datenbanken liegen auf dem Systemdatenträger, den ein Firmware-Update löscht. Wählen Sie im Reiter Speicher ein Dateisystem für sie.";
$TEXT{'mariadb_save'} = "Speichern";
$TEXT{'mariadb_storage_confirm'} = "Datenbank jetzt verschieben? Der Dienst wird neu gestartet.";
$TEXT{'mariadb_storage_saved'} = "Die Datenbanken liegen auf %s.";
$TEXT{'mariadb_storage_failed'} = "Die Datenbanken konnten nicht verschoben werden. Der Grund steht im Systemprotokoll (journalctl -u easynas).";
$TEXT{'mariadb_bad_vol'} = "Bitte wählen Sie ein Dateisystem oder ein Volume.";
$TEXT{'mariadb_fs_not_mounted'} = "Das Dateisystem %s ist nicht eingehängt.";
$TEXT{'mariadb_fs_not_root'} = "Das Dateisystem %s muss root gehören, und niemand sonst darf darin schreiben, sonst könnte jemand das Volume der Datenbanken austauschen. Zum Beheben, als root: chown root:root %s; chmod 755 %s";
$TEXT{'mariadb_move'} = "Dorthin verschieben";
$TEXT{'mariadb_filesystems_page'} = "Dateisystem";
$TEXT{'mariadb_no_fs'} = "Es gibt noch kein Dateisystem für sie. Legen Sie zuerst eines an:";
$TEXT{'mariadb_location'} = "Ablegen auf";
$TEXT{'mariadb_group_own'} = "Ein eigenes Volume, angelegt auf";
$TEXT{'mariadb_group_vols'} = "Eines Ihrer Volumes";
$TEXT{'mariadb_nowhere'} = "Es gibt noch keinen anderen Ort für sie. Legen Sie zuerst ein weiteres Volume oder Dateisystem an:";
$TEXT{'mariadb_volumes_page'} = "Volumes";
$TEXT{'mariadb_vol_not_root'} = "Das Volume %s muss root gehören, und niemand sonst darf darin schreiben, sonst könnte jemand das Verzeichnis der Datenbanken austauschen. Zum Beheben, als root: chown root:root %s; chmod 755 %s";
