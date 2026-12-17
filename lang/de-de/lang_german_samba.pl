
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
$TEXT{'samba_workgroup'} = "Workgroup Name";
$TEXT{'samba_netbios'} = "NetBios Name";
$TEXT{'samba_not_null'} = "Samba settings can't be null";
$TEXT{'samba_name'} = "Share Name";
$TEXT{'samba_vol'} = "Volume-Name";
$TEXT{'samba_path'} = "Pfad";
$TEXT{'samba_on_off'} = "An / Aus";
$TEXT{'samba_settings'} = "Einstellungen";
$TEXT{'samba_delete'} = "Löschen";
$TEXT{'samba_shared_vol'} = "Freigegebene Volumes";
$TEXT{'samba_delete_share'} = "Freigabe löschen ?";
$TEXT{'samba_add_smb'} = "Freigabe erstellen";
$TEXT{'samba_share_name'} = "Freigabe";
$TEXT{'samba_readonly'} = "lesen";
$TEXT{'samba_allow_guest'} = "Gastzugriff erlauben";
$TEXT{'samba_browsable'} = "Sichtbar";
$TEXT{'samba_save'} = "Speichern";
$TEXT{'samba_reset'} = "Zurücksetzen";
$TEXT{'samba_not_installed'} = "Samba ist nicht installiert";
$TEXT{'samba_missing_name'} = "Name nicht eingetragen"; 
$TEXT{'samba_share_exists'} = "Freigabe breits vorhanden"; 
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

$TEXT{'samba_edit_smb'} = "Samba-Freigabe bearbeiten";
$TEXT{'samba_edit'} = "Bearbeiten";
$TEXT{'samba_share_edited'} = "Freigabe aktualisiert.";
$TEXT{'samba_recycle'} = "Papierkorb";
$TEXT{'samba_timemachine'} = "Time Machine (Mac-Backups)";
$TEXT{'samba_timemachine_help'} = "Macs können mit Time Machine auf diese Freigabe sichern. Verbinden Sie sich auf dem Mac einmal im Finder damit (Gehe zu, Mit Server verbinden, smb://<NAS-Name>/<Freigabe>) und wählen Sie sie dann in den Time-Machine-Einstellungen aus. Eine Größenbegrenzung des Volumes verhindert, dass die Backups den Datenträger füllen. Der Papierkorb ist bei einer solchen Freigabe aus.";
$TEXT{'samba_bad_name'} = "Ein Freigabename besteht aus Buchstaben, Ziffern, '.', '_' und '-'; wählen Sie ein Volume aus der Liste.";
$TEXT{'samba_share_added'} = "Freigabe hinzugefügt.";
$TEXT{'samba_share_failed'} = "Die Freigabe konnte nicht gespeichert werden.";
$TEXT{'samba_owner'} = "Besitzer";
$TEXT{'samba_owner_note'} = "Der Zugriff richtet sich nach der Besitzergruppe des Volumes: in den Volume-Einstellungen ändern und die Freigabe neu speichern.";
