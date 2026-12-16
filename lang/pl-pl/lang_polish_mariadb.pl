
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
$TEXT{'mariadb_on_off'} = "WŁ./WYŁ.";
$TEXT{'mariadb_version'} = "Wersja";
$TEXT{'mariadb_port'} = "Port";
$TEXT{'mariadb_databases'} = "Bazy danych";
$TEXT{'mariadb_database'} = "Baza danych";
$TEXT{'mariadb_root_pw'} = "Hasło root";
$TEXT{'mariadb_new_db'} = "Nazwa nowej bazy";
$TEXT{'mariadb_create'} = "Utwórz";
$TEXT{'mariadb_no_db'} = "Brak baz danych.";
$TEXT{'mariadb_not_running'} = "Uruchom usługę MariaDB, aby zarządzać bazami.";
$TEXT{'mariadb_delete_confirm'} = "Usunąć tę bazę? Wszystkie dane zostaną utracone.";
$TEXT{'mariadb_db_created'} = "Utworzono bazę danych.";
$TEXT{'mariadb_db_deleted'} = "Usunięto bazę danych.";
$TEXT{'mariadb_db_failed'} = "Operacja na bazie danych nie powiodła się.";
$TEXT{'mariadb_bad_dbname'} = "Nieprawidłowa nazwa bazy (A-Z a-z 0-9 _ , maks. 64).";
$TEXT{'mariadb_root_pw_help'} = "Ustaw hasło root MariaDB używane przez klientów baz danych. Lokalne zarządzanie urządzeniem działa niezależnie od tego.";
$TEXT{'mariadb_new_pw'} = "Nowe hasło";
$TEXT{'mariadb_confirm_pw'} = "Potwierdź hasło";
$TEXT{'mariadb_set_pw'} = "Ustaw hasło";
$TEXT{'mariadb_pw_changed'} = "Zmieniono hasło root.";
$TEXT{'mariadb_pw_failed'} = "Nie udało się zmienić hasła root.";
$TEXT{'mariadb_pw_empty'} = "Hasło nie może być puste.";
$TEXT{'mariadb_pw_mismatch'} = "Hasła nie są zgodne.";
$TEXT{'mariadb_pw_invalid'} = "Hasło zawiera niedozwolone znaki.";
$TEXT{'mariadb_storage'} = "Magazyn";
$TEXT{'mariadb_storage_help'} = "Bazy danych są przechowywane na woluminie: własnym, mariadb, który EasyNAS tworzy w wybranym systemie plików, albo na jednym z Twoich. Wybranie innego miejsca przenosi je tam. Własny wolumin jest tworzony bez kopiowania przy zapisie, tak jak openSUSE robi to dla własnych baz danych: dzięki temu pliki baz danych pozostają szybkie.";
$TEXT{'mariadb_current_storage'} = "Obecne położenie";
$TEXT{'mariadb_not_chosen'} = "Jeszcze nie wybrano";
$TEXT{'mariadb_pick_volume'} = "Wybierz system plików dla baz danych na karcie Magazyn. MariaDB uruchomi się, gdy go otrzyma.";
$TEXT{'mariadb_on_system_disk'} = "Bazy danych są na dysku systemowym, który aktualizacja oprogramowania wymazuje. Wybierz dla nich system plików na karcie Magazyn.";
$TEXT{'mariadb_save'} = "Zapisz";
$TEXT{'mariadb_storage_confirm'} = "Przenieść teraz bazę? Usługa zostanie uruchomiona ponownie.";
$TEXT{'mariadb_storage_saved'} = "Bazy danych są na %s.";
$TEXT{'mariadb_storage_failed'} = "Nie udało się przenieść baz danych. Przyczyna jest w dzienniku systemu (journalctl -u easynas).";
$TEXT{'mariadb_bad_vol'} = "Wybierz system plików lub wolumin.";
$TEXT{'mariadb_fs_not_mounted'} = "System plików %s nie jest zamontowany.";
$TEXT{'mariadb_fs_not_root'} = "System plików %s musi należeć do roota i nikt inny nie może w nim zapisywać, inaczej ktoś mógłby podmienić wolumin baz danych. Aby to naprawić, jako root: chown root:root %s; chmod 755 %s";
$TEXT{'mariadb_move'} = "Przenieś je tam";
$TEXT{'mariadb_filesystems_page'} = "System plików";
$TEXT{'mariadb_no_fs'} = "Nie ma jeszcze dla nich systemu plików. Najpierw go utwórz:";
$TEXT{'mariadb_location'} = "Przechowuj na";
$TEXT{'mariadb_group_own'} = "Własny wolumin, utworzony w";
$TEXT{'mariadb_group_vols'} = "Jeden z Twoich woluminów";
$TEXT{'mariadb_nowhere'} = "Nie ma jeszcze innego miejsca, do którego można je przenieść. Najpierw utwórz kolejny wolumin lub system plików:";
$TEXT{'mariadb_volumes_page'} = "Woluminy";
$TEXT{'mariadb_vol_not_root'} = "Wolumin %s musi należeć do roota i nikt inny nie może w nim zapisywać, inaczej ktoś mógłby podmienić katalog baz danych. Aby to naprawić, jako root: chown root:root %s; chmod 755 %s";
