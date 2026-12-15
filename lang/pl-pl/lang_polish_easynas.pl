
# lang_polish_easynas.pl
# Version 1.2.0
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
# This file is part of EasyNAS (c) created by Yariv Hakim 2012-2022
#
# Homepage    : https://easynas.org
#
#########################################################################


$TEXT{'easynas'} = "EasyNAS";
$TEXT{'yariv'} = "Yariv Hakim";
$TEXT{'please_wait'} = "Proszę Czekać....";
$TEXT{'not_authorized'} = "Nie masz uprawnień do użycia tej funkcji";
$TEXT{'edit'} = "Edycja";
$TEXT{'delete'} = "Kasuj";
$TEXT{'about'} = "O...";
$TEXT{'save'} = "Zapisz";
$TEXT{'reset'} = "Resetuj";
$TEXT{'create'} = "Utwórz";
$TEXT{'add'} = "Dodaj";
$TEXT{'easynas_url'} = "https://easynas.org";
$TEXT{'running'} = "Działa na";
$TEXT{'close'} = "Zamknij";

#### Types ####
$TEXT{'storage'} = "Magazyn";
$TEXT{'system'} = "System";
$TEXT{'sharing'} = "Udostęnianie Plików";
$TEXT{'services'} = "Usługi";
$TEXT{'multimedia'} = "Multi Media";
$TEXT{'realm'} = "Domena (realm)";


#####   Login #####
$TEXT{'login'} = "Logowanie";
$TEXT{'login_to_easynas'} = "Zaloguj się do EasyNAS";
$TEXT{'login_username'} = "Nazwa użytkownika";
$TEXT{'login_password'} = "Hasło";
$TEXT{'login_remember_me'} = "Zapamiętaj mnie";

######  Dashboard ######
$TEXT{'dashboard'} = "Pulpit";
$TEXT{'dashboard_view_details'} = "Pokaż szczegóły";
$TEXT{'dashboard_update_available'} = "Dostępne są aktualizacje EasyNAS i dodatków.";
$TEXT{'dashboard_update_here'} = "Otwórz Dodatki";
$TEXT{'dashboard_drives'} = "Dyski";
$TEXT{'dashboard_filesystems'} = "Systemy plików";
$TEXT{'dashboard_users'} = "Użytkownicy";
$TEXT{'dashboard_volumes'} = "Wolumeny";
$TEXT{'dashboard_disk'} = "Dysk";
$TEXT{'dashboard_filesystem'} = "System plików";
$TEXT{'dashboard_failed'} = "Uszkodzony";
$TEXT{'dashboard_used'} = "Zajęte";
$TEXT{'dashboard_system'} = "System";
$TEXT{'dashboard_free'} = "Wolne";
$TEXT{'dashboard_good'} = "Dobry";
$TEXT{'dashboard_degreded'} = "Zdegradowany";
$TEXT{'dashboard_update_available'} = "Dostępne są aktualizacje EasyNAS i dodatków.";
$TEXT{'dashboard_click_here'} = " kliknij tutaj, aby zaktualizować";
$TEXT{'dashboard_cpu'} = "CPU";
$TEXT{'dashboard_cores'} = "rdzeni";
$TEXT{'dashboard_load'} = "Obciążenie";
$TEXT{'dashboard_memory'} = "Pamięć";
$TEXT{'dashboard_memory_available'} = "Dostępne";
$TEXT{'dashboard_swap'} = "Swap";

#### Search ####
$TEXT{'search'} = "Szukaj";

#### System Info ####
$TEXT{'sysinfo'} = "System Info";
$TEXT{'cpu'} = "CPU";
$TEXT{'vendor'} = "Dostawca";
$TEXT{'model'} = "Model";
$TEXT{'cache_size'} = "Rozmiar Cache";
$TEXT{'speed'} = "Prędkość";
$TEXT{'os'} = "OS";
$TEXT{'architecture'} = "Architektura";
$TEXT{'firmware'} = "Firmware";
$TEXT{'filesystem'} = "System Plików";
$TEXT{'memory'} = "Pamięć";
$TEXT{'total_memory'} = "Całkowita Pamięć";
$TEXT{'free_memory'} = "Wolna Pamięć";
$TEXT{'total_swap_memory'} = "Całkowita Pamięć Swap";
$TEXT{'free_swap_memory'} = "Wolna Pamięć Swap";

#### Settings ####
$TEXT{'settings'} = "Ustawienia";
$TEXT{'settings_date_time'} = "Data / Czas";
$TEXT{'settings_date'} = "Data";
$TEXT{'settings_time'} = "Czas";
$TEXT{'settings_date_help'} = "Ustawienie ręczne stosuje się, gdy NTP nie jest używany; w przeciwnym razie NTP ponownie zsynchronizuje zegar.";
$TEXT{'settings_date_set'} = "Data i czas zaktualizowane.";
$TEXT{'settings_cert'} = "Certyfikat";
$TEXT{'settings_cert_current'} = "Bieżący certyfikat";
$TEXT{'settings_cert_file'} = "Certyfikat (PEM)";
$TEXT{'settings_key_file'} = "Klucz prywatny (PEM, opcjonalnie)";
$TEXT{'settings_cert_help'} = "Prześlij pasujący certyfikat i klucz. Serwer WWW uruchomi się ponownie, aby je zastosować.";
$TEXT{'settings_cert_uploaded'} = "Certyfikat przesłany. Trwa restart w celu zastosowania...";
$TEXT{'no_cert'} = "Certifikatu nie znaleziono";
$TEXT{'settings_repo'} = "Repozytorium";
$TEXT{'settings_hostname'} = "Nazwa hosta";
$TEXT{'settings_port'} = "Port";
$TEXT{'settings_save'} = "Zapisz";
$TEXT{'settings_reset'} = "Resetuj";
$TEXT{'settings_bad_port'} = "Nieprawidłowy port";
$TEXT{'settings_saved'} = "Nowe ustawienia zostały zapisane. Do ich zastosowania może być wymagany restart.";

$TEXT{'change_settings_in_progress'} = "Trwa zmiana ustawień....";
$TEXT{'cert_details'} = "Szczegóły Certyfikatu";
$TEXT{'no_cert'} = "Certifikatu nie znaleziono";
$TEXT{'bad_cert'} = "Zły Certifikat";
$TEXT{'upload'} = "Wgraj";
$TEXT{'error_updating_date'} = "Bład aktualizacji Daty / Czasu";
$TEXT{'error_settings_demo'} = "Nie można znienić ustawień na stronie demo";
$TEXT{'enabled'} = "Włączone";
$TEXT{'disabled'} = "Wyłączone";
$TEXT{'enable'} = "Włącz";
$TEXT{'disable'} = "Wyłącz";

#### User Profile ####
$TEXT{'user_profile'} = "Profil Użytkownika";
$TEXT{'sign_out'} = "Wyloguj";
$TEXT{'profile_change_password'} = "Zmień hasło";
$TEXT{'profile_current'} = "Obecne hasło";
$TEXT{'profile_new'} = "Nowe hasło";
$TEXT{'profile_retype'} = "Powtórz nowe hasło";
$TEXT{'profile_shares_note'} = "To jest też Twoje hasło do udziałów plików (Samba, SSH, FTP).";
$TEXT{'profile_empty'} = "Wpisz nowe hasło.";
$TEXT{'profile_mismatch'} = "Nowe hasła nie są takie same.";
$TEXT{'profile_wrong_current'} = "Obecne hasło jest nieprawidłowe.";
$TEXT{'profile_failed'} = "Nie udało się zmienić hasła.";
$TEXT{'profile_changed'} = "Twoje hasło zostało zmienione.";
$TEXT{'profile_changed_shares'} = "Twoje hasło zostało zmienione. Jest to też Twoje hasło do udziałów plików (Samba, SSH, FTP).";
$TEXT{'login_locked'} = "Zbyt wiele nieudanych prób logowania. Spróbuj ponownie za %d min.";


#### Backup ####
$TEXT{'backup_restore'} = "Kopia zapasowa & Przywracanie";
$TEXT{'backup'} = "Kopia zapasowa";
$TEXT{'restore'} = "Przywracanie";
$TEXT{'file_name'} = "Nazwa pliku";
$TEXT{'backup_failed'} = "Błąd tworzenia kopii zapasowej";
$TEXT{'backup_completed'} = "Kopia zapasowa utworzona pomyślnie";
$TEXT{'restore_failed'} = "Przywracanie nieudane";
$TEXT{'testore_completed'} = "Przywracanie zakończone sukcesem";

#### Network settings ####
$TEXT{'network_setting'} = "Ustawienia Sieci";
$TEXT{'network_interface'} = "Interfejs";
$TEXT{'network_type'} = "Typ";
$TEXT{'network_state'} = "Stan";
$TEXT{'network_speed'} = "Prędkość";
$TEXT{'network_connection_type'} = "Typ połączenia";
$TEXT{'network_ip'} = "Adres IP";
$TEXT{'network_subnet'} = "Maska podsieci";
$TEXT{'network_gateway'} = "Brama";
$TEXT{'network_dns1'} = "Podstawowy DNS";
$TEXT{'network_dns2'} = "Zapasowy DNS";
$TEXT{'network_domain'} = "Domena";
$TEXT{'network_actions'} = "Akcje";
$TEXT{'network_edit'} = "Edytuj";
$TEXT{'network_static'} = "Statyczny";
$TEXT{'network_dhcp'} = "DHCP";
$TEXT{'network_saved'} = "Adres IP zmieniony";
$TEXT{'network_failed_to_save'} = "Nie udało się zmienić ustawień IP";
$TEXT{'network_moving'} = "Adres EasyNAS jest zmieniany. Ta strona otworzy się pod nowym adresem za kilka sekund:";
$TEXT{'network_moving_sign_in'} = "Przeglądarka może ponownie ostrzec o certyfikacie i trzeba będzie zalogować się ponownie.";
$TEXT{'network_moving_dhcp'} = "EasyNAS pobiera adres z DHCP. Jeśli ta strona nie wróci, adres jest nowy: pokazuje go menu konsoli EasyNAS.";
$TEXT{'network_manager_down'} = "Menedżer sieci nie działa";
$TEXT{'network_settings_can_not_change'} = "Ustawień sieci nie można zmienić";
$TEXT{'network_click_here_to_activate'} = "Kliknij tutaj, aby aktywować";

$TEXT{'error_ip_demo'} = "Nie można zmienić IP na stronie demo";
$TEXT{'network_restart'} = "Zrestartuj serwer EasyNAS by zastosować zmiany.";


#### Scheduler ##########
$TEXT{'scheduler'} = "Harmonogram";
$TEXT{'snapshots'} = "Migawka";
$TEXT{'syncs'} = "Zdalna Synchronizacja";
$TEXT{'scrubs'} = "Czyszczenie Systemów Plików";
$TEXT{'powers'} = "Kontrola Zasilania";
$TEXT{'create_sc'} = "Utwórz Harmonogram";
$TEXT{'schedule_snapshot'} = "Harmonogram Migawek";
$TEXT{'schedule_sync'} = "Harmonogram Zdalnej Synchronizacji";
$TEXT{'schedule_scrub'} = "Harmonogram Czyszczenia";
$TEXT{'schedule_power'} = "Harmonogram Zasilania";
$TEXT{'no_vol_selected'} = "Nie wybrano Woluminu";
$TEXT{'sc_exists'} = "Nazwa Harmonogramu już istnieje!";
$TEXT{'control_type'} = "Typ Kontroli";
$TEXT{'error_restarting_sc'} = "Błąd restartu harmonogramu";
$TEXT{'delete_sc'} = "Kasuj Harmonogram";
$TEXT{'error_deleting_sc'} = "Błąd kasowania harmonogramu";
$TEXT{'update_sc'} = "Uaktualij Harmonogram";
$TEXT{'sc_name'} = "Nazwa";
$TEXT{'remote_system'} = "System Zdalny";
$TEXT{'time'} = "Czas";
$TEXT{'date'} = "Data";
$TEXT{'day_of_week'} = "Dzień tygodnia";
$TEXT{'sc'} = "HARMONOGRAM";
$TEXT{'scs'} = "Harmonogramy";
$TEXT{'sc_name'} = "Nazwa";
$TEXT{'sc_task'} = "Zadanie";
$TEXT{'vol_name'} = "Nazwa Woluminu";
$TEXT{'fs_name'} = "Nazwa";
$TEXT{'fs_delete'} = "Kasuj Systemu Plików";
$TEXT{'weekday'} = "Dni tygodnia";
$TEXT{'delete_sc?'} = "Na pewno usunąć harmonogram ?";

### NETWORK ###
$TEXT{'network_settings'} = "Ustawienia Sieciowe";
$TEXT{'network_interfaces'} = "Interfejs Sieciowy";
$TEXT{'interface'} = "Interfejs";
$TEXT{'state'} = "Stan";
$TEXT{'broadcast'} = "Rozgłoszenie";
$TEXT{'net_mask'} = "Maska";
$TEXT{'hardware_mac'} = "Adres MAC";
$TEXT{'dhcp'} = "DHCP";
$TEXT{'static'} = "Statyczny";
$TEXT{'ip_address'} = "Adres IP";
$TEXT{'subnet_mask'} = "Maska Podsieci";
$TEXT{'gateway'} = "Brama";
$TEXT{'domain'} = "Domena";
$TEXT{'pri_dns'} = "Podstawowy DNS";
$TEXT{'sec_dns'} = "Zapasowy DNS";
$TEXT{'state_up'} = "Góra";
$TEXT{'state_down'} = "Dół";
$TEXT{'error_ip_demo'} = "Nie można zmienić IP na stronie demo";
$TEXT{'network_restart'} = "Zrestartuj serwer EasyNAS by zastosować zmiany.";

#### Realm ####
$TEXT{'computers'} = "Komputery";
$TEXT{'computers_manager'} = "Menedżer komputerów";


#### Monitor ####
$TEXT{'cpu'} = "CPU";
$TEXT{'memory'} = "Pamięć";
$TEXT{'disk_io'} = "Dysk IO";
$TEXT{'network_band'} = "Przepustowość Sieci";


#### Power Managment ####
$TEXT{'power_management'} = "Zasilanie";
$TEXT{'shutdown_restart'} = "Wyłącz / Restartuj";
$TEXT{'power_restart'} = "Uruchom ponownie";
$TEXT{'power_shutdown'} = "Wyłącz";
$TEXT{'power_restarting'} = "Urządzenie jest ponownie uruchamiane...";
$TEXT{'power_shuttingdown'} = "Urządzenie jest wyłączane...";
$TEXT{'power_restart_confirm'} = "Uruchomić urządzenie ponownie teraz?";
$TEXT{'power_shutdown_confirm'} = "Wyłączyć urządzenie teraz?";
$TEXT{'error_restart_demo'} = "Nie można uruchomić ponownie na stronie demo";
$TEXT{'restart_system'} = "Restartuję System......";
$TEXT{'error_shutdown_demo'} = "Nie można wyłączyć na stronie demo";
$TEXT{'shutdown_system'} = "Wyłączam System.....";
$TEXT{'execute_immediately'} = "Natychmiastowe uruchomienie/wyłączenie systemu.";
$TEXT{'restart'} = "Restartuj";
$TEXT{'shutdown'} = "Wyłącz";
$TEXT{'close_service'} = "Zamykam Usługi.....";
$TEXT{'close_fs'} = "Odmontowuję System Plików.....";
$TEXT{'restart_are_u_sure'} = "Na pewno restartować ?";
$TEXT{'restart_help'} = "Masz zamiar uruchomić ponownie EasyNAS<br> Zapisz wszystkie swoje pliki i zamknij otwarte usługi<br><br> Naciśnij Restartuj gdy będziesz gotowy";
$TEXT{'shutdown_help'} = "Masz zamiar wyłączyć EasyNAS<br> Zapisz wszystkie swoje pliki i zamknij otwarte usługi<br><br> Naciśnij wyłącz gdy będziesz gotowy";

#### Firmware ####
$TEXT{'firmware'} = "Firmware";
$TEXT{'firmware_name'} = "Nazwa";
$TEXT{'firmware_desc'} = "Opis";
$TEXT{'firmware_new'} = "Nowa wersja";
$TEXT{'firmware_current'} = "Bieżąca wersja";
$TEXT{'firmware_actions'} = "Akcje";
$TEXT{'firmware_update_r_u_sure'} = "Czy na pewno chcesz zaktualizować?";
$TEXT{'firmware_update'} = "Aktualizuj";
$TEXT{'firmware_update_available'} = "Nowe aktualizacje dostęne";
$TEXT{'firmware_here'} = " kliknij tutaj, aby zaktualizować";
$TEXT{'firmware_refresh'} = "Odśwież";
$TEXT{'firmware_refreshed'} = "Repositoria odświeżone";
$TEXT{'firmware_noupdate'} = "Brak dostępnych aktualizacji";
$TEXT{'firmware_update_success'} = "Aktualizacja zakończona pomyślnie";
$TEXT{'firmware_update_failed'} = "Aktualizacja nie powiodła się";
$TEXT{'firmware_updating'} = "Aktualizacja systemu trwa w tle...";
$TEXT{'firmware_phase_down'} = "pobieranie";
$TEXT{'firmware_phase_inst'} = "instalowanie";
$TEXT{'firmware_phase_prep'} = "przygotowanie";

#### Addons #####
$TEXT{'addons'} = "Dodatki";
$TEXT{'addons_sharing'} = "Udostępnianie plików";
$TEXT{'addons_storage'} = "Magazyn i kopie zapasowe";
$TEXT{'addons_multimedia'} = "Multimedia";
$TEXT{'addons_services'} = "Usługi";
# Addon grid category labels, keyed by package group code (easynas-<group>-*).
$TEXT{'addons_fs'} = "Udostępnianie plików";
$TEXT{'addons_mm'} = "Multimedia";
$TEXT{'addons_srv'} = "Usługa";
$TEXT{'addons_stg'} = "Magazyn";
$TEXT{'addons_easynas'} = "EasyNAS";
$TEXT{'addons_lang'} = "Język";
$TEXT{'addons_other'} = "Inne aplikacje";
$TEXT{'addons_name'} = "Nazwa dodatku";
$TEXT{'addons_version'} = "Wersja";
$TEXT{'addons_update'} = "Aktualizuj";
$TEXT{'addons_delete'} = "Usuń";
$TEXT{'addons_status'} = "Status";
$TEXT{'addons_desc'} = "Opis";
$TEXT{'addons_actions'} = "Akcje";
$TEXT{'addons_install'} = "Zainstaluj";
$TEXT{'addons_delete'} = "Usuń";
$TEXT{'addons_update'} = "Aktualizuj";
$TEXT{'addons_install?'} = "Zainstalować dodatek?";
$TEXT{'addons_update?'} = "Zaktualizować dodatek?";
$TEXT{'addons_delete?'} = "Usunąć dodatek?";
$TEXT{'addons_info'} = "Informacje";
$TEXT{'addons_installed'} = "Dodatek zainstalowany pomyślnie";
$TEXT{'addons_not_installed'} = "Błąd instalacji dodatku";
$TEXT{'addons_notinst'} = "niezainstalowany";
$TEXT{'addons_deleted'} = "Dodatek usunięty pomyślnie";
$TEXT{'addons_not_deleted'} = "Błąd usuwania dodatku";
$TEXT{'addons_updated'} = "Dodatek zaktualizowany pomyślnie";
$TEXT{'addons_not_updated'} = "Błąd aktualizacji dodatku";
$TEXT{'addons_close'} = "Zamknij";
$TEXT{'addons_details'} = "Szczegóły";
$TEXT{'addons_version'} = "Wersja";
$TEXT{'addons_nodesc'} = "Brak opisu.";


$TEXT{'firmware_upgrade'} = "Aktualizacja Firmware";
$TEXT{'lang'} = "Język";
$TEXT{'other_apps'} = "Inne Aplikacje";
$TEXT{'component'} = "Komponenty";
$TEXT{'author'} = "Autor";
$TEXT{'version'} = "Wersja";
$TEXT{'current_version'} = "Bieżąca Wersja";
$TEXT{'new_version'} = "Nowa Wersja";
$TEXT{'package_name'} = "Nazwa pakietu";
$TEXT{'update'} = "Aktualizuj";
$TEXT{'refresh'} = "Odśwież";
$TEXT{'refresh_failed'} = "Odświeżanie nieudane";
$TEXT{'installed_version'} = "Instalowana Wersja";
$TEXT{'current_version'} = "Bieżąca Wersja";
$TEXT{'install_addon'} = "Instaluj Dodatek";
$TEXT{'uninstall_addon'} = "Odinstaluj Dodatek";
$TEXT{'upgrade_addon'} = "Uaktualnij Dodatek";
$TEXT{'check_for_update'} = "Sprawdź aktualizacje";
$TEXT{'cheking_firmware_availble'} = "Sprawdź dostępną wersję firmware: ";
$TEXT{'latest_firmware'} = "Twój system ma już najnowszą dostępną wersję firmware";
$TEXT{'download_latest_version_here'} = "Pobierz najnowszą wersję z  <a href=https://repo.easysys.io/easynas target=New_Page>here</a>";
$TEXT{'upgrade_in_progress'} = "Aktualizacja w toku.........";
$TEXT{'downloading_firmware'} = "Pobieranie firmware.......";
$TEXT{'installing_new_firmware'} = "Instaluję nowy firmware......";
$TEXT{'firmware_upgraded'} = "Firmware Zaktualizowany";
$TEXT{'error_upgrading'} = "Błąd aktualizacji, spróbuj ponownie później";
$TEXT{'error_connecting'} = "Błąd podłączenia do repozytorium EasyNAS, proszę spróbować później";
$TEXT{'failed_to_refresh_repo'} = "Błąd odświeżania repozytorium EasyNAS. Proszę spróbować później";
$TEXT{'failed_to_install_addon'} = "Nie udało się zainstalować dodatku";
$TEXT{'refresh_repo'} = "Odśwież Repozytorium";
$TEXT{'failed_to_delete_addon'} = "Nie udało się skasować dodatku";
$TEXT{'install_addon?'} = "Zainstalować Dodatek ?";
$TEXT{'update_addon?'} = "Uaktualnić Dodatek ?";
$TEXT{'delete_addon?'} = "Skasować Dodatek ?";
$TEXT{'update_all'} = "Uaktualnij Wszystko";
$TEXT{'firmware_refreshed'} = "Repositoria odświeżone";
$TEXT{'firmware_not_refreshed'} = "Błąd odświeżania repozytoriów";

#### Disk ####
$TEXT{'disk_manager'} = "Menadżer Dysku";
$TEXT{'disk'} = "Dysk";
$TEXT{'disk_size'} = "Rozmiar";
$TEXT{'disk_status'} = "Status";
$TEXT{'disk_type'} = "Typ";
$TEXT{'disk_health'} = "Stan";
$TEXT{'disk_model'} = "Model";
$TEXT{'disk_serial'} = "Numer seryjny";
$TEXT{'disk_firmware'} = "Firmware";
$TEXT{'disk_actions'} = "Akcje";
$TEXT{'disk_free'} = "Wolny";
$TEXT{'disk_used'} = "Zajęty";
$TEXT{'disk_system'} = "Systemowy";
$TEXT{'disk_bad'} = "Uszkodzony";
$TEXT{'disk_good'} = "Dobry";
$TEXT{'disk_unknown'} = "Nieznany";
$TEXT{'disk_format_are_u_sure'} = "Sformatować ten dysk? Wszystkie dane na nim zostaną usunięte.";
$TEXT{'disk_format'} = "Format";
$TEXT{'disk_settings'} = "Ustawienia Dysku";
$TEXT{'disk_format_success'} = "Dysk sformatowany poprawnie";
$TEXT{'disk_format_failed'} = "Formatowanie dysku nie powiodło się";
$TEXT{'disk_write_io_errs'} = "Błędy zapisu";
$TEXT{'disk_read_io_errs'} = "Błędy odczytu";
$TEXT{'disk_flush_io_errs'} = "Błędy opróżniania (flush)";
$TEXT{'disk_corruption_errs'} = "Błędy uszkodzenia danych";
$TEXT{'disk_generation_errs'} = "Błędy generacji";
$TEXT{'disk_clean_errs'} = "Wyczyść błędy";
$TEXT{'disk_clean_errs_success'} = "Błędy wyczyszczone";
$TEXT{'disk_clean_errs_failed'} = "Nie udało się wyczyścić błędów";
$TEXT{'disk_close'} = "Zamknij";

#### File System ####
$TEXT{'fs'} = "System Plików";
$TEXT{'fs_create'} = "Utwórz system plików";
$TEXT{'fs_name'} = "Nazwa";
$TEXT{'fs_raid_level'} = "Poziom RAID";
$TEXT{'fs_compression'} = "Kompresja";
$TEXT{'fs_ssd_optimization'} = "Optymalizacja SSD";
$TEXT{'fs_auto_defrag'} = "Automatyczna defragmentacja";
$TEXT{'fs_auto_mount'} = "Automatyczne montowanie";
$TEXT{'fs_add'} = "Dodaj system plików";
$TEXT{'fs_reset'} = "Resetuj";
$TEXT{'fs_used'} = "Zajęte";
$TEXT{'fs_status'} = "Status";
$TEXT{'fs_drives'} = "Dyski";
$TEXT{'fs_health'} = "Stan";
$TEXT{'fs_readonly'} = "Tylko do odczytu";
$TEXT{'fs_read&write'} = "Odczyt i zapis";
$TEXT{'fs_filesystem_contain_vol'} = "System plików zawiera wolumeny";
$TEXT{'fs_failed_changing_label'} = "Nie udało się zmienić etykiety systemu plików";
$TEXT{'fs_invalid_name'} = "Nieprawidłowa nazwa: dozwolone są tylko litery, cyfry, myślnik i podkreślenie";
$TEXT{'fs_busy'} = "System plików jest nadal używany (otwarte pliki). Zamknij je lub zrestartuj usługi udostępniania i spróbuj ponownie";
$TEXT{'fs_name_changed'} = "Nazwa systemu plików została zmieniona";
$TEXT{'fs_umount_first'} = "System plików musi zostać odmontowany przed zmianą nazwy";
$TEXT{'fs_failed_formating_disk'} = "Formatowanie dysków nie powiodło się";
$TEXT{'fs_failed_creating_dir'} = "Nie udało się utworzyć katalogu";
$TEXT{'fs_failed_mounting'} = "Montowanie systemu plików nie powiodło się";
$TEXT{'fs_mounted'} = "System plików zamontowany";
$TEXT{'fs_size'} = "Rozmiar";
$TEXT{'fs_better'} = "Lepsza";
$TEXT{'fs_faster'} = "Szybsza";
$TEXT{'fs_optimized'} = "Zoptymalizowana";
$TEXT{'fs_none'} = "Brak";
$TEXT{'fs_mount'} = "Zamontuj";
$TEXT{'fs_unmount'} = "Odmontuj";
$TEXT{'fs_delete?'} = "Usunąć system plików?";
$TEXT{'fs_change_settings'} = "Zmień ustawienia";

$TEXT{'cancel'} = "Anuluj";
$TEXT{'resume'} = "Wznów";
$TEXT{'snapshot'} = "Migawka";
$TEXT{'filesystems'} = "System Plików";
$TEXT{'fs_manager'} = "Menadżer SystemU Plików";
$TEXT{'better'} = "Lepszy";
$TEXT{'faster'} = "Szybszy";
$TEXT{'none'} = "Nic";
$TEXT{'health'} = "Zdrowie";
$TEXT{'logs'} = "Dzienniki";
$TEXT{'good'} = "Dobry";
$TEXT{'degraded'} = "Zdegradowany";
$TEXT{'disk_errors'} = "Błędy dysku";
$TEXT{'insufficient'} = "Za mało dysków";
$TEXT{'damaged'} = "Uszkodzone dane";
$TEXT{'one_copy'} = "Brak kopii";
$TEXT{'fs_checked'} = "Sprawdzono";
$TEXT{'fs_not_checked'} = "Jeszcze nie sprawdzono";
$TEXT{'fs_check'} = "Kontrola stanu";
$TEXT{'fs_check_about'} = "Kontrola odczytuje wszystko z dysków i porównuje z sumami kontrolnymi, aby znaleźć uszkodzone dane, zanim będą potrzebne. Dane, które mają dobrą kopię (RAID 1, 10, 5 lub 6), są naprawiane.";
$TEXT{'fs_check_last'} = "Ostatnia kontrola";
$TEXT{'fs_check_damaged'} = "Część danych jest uszkodzona i nie udało się jej naprawić. Usuń poniższe pliki lub przywróć je z kopii zapasowej, a potem sprawdź ponownie.";
$TEXT{'fs_check_nofiles'} = "Nie wiadomo, które to pliki: dziennik systemowy ich nie podał.";
$TEXT{'fs_check_fixed'} = "Znaleziono błędy i je naprawiono. Jeśli to się powtórzy, być może dysk ulega awarii.";
$TEXT{'fs_check_ok'} = "Brak błędów.";
$TEXT{'fs_check_every'} = "Sprawdzaj automatycznie";
$TEXT{'fs_check_weekly'} = "Co tydzień";
$TEXT{'fs_check_monthly'} = "Co miesiąc";
$TEXT{'fs_check_quarterly'} = "Co trzy miesiące";
$TEXT{'fs_check_never'} = "Nigdy";
$TEXT{'fs_check_when'} = "Rozpoczyna się o 2:00 w nocy albo gdy NAS zostanie następnym razem włączony. Na dużych dyskach może trwać wiele godzin; w tym czasie można korzystać z systemu plików.";
$TEXT{'fs_check_now'} = "Sprawdź teraz";
$TEXT{'fs_check_saved'} = "Zapisano.";
$TEXT{'fs_check_not_saved'} = "Nie udało się zapisać, jak często sprawdzać system plików.";
$TEXT{'remove_hd'} = "Usuń HD";
$TEXT{'replace_hd'} = "Zamień HD";
$TEXT{'source_hd'} = "Źródłowy HD";
$TEXT{'target_hd'} = "Docelowy HD";
$TEXT{'failed_to_remove_hd'} = "Nie można usunąć HD";
$TEXT{'fs_hd_removed'} = "HD usunięty poprawnie";
$TEXT{'fs_hd_added'} = "HD dodany poprawnie";
$TEXT{'fs_hd_replaced'} = "HD zamieniony poprawnie";
$TEXT{'fs_failed_to_replace'} = "NIe udało się zastąpić HD";
$TEXT{'add_hd'} = "Dodaj Dysk Twardy";
$TEXT{'failed_to_add_HD'} = "Nie udało się dodać HD";
$TEXT{'repair_hd'} = "Napraw HD";
$TEXT{'fs_need_to_be_unmounted'} = "System plików musi zostać odmontowany";
$TEXT{'fs_need_to_be_mounted'} = "FSystem plików musi zostać zamontowany";
$TEXT{'check&repair_hd'} = "Sprawdź & Napraw HD";
$TEXT{'create_fs'} = "Utwórz System Plików";
$TEXT{'fs_deleted'} = "System plików usunięty pomyślnie";
$TEXT{'no_disks_were_selected'} = "Nie wybrano dysków";
$TEXT{'no_fs_name_was_entered'} = "Nie wprowadzono nazwy systemu plików";
$TEXT{'reserved_fs'} = "ROOT jest nazwą zarezerwowaną";
$TEXT{'raid_0_require_two'} = "Raid 0 wymaga co najmniej dwóch dysków";
$TEXT{'raid_1_require_two'} = "Raid 1 wymaga co najmniej dwóch dysków";
$TEXT{'raid_10_require_four'} = "Raid 10 wymaga co najmniej czterech dysków";
$TEXT{'raid_5_require_three'} = "Raid 5 wymaga co najmniej trzech dysków";
$TEXT{'raid_6_require_four'} = "Raid 6 wymaga co najmniej czterech dysków";
$TEXT{'raid_the_same'} = "Poziom RAID jest taki sam, nie jest wymagane żadne działanie.";
$TEXT{'raid_require_force'} = "Przechodzenie między poziomami rajdu zmniejszy integralność, musisz wymusić tę zmianę.";
$TEXT{'raid_converting'} = "Trwa konwersja systemu plików na nowy poziom RAID w tle. To może chwilę potrwać.";
$TEXT{'fs_not_mounted'} = "Do tej akcji system plików musi być zamontowany.";
$TEXT{'fs_balancing'} = "Trwa balansowanie systemu plików w tle.";
$TEXT{'fs_scrubbing'} = "Scrub uruchomiony; trwa weryfikacja systemu plików.";
$TEXT{'fs_repairing'} = "Naprawa rozpoczęta: scrub odtwarza uszkodzone bloki z nadmiarowości.";
$TEXT{'fs_removing_disk'} = "Trwa usuwanie dysku w tle; dane są migrowane.";
$TEXT{'fs_disk_added'} = "Dysk dodany. Uruchom balansowanie, aby rozłożyć dane.";
$TEXT{'fs_failed_adding_disk'} = "Nie udało się dodać dysku.";
$TEXT{'fs_replacing_disk'} = "Trwa wymiana dysku w tle.";
$TEXT{'fs_missing_off'} = "Brakuje dysku tego systemu plików, dlatego nie jest on zamontowany. Sprawdź kable i zasilanie dysku, a potem uruchom NAS ponownie. Jeśli dysk jest uszkodzony, zamontuj system plików bez niego, a następnie wymień dysk.";
$TEXT{'fs_missing_on'} = "Brakuje dysku tego systemu plików. Działa on bez niego, ale awaria kolejnego dysku może spowodować utratę wszystkich danych.";
$TEXT{'fs_degraded?'} = "Zamontować bez brakującego dysku? Do czasu jego wymiany awaria kolejnego dysku może spowodować utratę wszystkich danych.";
$TEXT{'fs_mount_degraded'} = "Zamontuj bez brakującego dysku";
$TEXT{'fs_degraded_failed'} = "Nie udało się zamontować systemu plików bez tego dysku. Tylko RAID 1, 10, 5 i 6 mogą działać bez jednego dysku.";
$TEXT{'fs_replace_missing'} = "Wymień brakujący dysk";
$TEXT{'fs_missing_replace'} = "Brakuje dysku. Włóż nowy, co najmniej tak samo duży, i zastąp nim brakujący. W tym czasie można korzystać z systemu plików.";
$TEXT{'fs_missing_first'} = "Brakuje dysku tego systemu plików. Najpierw go wymień.";
$TEXT{'fs_missing_disk'} = "Brakujący dysk";
$TEXT{'fs_disk_gone'} = "Nieobecny";
$TEXT{'fs_disk_missing'} = "Brakuje";
$TEXT{'fs_replace'} = "Wymień";
$TEXT{'fs_replace_failed'} = "Nie udało się wymienić dysku. Nowy musi być co najmniej tak duży jak stary.";
$TEXT{'fs_drop'} = "Kontynuuj bez niego";
$TEXT{'fs_drop?'} = "Kontynuować z jednym dyskiem mniej? Jego dane zostaną ponownie skopiowane z pozostałych, co trochę potrwa.";
$TEXT{'fs_back'} = "Wszystkie dyski są znów dostępne. Dane zapisane, gdy jednego brakowało, mają tylko jedną kopię.";
$TEXT{'fs_restore'} = "Przywróć drugie kopie";
$TEXT{'fs_restoring'} = "Trwa przywracanie drugich kopii w tle.";
$TEXT{'fs_free'} = "Wolne";
$TEXT{'fs_is_mounted'} = "Zamontowany";
$TEXT{'fs_not_mounted_now'} = "Niezamontowany";
$TEXT{'fs_health_good'} = "Nie znaleziono żadnych problemów.";
$TEXT{'fs_health_degraded'} = "Brakuje dysku. Zobacz dyski poniżej.";
$TEXT{'fs_health_damaged'} = "Ostatnie sprawdzenie znalazło dane, których nie udało się naprawić. Zobacz Kontrolę stanu.";
$TEXT{'fs_health_disk_errors'} = "Dysk zgłosił błędy, także jeśli sprawdzenie je naprawiło. Zobacz jego stan na stronie Dysk.";
$TEXT{'fs_health_insufficient'} = "Mniej dysków, niż wymaga poziom RAID.";
$TEXT{'fs_health_one_copy'} = "Wszystkie dyski są znów dostępne. Dane zapisane, gdy jednego brakowało, mają tylko jedną kopię. Przywróć drugie kopie.";
$TEXT{'fs_disk_failing'} = "Jeden z dysków nie przechodzi własnego testu stanu. Wymień go wkrótce: zobacz dyski poniżej.";
$TEXT{'fs_add_disk'} = "Dodaj dysk twardy";
$TEXT{'fs_replace_disk'} = "Wymień dysk twardy";
$TEXT{'fs_replace_from'} = "Dysk do wymiany";
$TEXT{'fs_select_disk'} = "Wybierz wolny dysk";
$TEXT{'fs_apply'} = "Zastosuj";
$TEXT{'failed_creating_directory'} = "Nie udało się utworzyć katalogu.";
$TEXT{'failed_creating_fs'} = "Nie udało się utworzyć systemu plików.";
$TEXT{'failed_mounting_fs'} = "Nie udało się zamontować systemu plików.";
$TEXT{'mount_fs'} = "Zamontuj System Plików";
$TEXT{'unmount_fs'} = "Odmontuj System Plików";
$TEXT{'fs_failed_unmounting_fs'} = "Odmontowanie systemu plików nie powiodło się.";
$TEXT{'no_free_disk'} = "Brak dostęnych wolnych dysków";
$TEXT{'raid_profile'} = "Profil Raid";
$TEXT{'compression'} = "Kompresja";
$TEXT{'disks'} = "Dyski";
$TEXT{'ssd_optimization'} = "Optymizacja SSD";
$TEXT{'auto_mount'} = "Auto Montowanie";
$TEXT{'auto_defrag'} = "Auto Defrag";
$TEXT{'mount_option'} = "Opcje Montowania";
$TEXT{'file_system_name'} = "Nazwa Systemu Plików";
$TEXT{'fs_raidlevel'} = "Poziom RAID";
$TEXT{'raid_profile'} = "Profil Raid";
$TEXT{'force_raid_change'} = "Wymuś Zmianę Raid";
$TEXT{'change_raid'} = "Zmiana Raid";
$TEXT{'fs_change_name'} = "Zmień nazwę";
$TEXT{'fs_mount_options'} = "Opcje Montowania";
$TEXT{'fs_disks'} = "Dyski";
$TEXT{'number'} = "Numer";
$TEXT{'disk'} = "Dysk";
$TEXT{'total_size'} = "Całkowity Rozmiar";
$TEXT{'status'} = "Status";
$TEXT{'remove_hd?'} = "Czy na pewno chcesz usunąć dysk twardy ?";
$TEXT{'repair_hd?'} = "Czy na pewno chcesz nareperować dysk twardy ?";
$TEXT{'check_repair_complete'} = "Sprawdzenie & Naprawa zakończona";
$TEXT{'add_hd'} = "Dodaj Dysk Twardy";
$TEXT{'no_free_disks_available'} = "Brak wolnych dysków";
$TEXT{'drives'} = "Dyski";
$TEXT{'fs_limit'} = "Limit Przydziału Systemu Plików";
$TEXT{'0_no_limit'} = "(Wprowadź 0 dla braku limitu)";
$TEXT{'failed_limit'} = "Nie udało się ustawić limitu przydziału dla systemy plików";
$TEXT{'filesystem_contain_vol'} = "System Plików zawiera Woluminy";
$TEXT{'filesystem_not_changed'} = "Nazwa Systemu Plików nie została zmieniona";
$TEXT{'fs_created'} = "Systemu Plików utworzony poprawnie";

$TEXT{'fs_jbod_info'} = "JBOD (just a bunch of disks) łączy grupę dysków w jeden wolumen logiczny, bez nadmiarowości i bez stripingu.";
$TEXT{'fs_raid0_info'} = "RAID 0 (striping) rozkłada dane równomiernie na dwa lub więcej dysków, bez parzystości i nadmiarowości. Awaria jednego dysku powoduje utratę całej macierzy, ponieważ dane są rozłożone na wszystkich dyskach.";
$TEXT{'fs_raid1_info'} = "RAID 1 to dokładna kopia (lustro) danych na dwóch lub więcej dyskach; klasyczna para RAID 1 składa się z dwóch dysków. Brak parzystości i stripingu.";
$TEXT{'fs_raid5_info'} = "RAID 5 to striping na poziomie bloków z rozproszoną parzystością. Po awarii jednego dysku dane można odtworzyć z parzystości. RAID 5 wymaga co najmniej trzech dysków.";
$TEXT{'fs_raid6_info'} = "RAID 6 rozszerza RAID 5 o drugi blok parzystości: striping na poziomie bloków z dwoma blokami parzystości rozproszonymi na wszystkich dyskach.";
$TEXT{'fs_raid10_info'} = "RAID 10 łączy mirroring ze stripingiem: dane są rozkładane na lustrzane pary. Toleruje awarię jednego dysku na lustro i wymaga co najmniej czterech dysków.";

#### Volumes ####
$TEXT{'vol_manager'} = "Menadżer Woluminów";
$TEXT{'vol_create'} = "Utwórz wolumen";
$TEXT{'vol_name'} = "Nazwa Woluminu";
$TEXT{'vol_filesystem'} = "System plików";
$TEXT{'vol_user_owner'} = "Właściciel (użytkownik)";
$TEXT{'vol_group_owner'} = "Właściciel (grupa)";
$TEXT{'vol_no_vol_name'} = "Nie podano nazwy wolumenu";
$TEXT{'vol_no_fs_selected'} = "Nie wybrano systemu plików";
$TEXT{'vol_created'} = "Wolumen utworzony pomyślnie";
$TEXT{'vol_id'} = "ID";
$TEXT{'vol_size'} = "Rozmiar";
$TEXT{'vol_fs'} = "System plików";
$TEXT{'vol_actions'} = "Akcje";
$TEXT{'vol_delete'} = "Usuń wolumen";
$TEXT{'vol_delete?'} = "Czy na pewno chcesz usunąć wolumen?";
$TEXT{'vol_faild_to_delete'} = "Nie udało się usunąć wolumenu";
$TEXT{'vol_deleted'} = "Wolumen usunięty pomyślnie";
$TEXT{'vol_snapshot'} = "Migawka";
$TEXT{'vol_settings'} = "Ustawienia";
$TEXT{'vol_permission'} = "Uprawnienia wolumenu";
$TEXT{'vol_user'} = "Użytkownik";
$TEXT{'vol_group'} = "Grupa";
$TEXT{'vol_others'} = "Inni";
$TEXT{'vol_readonly'} = "Tylko do odczytu";
$TEXT{'vol_read&write'} = "Odczyt i zapis";
$TEXT{'vol_deny'} = "Odmów";
$TEXT{'vol_reset'} = "Resetuj";
$TEXT{'vol_save'} = "Zapisz";
$TEXT{'vol_create_snapshot'} = "Utwórz migawkę";
$TEXT{'vol_snapshot_name'} = "Nazwa migawki";
$TEXT{'vol_no_snapshot_name'} = "Nie podano nazwy migawki";
$TEXT{'vol_failed_to_add_snapshot'} = "Nie udało się utworzyć migawki";
$TEXT{'vol_snapshot_created'} = "Migawka utworzona pomyślnie";
$TEXT{'vol_saved'} = "Wolumen zapisany pomyślnie";
$TEXT{'vol_no_fs'} = "Brak dostępnego systemu plików";

$TEXT{'failed_to_change_owner'} = "Nie udało się zmienić właściciela";
$TEXT{'failed_to_change_permission'} = "Nie udało się zmienić uprawnień";
$TEXT{'group_owner'} = "Właściciel Grupy";
$TEXT{'user_permission'} = "Uprawnienia Użytkownika";
$TEXT{'group_permission'} = "Uprawnienia Grupy";
$TEXT{'others_permission'} = "Pozostałe Uprawnienia";
$TEXT{'vols'} = "Woluminy";
$TEXT{'vol'} = "Wolumin";
$TEXT{'id'} = "ID";
$TEXT{'vol_name'} = "Nazwa Woluminu";
$TEXT{'size'} = "Rozmiar";
$TEXT{'delete_vol?'} = "Czy na pewno chcesz usunąć wolumin ?";
$TEXT{'no_schedule_name'} = "Nie wprowadzono nazwy harmonogramu.";
$TEXT{'failed_add_vol'} = "Nie udało się dodać woluminu.";
$TEXT{'group_created'} = "Grupa zostałą utworzona pomyślnie";
$TEXT{'group_deleted'} = "Grupa została pomyślnie usunięta";


#### Sync ####
$TEXT{'sync'} = "Synchronizuj Woluminy";
$TEXT{'hostname'} = "Nazwa Hosta";
$TEXT{'rdir'} = "Zdalny Katalog";
$TEXT{'password'} = "Hasło";
$TEXT{'sync_option'} = "Opcje Syncchronizacji";
$TEXT{'sync_complete'} = "Synchronizacja Kompletna";
$TEXT{'failed_to_sync'} = "Synchronizacja NIE UDANA !";
$TEXT{'sync_could_not_connect'} = "Nie można połączyć z serwerem RSync";
$TEXT{'sync_bad_user_password'} = "Błąd Synchronizacji - Nieprawidłowy Użytkownik lub Hasło";
$TEXT{'no_hostname'} = "Nie wprowadzono nazwy Hosta";
$TEXT{'no_rdir'} = "Nie wprowadzono zdalnego katalogu";
$TEXT{'no_vol'} = "Nie wybrano Woluminu";

#### Users ####
$TEXT{'users_manager'} = "Menadżer Urzytkowników";
$TEXT{'users_create'} = "Utwórz użytkownika";
$TEXT{'users_id'} = "ID";
$TEXT{'users_name'} = "Nazwa użytkownika";
$TEXT{'users_desc'} = "Opis";
$TEXT{'users_groups'} = "Grupy";
$TEXT{'users_actions'} = "Akcje";
$TEXT{'users_password'} = "Hasło";
$TEXT{'users_password_retype'} = "Powtórz hasło";
$TEXT{'users_created'} = "Użytkownik utworzony pomyślnie";
$TEXT{'users_deleted'} = "Użytkownik usunięty pomyślnie";
$TEXT{'users_add'} = "Dodaj użytkownika";
$TEXT{'users_reset'} = "Resetuj";
$TEXT{'users_delete'} = "Usuń użytkownika";
$TEXT{'users_settings'} = "Ustawienia";
$TEXT{'users_change_password'} = "Zmień hasło";
$TEXT{'users_passwords_do_no_match'} = "Hasła nie są zgodne";
$TEXT{'users_password_must_exist'} = "Hasło jest wymagane";
$TEXT{'users_user_must_exist'} = "Użytkownik jest wymagany";
$TEXT{'users_failed_to_add_user'} = "Nie udało się dodać użytkownika";
$TEXT{'users_failed_to_add_samba_user'} = "Nie udało się dodać użytkownika Samba";
$TEXT{'users_failed_to_add_samba_user'} = "Nie udało się dodać użytkownika Samba";
$TEXT{'users_failed_to_delete_user'} = "Nie udało się usunąć użytkownika";
$TEXT{'users_delete?'} = "Czy na pewno chcesz usunąć użytkownika?";
$TEXT{'users_change_password'} = "Zmień hasło";
$TEXT{'users_save_password'} = "Zapisz hasło";
$TEXT{'users_password_changed'} = "Hasło zmienione pomyślnie";
$TEXT{'users_save'} = "Zapisz";
$TEXT{'users_settings_failed_to_save'} = "Nie udało się zapisać ustawień";
$TEXT{'users_settings_saved'} = "Ustawienia zapisane pomyślnie";
$TEXT{'users_admin'} = "Administrator";
$TEXT{'users_admin_help'} = "Może logować się tym kontem do interfejsu WWW i zmieniać wszystkie ustawienia, tak jak konto admin.";
$TEXT{'users_bad_name'} = "Nazwa użytkownika zaczyna się od litery lub '_' i zawiera tylko litery, cyfry, '.', '_' i '-' (najwyżej 32).";
$TEXT{'users_failed_to_change_password'} = "Nie udało się zmienić hasła";
$TEXT{'users_failed_to_delete_samba_user'} = "Nie udało się usunąć użytkownika Samby";


#### Groups ####
$TEXT{'groups_manager'} = "Menadżer Grup";
$TEXT{'groups_create'} = "Utwórz grupę";
$TEXT{'groups_failed_to_add'} = "Nie udało się dodać grupy";
$TEXT{'group_delete'} = "Usuń grupę";
$TEXT{'group'} = "Grupa";
$TEXT{'groups'} = "Grupy";
$TEXT{'group_can_not_delete'} = "nie może zostać usunięta";
$TEXT{'groups_failed_to_delete'} = "Nie udało się usunąć grupy";
$TEXT{'group_name'} = "Nazwa Grupy";
$TEXT{'access_permission'} = "Uprawnienia Dostępu";
$TEXT{'groups_settings'} = "Ustawienia Grupy";
$TEXT{'groups_id'} = "ID grupy";
$TEXT{'groups_name'} = "Nazwa grupy";
$TEXT{'groups_actions'} = "Akcje";
$TEXT{'groups_delete?'} = "Czy na pewno chcesz usunąć grupę?";
$TEXT{'groups_add'} = "Dodaj grupę";
$TEXT{'groups_reset'} = "Resetuj";
$TEXT{'groups_deleted'} = "Grupa usunięta pomyślnie";
$TEXT{'groups_added'} = "Grupa dodana pomyślnie";



#### Security ####
$TEXT{'security'} = "Zabezpieczenia";
$TEXT{'access_control'} = "Kontrola dostępu";
$TEXT{'security_help'} = "";
$TEXT{'enter_ip_or_network'} = "Wprowadź adres IP lub sieć, z której połączenia z tym serwerem będą dozwolone lub odrzucone";
$TEXT{'error_security_demo'} = "Nie mogę zmienić ACL na stronie demo";

#### Addon descriptions (addons grid (i) + each addon's page) ####
$TEXT{'about_easynas'} = "Rdzeń EasyNAS: interfejs WWW, zarządzanie pamięcią masową i system aktualizacji.";
$TEXT{'about_samba'} = "Udostępnianie plików zgodne z Windows (SMB/CIFS): wolumeny dla klientów Windows, macOS i Linux.";
$TEXT{'about_nfs'} = "Eksporty NFS dla klientów Linux/UNIX: udostępnianie wolumenów przez sieciowy system plików.";
$TEXT{'about_afp'} = "Apple Filing Protocol (netatalk): wolumeny dla starszych klientów macOS i kopii Time Machine.";
$TEXT{'about_files'} = "Menedżer plików WWW: przeglądanie wolumenów w przeglądarce, wysyłanie i pobieranie plików oraz całych folderów, podgląd obrazów i tekstu, kopiowanie, przenoszenie, zmiana nazw i usuwanie. Użytkownicy NAS logują się własnym kontem i działają z jego uprawnieniami.";
$TEXT{'about_ftp'} = "Transfer plików FTP (pure-ftpd): użytkownicy logują się kontami EasyNAS i mają dostęp do wolumenów.";
$TEXT{'about_ssh'} = "Bezpieczny dostęp powłoki do urządzenia, w tym transfer plików SFTP.";
$TEXT{'about_rsyncd'} = "Demon rsync: wolumeny jako moduły rsync do szybkiej zdalnej synchronizacji i kopii zapasowych.";
$TEXT{'about_tftp'} = "Serwer TFTP: udostępnianie jednego wolumenu przez Trivial FTP, np. dla obrazów PXE i urządzeń sieciowych.";
$TEXT{'about_dlna'} = "Serwer multimediów DLNA/UPnP (minidlna): strumieniowanie muzyki, zdjęć i filmów do telewizorów i odtwarzaczy.";
$TEXT{'about_jellyfin'} = "Serwer multimediów Jellyfin: filmy, seriale, muzyka i zdjęcia w przeglądarce, na telewizorach i telefonach.";
$TEXT{'about_iscsi'} = "Cel iSCSI: obrazy dysków przechowywane na wolumenie jako urządzenia blokowe (LUN) dla inicjatorów iSCSI.";
$TEXT{'about_radius'} = "Serwer FreeRADIUS: centralne uwierzytelnianie urządzeń sieciowych, np. punktów dostępowych Wi-Fi i przełączników.";
$TEXT{'about_lxc'} = "Kontenery Linux (LXC): lekkie kontenery na urządzeniu z terminalem WWW.";
$TEXT{'about_mariadb'} = "Serwer bazy danych MariaDB dla aplikacji wymagających magazynu SQL.";
$TEXT{'about_german'} = "Niemiecki pakiet językowy interfejsu EasyNAS.";
$TEXT{'about_polish'} = "Polski pakiet językowy interfejsu EasyNAS.";
$TEXT{'about_chinese'} = "Pakiet językowy chiński uproszczony dla interfejsu EasyNAS.";
$TEXT{'about_portuguese'} = "Pakiet językowy portugalski (brazylijski) dla interfejsu EasyNAS.";

$TEXT{'settings_channel'} = "Kanał aktualizacji";
$TEXT{'settings_channel_stable'} = "Stabilny";
$TEXT{'settings_channel_stable_help'} = "przetestowane wydania; zalecany";
$TEXT{'settings_channel_testing'} = "Testowy";
$TEXT{'settings_channel_testing_help'} = "wersje przedpremierowe z najnowszymi zmianami; mogą zawierać błędy";
$TEXT{'settings_channel_help'} = "Skąd aktualizowane są EasyNAS i dodatki. Zmiana kanału niczego nie instaluje; aktualizacje z nowego kanału pojawiają się w Dodatkach. Po powrocie do kanału stabilnego nowsze wersje testowe zostają, dopóki kanał stabilny ich nie dogoni.";
$TEXT{'settings_channel_testing_confirm'} = "Wersje testowe są przedpremierowe i mogą zawierać błędy. Przełączyć to urządzenie na kanał testowy?";
$TEXT{'settings_channel_changed'} = "Zmieniono kanał aktualizacji. Trwa sprawdzanie aktualizacji w tle.";
$TEXT{'settings_channel_same'} = "Urządzenie już korzysta z tego kanału.";
$TEXT{'settings_channel_bad'} = "Nieznany kanał aktualizacji.";
$TEXT{'settings_channel_busy'} = "Trwa aktualizacja; zmień kanał po jej zakończeniu.";
$TEXT{'settings_channel_locked'} = "Menedżer pakietów jest zajęty (trwa instalacja lub aktualizacja dodatku). Spróbuj ponownie po jej zakończeniu.";
$TEXT{'settings_channel_failed'} = "Nie udało się zmienić kanału aktualizacji.";
$TEXT{'settings_channel_unreachable'} = "Repozytorium kanału jest nieosiągalne; kanał aktualizacji nie został zmieniony.";
$TEXT{'settings_repos'} = "Skonfigurowane repozytoria";
$TEXT{'settings_repo_name'} = "Nazwa";
$TEXT{'settings_repo_url'} = "URL";
$TEXT{'settings_repo_enabled'} = "Włączone";
$TEXT{'settings_repos_none'} = "Nie znaleziono repozytoriów.";
$TEXT{'settings_bad_hostname'} = "Nazwa hosta składa się z liter, cyfr i '-', w częściach oddzielonych '.'.";
$TEXT{'settings_failed'} = "Nie udało się zapisać ustawień.";
$TEXT{'settings_cert_bad'} = "Plik certyfikatu lub klucza jest nieprawidłowy.";
$TEXT{'settings_cert_mismatch'} = "Certyfikat nie pasuje do klucza.";
$TEXT{'settings_cert_failed'} = "Nie udało się zapisać certyfikatu.";
$TEXT{'addons_q_waiting'} = "Oczekuje";
$TEXT{'addons_q_installing'} = "Instalowanie";
$TEXT{'addons_q_updating'} = "Aktualizowanie";
$TEXT{'addons_q_done'} = "Gotowe";
$TEXT{'addons_q_failed'} = "Niepowodzenie";
$TEXT{'addons_check'} = "Sprawdź aktualizacje";
$TEXT{'addons_checking'} = "Sprawdzanie aktualizacji";
$TEXT{'addons_checked'} = "Sprawdzono aktualizacje.";
$TEXT{'addons_check_failed'} = "Nie udało się sprawdzić aktualizacji w kanale.";
$TEXT{'addons_check_locked'} = "Menedżer pakietów jest zajęty. Sprawdź ponownie po zakończeniu trwającej instalacji lub aktualizacji.";
$TEXT{'addons_unavail_arm'} = "Niedostępne na ARM";
$TEXT{'addons_unavail_arm_tip'} = "Brak wersji dla ARM u autorów oprogramowania.";
$TEXT{'about_phpmyadmin'} = "Zarządzaj bazami MariaDB w przeglądarce za pomocą phpMyAdmin.";
$TEXT{'wizard'} = "Kreator konfiguracji";
$TEXT{'wizard_title'} = "Kreator konfiguracji";
$TEXT{'wizard_step_user'} = "Użytkownik";
$TEXT{'wizard_step_fs'} = "System plików";
$TEXT{'wizard_step_vol'} = "Wolumin";
$TEXT{'wizard_step_share'} = "Udział";
$TEXT{'wizard_step_done'} = "Gotowe";
$TEXT{'wizard_back'} = "Wstecz";
$TEXT{'wizard_skip'} = "Pomiń";
$TEXT{'wizard_exit'} = "Zamknij kreator";
$TEXT{'wizard_finish'} = "Zakończ";
$TEXT{'wizard_skipped'} = "Pominięto";
$TEXT{'wizard_use_this'} = "Użyj";
$TEXT{'wizard_user_intro'} = "Najpierw konto, które będzie korzystać z udziału. Jego nazwą i hasłem logujesz się z komputera.";
$TEXT{'wizard_user_help'} = "Zwykły użytkownik: ma dostęp do swoich udziałów, nie do tego interfejsu. Później możesz nadać mu prawa administratora na stronie Użytkownicy.";
$TEXT{'wizard_user_create'} = "Utwórz użytkownika";
$TEXT{'wizard_user_chosen'} = "Użytkownik: %s";
$TEXT{'wizard_or_existing_user'} = "Lub użyj istniejącego użytkownika:";
$TEXT{'wizard_pick_user'} = "Wybierz użytkownika z listy.";
$TEXT{'wizard_fs_intro'} = "Teraz system plików: dyski, na których będą przechowywane pliki.";
$TEXT{'wizard_fs_disks'} = "Dyski";
$TEXT{'wizard_fs_raid_help'} = "Jeden dysk jest używany bez nadmiarowości. Dwa lub więcej są lustrzane: każdy plik leży na dwóch dyskach, więc awaria jednego niczego nie niszczy (dostępna jest około połowa łącznej pojemności).";
$TEXT{'wizard_fs_name'} = "Nazwa systemu plików";
$TEXT{'wizard_fs_erase'} = "Wymaż wszystko na wybranych dyskach";
$TEXT{'wizard_fs_create'} = "Wymaż dyski i utwórz system plików";
$TEXT{'wizard_fs_chosen'} = "System plików: %s";
$TEXT{'wizard_confirm_erase'} = "Zaznacz pole, aby potwierdzić, że wybrane dyski można wymazać.";
$TEXT{'wizard_disk_not_free'} = "Jeden z wybranych dysków jest w użyciu. Wybierz spośród pokazanych wolnych dysków.";
$TEXT{'wizard_no_disks'} = "Brak wolnych dysków: każdy należy do systemu lub do istniejącego systemu plików. Dodaj dysk albo użyj istniejącego systemu plików.";
$TEXT{'wizard_or_existing_fs'} = "Lub użyj istniejącego systemu plików:";
$TEXT{'wizard_pick_fs'} = "Wybierz system plików z listy.";
$TEXT{'wizard_vol_intro'} = "Następnie wolumin: folder w systemie plików na udostępniane pliki.";
$TEXT{'wizard_vol_name'} = "Nazwa woluminu";
$TEXT{'wizard_vol_fs'} = "Na systemie plików";
$TEXT{'wizard_vol_access'} = "Kto może z niego korzystać";
$TEXT{'wizard_vol_all'} = "Wszyscy użytkownicy";
$TEXT{'wizard_vol_only'} = "Tylko %s";
$TEXT{'wizard_vol_create'} = "Utwórz wolumin";
$TEXT{'wizard_vol_chosen'} = "Wolumin: %s";
$TEXT{'wizard_no_fs'} = "Nie ma jeszcze systemu plików. Wróć o krok, aby go utworzyć.";
$TEXT{'wizard_or_existing_vol'} = "Lub użyj istniejącego woluminu:";
$TEXT{'wizard_pick_vol'} = "Wybierz wolumin z listy.";
$TEXT{'wizard_share_intro'} = "Na koniec udostępnij wolumin w sieci (Samba), aby komputery z Windows, macOS i Linux mogły go otwierać.";
$TEXT{'wizard_share_name'} = "Nazwa udziału";
$TEXT{'wizard_share_vol'} = "Wolumin";
$TEXT{'wizard_share_help'} = "Udział pozwala na odczyt i zapis oraz wymaga nazwy użytkownika i hasła. Samba zostanie uruchomiona i włączona przy starcie.";
$TEXT{'wizard_share_create'} = "Udostępnij";
$TEXT{'wizard_samba_missing'} = "Udostępnianie wymaga dodatku Samba, który nie jest zainstalowany lub jest zbyt stary dla kreatora. Zainstaluj lub zaktualizuj go na stronie Dodatki i wróć tutaj.";
$TEXT{'wizard_open_addons'} = "Otwórz Dodatki";
$TEXT{'wizard_no_vol'} = "Nie ma jeszcze woluminu. Wróć o krok, aby go utworzyć.";
$TEXT{'wizard_done_intro'} = "To wszystko. Skonfigurowano:";
$TEXT{'wizard_connect'} = "Aby otworzyć udział z komputera:";
$TEXT{'wizard_connect_as'} = "Zaloguj się jako %s z hasłem tego konta.";
$TEXT{'vol_bad_name'} = "Nazwa woluminu składa się z liter, cyfr, '.', '_' i '-' i zaczyna się literą, cyfrą lub '_'.";
$TEXT{'vol_bad_owner'} = "Właścicielem musi być istniejący użytkownik i grupa.";
$TEXT{'vol_not_created'} = "Nie utworzono woluminu. Czy system plików jest zamontowany, a nazwa wolna?";
$TEXT{'fs_op_running'} = "Na tym systemie plików trwa operacja w tle; ustawienia są zablokowane do jej zakończenia";
$TEXT{'fs_op_ctl_failed'} = "Nie udało się rozpocząć konwersji.";
$TEXT{'fs_no_op'} = "Na tym systemie plików nie trwa żadna operacja.";
$TEXT{'fs_op_no_pause'} = "Tę operację można tylko zatrzymać, nie wstrzymać.";
$TEXT{'fs_op_ctl_done'} = "Gotowe.";
$TEXT{'vol_not_saved'} = "Nie zmieniono właściciela i uprawnień woluminu.";
$TEXT{'addons_none'} = "Brak zainstalowanych dodatków.";
$TEXT{'addons_updates'} = "Aktualizacje";
$TEXT{'addons_update_all_confirm'} = "Zaktualizować teraz wszystkie dodatki?";
$TEXT{'addons_updating_all'} = "Aktualizowanie wszystkich";
$TEXT{'addons_update_all'} = "Zaktualizuj wszystkie";
$TEXT{'addons_updating_one'} = "Aktualizowanie";
$TEXT{'addons_open'} = "Otwórz";
$TEXT{'addons_delete_confirm'} = "Usunąć ten dodatek?";
$TEXT{'addons_installing'} = "Instalowanie";
$TEXT{'fs_pause'} = "Wstrzymaj";
$TEXT{'fs_stop'} = "Zatrzymaj";
$TEXT{'fs_paused'} = "wstrzymano";
$TEXT{'fs_op_working'} = "trwa...";
$TEXT{'fs_op_locked'} = "Ustawienia systemu plików są zablokowane do zakończenia tej operacji.";
$TEXT{'logs_title'} = "Dzienniki";
$TEXT{'logs_file'} = "Dziennik";
$TEXT{'logs_lines'} = "Wiersze";
$TEXT{'logs_refresh'} = "Odśwież";
$TEXT{'logs_empty'} = "Dziennik jest pusty.";
$TEXT{'settings_snapshots'} = "Liczba przechowywanych migawek aktualizacji";
$TEXT{'settings_snapshots_na'} = "niedostępne (brak migawek)";
$TEXT{'settings_snapshots_help'} = "Ile migawek sprzed i po aktualizacji zachować, zanim starsze zostaną usunięte.";
