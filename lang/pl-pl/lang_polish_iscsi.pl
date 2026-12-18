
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
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2021
#
# Homepage    : https://www.easynas.org
#
#########################################################################

#### iSCSI ####
$TEXT{'iscsi'} = "iSCSI";
$TEXT{'iscsi_on_off'} = "WŁ/WYŁ";
$TEXT{'iscsi_settings'} = "Ustawienia";
$TEXT{'iscsi_tid'} = "Docelowe ID";
$TEXT{'iscsi_target'} = "iSCSI Docelowa Nazwa";
$TEXT{'iscsi_name'} = "iSCSI Nazwa dysku";
$TEXT{'iscsi_state'} = "Stan";
$TEXT{'iscsi_targets'} = "Docelowe iSCSI";
$TEXT{'iscsi_disks'} = "iSCSI Diski";
$TEXT{'iscsi_size'} = "Rozmiar Dysku";
$TEXT{'iscsi_init'} = "iSCSI Inicjator IP";
$TEXT{'iscsi_vol_name'} = "Nazwa Woluminu";
$TEXT{'iscsi_path'} = "Ścieżka";
$TEXT{'iscsi_actions'}= "Akcja";
$TEXT{'iscsi_add_disk'} = "Dodaj iSCSI Dysk";
$TEXT{'iscsi_delete?'} = "Kasuj Docelowe iSCSI ?";
$TEXT{'iscsi_vol'} = "Wolumin";
$TEXT{'iscsi_save'} = "Zapisz";
$TEXT{'iscsi_reset'} = "Resetuj";
$TEXT{'iscsi_failed_delete'} = "Błąd kasowania docelowego iSCSI";
$TEXT{'iscsi_failed_create_disk'} = "iSCSI tworzenie dysku nieudane";
$TEXT{'iscsi_failed_create_lun'} = "iSCSI tworzenie LUN nieudane ";
$TEXT{'iscsi_service_off'} = "Usługa iSCSI jest wyłączona, więc cel nie został dodany. Włącz usługę, a następnie dodaj cel ponownie.";
$TEXT{'iscsi_created'} = "iSCSI dysk utworzony";
$TEXT{'iscsi_failed_save'} = "Błąd zapisu konfiguracji iSCSI";
$TEXT{'iscsi_saved'} = "iSCSI konfiguracja zapisana";
$TEXT{'iscsi_lun'} = "LUN";
$TEXT{'iscsi_online'} = "Online";
$TEXT{'iscsi_started'} = "usługa iSCSI uruchomiona";
$TEXT{'iscsi_stopped'} = "usługa iSCSI zatrzymana";
$TEXT{'iscsi_not_installed'} = "iSCSI nie zainstalowane";
$TEXT{'iscsi_deleted'} = "iSCSI udostępnienie skasowane";

$TEXT{'iscsi_volume_unsafe'} = "Wolumin %s musi należeć do roota i nikt inny nie może w nim zapisywać, inaczej ktoś mógłby podmienić jego pliki dysków. Wybierz własny wolumin dla iSCSI albo napraw to, jako root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_unsafe'} = "System plików %s musi należeć do roota i nikt inny nie może w nim zapisywać, inaczej ktoś mógłby podmienić jego pliki dysków. Aby to naprawić, jako root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_not_mounted'} = "System plików %s nie jest zamontowany.";
$TEXT{'iscsi_group_own'} = "Własny wolumin (iscsi), utworzony w";
$TEXT{'iscsi_group_vols'} = "Jeden z Twoich woluminów";
$TEXT{'iscsi_bad_input'} = "Nieprawidłowe parametry celu.";
$TEXT{'iscsi_disk'} = "Plik magazynu";
$TEXT{'iscsi_delete'} = "Usunąć cel? Podłączone do niego komputery zostaną rozłączone.";
$TEXT{'iscsi_add'} = "Dodaj cel";
$TEXT{'iscsi_disk_name'} = "Nazwa pliku dysku";
$TEXT{'iscsi_acl'} = "Dozwolony adres IP inicjatora (puste = wszystkie)";
$TEXT{'iscsi_nocow'} = "Bez kopiowania przy zapisie (szybsze dla dysków maszyn wirtualnych)";
$TEXT{'iscsi_nocow_help'} = "Btrfs zwykle zapisuje zmiany w nowym miejscu, co spowalnia plik dysku, który jest ciągle nadpisywany. Bez tego dysk jest szybszy, ale Btrfs nie sprawdza już tego pliku pod kątem uszkodzeń, nie naprawia go z drugiej kopii i go nie kompresuje. Migawki woluminu nadal działają.";
