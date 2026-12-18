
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
$TEXT{'iscsi_on_off'} = "EIN/AUS";
$TEXT{'iscsi_target'} = "iSCSI-Target-Name";
$TEXT{'iscsi_targets'} = "iSCSI-Targets";
$TEXT{'iscsi_size'} = "Plattengröße";
$TEXT{'iscsi_actions'} = "Aktionen";
$TEXT{'iscsi_vol'} = "Volume";
$TEXT{'iscsi_save'} = "Speichern";
$TEXT{'iscsi_reset'} = "Zurücksetzen";
$TEXT{'iscsi_failed_delete'} = "iSCSI-Target konnte nicht gelöscht werden";
$TEXT{'iscsi_failed_create_lun'} = "iSCSI-LUN konnte nicht angelegt werden";
$TEXT{'iscsi_service_off'} = "Der iSCSI-Dienst ist ausgeschaltet, daher wurde das Ziel nicht angelegt. Schalten Sie den Dienst ein und legen Sie das Ziel dann erneut an.";
$TEXT{'iscsi_volume_unsafe'} = "Das Volume %s muss root gehören, und niemand sonst darf darin schreiben, sonst könnte jemand seine Datenträgerdateien austauschen. Wählen Sie ein eigenes Volume für iSCSI, oder beheben Sie es, als root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_unsafe'} = "Das Dateisystem %s muss root gehören, und niemand sonst darf darin schreiben, sonst könnte jemand seine Datenträgerdateien austauschen. Zum Beheben, als root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_not_mounted'} = "Das Dateisystem %s ist nicht eingehängt.";
$TEXT{'iscsi_group_own'} = "Ein eigenes Volume (iscsi), angelegt auf";
$TEXT{'iscsi_group_vols'} = "Eines Ihrer Volumes";
$TEXT{'iscsi_bad_input'} = "Ungültige Target-Parameter.";
$TEXT{'iscsi_disk'} = "Speicherdatei";
$TEXT{'iscsi_delete'} = "Target löschen? Damit verbundene Computer werden getrennt.";
$TEXT{'iscsi_add'} = "Target hinzufügen";
$TEXT{'iscsi_disk_name'} = "Name der Plattendatei";
$TEXT{'iscsi_acl'} = "Erlaubte Initiator-IP (leer = alle)";
$TEXT{'iscsi_nocow'} = "Ohne Copy-on-Write (schneller für Festplatten virtueller Maschinen)";
$TEXT{'iscsi_nocow_help'} = "Btrfs schreibt Änderungen normalerweise an eine neue Stelle, was eine ständig überschriebene Festplattendatei verlangsamt. Ohne Copy-on-Write ist die Festplatte schneller, aber Btrfs prüft diese Datei nicht mehr auf Schäden, repariert sie nicht aus einer zweiten Kopie und komprimiert sie nicht. Snapshots des Volumes funktionieren weiterhin.";
