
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

$TEXT{'virtualization'} = "Wirtualizacja";
$TEXT{'lxc_name'} = "Nazwa";
$TEXT{'lxc_state'} = "Stan";
$TEXT{'lxc_ip'} = "IP";
$TEXT{'lxc_action'} = "Akcja";
$TEXT{'lxc_create'} = "Utwórz nowy system";
$TEXT{'lxc_start'} = "Uruchom";
$TEXT{'lxc_stop'} = "Zatrzymaj";
$TEXT{'lxc_terminal'} = "Terminal";
$TEXT{'lxc_none'} = "Brak kontenerów.";
$TEXT{'lxc_delete'} = "Usuń";
$TEXT{'lxc_delete_confirm'} = "Usunąć ten kontener i całą jego zawartość? Tej operacji nie można cofnąć.";
$TEXT{'lxc_deleted'} = "Kontener usunięty.";
$TEXT{'lxc_dismiss'} = "Odrzuć";
$TEXT{'lxc_autostart'} = "Uruchamiaj przy starcie";
$TEXT{'lxc_autostart_on'} = "Uruchamiaj przy starcie";
$TEXT{'lxc_autostart_off'} = "Nie uruchamiaj przy starcie";
$TEXT{'lxc_state_creating'} = "Tworzenie...";
$TEXT{'lxc_state_failed'} = "Tworzenie nie powiodło się (zobacz /var/log/easynas/lxc.log)";
$TEXT{'lxc_image'} = "Obraz";
$TEXT{'lxc_image_help'} = "Pobierany dla tego urządzenia z images.linuxcontainers.org";
$TEXT{'lxc_no_images'} = "Nie udało się pobrać listy obrazów z images.linuxcontainers.org. Czy urządzenie jest online?";
$TEXT{'lxc_network'} = "Sieć";
$TEXT{'lxc_network_nat'} = "Prywatna";
$TEXT{'lxc_network_nat_help'} = "adres w prywatnej sieci wewnątrz NAS (10.0.3.x). Kontener ma dostęp do internetu; inne urządzenia w sieci go nie widzą.";
$TEXT{'lxc_network_lan'} = "Twoja sieć";
$TEXT{'lxc_network_lan_help'} = "własny adres od routera, jak kolejny komputer w sieci. Inne urządzenia mają do niego dostęp; sam NAS nie.";
$TEXT{'lxc_create_button'} = "Utwórz";
$TEXT{'lxc_cancel'} = "Anuluj";
$TEXT{'lxc_save'} = "Zapisz";
$TEXT{'lxc_creating'} = "Pobieranie obrazu i tworzenie kontenera. To potrwa kilka minut; lista zaktualizuje się sama.";
$TEXT{'lxc_bad_name'} = "Nazwa składa się z liter, cyfr, '.', '_' i '-' i zaczyna się literą lub cyfrą.";
$TEXT{'lxc_exists'} = "Kontener o tej nazwie już istnieje.";
$TEXT{'lxc_bad_image'} = "Wybierz obraz z listy.";
$TEXT{'lxc_failed'} = "Nie udało się. Zobacz /var/log/easynas/lxc.log.";
$TEXT{'lxc_start_failed'} = "Kontener się nie uruchomił. Przyczyna jest w /var/log/easynas/lxc.log.";
$TEXT{'lxc_terminal_connecting'} = "Łączenie...";
$TEXT{'lxc_terminal_connected'} = "Połączono z";
$TEXT{'lxc_terminal_closed'} = "Sesja zakończona. Odśwież stronę, aby otworzyć nową.";
$TEXT{'lxc_terminal_noxterm'} = "Nie udało się załadować terminala z cdn.jsdelivr.net. Przeglądarka potrzebuje do tego dostępu do internetu.";
$TEXT{'lxc_storage'} = "Magazyn kontenerów";
$TEXT{'lxc_storage_help'} = "Kontenery są przechowywane na woluminie, więc przetrwają aktualizacje firmware, które czyszczą dysk systemowy. Istniejące kontenery zostaną skopiowane; najpierw zatrzymaj wszystkie.";
$TEXT{'lxc_volume_help'} = "Kontenery są przechowywane na woluminie (w folderze lxc), więc przetrwają aktualizacje firmware, które czyszczą dysk systemowy. Ten i każdy następny kontener trafi właśnie tam.";
$TEXT{'lxc_volume_set_help'} = "Wszystkie kontenery są na tym woluminie. Aby przenieść je na inny, użyj Zmień na stronie kontenerów.";
$TEXT{'lxc_no_vol_create'} = "Kontenery są przechowywane na woluminie, a żadnego jeszcze nie ma.";
$TEXT{'lxc_create_vol'} = "Najpierw utwórz wolumin";
$TEXT{'lxc_pick_on_create'} = "Kontenery są przechowywane na woluminie wybieranym przy tworzeniu pierwszego.";
$TEXT{'lxc_volume'} = "Wolumin";
$TEXT{'lxc_no_vol'} = "Brak woluminów. Najpierw utwórz wolumin.";
$TEXT{'lxc_bad_vol'} = "Wybierz wolumin.";
$TEXT{'lxc_storage_saved'} = "Zmieniono magazyn kontenerów.";
$TEXT{'lxc_storage_failed'} = "Nie zmieniono magazynu kontenerów. Najpierw zatrzymaj wszystkie kontenery; zobacz /var/log/easynas/lxc.log.";
$TEXT{'lxc_volume_unsafe'} = "Wolumin kontenerów musi należeć do root i nikt inny nie może na nim zapisywać. Na stronie Woluminy otwórz ustawienia woluminu i ustaw właściciela na root, a grupę i innych na tylko odczyt. Udziały na tym woluminie będą wtedy tylko do odczytu, więc najlepszy jest osobny wolumin tylko na kontenery.";
$TEXT{'lxc_internal_warning'} = "Kontenery są na dysku systemowym, który aktualizacja firmware czyści.";
$TEXT{'lxc_choose_volume'} = "Przenieś na wolumin";
$TEXT{'lxc_kept_on'} = "Kontenery są na";
$TEXT{'lxc_change'} = "Zmień";
