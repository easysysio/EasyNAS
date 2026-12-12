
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

$TEXT{'virtualization'} = "Virtualisierung";
$TEXT{'lxc_name'} = "Name";
$TEXT{'lxc_state'} = "Status";
$TEXT{'lxc_ip'} = "IP";
$TEXT{'lxc_action'} = "Aktion";
$TEXT{'lxc_create'} = "Neues System anlegen";
$TEXT{'lxc_start'} = "Starten";
$TEXT{'lxc_stop'} = "Stoppen";
$TEXT{'lxc_terminal'} = "Terminal";
$TEXT{'lxc_none'} = "Keine Container.";
$TEXT{'lxc_delete'} = "Löschen";
$TEXT{'lxc_delete_confirm'} = "Diesen Container mit seinem gesamten Inhalt löschen? Das kann nicht rückgängig gemacht werden.";
$TEXT{'lxc_deleted'} = "Container gelöscht.";
$TEXT{'lxc_dismiss'} = "Ausblenden";
$TEXT{'lxc_autostart'} = "Beim Systemstart starten";
$TEXT{'lxc_autostart_on'} = "Beim Systemstart starten";
$TEXT{'lxc_autostart_off'} = "Nicht beim Systemstart starten";
$TEXT{'lxc_state_creating'} = "Wird angelegt...";
$TEXT{'lxc_state_failed'} = "Das Anlegen ist fehlgeschlagen (siehe /var/log/easynas/lxc.log)";
$TEXT{'lxc_image'} = "Image";
$TEXT{'lxc_image_help'} = "Wird für dieses Gerät von images.linuxcontainers.org geladen";
$TEXT{'lxc_no_images'} = "Die Image-Liste konnte nicht von images.linuxcontainers.org geladen werden. Ist das Gerät online?";
$TEXT{'lxc_network'} = "Netzwerk";
$TEXT{'lxc_network_nat'} = "Privat";
$TEXT{'lxc_network_nat_help'} = "eine Adresse in einem privaten Netz innerhalb des NAS (10.0.3.x). Der Container erreicht das Internet; andere Geräte im Netzwerk erreichen ihn nicht.";
$TEXT{'lxc_network_lan'} = "Ihr Netzwerk";
$TEXT{'lxc_network_lan_help'} = "eigene Adresse von Ihrem Router, wie ein weiterer Computer im Netzwerk. Andere Geräte erreichen den Container; das NAS selbst nicht.";
$TEXT{'lxc_create_button'} = "Anlegen";
$TEXT{'lxc_cancel'} = "Abbrechen";
$TEXT{'lxc_save'} = "Speichern";
$TEXT{'lxc_creating'} = "Das Image wird geladen und der Container angelegt. Das dauert einige Minuten; die Liste aktualisiert sich selbst.";
$TEXT{'lxc_bad_name'} = "Ein Name besteht aus Buchstaben, Ziffern, '.', '_' und '-' und beginnt mit Buchstabe oder Ziffer.";
$TEXT{'lxc_exists'} = "Es gibt bereits einen Container mit diesem Namen.";
$TEXT{'lxc_bad_image'} = "Wählen Sie ein Image aus der Liste.";
$TEXT{'lxc_failed'} = "Das hat nicht funktioniert. Siehe /var/log/easynas/lxc.log.";
$TEXT{'lxc_start_failed'} = "Der Container ist nicht gestartet. Der Grund steht in /var/log/easynas/lxc.log.";
$TEXT{'lxc_terminal_connecting'} = "Verbinde...";
$TEXT{'lxc_terminal_connected'} = "Verbunden mit";
$TEXT{'lxc_terminal_closed'} = "Die Sitzung wurde beendet. Laden Sie die Seite neu, um eine neue zu öffnen.";
$TEXT{'lxc_terminal_noxterm'} = "Das Terminal konnte nicht von cdn.jsdelivr.net geladen werden. Dieser Browser braucht dafür Internetzugang.";
$TEXT{'lxc_storage'} = "Container-Speicher";
$TEXT{'lxc_storage_help'} = "Container liegen auf einem Volume und überstehen so Firmware-Updates, die die Systemplatte löschen. Vorhandene Container werden kopiert; stoppen Sie vorher alle.";
$TEXT{'lxc_volume_help'} = "Container liegen auf einem Volume (im Ordner lxc) und überstehen so Firmware-Updates, die die Systemplatte löschen. Dieser und alle weiteren Container kommen dorthin.";
$TEXT{'lxc_volume_set_help'} = "Alle Container liegen auf diesem Volume. Um alle auf ein anderes zu verschieben, nutzen Sie Ändern auf der Container-Seite.";
$TEXT{'lxc_no_vol_create'} = "Container liegen auf einem Volume, und es gibt noch keines.";
$TEXT{'lxc_create_vol'} = "Zuerst ein Volume anlegen";
$TEXT{'lxc_pick_on_create'} = "Container liegen auf einem Volume, das beim Anlegen des ersten gewählt wird.";
$TEXT{'lxc_volume'} = "Volume";
$TEXT{'lxc_no_vol'} = "Keine Volumes vorhanden. Legen Sie zuerst ein Volume an.";
$TEXT{'lxc_bad_vol'} = "Wählen Sie ein Volume.";
$TEXT{'lxc_storage_saved'} = "Container-Speicher geändert.";
$TEXT{'lxc_storage_failed'} = "Der Container-Speicher wurde nicht geändert. Stoppen Sie zuerst alle Container; siehe /var/log/easynas/lxc.log.";
$TEXT{'lxc_volume_unsafe'} = "Das Volume der Container muss root gehören, und niemand sonst darf darauf schreiben. Öffnen Sie auf der Seite Volumes die Einstellungen des Volumes und setzen Sie den Besitzer auf root sowie Gruppe und Andere auf nur Lesen. Freigaben auf diesem Volume sind dann schreibgeschützt; am besten ist ein eigenes Volume nur für Container.";
$TEXT{'lxc_internal_warning'} = "Die Container liegen auf der Systemplatte, die ein Firmware-Update löscht.";
$TEXT{'lxc_choose_volume'} = "Auf einem Volume ablegen";
$TEXT{'lxc_kept_on'} = "Container liegen auf";
$TEXT{'lxc_change'} = "Ändern";
