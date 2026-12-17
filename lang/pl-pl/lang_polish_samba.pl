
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
$TEXT{'samba_workgroup'} = "Nazwa Grupy Roboczej";
$TEXT{'samba_netbios'} = "Nazwa NetBios";
$TEXT{'samba_not_null'} = "Ustawienia Samby nie mogą być puste";
$TEXT{'samba_name'} = "Nazwa Udostęnienia";
$TEXT{'samba_vol'} = "Nazwa Woluminu";
$TEXT{'samba_path'} = "Ścieżka";
$TEXT{'samba_on_off'} = "WŁ / WYŁ";
$TEXT{'samba_settings'} = "Ustawienia";
$TEXT{'samba_delete'} = "Kasuj";
$TEXT{'samba_shared_vol'} = "Udostępnione Woluminy";
$TEXT{'samba_delete_share'} = "Kasuj Udostępnienie ?";
$TEXT{'samba_add_smb'} = "Dodaj udostępnienie Samba";
$TEXT{'samba_share_name'} = "Nazwa udziału";
$TEXT{'samba_readonly'} = "Tylko Odczyt";
$TEXT{'samba_allow_guest'} = "Zezwól dla Gościa ";
$TEXT{'samba_browsable'} = "Możliwość przeglądania";
$TEXT{'samba_recycle'} = "Kosz";
$TEXT{'samba_timemachine'} = "Time Machine (kopie zapasowe Mac)";
$TEXT{'samba_timemachine_help'} = "Komputery Mac mogą tworzyć kopie zapasowe w tym udziale za pomocą Time Machine. Na Macu połącz się z nim raz w Finderze (Idź, Połącz z serwerem, smb://<nazwa NAS>/<udział>), a następnie wybierz go w ustawieniach Time Machine. Limit rozmiaru woluminu nie pozwala kopiom zapełnić dysku. Kosz jest w takim udziale wyłączony.";
$TEXT{'samba_save'} = "Zapisz";
$TEXT{'samba_reset'} = "Resetuj";
$TEXT{'samba_not_installed'} = "Samba nie zainstalowana";
$TEXT{'samba_missing_name'} = "Nie wprowadzona nazwa udostępnienia"; 
$TEXT{'samba_share_exists'} = "Nazwa udostępnienia już istnieje"; 
$TEXT{'samba_help'} = "
Usługa SAMBA pozwala udostępniać woluminy dla  systemów z rodziny Windows.<br>
Usługa NMB pozwala udostępniać nazwę systemu komputerom z systemem Windows.<br><br>
WŁ / WYŁ: włącz lub wyłącz usługę<br>
SMB - włącz lub wyłącz usługę SAMBA<br>
NMB - włącz lub wyłącz usługę NMB<br><br>
Ustawienia:<br>
Nazwa Grupy Roboczej - nazwa sieci windows.<br>
Nazwa Netbios - Nazwa EasyNAS w sieci windows<br><br>
Udostępnione Woluminy:<br>
zobacz i kasuj woluminy udostępnione w usłudze SAMBA";

$TEXT{'samba_edit_smb'} = "Edytuj udział Samba";
$TEXT{'samba_edit'} = "Edytuj";
$TEXT{'samba_share_edited'} = "Zaktualizowano udział.";
$TEXT{'samba_bad_name'} = "Nazwa udziału składa się z liter, cyfr, '.', '_' i '-'; wybierz wolumin z listy.";
$TEXT{'samba_share_added'} = "Dodano udział.";
$TEXT{'samba_share_failed'} = "Nie udało się zapisać udziału.";
$TEXT{'samba_owner'} = "Właściciel";
$TEXT{'samba_owner_note'} = "Dostęp wynika z grupy właściciela woluminu: zmień ją w ustawieniach woluminu, a potem zapisz udział ponownie.";
