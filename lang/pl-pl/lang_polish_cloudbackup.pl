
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
$TEXT{'cloudbackup'} = "Kopia w chmurze";
$TEXT{'about_cloudbackup_long'} = "Kopie zapasowe woluminów w Google Drive, Box lub Dropbox. Kopia w chmurze podąża za NAS, tylko w jedną stronę: pliki zmienione lub usunięte na NAS zostają w chmurze, w wersjach z datą, przez wybraną liczbę dni. Nic w chmurze nigdy nie zmienia NAS, poza przywracaniem, które uruchomisz.";
$TEXT{'cloud_accounts'} = "Konta w chmurze";
$TEXT{'cloud_account'} = "Konto";
$TEXT{'cloud_connected_on'} = "Połączono";
$TEXT{'cloud_own_key'} = "własny klucz aplikacji";
$TEXT{'cloud_test'} = "Sprawdź";
$TEXT{'cloud_remove'} = "Usuń";
$TEXT{'cloud_account_delete_q'} = "Usunąć to konto z EasyNAS? Jego kopie w chmurze zostaną. Aby całkiem odebrać dostęp, usuń też EasyNAS w ustawieniach konta u dostawcy.";
$TEXT{'cloud_no_accounts'} = "Nie połączono jeszcze żadnego konta w chmurze. Połącz jedno, aby robić do niego kopie:";
$TEXT{'cloud_connect'} = "Połącz %s";
$TEXT{'cloud_advanced'} = "Zaawansowane: połącz z własnym kluczem aplikacji";
$TEXT{'cloud_own_key_help'} = "Użyj tego, jeśli dostawca odrzuca logowanie (na przykład Google podaje, że aplikacja osiągnęła limit logowań) albo jeśli wolisz własny klucz. Utwórz u dostawcy klienta typu aplikacja komputerowa (w Google: Google Cloud Console, Google Drive API) i wpisz jego identyfikator i klucz tajny.";
$TEXT{'cloud_provider'} = "Dostawca";
$TEXT{'cloud_client_id'} = "Identyfikator klienta";
$TEXT{'cloud_client_secret'} = "Klucz tajny klienta";
$TEXT{'cloud_connect_own'} = "Połącz z tym kluczem";
$TEXT{'cloud_auth_title'} = "Łączenie z %s";
$TEXT{'cloud_auth_step1'} = "Otwórz stronę logowania, zaloguj się i zezwól EasyNAS na dostęp.";
$TEXT{'cloud_auth_open'} = "Otwórz stronę logowania";
$TEXT{'cloud_auth_step2'} = "Przeglądarka pokaże potem stronę błędu, bo próbuje otworzyć 127.0.0.1 (twój własny komputer). Tak ma być.";
$TEXT{'cloud_auth_step3'} = "Skopiuj cały adres z paska adresu tej strony i wklej go tutaj:";
$TEXT{'cloud_auth_finish'} = "Zakończ łączenie";
$TEXT{'cloud_auth_time'} = "Logowanie czeka 15 minut.";
$TEXT{'cloud_cancel'} = "Anuluj";
$TEXT{'cloud_auth_ended'} = "Logowanie wygasło przed zakończeniem. Połącz konto ponownie.";
$TEXT{'cloud_close'} = "Zamknij";
$TEXT{'cloud_backups'} = "Kopie zapasowe";
$TEXT{'cloud_volume'} = "Wolumin";
$TEXT{'cloud_schedule'} = "Kiedy";
$TEXT{'cloud_last'} = "Ostatnia kopia";
$TEXT{'cloud_next'} = "Następna";
$TEXT{'cloud_encrypted'} = "Zaszyfrowana";
$TEXT{'cloud_keep_days'} = "starsze wersje przechowywane %d dni";
$TEXT{'cloud_keep_forever'} = "starsze wersje przechowywane zawsze";
$TEXT{'cloud_never'} = "jeszcze nie";
$TEXT{'cloud_restore_into'} = "Przywracanie do";
$TEXT{'cloud_run'} = "Utwórz kopię teraz";
$TEXT{'cloud_stop'} = "Zatrzymaj";
$TEXT{'cloud_edit'} = "Zmień";
$TEXT{'cloud_restore'} = "Przywróć";
$TEXT{'cloud_log'} = "Dziennik";
$TEXT{'cloud_delete_q'} = "Usunąć tę kopię zapasową? Jej kopia w chmurze zostanie; usuń ją tam, jeśli nie jest już potrzebna.";
$TEXT{'cloud_no_backups'} = "Nie ma jeszcze kopii zapasowych.";
$TEXT{'cloud_no_volumes'} = "Nie ma jeszcze woluminu do skopiowania. Najpierw utwórz jeden:";
$TEXT{'cloud_volumes_page'} = "Woluminy";
$TEXT{'cloud_new_backup'} = "Nowa kopia zapasowa";
$TEXT{'cloud_to_account'} = "Na konto";
$TEXT{'cloud_sched_daily'} = "Codziennie";
$TEXT{'cloud_sched_weekly'} = "Co tydzień";
$TEXT{'cloud_sched_manual'} = "Tylko na żądanie";
$TEXT{'cloud_daily_at'} = "Codziennie o %s";
$TEXT{'cloud_weekly_at'} = "W każdy dzień: %s, o %s";
$TEXT{'cloud_when_asked'} = "Na żądanie";
$TEXT{'cloud_day'} = "Dzień";
$TEXT{'cloud_hour'} = "Godzina";
$TEXT{'cloud_day_help'} = "Dzień liczy się tylko przy kopii cotygodniowej. Kopia pominięta, gdy NAS był wyłączony, wykona się po jego włączeniu.";
$TEXT{'cloud_day_0'} = "niedziela";
$TEXT{'cloud_day_1'} = "poniedziałek";
$TEXT{'cloud_day_2'} = "wtorek";
$TEXT{'cloud_day_3'} = "środa";
$TEXT{'cloud_day_4'} = "czwartek";
$TEXT{'cloud_day_5'} = "piątek";
$TEXT{'cloud_day_6'} = "sobota";
$TEXT{'cloud_keep'} = "Przechowuj starsze wersje przez (dni)";
$TEXT{'cloud_keep_help'} = "Pliki zmienione lub usunięte na NAS zostają w chmurze przez tyle dni. 0 przechowuje je zawsze (zajmują miejsce na koncie).";
$TEXT{'cloud_bwlimit'} = "Limit wysyłania (Mbit/s)";
$TEXT{'cloud_bwlimit_help'} = "0 oznacza brak limitu. Limit zostawia miejsce na łączu internetowym dla wszystkiego innego.";
$TEXT{'cloud_encrypt'} = "Szyfruj kopię";
$TEXT{'cloud_encrypt_warning'} = "Pliki i ich nazwy są szyfrowane na NAS przed wysłaniem, więc dostawca nie może ich odczytać. Bez tego hasła nikt nie odczyta kopii, także EasyNAS. Zapisz je i przechowuj w bezpiecznym miejscu, z dala od NAS. Nie można go później zmienić.";
$TEXT{'cloud_password'} = "Hasło szyfrowania (co najmniej 8 znaków)";
$TEXT{'cloud_password_again'} = "To samo hasło ponownie";
$TEXT{'cloud_add'} = "Dodaj kopię zapasową";
$TEXT{'cloud_save'} = "Zapisz";
$TEXT{'cloud_back'} = "Wstecz";
$TEXT{'cloud_restore_help'} = "Pliki wracają do nowego woluminu obok oryginalnego, nazwanego jak on z dopiskiem -restored i datą. Nic na NAS nie zostanie nadpisane. Potem skopiuj, czego potrzebujesz, i usuń nowy wolumin na stronie Woluminy.";
$TEXT{'cloud_restore_from'} = "Co przywrócić";
$TEXT{'cloud_latest'} = "Najnowsza kopia";
$TEXT{'cloud_version_of'} = "Pliki zmienione lub usunięte przy kopii z %s";
$TEXT{'cloud_versions_help'} = "Starsza wersja zawiera tylko pliki, które kopia w tym czasie zastąpiła lub usunęła, takie, jakie były przedtem.";
$TEXT{'cloud_restore_start'} = "Przywróć";
$TEXT{'cloud_log_backup'} = "Ostatnia kopia";
$TEXT{'cloud_log_restore'} = "Ostatnie przywracanie";
$TEXT{'cloud_log_empty'} = "Na razie nic.";
$TEXT{'cloud_result_ok'} = "Gotowe";
$TEXT{'cloud_result_failed'} = "Błąd";
$TEXT{'cloud_result_running'} = "W toku";
$TEXT{'cloud_result_waiting'} = "Czeka";
$TEXT{'cloud_result_stopped'} = "Zatrzymana";
$TEXT{'cloud_result_interrupted'} = "Przerwana";
$TEXT{'cloud_interrupted'} = "Kopia została przerwana przed ukończeniem, najpewniej z powodu ponownego uruchomienia NAS. Następna kopia będzie kontynuowana od miejsca, w którym ta się zatrzymała.";
$TEXT{'cloud_restore_interrupted'} = "Przywracanie zostało przerwane przed ukończeniem, najpewniej z powodu ponownego uruchomienia NAS. Usuń przywrócony wolumin i przywróć ponownie.";
$TEXT{'cloud_bad_provider'} = "Wybierz dostawcę.";
$TEXT{'cloud_bad_key'} = "Identyfikator lub klucz tajny są nieprawidłowe. Skopiuj je ponownie od dostawcy.";
$TEXT{'cloud_auth_failed'} = "Nie udało się połączyć konta.";
$TEXT{'cloud_auth_wrong'} = "To nie jest adres, na którym przeglądarka zatrzymała się po zezwoleniu na dostęp. Skopiuj cały adres z paska adresu, zaczynający się od http://127.0.0.1.";
$TEXT{'cloud_connected'} = "%s jest połączone. Możesz teraz dodać do niego kopię zapasową.";
$TEXT{'cloud_bad_account'} = "Wybierz konto z listy.";
$TEXT{'cloud_account_in_use'} = "Kopia zapasowa używa tego konta. Najpierw usuń kopię.";
$TEXT{'cloud_account_del_failed'} = "Nie udało się usunąć konta.";
$TEXT{'cloud_account_deleted'} = "Konto zostało usunięte z EasyNAS.";
$TEXT{'cloud_account_test_failed'} = "Konto nie odpowiada. Jeśli tak zostanie, usuń je i połącz ponownie.";
$TEXT{'cloud_account_ok'} = "%s odpowiada: zajęte %s z %s, wolne %s.";
$TEXT{'cloud_bad_volume'} = "Wybierz wolumin z listy.";
$TEXT{'cloud_bad_schedule'} = "Sprawdź, kiedy działa kopia, liczbę dni i limit.";
$TEXT{'cloud_password_rules'} = "Hasło szyfrowania musi mieć od 8 do 128 znaków.";
$TEXT{'cloud_password_mismatch'} = "Hasła nie są takie same.";
$TEXT{'cloud_job_exists'} = "Ten wolumin jest już kopiowany na to konto.";
$TEXT{'cloud_job_add_failed'} = "Nie udało się dodać kopii zapasowej.";
$TEXT{'cloud_job_added'} = "Kopia zapasowa została dodana. Kliknij Utwórz kopię teraz, aby od razu zrobić pierwszą.";
$TEXT{'cloud_job_added_enc'} = "Zaszyfrowana kopia została dodana. Przechowuj hasło bezpiecznie: bez niego kopii nie da się odczytać. Kliknij Utwórz kopię teraz, aby od razu zrobić pierwszą.";
$TEXT{'cloud_bad_job'} = "Nie ma takiej kopii zapasowej.";
$TEXT{'cloud_job_set_failed'} = "Nie udało się zmienić kopii zapasowej.";
$TEXT{'cloud_job_saved'} = "Zapisano.";
$TEXT{'cloud_deleted'} = "Kopia zapasowa została usunięta. Jej kopia w chmurze zostaje.";
$TEXT{'cloud_delete_failed'} = "Nie udało się usunąć kopii zapasowej.";
$TEXT{'cloud_started'} = "Kopia się rozpoczyna. Pierwsza kopia może trwać godziny lub dni, zależnie od ilości danych i łącza.";
$TEXT{'cloud_run_failed'} = "Nie udało się uruchomić kopii.";
$TEXT{'cloud_stopped'} = "Zatrzymano. Następna kopia będzie kontynuować od miejsca, w którym ta się zatrzymała.";
$TEXT{'cloud_stop_failed'} = "Nie udało się zatrzymać.";
$TEXT{'cloud_bad_version'} = "Wybierz z listy, co przywrócić.";
$TEXT{'cloud_restore_failed'} = "Nie udało się uruchomić przywracania.";
$TEXT{'cloud_restore_started'} = "Przywracanie się rozpoczyna, do nowego woluminu %s.";
$TEXT{'cloud_versions_failed'} = "Nie udało się wyświetlić starszych wersji; najnowszą kopię nadal można przywrócić.";
