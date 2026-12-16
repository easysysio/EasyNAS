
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
$TEXT{'cloudbackup'} = "Backup na nuvem";
$TEXT{'about_cloudbackup_long'} = "Faça backup dos volumes no Google Drive, Box ou Dropbox. A cópia na nuvem acompanha o NAS, em um só sentido: arquivos alterados ou excluídos no NAS ficam na nuvem, em versões com data, pelos dias que você escolher. Nada na nuvem altera o NAS, exceto uma restauração que você iniciar.";
$TEXT{'cloud_accounts'} = "Contas na nuvem";
$TEXT{'cloud_account'} = "Conta";
$TEXT{'cloud_connected_on'} = "Conectada";
$TEXT{'cloud_own_key'} = "chave de app própria";
$TEXT{'cloud_test'} = "Testar";
$TEXT{'cloud_remove'} = "Remover";
$TEXT{'cloud_account_delete_q'} = "Remover esta conta do EasyNAS? Os backups dela na nuvem continuam lá. Para retirar o acesso por completo, remova também o EasyNAS nas configurações da conta no provedor.";
$TEXT{'cloud_no_accounts'} = "Nenhuma conta na nuvem está conectada ainda. Conecte uma para fazer backup nela:";
$TEXT{'cloud_connect'} = "Conectar %s";
$TEXT{'cloud_advanced'} = "Avançado: conectar com a sua própria chave de app";
$TEXT{'cloud_own_key_help'} = "Use isto se o provedor recusar o login (por exemplo, quando o Google diz que o app atingiu o limite de logins) ou se preferir uma chave própria. Crie no provedor um cliente do tipo app para computador (no Google: Google Cloud Console, Google Drive API) e informe o ID e a chave secreta.";
$TEXT{'cloud_provider'} = "Provedor";
$TEXT{'cloud_client_id'} = "ID do cliente";
$TEXT{'cloud_client_secret'} = "Chave secreta do cliente";
$TEXT{'cloud_connect_own'} = "Conectar com esta chave";
$TEXT{'cloud_auth_title'} = "Conectando %s";
$TEXT{'cloud_auth_step1'} = "Abra a página de login, entre e permita o acesso do EasyNAS.";
$TEXT{'cloud_auth_open'} = "Abrir a página de login";
$TEXT{'cloud_auth_step2'} = "Depois o navegador mostra uma página de erro, porque tenta abrir 127.0.0.1 (o seu próprio computador). Isso é esperado.";
$TEXT{'cloud_auth_step3'} = "Copie o endereço inteiro da barra de endereços dessa página e cole aqui:";
$TEXT{'cloud_auth_finish'} = "Concluir a conexão";
$TEXT{'cloud_auth_time'} = "O login espera por 15 minutos.";
$TEXT{'cloud_cancel'} = "Cancelar";
$TEXT{'cloud_auth_ended'} = "O login terminou antes de ser concluído. Conecte a conta de novo.";
$TEXT{'cloud_close'} = "Fechar";
$TEXT{'cloud_backups'} = "Backups";
$TEXT{'cloud_volume'} = "Volume";
$TEXT{'cloud_schedule'} = "Quando";
$TEXT{'cloud_last'} = "Último backup";
$TEXT{'cloud_next'} = "Próximo";
$TEXT{'cloud_encrypted'} = "Criptografado";
$TEXT{'cloud_keep_days'} = "versões antigas mantidas por %d dias";
$TEXT{'cloud_keep_forever'} = "versões antigas mantidas para sempre";
$TEXT{'cloud_never'} = "ainda não";
$TEXT{'cloud_restore_into'} = "Restauração em";
$TEXT{'cloud_run'} = "Fazer backup agora";
$TEXT{'cloud_stop'} = "Parar";
$TEXT{'cloud_edit'} = "Alterar";
$TEXT{'cloud_restore'} = "Restaurar";
$TEXT{'cloud_log'} = "Registro";
$TEXT{'cloud_delete_q'} = "Remover este backup? A cópia dele na nuvem continua lá; exclua-a no provedor se não precisar mais dela.";
$TEXT{'cloud_no_backups'} = "Ainda não há backups.";
$TEXT{'cloud_no_volumes'} = "Ainda não há volume para fazer backup. Crie um primeiro:";
$TEXT{'cloud_volumes_page'} = "Volumes";
$TEXT{'cloud_new_backup'} = "Novo backup";
$TEXT{'cloud_to_account'} = "Para a conta";
$TEXT{'cloud_sched_daily'} = "Todo dia";
$TEXT{'cloud_sched_weekly'} = "Toda semana";
$TEXT{'cloud_sched_manual'} = "Só quando eu pedir";
$TEXT{'cloud_daily_at'} = "Todo dia às %s";
$TEXT{'cloud_weekly_at'} = "Toda(o) %s às %s";
$TEXT{'cloud_when_asked'} = "Quando pedido";
$TEXT{'cloud_day'} = "Dia";
$TEXT{'cloud_hour'} = "Hora";
$TEXT{'cloud_day_help'} = "O dia só vale para o backup semanal. Um backup perdido porque o NAS estava desligado é feito quando ele voltar.";
$TEXT{'cloud_day_0'} = "domingo";
$TEXT{'cloud_day_1'} = "segunda-feira";
$TEXT{'cloud_day_2'} = "terça-feira";
$TEXT{'cloud_day_3'} = "quarta-feira";
$TEXT{'cloud_day_4'} = "quinta-feira";
$TEXT{'cloud_day_5'} = "sexta-feira";
$TEXT{'cloud_day_6'} = "sábado";
$TEXT{'cloud_keep'} = "Manter versões antigas por (dias)";
$TEXT{'cloud_keep_help'} = "Arquivos alterados ou excluídos no NAS ficam na nuvem por esse número de dias. 0 os mantém para sempre (eles ocupam espaço na conta).";
$TEXT{'cloud_bwlimit'} = "Limite de envio (Mbit/s)";
$TEXT{'cloud_bwlimit_help'} = "0 significa sem limite. Um limite deixa espaço na sua conexão de internet para todo o resto.";
$TEXT{'cloud_encrypt'} = "Criptografar o backup";
$TEXT{'cloud_encrypt_warning'} = "Os arquivos e seus nomes são criptografados no NAS antes do envio, então o provedor não consegue lê-los. Sem esta senha ninguém consegue ler o backup, nem o EasyNAS. Anote-a e guarde em um lugar seguro, longe do NAS. Ela não pode ser alterada depois.";
$TEXT{'cloud_password'} = "Senha de criptografia (8 caracteres ou mais)";
$TEXT{'cloud_password_again'} = "A mesma senha de novo";
$TEXT{'cloud_add'} = "Adicionar o backup";
$TEXT{'cloud_save'} = "Salvar";
$TEXT{'cloud_back'} = "Voltar";
$TEXT{'cloud_restore_help'} = "Os arquivos voltam para um novo volume ao lado do original, com o nome dele seguido de -restored e da data. Nada no NAS é sobrescrito. Ao terminar, copie o que precisar e exclua o novo volume na página Volumes.";
$TEXT{'cloud_restore_from'} = "O que restaurar";
$TEXT{'cloud_latest'} = "O backup mais recente";
$TEXT{'cloud_version_of'} = "Arquivos alterados ou excluídos no backup de %s";
$TEXT{'cloud_versions_help'} = "Uma versão antiga contém só os arquivos que um backup daquele momento substituiu ou removeu, como eram antes dele.";
$TEXT{'cloud_restore_start'} = "Restaurar";
$TEXT{'cloud_log_backup'} = "Último backup";
$TEXT{'cloud_log_restore'} = "Última restauração";
$TEXT{'cloud_log_empty'} = "Nada ainda.";
$TEXT{'cloud_result_ok'} = "Concluído";
$TEXT{'cloud_result_failed'} = "Falhou";
$TEXT{'cloud_result_running'} = "Em andamento";
$TEXT{'cloud_result_waiting'} = "Aguardando";
$TEXT{'cloud_result_stopped'} = "Parado";
$TEXT{'cloud_result_interrupted'} = "Interrompido";
$TEXT{'cloud_interrupted'} = "O backup parou antes de terminar, provavelmente porque o NAS foi reiniciado. O próximo backup continua de onde este parou.";
$TEXT{'cloud_restore_interrupted'} = "A restauração parou antes de terminar, provavelmente porque o NAS foi reiniciado. Exclua o volume restaurado e restaure novamente.";
$TEXT{'cloud_bad_provider'} = "Escolha um provedor.";
$TEXT{'cloud_bad_key'} = "O ID ou a chave secreta do cliente não estão certos. Copie-os de novo do provedor.";
$TEXT{'cloud_auth_failed'} = "Não foi possível conectar a conta.";
$TEXT{'cloud_auth_wrong'} = "Esse não é o endereço em que o navegador parou depois que você permitiu o acesso. Copie o endereço inteiro da barra de endereços, começando por http://127.0.0.1.";
$TEXT{'cloud_connected'} = "%s está conectado. Agora você pode adicionar um backup para ele.";
$TEXT{'cloud_bad_account'} = "Escolha uma conta da lista.";
$TEXT{'cloud_account_in_use'} = "Um backup usa esta conta. Remova o backup primeiro.";
$TEXT{'cloud_account_del_failed'} = "Não foi possível remover a conta.";
$TEXT{'cloud_account_deleted'} = "A conta foi removida do EasyNAS.";
$TEXT{'cloud_account_test_failed'} = "A conta não responde. Se continuar assim, remova-a e conecte de novo.";
$TEXT{'cloud_account_ok'} = "%s responde: %s usados de %s, %s livres.";
$TEXT{'cloud_bad_volume'} = "Escolha um volume da lista.";
$TEXT{'cloud_bad_schedule'} = "Confira quando o backup roda, os dias e o limite.";
$TEXT{'cloud_password_rules'} = "A senha de criptografia deve ter de 8 a 128 caracteres.";
$TEXT{'cloud_password_mismatch'} = "As duas senhas não são iguais.";
$TEXT{'cloud_job_exists'} = "Este volume já tem backup nesta conta.";
$TEXT{'cloud_job_add_failed'} = "Não foi possível adicionar o backup.";
$TEXT{'cloud_job_added'} = "O backup foi adicionado. Clique em Fazer backup agora para criar a primeira cópia já.";
$TEXT{'cloud_job_added_enc'} = "O backup criptografado foi adicionado. Guarde bem a senha: sem ela o backup não pode ser lido. Clique em Fazer backup agora para criar a primeira cópia já.";
$TEXT{'cloud_bad_job'} = "Esse backup não existe.";
$TEXT{'cloud_job_set_failed'} = "Não foi possível alterar o backup.";
$TEXT{'cloud_job_saved'} = "Salvo.";
$TEXT{'cloud_deleted'} = "O backup foi removido. A cópia dele na nuvem continua lá.";
$TEXT{'cloud_delete_failed'} = "Não foi possível remover o backup.";
$TEXT{'cloud_started'} = "O backup está começando. Um primeiro backup pode levar horas ou dias, conforme a quantidade de dados e a conexão.";
$TEXT{'cloud_run_failed'} = "Não foi possível iniciar o backup.";
$TEXT{'cloud_stopped'} = "Parado. O próximo backup continua de onde este parou.";
$TEXT{'cloud_stop_failed'} = "Não foi possível parar.";
$TEXT{'cloud_bad_version'} = "Escolha na lista o que restaurar.";
$TEXT{'cloud_restore_failed'} = "Não foi possível iniciar a restauração.";
$TEXT{'cloud_restore_started'} = "A restauração está começando, no novo volume %s.";
$TEXT{'cloud_versions_failed'} = "Não foi possível listar as versões antigas; ainda dá para restaurar o backup mais recente.";
