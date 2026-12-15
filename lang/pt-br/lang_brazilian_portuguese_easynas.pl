
# lang_brazilian_portuguese_easynas.pl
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
$TEXT{'please_wait'} = "Por favor, aguarde...";
$TEXT{'not_authorized'} = "Você não está autorizado a usar esta função";
$TEXT{'edit'} = "Editar";
$TEXT{'delete'} = "Eliminar";
$TEXT{'about'} = "Sobre";
$TEXT{'save'} = "Salvar";
$TEXT{'reset'} = "Redefinir";
$TEXT{'create'} = "Criar";
$TEXT{'add'} = "Adicionar";
$TEXT{'easynas_url'} = "https://easynas.org";
$TEXT{'running'} = "Executando em";
$TEXT{'close'} = "Fechar";

#### Types ####
$TEXT{'storage'} = "Armazenamento";
$TEXT{'system'} = "Sistema";
$TEXT{'sharing'} = "Compartilhamento de Arquivos";
$TEXT{'services'} = "Serviços";
$TEXT{'multimedia'} = "Multimídia";
$TEXT{'realm'} = "Domínio (realm)";


#####   Login #####
$TEXT{'login'} = "Login";
$TEXT{'login_to_easynas'} = "Entrar no EasyNAS";
$TEXT{'login_username'} = "Nome de usuário";
$TEXT{'login_password'} = "Senha";
$TEXT{'login_remember_me'} = "Lembrar de mim";

######  Dashboard ######
$TEXT{'dashboard'} = "Painel";
$TEXT{'dashboard_view_details'} = "Ver detalhes";
$TEXT{'dashboard_update_available'} = "Há atualizações disponíveis para o EasyNAS e seus complementos.";
$TEXT{'dashboard_update_here'} = "Abrir Complementos";
$TEXT{'dashboard_drives'} = "Discos";
$TEXT{'dashboard_filesystems'} = "Sistemas de arquivos";
$TEXT{'dashboard_users'} = "Usuários";
$TEXT{'dashboard_volumes'} = "Volumes";
$TEXT{'dashboard_disk'} = "Disco";
$TEXT{'dashboard_filesystem'} = "Sistema de arquivos";
$TEXT{'dashboard_failed'} = "Com falha";
$TEXT{'dashboard_used'} = "Usado";
$TEXT{'dashboard_system'} = "Sistema";
$TEXT{'dashboard_free'} = "Livre";
$TEXT{'dashboard_good'} = "Bom";
$TEXT{'dashboard_degreded'} = "Degradado";
$TEXT{'dashboard_update_available'} = "Há atualizações disponíveis para o EasyNAS e seus complementos.";
$TEXT{'dashboard_click_here'} = " clique aqui para atualizar";
$TEXT{'dashboard_cpu'} = "CPU";
$TEXT{'dashboard_cores'} = "núcleos";
$TEXT{'dashboard_load'} = "Carga";
$TEXT{'dashboard_memory'} = "Memória";
$TEXT{'dashboard_memory_available'} = "Disponível";
$TEXT{'dashboard_swap'} = "Swap";

#### Search ####
$TEXT{'search'} = "Pesquisa";

#### System Info ####
$TEXT{'sysinfo'} = "Informações do sistema";
$TEXT{'cpu'} = "CPU";
$TEXT{'vendor'} = "Fornecedor";
$TEXT{'model'} = "Modelo";
$TEXT{'cache_size'} = "Tamanho Cache";
$TEXT{'speed'} = "Velocidade";
$TEXT{'os'} = "SO";
$TEXT{'architecture'} = "Arquitetura";
$TEXT{'firmware'} = "Firmware";
$TEXT{'filesystem'} = "Sistema de Arquivos";
$TEXT{'memory'} = "Memória";
$TEXT{'total_memory'} = "Memória Total";
$TEXT{'free_memory'} = "Memória Livre";
$TEXT{'total_swap_memory'} = "Memória de Troca Total";
$TEXT{'free_swap_memory'} = "Memória de Troca Livre";

#### Settings ####
$TEXT{'settings'} = "Configurações";
$TEXT{'settings_date_time'} = "Data / Hora";
$TEXT{'settings_date'} = "Data";
$TEXT{'settings_time'} = "Hora";
$TEXT{'settings_date_help'} = "O ajuste manual é para quando o NTP não está em uso; caso contrário o NTP ressincroniza o relógio.";
$TEXT{'settings_date_set'} = "Data e hora atualizadas.";
$TEXT{'settings_cert'} = "Certificado";
$TEXT{'settings_cert_current'} = "Certificado atual";
$TEXT{'settings_cert_file'} = "Certificado (PEM)";
$TEXT{'settings_key_file'} = "Chave privada (PEM, opcional)";
$TEXT{'settings_cert_help'} = "Envie um certificado e uma chave correspondentes. O servidor web reinicia para aplicá-los.";
$TEXT{'settings_cert_uploaded'} = "Certificado enviado. Reiniciando para aplicar...";
$TEXT{'no_cert'} = "Nenhum certificado localizado";
$TEXT{'settings_repo'} = "Repositório";
$TEXT{'settings_hostname'} = "Nome do host";
$TEXT{'settings_port'} = "Porta";
$TEXT{'settings_save'} = "Salvar";
$TEXT{'settings_reset'} = "Redefinir";
$TEXT{'settings_bad_port'} = "Porta inválida";
$TEXT{'settings_saved'} = "As novas configurações foram salvas. Pode ser necessário reiniciar para que tenham efeito.";

$TEXT{'change_settings_in_progress'} = "Alteração de configurações em progresso...";
$TEXT{'cert_details'} = "Detalhes do Certificado";
$TEXT{'no_cert'} = "Nenhum certificado localizado";
$TEXT{'bad_cert'} = "Certificado inválido";
$TEXT{'upload'} = "Envio";
$TEXT{'error_updating_date'} = "Atualização de Data/Hora errada";
$TEXT{'error_settings_demo'} = "Não é possivel alterar as configurações em site demonstração.";
$TEXT{'enabled'} = "Ativado";
$TEXT{'disabled'} = "Desativado";
$TEXT{'enable'} = "Ativar";
$TEXT{'disable'} = "Desativar";

#### User Profile ####
$TEXT{'user_profile'} = "Perfil do usuário";
$TEXT{'sign_out'} = "Sair";
$TEXT{'profile_change_password'} = "Alterar senha";
$TEXT{'profile_current'} = "Senha atual";
$TEXT{'profile_new'} = "Nova senha";
$TEXT{'profile_retype'} = "Repita a nova senha";
$TEXT{'profile_shares_note'} = "Esta também é a sua senha para os compartilhamentos de arquivos (Samba, SSH, FTP).";
$TEXT{'profile_empty'} = "Digite uma nova senha.";
$TEXT{'profile_mismatch'} = "As novas senhas não coincidem.";
$TEXT{'profile_wrong_current'} = "A senha atual não está correta.";
$TEXT{'profile_failed'} = "Não foi possível alterar a senha.";
$TEXT{'profile_changed'} = "Sua senha foi alterada.";
$TEXT{'profile_changed_shares'} = "Sua senha foi alterada. Ela também é a sua senha para os compartilhamentos de arquivos (Samba, SSH, FTP).";
$TEXT{'login_locked'} = "Muitas tentativas de entrada sem sucesso. Tente novamente em %d minuto(s).";


#### Backup ####
$TEXT{'backup_restore'} = "Backup e Restauração";
$TEXT{'backup'} = "Backup";
$TEXT{'restore'} = "Restaurar";
$TEXT{'file_name'} = "Nome do arquivo";
$TEXT{'backup_failed'} = "Falha no backup";
$TEXT{'backup_completed'} = "Backup concluído com sucesso";
$TEXT{'restore_failed'} = "Falha na restauração";
$TEXT{'testore_completed'} = "Restauração concluída";

#### Network settings ####
$TEXT{'network_setting'} = "Configurações de rede";
$TEXT{'network_interface'} = "Interface";
$TEXT{'network_type'} = "Tipo";
$TEXT{'network_state'} = "Estado";
$TEXT{'network_speed'} = "Velocidade";
$TEXT{'network_connection_type'} = "Tipo de conexão";
$TEXT{'network_ip'} = "Endereço IP";
$TEXT{'network_subnet'} = "Máscara de sub-rede";
$TEXT{'network_gateway'} = "Gateway";
$TEXT{'network_dns1'} = "DNS primário";
$TEXT{'network_dns2'} = "DNS secundário";
$TEXT{'network_domain'} = "Domínio";
$TEXT{'network_actions'} = "Ações";
$TEXT{'network_edit'} = "Editar";
$TEXT{'network_static'} = "Estático";
$TEXT{'network_dhcp'} = "DHCP";
$TEXT{'network_saved'} = "Endereço IP alterado";
$TEXT{'network_failed_to_save'} = "Falha ao alterar as configurações de IP";
$TEXT{'network_moving'} = "O endereço do EasyNAS está sendo alterado. Esta página será aberta no novo endereço em alguns segundos:";
$TEXT{'network_moving_sign_in'} = "O navegador pode avisar novamente sobre o certificado, e será preciso entrar de novo.";
$TEXT{'network_moving_dhcp'} = "O EasyNAS está obtendo o endereço por DHCP. Se esta página não voltar, o endereço mudou: o menu do console do EasyNAS mostra o novo.";
$TEXT{'network_manager_down'} = "O gerenciador de rede não está em execução";
$TEXT{'network_settings_can_not_change'} = "As configurações de rede não podem ser alteradas";
$TEXT{'network_click_here_to_activate'} = "Clique aqui para ativar";

$TEXT{'error_ip_demo'} = "Não pode alterar IP no site demonstração";
$TEXT{'network_restart'} = "Reinicie o servidor EasyNAS para que as alterações sejam aceitas.";


#### Scheduler ##########
$TEXT{'scheduler'} = "Agendador";
$TEXT{'snapshots'} = "Snapshots";
$TEXT{'syncs'} = "Syncs Remota";
$TEXT{'scrubs'} = "Sistema de Arquivos Scrub";
$TEXT{'powers'} = "Controle de Energia";
$TEXT{'create_sc'} = "Criar Agendador";
$TEXT{'schedule_snapshot'} = "Agenda Snapshot";
$TEXT{'schedule_sync'} = "Agenda Sync Remota";
$TEXT{'schedule_scrub'} = "Agenda Scrub";
$TEXT{'schedule_power'} = "Agenda de Controle de Energia";
$TEXT{'no_vol_selected'} = "Nenhum volume foi selecionado";
$TEXT{'sc_exists'} = "Nome do agendador já existe";
$TEXT{'control_type'} = "Tipo de Controle";
$TEXT{'error_restarting_sc'} = "Erro de inicialização do agendador";
$TEXT{'delete_sc'} = "Eliminar Agendador";
$TEXT{'error_deleting_sc'} = "Erro ao eliminar agendador";
$TEXT{'update_sc'} = "Atualizar Agendador";
$TEXT{'sc_name'} = "Nome";
$TEXT{'remote_system'} = "Sistema Remoto";
$TEXT{'time'} = "Hora";
$TEXT{'date'} = "Data";
$TEXT{'day_of_week'} = "Dia da semana";
$TEXT{'sc'} = "AGENDA";
$TEXT{'scs'} = "Agendas";
$TEXT{'sc_name'} = "Nome";
$TEXT{'sc_task'} = "Tarefa";
$TEXT{'vol_name'} = "Nome Volume";
$TEXT{'fs_name'} = "Nome";
$TEXT{'fs_delete'} = "Excluir sistema de arquivos";
$TEXT{'weekday'} = "Dia Semana";
$TEXT{'delete_sc?'} = "Tem certeza de que deseja eliminar o agendador ?";

### NETWORK ###
$TEXT{'network_settings'} = "Configurações de rede";
$TEXT{'network_interfaces'} = "Interface de rede";
$TEXT{'interface'} = "Interface";
$TEXT{'state'} = "Estado";
$TEXT{'broadcast'} = "Broadcast";
$TEXT{'net_mask'} = "Máscara";
$TEXT{'hardware_mac'} = "Endereço MAC";
$TEXT{'dhcp'} = "DHCP";
$TEXT{'static'} = "Estático";
$TEXT{'ip_address'} = "Endereço IP";
$TEXT{'subnet_mask'} = "Máscara de sub-rede";
$TEXT{'gateway'} = "Gateway";
$TEXT{'domain'} = "Domínio";
$TEXT{'pri_dns'} = "DNS primário";
$TEXT{'sec_dns'} = "DNS secundário";
$TEXT{'state_up'} = "Ativa";
$TEXT{'state_down'} = "Inativa";
$TEXT{'error_ip_demo'} = "Não pode alterar IP no site demonstração";
$TEXT{'network_restart'} = "Reinicie o servidor EasyNAS para que as alterações sejam aceitas.";

#### Realm ####
$TEXT{'computers'} = "Computadores";
$TEXT{'computers_manager'} = "Gerenciador de computadores";


#### Monitor ####
$TEXT{'cpu'} = "CPU";
$TEXT{'memory'} = "Memória";
$TEXT{'disk_io'} = "E/S de disco";
$TEXT{'network_band'} = "Largura de banda de rede";


#### Power Managment ####
$TEXT{'power_management'} = "Gerenciamento de Energia";
$TEXT{'shutdown_restart'} = "Desligar / Reiniciar";
$TEXT{'power_restart'} = "Reiniciar";
$TEXT{'power_shutdown'} = "Desligar";
$TEXT{'power_restarting'} = "O dispositivo está reiniciando...";
$TEXT{'power_shuttingdown'} = "O dispositivo está desligando...";
$TEXT{'power_restart_confirm'} = "Reiniciar o dispositivo agora?";
$TEXT{'power_shutdown_confirm'} = "Desligar o dispositivo agora?";
$TEXT{'error_restart_demo'} = "Não é possivel reiniciar em site demonstração";
$TEXT{'restart_system'} = "Reiniciando o sistema...";
$TEXT{'error_shutdown_demo'} = "Não é possivel desligar em site demonstração";
$TEXT{'shutdown_system'} = "Desligando o sistema...";
$TEXT{'execute_immediately'} = "Execute a reinicialização/desligamento do sistema imediatamente!";
$TEXT{'restart'} = "Reiniciar";
$TEXT{'shutdown'} = "Desligar";
$TEXT{'close_service'} = "Encerrando serviços.....";
$TEXT{'close_fs'} = "Desmontando sistemas de arquivos.....";
$TEXT{'restart_are_u_sure'} = "Tem certeza de que deseja reiniciar?";
$TEXT{'restart_help'} = "Você está prestes a reiniciar o EasyNAS<br>Salve todos os seus arquivos e feche os serviços abertos<br><br>Clique em Reiniciar quando estiver pronto";
$TEXT{'shutdown_help'} = "Você está prestes a desligar o EasyNAS<br>Salve todos os seus arquivos e feche os serviços abertos<br><br>Clique em Desligar quando estiver pronto";

#### Firmware ####
$TEXT{'firmware'} = "Firmware";
$TEXT{'firmware_name'} = "Nome";
$TEXT{'firmware_desc'} = "Descrição";
$TEXT{'firmware_new'} = "Nova versão";
$TEXT{'firmware_current'} = "Versão atual";
$TEXT{'firmware_actions'} = "Ações";
$TEXT{'firmware_update_r_u_sure'} = "Tem certeza de que deseja atualizar?";
$TEXT{'firmware_update'} = "Atualizar";
$TEXT{'firmware_update_available'} = "Novas atualizações disponíveis";
$TEXT{'firmware_here'} = " clique aqui para atualizar";
$TEXT{'firmware_refresh'} = "Recarregar";
$TEXT{'firmware_refreshed'} = "Repositórios recarregados";
$TEXT{'firmware_noupdate'} = "Nenhuma atualização disponível";
$TEXT{'firmware_update_success'} = "Atualização concluída com sucesso";
$TEXT{'firmware_update_failed'} = "Falha na atualização";
$TEXT{'firmware_updating'} = "Atualização do sistema em execução em segundo plano...";
$TEXT{'firmware_phase_down'} = "baixando";
$TEXT{'firmware_phase_inst'} = "instalando";
$TEXT{'firmware_phase_prep'} = "preparando";

#### Addons #####
$TEXT{'addons'} = "Complementos";
$TEXT{'addons_sharing'} = "Compartilhamento de Arquivos";
$TEXT{'addons_storage'} = "Armazenamento e Backup";
$TEXT{'addons_multimedia'} = "Multimídia";
$TEXT{'addons_services'} = "Serviços";
# Addon grid category labels, keyed by package group code (easynas-<group>-*).
$TEXT{'addons_fs'} = "Compartilhamento de Arquivos";
$TEXT{'addons_mm'} = "Multimídia";
$TEXT{'addons_srv'} = "Serviço";
$TEXT{'addons_stg'} = "Armazenamento";
$TEXT{'addons_easynas'} = "EasyNAS";
$TEXT{'addons_lang'} = "Idioma";
$TEXT{'addons_other'} = "Outros aplicativos";
$TEXT{'addons_name'} = "Nome do complemento";
$TEXT{'addons_version'} = "Versão";
$TEXT{'addons_update'} = "Atualizar";
$TEXT{'addons_delete'} = "Excluir";
$TEXT{'addons_status'} = "Status";
$TEXT{'addons_desc'} = "Descrição";
$TEXT{'addons_actions'} = "Ações";
$TEXT{'addons_install'} = "Instalar";
$TEXT{'addons_delete'} = "Excluir";
$TEXT{'addons_update'} = "Atualizar";
$TEXT{'addons_install?'} = "Instalar o complemento?";
$TEXT{'addons_update?'} = "Atualizar o complemento?";
$TEXT{'addons_delete?'} = "Excluir o complemento?";
$TEXT{'addons_info'} = "Informações";
$TEXT{'addons_installed'} = "Complemento instalado com sucesso";
$TEXT{'addons_not_installed'} = "Erro ao instalar o complemento";
$TEXT{'addons_notinst'} = "não instalado";
$TEXT{'addons_deleted'} = "Complemento removido com sucesso";
$TEXT{'addons_not_deleted'} = "Erro ao remover o complemento";
$TEXT{'addons_updated'} = "Complemento atualizado com sucesso";
$TEXT{'addons_not_updated'} = "Erro ao atualizar o complemento";
$TEXT{'addons_close'} = "Fechar";
$TEXT{'addons_details'} = "Detalhes";
$TEXT{'addons_version'} = "Versão";
$TEXT{'addons_nodesc'} = "Nenhuma descrição disponível.";


$TEXT{'firmware_upgrade'} = "Atualização de firmware";
$TEXT{'lang'} = "Idioma";
$TEXT{'other_apps'} = "Outros aplicativos";
$TEXT{'component'} = "Componente";
$TEXT{'author'} = "Autor";
$TEXT{'version'} = "Versão";
$TEXT{'current_version'} = "Versão atual";
$TEXT{'new_version'} = "Nova versão";
$TEXT{'package_name'} = "Nome do pacote";
$TEXT{'update'} = "Atualizar";
$TEXT{'refresh'} = "Recarregar";
$TEXT{'refresh_failed'} = "Falha ao recarregar";
$TEXT{'installed_version'} = "Versão instalada";
$TEXT{'current_version'} = "Versão atual";
$TEXT{'install_addon'} = "Instalar complemento";
$TEXT{'uninstall_addon'} = "Desinstalar complemento";
$TEXT{'upgrade_addon'} = "Atualizar complemento";
$TEXT{'check_for_update'} = "Verifique por atualização";
$TEXT{'cheking_firmware_availble'} = "Verificando firmware mais recente disponível em EasyNAS...";
$TEXT{'latest_firmware'} = "Seu sistema possui a última versão disponível do firmware";
$TEXT{'download_latest_version_here'} = "Baixe a última versão <a href=https://repo.easysys.io/easynas target=New_Page>aqui</a>";
$TEXT{'upgrade_in_progress'} = "Atualização em progresso...";
$TEXT{'downloading_firmware'} = "Baixando o firmware...";
$TEXT{'installing_new_firmware'} = "Instalando novo firmware...";
$TEXT{'firmware_upgraded'} = "Atualização do firmware com sucesso!";
$TEXT{'error_upgrading'} = "Erro na atualização do firmware - Tente novamente mais tarde, por favor.";
$TEXT{'error_connecting'} = "Erro ao conectar ao repositório do EasyNAS, tente novamente mais tarde";
$TEXT{'failed_to_refresh_repo'} = "Falha ao recarregar o repositório do EasyNAS. Tente novamente mais tarde";
$TEXT{'failed_to_install_addon'} = "Falha ao instalar o complemento";
$TEXT{'refresh_repo'} = "Recarregar repositório";
$TEXT{'failed_to_delete_addon'} = "Falha ao remover o complemento";
$TEXT{'install_addon?'} = "Instalar o complemento?";
$TEXT{'update_addon?'} = "Atualizar o complemento?";
$TEXT{'delete_addon?'} = "Excluir o complemento?";
$TEXT{'update_all'} = "Atualizar tudo";
$TEXT{'firmware_refreshed'} = "Repositórios recarregados";
$TEXT{'firmware_not_refreshed'} = "Erro ao recarregar os repositórios";

#### Disk ####
$TEXT{'disk_manager'} = "Gerenciador de Disco";
$TEXT{'disk'} = "Disco";
$TEXT{'disk_size'} = "Tamanho";
$TEXT{'disk_status'} = "Status";
$TEXT{'disk_type'} = "Tipo";
$TEXT{'disk_health'} = "Saúde";
$TEXT{'disk_model'} = "Modelo";
$TEXT{'disk_serial'} = "Número de série";
$TEXT{'disk_firmware'} = "Firmware";
$TEXT{'disk_actions'} = "Ações";
$TEXT{'disk_free'} = "Livre";
$TEXT{'disk_used'} = "Usado";
$TEXT{'disk_system'} = "Sistema";
$TEXT{'disk_bad'} = "Defeituoso";
$TEXT{'disk_good'} = "Bom";
$TEXT{'disk_unknown'} = "Desconhecido";
$TEXT{'disk_format_are_u_sure'} = "Formatar este disco? Tudo o que há nele será apagado.";
$TEXT{'disk_format'} = "Formatar";
$TEXT{'disk_settings'} = "Configurações de Disco";
$TEXT{'disk_format_success'} = "Disco formatado com sucesso";
$TEXT{'disk_format_failed'} = "Falha ao formatar o disco";
$TEXT{'disk_write_io_errs'} = "Erros de gravação";
$TEXT{'disk_read_io_errs'} = "Erros de leitura";
$TEXT{'disk_flush_io_errs'} = "Erros de flush";
$TEXT{'disk_corruption_errs'} = "Erros de corrupção";
$TEXT{'disk_generation_errs'} = "Erros de geração";
$TEXT{'disk_clean_errs'} = "Limpar erros";
$TEXT{'disk_clean_errs_success'} = "Erros limpos";
$TEXT{'disk_clean_errs_failed'} = "Falha ao limpar os erros";
$TEXT{'disk_close'} = "Fechar";

#### File System ####
$TEXT{'fs'} = "Sistema de Arquivos";
$TEXT{'fs_create'} = "Criar sistema de arquivos";
$TEXT{'fs_name'} = "Nome";
$TEXT{'fs_raid_level'} = "Nível de RAID";
$TEXT{'fs_compression'} = "Compressão";
$TEXT{'fs_ssd_optimization'} = "Otimização para SSD";
$TEXT{'fs_auto_defrag'} = "Desfragmentação automática";
$TEXT{'fs_auto_mount'} = "Montagem automática";
$TEXT{'fs_add'} = "Adicionar sistema de arquivos";
$TEXT{'fs_reset'} = "Redefinir";
$TEXT{'fs_used'} = "Usado";
$TEXT{'fs_status'} = "Status";
$TEXT{'fs_drives'} = "Discos";
$TEXT{'fs_health'} = "Saúde";
$TEXT{'fs_readonly'} = "Somente leitura";
$TEXT{'fs_read&write'} = "Leitura e gravação";
$TEXT{'fs_filesystem_contain_vol'} = "O sistema de arquivos contém volumes";
$TEXT{'fs_failed_changing_label'} = "Não foi possível alterar o rótulo do sistema de arquivos";
$TEXT{'fs_invalid_name'} = "Nome inválido: use apenas letras, dígitos, hífen e sublinhado";
$TEXT{'fs_busy'} = "O sistema de arquivos ainda está em uso (arquivos abertos). Feche-os ou reinicie os serviços de compartilhamento e tente novamente";
$TEXT{'fs_name_changed'} = "O nome do sistema de arquivos foi alterado";
$TEXT{'fs_umount_first'} = "O sistema de arquivos precisa ser desmontado antes de alterar o nome";
$TEXT{'fs_failed_formating_disk'} = "Falha ao formatar os discos";
$TEXT{'fs_failed_creating_dir'} = "Falha ao criar o diretório";
$TEXT{'fs_failed_mounting'} = "Falha ao montar o sistema de arquivos";
$TEXT{'fs_mounted'} = "Sistema de arquivos montado";
$TEXT{'fs_size'} = "Tamanho";
$TEXT{'fs_better'} = "Melhor";
$TEXT{'fs_faster'} = "Mais rápida";
$TEXT{'fs_optimized'} = "Otimizada";
$TEXT{'fs_none'} = "Nenhuma";
$TEXT{'fs_mount'} = "Montar";
$TEXT{'fs_unmount'} = "Desmontar";
$TEXT{'fs_delete?'} = "Excluir o sistema de arquivos?";
$TEXT{'fs_change_settings'} = "Alterar configurações";

$TEXT{'cancel'} = "Cancelar";
$TEXT{'resume'} = "Retomar";
$TEXT{'snapshot'} = "Snapshot";
$TEXT{'filesystems'} = "Sistemas de arquivos";
$TEXT{'fs_manager'} = "Gerenciador Sistema de Arquivos";
$TEXT{'better'} = "Melhor";
$TEXT{'faster'} = "Mais rápida";
$TEXT{'none'} = "Nenhuma";
$TEXT{'health'} = "Saúde";
$TEXT{'logs'} = "Registros";
$TEXT{'good'} = "Bom";
$TEXT{'degraded'} = "Degradado";
$TEXT{'disk_errors'} = "Erros de disco";
$TEXT{'insufficient'} = "Discos insuficientes";
$TEXT{'damaged'} = "Dados danificados";
$TEXT{'one_copy'} = "Cópias faltando";
$TEXT{'fs_checked'} = "Verificado em";
$TEXT{'fs_not_checked'} = "Ainda não verificado";
$TEXT{'fs_check'} = "Verificação de saúde";
$TEXT{'fs_check_about'} = "Uma verificação lê tudo o que está nos discos e compara com as somas de verificação, para encontrar dados danificados antes que você precise deles. O que tem uma cópia boa (RAID 1, 10, 5 ou 6) é reparado.";
$TEXT{'fs_check_last'} = "Última verificação";
$TEXT{'fs_check_damaged'} = "Alguns dados estão danificados e não puderam ser reparados. Exclua os arquivos abaixo ou restaure-os de um backup e verifique novamente.";
$TEXT{'fs_check_nofiles'} = "Não se sabe quais são os arquivos: o log do sistema não indicou nenhum.";
$TEXT{'fs_check_fixed'} = "Erros foram encontrados e reparados. Se acontecer de novo, um disco pode estar falhando.";
$TEXT{'fs_check_ok'} = "Nenhum erro.";
$TEXT{'fs_check_every'} = "Verificar automaticamente";
$TEXT{'fs_check_weekly'} = "Toda semana";
$TEXT{'fs_check_monthly'} = "Todo mês";
$TEXT{'fs_check_quarterly'} = "A cada três meses";
$TEXT{'fs_check_never'} = "Nunca";
$TEXT{'fs_check_when'} = "Começa às 2:00 da madrugada ou quando o NAS for ligado novamente. Pode levar horas em discos grandes; o sistema de arquivos pode ser usado enquanto isso.";
$TEXT{'fs_check_now'} = "Verificar agora";
$TEXT{'fs_check_saved'} = "Salvo.";
$TEXT{'fs_check_not_saved'} = "Não foi possível salvar a frequência de verificação do sistema de arquivos.";
$TEXT{'remove_hd'} = "Remover HD";
$TEXT{'replace_hd'} = "Substituir disco";
$TEXT{'source_hd'} = "Disco de origem";
$TEXT{'target_hd'} = "Disco de destino";
$TEXT{'failed_to_remove_hd'} = "Falha ao remover HD";
$TEXT{'fs_hd_removed'} = "Disco removido com sucesso";
$TEXT{'fs_hd_added'} = "Disco adicionado com sucesso";
$TEXT{'fs_hd_replaced'} = "Disco substituído com sucesso";
$TEXT{'fs_failed_to_replace'} = "Falha ao substituir o disco";
$TEXT{'add_hd'} = "Adiciona Disco Rígido";
$TEXT{'failed_to_add_HD'} = "Falha ao adicionar HD";
$TEXT{'repair_hd'} = "Reparar HD";
$TEXT{'fs_need_to_be_unmounted'} = "Sistema de Arquivos necessita ser desmontado";
$TEXT{'fs_need_to_be_mounted'} = "O sistema de arquivos precisa estar montado";
$TEXT{'check&repair_hd'} = "Verifica e Repara HD";
$TEXT{'create_fs'} = "Criar Sistema de Arquivos";
$TEXT{'fs_deleted'} = "Sistema de arquivos excluído com sucesso";
$TEXT{'no_disks_were_selected'} = "Discos não foram selecionados";
$TEXT{'no_fs_name_was_entered'} = "Nenhum nome de Sistema de Arquivos foi introduzido";
$TEXT{'reserved_fs'} = "O ROOT é um nome reservado";
$TEXT{'raid_0_require_two'} = "Raid 0 requer ao menos dois discos";
$TEXT{'raid_1_require_two'} = "Raid 1 requer ao menos dois discos";
$TEXT{'raid_10_require_four'} = "Raid 10 requer ao menos quatro discos";
$TEXT{'raid_5_require_three'} = "Raid 5 requer ao menos três discos";
$TEXT{'raid_6_require_four'} = "Raid 6 requer ao menos quatro discos";
$TEXT{'raid_the_same'} = "O nível de RAID é o mesmo, nenhuma ação necessária.";
$TEXT{'raid_require_force'} = "Mudar o nível de RAID reduz a integridade; é preciso forçar esta alteração.";
$TEXT{'raid_converting'} = "Convertendo o sistema de arquivos para o novo nível de RAID em segundo plano. Isso pode demorar.";
$TEXT{'fs_not_mounted'} = "O sistema de arquivos precisa estar montado para esta ação.";
$TEXT{'fs_balancing'} = "Balanceando o sistema de arquivos em segundo plano.";
$TEXT{'fs_scrubbing'} = "Verificação (scrub) iniciada; o sistema de arquivos está sendo verificado.";
$TEXT{'fs_repairing'} = "Reparo iniciado: o scrub reconstrói blocos defeituosos a partir da redundância.";
$TEXT{'fs_removing_disk'} = "Removendo o disco em segundo plano; os dados estão sendo migrados.";
$TEXT{'fs_disk_added'} = "Disco adicionado. Execute o balanceamento para distribuir os dados.";
$TEXT{'fs_failed_adding_disk'} = "Falha ao adicionar o disco.";
$TEXT{'fs_replacing_disk'} = "Substituindo o disco em segundo plano.";
$TEXT{'fs_missing_off'} = "Falta um disco deste sistema de arquivos, por isso ele não está montado. Verifique os cabos e a alimentação do disco e reinicie o NAS. Se o disco estiver com defeito, monte o sistema de arquivos sem ele e depois substitua-o.";
$TEXT{'fs_missing_on'} = "Falta um disco deste sistema de arquivos. Ele funciona sem o disco, mas a falha de outro pode causar a perda de tudo o que há nele.";
$TEXT{'fs_degraded?'} = "Montar sem o disco que falta? Até que ele seja substituído, a falha de outro disco pode causar a perda de tudo.";
$TEXT{'fs_mount_degraded'} = "Montar sem o disco que falta";
$TEXT{'fs_degraded_failed'} = "Não foi possível montar o sistema de arquivos sem esse disco. Somente RAID 1, 10, 5 e 6 funcionam sem um disco.";
$TEXT{'fs_replace_missing'} = "Substituir o disco que falta";
$TEXT{'fs_missing_replace'} = "Falta um disco. Coloque um novo, pelo menos do mesmo tamanho, e substitua o que falta por ele. Enquanto isso, o sistema de arquivos pode ser usado.";
$TEXT{'fs_missing_first'} = "Falta um disco deste sistema de arquivos. Substitua-o primeiro.";
$TEXT{'fs_missing_disk'} = "O disco que falta";
$TEXT{'fs_disk_gone'} = "Ausente";
$TEXT{'fs_disk_missing'} = "Faltando";
$TEXT{'fs_replace'} = "Substituir";
$TEXT{'fs_replace_failed'} = "Não foi possível substituir o disco. O novo precisa ter pelo menos o tamanho do antigo.";
$TEXT{'fs_drop'} = "Continuar sem ele";
$TEXT{'fs_drop?'} = "Continuar com um disco a menos? Os dados dele serão copiados novamente a partir dos outros, o que leva algum tempo.";
$TEXT{'fs_back'} = "Todos os discos estão presentes novamente. O que foi gravado enquanto um faltava tem apenas uma cópia.";
$TEXT{'fs_restore'} = "Restaurar as segundas cópias";
$TEXT{'fs_restoring'} = "Restaurando as segundas cópias em segundo plano.";
$TEXT{'fs_free'} = "Livre";
$TEXT{'fs_is_mounted'} = "Montado";
$TEXT{'fs_not_mounted_now'} = "Não montado";
$TEXT{'fs_health_good'} = "Nenhum problema foi encontrado.";
$TEXT{'fs_health_degraded'} = "Falta um disco. Veja os discos abaixo.";
$TEXT{'fs_health_damaged'} = "A última verificação encontrou dados que não pôde reparar. Veja Verificação de saúde.";
$TEXT{'fs_health_disk_errors'} = "Um disco apresentou erros, mesmo que uma verificação os tenha reparado. Veja o estado dele na página Disco.";
$TEXT{'fs_health_insufficient'} = "Menos discos do que o nível de RAID exige.";
$TEXT{'fs_health_one_copy'} = "Todos os discos estão presentes novamente. O que foi gravado enquanto um faltava tem apenas uma cópia. Restaure as segundas cópias.";
$TEXT{'fs_disk_failing'} = "Um dos discos está falhando no próprio teste de integridade. Substitua-o em breve: veja os discos abaixo.";
$TEXT{'fs_add_disk'} = "Adicionar disco rígido";
$TEXT{'fs_replace_disk'} = "Substituir disco rígido";
$TEXT{'fs_replace_from'} = "Disco a substituir";
$TEXT{'fs_select_disk'} = "Selecione um disco livre";
$TEXT{'fs_apply'} = "Aplicar";
$TEXT{'failed_creating_directory'} = "Falha na criação de um diretório.";
$TEXT{'failed_creating_fs'} = "Falha na criação de um Sistema de Arquivos.";
$TEXT{'failed_mounting_fs'} = "Falha na montagem de um Sistema de Arquivos.";
$TEXT{'mount_fs'} = "Montagem Sistema de Arquivos";
$TEXT{'unmount_fs'} = "Desmontagem Sistema de Arquivos";
$TEXT{'fs_failed_unmounting_fs'} = "Falha ao desmontar um sistema de arquivos.";
$TEXT{'no_free_disk'} = "Não há discos livres!";
$TEXT{'raid_profile'} = "Perfil de Raid";
$TEXT{'compression'} = "Compressão";
$TEXT{'disks'} = "Discos";
$TEXT{'ssd_optimization'} = "Otimização de SSD";
$TEXT{'auto_mount'} = "Montagem automática";
$TEXT{'auto_defrag'} = "Defragmentação automática";
$TEXT{'mount_option'} = "Opções de Montagem";
$TEXT{'file_system_name'} = "Nome Sistema de Arquivos";
$TEXT{'fs_raidlevel'} = "Nível de RAID";
$TEXT{'raid_profile'} = "Perfil de Raid";
$TEXT{'force_raid_change'} = "Alteração de Raid forçada";
$TEXT{'change_raid'} = "Alterar Raid";
$TEXT{'fs_change_name'} = "Alterar nome";
$TEXT{'fs_mount_options'} = "Opções de Montagem";
$TEXT{'fs_disks'} = "Discos";
$TEXT{'number'} = "Número";
$TEXT{'disk'} = "Disco";
$TEXT{'total_size'} = "Tamanho Total";
$TEXT{'status'} = "Estado";
$TEXT{'remove_hd?'} = "Tem certeza que deseja remover o disco rígido ?";
$TEXT{'repair_hd?'} = "Tem certeza que deseja reparar o disco rígido ?";
$TEXT{'check_repair_complete'} = "Verificação e reparo concluídos";
$TEXT{'add_hd'} = "Adiciona Disco Rígido";
$TEXT{'no_free_disks_available'} = "Não há discos livres disponíveis!";
$TEXT{'drives'} = "Discos";
$TEXT{'fs_limit'} = "Limite de quota no Sistema de Arquivos";
$TEXT{'0_no_limit'} = "(Entre 0 para sem limites)";
$TEXT{'failed_limit'} = "Falha na limitação de quota no Sistema de Arquivos";
$TEXT{'filesystem_contain_vol'} = "O sistema de arquivos contém volumes";
$TEXT{'filesystem_not_changed'} = "O nome do sistema de arquivos não foi alterado";
$TEXT{'fs_created'} = "Sistema de arquivos criado com sucesso";

$TEXT{'fs_jbod_info'} = "JBOD (just a bunch of disks) combina um grupo de discos em um único volume lógico, sem redundância e sem striping.";
$TEXT{'fs_raid0_info'} = "RAID 0 (striping) distribui os dados uniformemente entre dois ou mais discos, sem paridade ou redundância. A falha de um único disco derruba toda a matriz, pois os dados estão distribuídos em todos os discos.";
$TEXT{'fs_raid1_info'} = "RAID 1 mantém uma cópia exata (espelho) dos dados em dois ou mais discos; um par clássico de RAID 1 tem dois discos. Sem paridade e sem striping.";
$TEXT{'fs_raid5_info'} = "RAID 5 usa striping em nível de bloco com paridade distribuída. Após a falha de um único disco, os dados podem ser reconstruídos a partir da paridade. RAID 5 exige pelo menos três discos.";
$TEXT{'fs_raid6_info'} = "RAID 6 estende o RAID 5 com um segundo bloco de paridade: striping em nível de bloco com dois blocos de paridade distribuídos entre todos os discos.";
$TEXT{'fs_raid10_info'} = "RAID 10 combina espelhamento e striping: os dados são distribuídos em pares espelhados. Tolera a falha de um disco por espelho e exige pelo menos quatro discos.";

#### Volumes ####
$TEXT{'vol_manager'} = "Gerenciador de Volume";
$TEXT{'vol_create'} = "Criar volume";
$TEXT{'vol_name'} = "Nome Volume";
$TEXT{'vol_filesystem'} = "Sistema de arquivos";
$TEXT{'vol_user_owner'} = "Proprietário (usuário)";
$TEXT{'vol_group_owner'} = "Proprietário (grupo)";
$TEXT{'vol_no_vol_name'} = "Nenhum nome de volume foi informado";
$TEXT{'vol_no_fs_selected'} = "Nenhum sistema de arquivos foi selecionado";
$TEXT{'vol_created'} = "Volume criado com sucesso";
$TEXT{'vol_id'} = "ID";
$TEXT{'vol_size'} = "Tamanho";
$TEXT{'vol_fs'} = "Sistema de arquivos";
$TEXT{'vol_actions'} = "Ações";
$TEXT{'vol_delete'} = "Excluir volume";
$TEXT{'vol_delete?'} = "Tem certeza de que deseja excluir o volume?";
$TEXT{'vol_faild_to_delete'} = "Falha ao excluir o volume";
$TEXT{'vol_deleted'} = "Volume excluído com sucesso";
$TEXT{'vol_snapshot'} = "Snapshot";
$TEXT{'vol_settings'} = "Configurações";
$TEXT{'vol_permission'} = "Permissões do volume";
$TEXT{'vol_user'} = "Usuário";
$TEXT{'vol_group'} = "Grupo";
$TEXT{'vol_others'} = "Outros";
$TEXT{'vol_readonly'} = "Somente leitura";
$TEXT{'vol_read&write'} = "Leitura e gravação";
$TEXT{'vol_deny'} = "Negar";
$TEXT{'vol_reset'} = "Redefinir";
$TEXT{'vol_save'} = "Salvar";
$TEXT{'vol_create_snapshot'} = "Criar snapshot";
$TEXT{'vol_snapshot_name'} = "Nome do snapshot";
$TEXT{'vol_no_snapshot_name'} = "Nenhum nome de snapshot foi informado";
$TEXT{'vol_failed_to_add_snapshot'} = "Falha ao criar o snapshot";
$TEXT{'vol_snapshot_created'} = "Snapshot criado com sucesso";
$TEXT{'vol_saved'} = "Volume salvo com sucesso";
$TEXT{'vol_no_fs'} = "Nenhum sistema de arquivos disponível";

$TEXT{'failed_to_change_owner'} = "Falha ao alterar o proprietário";
$TEXT{'failed_to_change_permission'} = "Falha ao alterar a permissão";
$TEXT{'group_owner'} = "Proprietário do Grupo";
$TEXT{'user_permission'} = "Permissão do Usuário";
$TEXT{'group_permission'} = "Permissão do Grupo";
$TEXT{'others_permission'} = "Outras Permissões";
$TEXT{'vols'} = "Volumes";
$TEXT{'vol'} = "Volume";
$TEXT{'id'} = "ID";
$TEXT{'vol_name'} = "Nome Volume";
$TEXT{'size'} = "Tamanho";
$TEXT{'delete_vol?'} = "Você tem certeza que deseja eliminar o volume ?";
$TEXT{'no_schedule_name'} = "Nenhum nome de agendamento foi digitado.";
$TEXT{'failed_add_vol'} = "Falha na adição de um volume.";
$TEXT{'group_created'} = "Grupo criado com sucesso";
$TEXT{'group_deleted'} = "Grupo excluído com sucesso";


#### Sync ####
$TEXT{'sync'} = "Sincronia de Volumes";
$TEXT{'hostname'} = "Nome do Host";
$TEXT{'rdir'} = "Diretório Remoto";
$TEXT{'password'} = "Senha";
$TEXT{'sync_option'} = "Opção de Sincronia";
$TEXT{'sync_complete'} = "Sincronia concluída";
$TEXT{'failed_to_sync'} = "Falha ao sincronizar";
$TEXT{'sync_could_not_connect'} = "Não pode conectar ao servidor RSync";
$TEXT{'sync_bad_user_password'} = "Falha ao sincronizar - Usuário ou senha incorreta";
$TEXT{'no_hostname'} = "Nome do Host não foi digitado";
$TEXT{'no_rdir'} = "Diretório remoto não foi digitado";
$TEXT{'no_vol'} = "Volume não foi selecionado";

#### Users ####
$TEXT{'users_manager'} = "Gerenciador de Usuários";
$TEXT{'users_create'} = "Criar usuário";
$TEXT{'users_id'} = "ID";
$TEXT{'users_name'} = "Nome de usuário";
$TEXT{'users_desc'} = "Descrição";
$TEXT{'users_groups'} = "Grupos";
$TEXT{'users_actions'} = "Ações";
$TEXT{'users_password'} = "Senha";
$TEXT{'users_password_retype'} = "Repita a senha";
$TEXT{'users_created'} = "Usuário criado com sucesso";
$TEXT{'users_deleted'} = "Usuário excluído com sucesso";
$TEXT{'users_add'} = "Adicionar usuário";
$TEXT{'users_reset'} = "Redefinir";
$TEXT{'users_delete'} = "Excluir usuário";
$TEXT{'users_settings'} = "Configurações";
$TEXT{'users_change_password'} = "Alterar senha";
$TEXT{'users_passwords_do_no_match'} = "As senhas não coincidem";
$TEXT{'users_password_must_exist'} = "A senha é obrigatória";
$TEXT{'users_user_must_exist'} = "O usuário é obrigatório";
$TEXT{'users_failed_to_add_user'} = "Falha ao adicionar o usuário";
$TEXT{'users_failed_to_add_samba_user'} = "Falha ao adicionar o usuário Samba";
$TEXT{'users_failed_to_add_samba_user'} = "Falha ao adicionar o usuário Samba";
$TEXT{'users_failed_to_delete_user'} = "Falha ao excluir o usuário";
$TEXT{'users_delete?'} = "Tem certeza de que deseja excluir o usuário?";
$TEXT{'users_change_password'} = "Alterar senha";
$TEXT{'users_save_password'} = "Salvar senha";
$TEXT{'users_password_changed'} = "Senha alterada com sucesso";
$TEXT{'users_save'} = "Salvar";
$TEXT{'users_settings_failed_to_save'} = "Falha ao salvar as configurações";
$TEXT{'users_settings_saved'} = "Configurações salvas com sucesso";
$TEXT{'users_admin'} = "Administrador";
$TEXT{'users_admin_help'} = "Pode entrar nesta interface web com esta conta e alterar todas as configurações, como a conta admin.";
$TEXT{'users_bad_name'} = "Um nome de usuário começa com uma letra ou '_' e usa apenas letras, dígitos, '.', '_' e '-' (no máximo 32).";
$TEXT{'users_failed_to_change_password'} = "Falha ao alterar a senha";
$TEXT{'users_failed_to_delete_samba_user'} = "Falha ao excluir o usuário do Samba";


#### Groups ####
$TEXT{'groups_manager'} = "Gerenciador de Grupos";
$TEXT{'groups_create'} = "Criar grupo";
$TEXT{'groups_failed_to_add'} = "Falha ao adicionar o grupo";
$TEXT{'group_delete'} = "Excluir grupo";
$TEXT{'group'} = "Grupo";
$TEXT{'groups'} = "Grupos";
$TEXT{'group_can_not_delete'} = "não pode ser excluído";
$TEXT{'groups_failed_to_delete'} = "Falha ao excluir o grupo";
$TEXT{'group_name'} = "nome do Grupo";
$TEXT{'access_permission'} = "Permissão de Acesso";
$TEXT{'groups_settings'} = "Configurações de Grupos";
$TEXT{'groups_id'} = "ID do grupo";
$TEXT{'groups_name'} = "Nome do grupo";
$TEXT{'groups_actions'} = "Ações";
$TEXT{'groups_delete?'} = "Tem certeza de que deseja excluir o grupo?";
$TEXT{'groups_add'} = "Adicionar grupo";
$TEXT{'groups_reset'} = "Redefinir";
$TEXT{'groups_deleted'} = "Grupo excluído com sucesso";
$TEXT{'groups_added'} = "Grupo adicionado com sucesso";



#### Security ####
$TEXT{'security'} = "Segurança";
$TEXT{'access_control'} = "Controle de Acesso";
$TEXT{'security_help'} = "Controle de Acesso <br><br> Permitir ou negar o acesso ao menu de administração de IPs ou da rede<br><br> Permitir todas as conexões: Qualquer um pode acessar o menu de administração. <br> Negar conexão a partir da lista: Qualquer um da lista não pode acessar o menu de administração, o restante pode.<br> Permitir conexão a partir da lista: Qualquer um da lista pode acessar o menu de administração, o restante não pode.<br><br> A lista de IP/rede precisa estar no seguinte formato:<br> IP: x.y.z.w <br> Sub-rede (subnet):  x.y.z.w/[1-32] <br>";
$TEXT{'enter_ip_or_network'} = "Digite o endereço IP ou a rede na qual as conexões para este servidor serão permitidas ou rejeitadas";
$TEXT{'error_security_demo'} = "Não é possível alterar ACL em site demonstração";

#### Addon descriptions (addons grid (i) + each addon's page) ####
$TEXT{'about_easynas'} = "O núcleo do EasyNAS: interface web, gerenciamento de armazenamento e o sistema de atualização.";
$TEXT{'about_samba'} = "Compartilhamento de arquivos compatível com Windows (SMB/CIFS): compartilhe volumes com clientes Windows, macOS e Linux.";
$TEXT{'about_nfs'} = "Exportações NFS para clientes Linux/UNIX: compartilhe volumes pelo sistema de arquivos de rede.";
$TEXT{'about_afp'} = "Apple Filing Protocol (netatalk): compartilhe volumes com clientes macOS antigos e backups do Time Machine.";
$TEXT{'about_files'} = "Gerenciador de arquivos web: navegue pelos volumes no navegador, envie e baixe arquivos e pastas inteiras, visualize imagens e textos, copie, mova, renomeie e exclua. Usuários do NAS entram com a própria conta e agem com as permissões dela.";
$TEXT{'about_ftp'} = "Transferência de arquivos FTP (pure-ftpd): os usuários entram com suas contas EasyNAS e acessam os volumes.";
$TEXT{'about_ssh'} = "Acesso shell seguro ao dispositivo, incluindo transferência de arquivos SFTP.";
$TEXT{'about_rsyncd'} = "Daemon rsync: exponha volumes como módulos rsync para sincronização remota rápida e backups.";
$TEXT{'about_tftp'} = "Servidor TFTP: sirva um volume por Trivial FTP, por exemplo para imagens de boot PXE e equipamentos de rede.";
$TEXT{'about_dlna'} = "Servidor de mídia DLNA/UPnP (minidlna): transmita músicas, fotos e vídeos para TVs e players.";
$TEXT{'about_jellyfin'} = "Servidor de mídia Jellyfin: filmes, séries, músicas e fotos no navegador, em TVs e celulares.";
$TEXT{'about_iscsi'} = "Alvo iSCSI: publique imagens de disco armazenadas em um volume como dispositivos de bloco (LUNs) para iniciadores iSCSI.";
$TEXT{'about_radius'} = "Servidor FreeRADIUS: autenticação central para equipamentos de rede como pontos de acesso Wi-Fi e switches.";
$TEXT{'about_lxc'} = "Contêineres Linux (LXC): execute contêineres leves no dispositivo com terminal web.";
$TEXT{'about_mariadb'} = "Servidor de banco de dados MariaDB para aplicações que precisam de armazenamento SQL.";
$TEXT{'about_german'} = "Pacote de idioma alemão para a interface do EasyNAS.";
$TEXT{'about_polish'} = "Pacote de idioma polonês para a interface do EasyNAS.";
$TEXT{'about_chinese'} = "Pacote de idioma chinês simplificado para a interface do EasyNAS.";
$TEXT{'about_portuguese'} = "Pacote de idioma português do Brasil para a interface do EasyNAS.";

$TEXT{'settings_channel'} = "Canal de atualização";
$TEXT{'settings_channel_stable'} = "Estável";
$TEXT{'settings_channel_stable_help'} = "versões testadas; recomendado";
$TEXT{'settings_channel_testing'} = "Testes";
$TEXT{'settings_channel_testing_help'} = "versões prévias com as mudanças mais recentes; podem conter erros";
$TEXT{'settings_channel_help'} = "De onde o EasyNAS e seus complementos são atualizados. Trocar de canal não instala nada; as atualizações do novo canal aparecem em Complementos. Ao voltar para o Estável, as versões de teste mais novas permanecem até que o Estável as alcance.";
$TEXT{'settings_channel_testing_confirm'} = "As versões de teste são prévias e podem conter erros. Mudar este equipamento para o canal de testes?";
$TEXT{'settings_channel_changed'} = "Canal de atualização alterado. Verificando atualizações em segundo plano.";
$TEXT{'settings_channel_same'} = "O equipamento já está neste canal.";
$TEXT{'settings_channel_bad'} = "Canal de atualização desconhecido.";
$TEXT{'settings_channel_busy'} = "Há uma atualização em andamento; troque o canal quando ela terminar.";
$TEXT{'settings_channel_locked'} = "O gerenciador de pacotes está ocupado (há uma instalação ou atualização em andamento). Tente novamente quando terminar.";
$TEXT{'settings_channel_failed'} = "Não foi possível mudar o canal de atualização.";
$TEXT{'settings_channel_unreachable'} = "Não foi possível acessar o repositório do canal; o canal de atualização não foi alterado.";
$TEXT{'settings_repos'} = "Repositórios configurados";
$TEXT{'settings_repo_name'} = "Nome";
$TEXT{'settings_repo_url'} = "URL";
$TEXT{'settings_repo_enabled'} = "Ativado";
$TEXT{'settings_repos_none'} = "Nenhum repositório encontrado.";
$TEXT{'settings_bad_hostname'} = "Um nome de host tem letras, dígitos e '-', em partes separadas por '.'.";
$TEXT{'settings_failed'} = "Não foi possível salvar as configurações.";
$TEXT{'settings_cert_bad'} = "O arquivo de certificado ou de chave não é válido.";
$TEXT{'settings_cert_mismatch'} = "O certificado não corresponde à chave.";
$TEXT{'settings_cert_failed'} = "Não foi possível salvar o certificado.";
$TEXT{'addons_q_waiting'} = "Aguardando";
$TEXT{'addons_q_installing'} = "Instalando";
$TEXT{'addons_q_updating'} = "Atualizando";
$TEXT{'addons_q_done'} = "Concluído";
$TEXT{'addons_q_failed'} = "Falhou";
$TEXT{'addons_check'} = "Verificar atualizações";
$TEXT{'addons_checking'} = "Verificando atualizações";
$TEXT{'addons_checked'} = "Atualizações verificadas.";
$TEXT{'addons_check_failed'} = "Não foi possível verificar atualizações no canal.";
$TEXT{'addons_check_locked'} = "O gerenciador de pacotes está ocupado. Verifique novamente quando a instalação ou atualização em andamento terminar.";
$TEXT{'addons_unavail_arm'} = "Não disponível em ARM";
$TEXT{'addons_unavail_arm_tip'} = "Não há versão para ARM disponibilizada pelo projeto original.";
$TEXT{'about_phpmyadmin'} = "Gerencie os bancos de dados MariaDB no navegador com o phpMyAdmin.";
$TEXT{'wizard'} = "Assistente de configuração";
$TEXT{'wizard_title'} = "Assistente de configuração";
$TEXT{'wizard_step_user'} = "Usuário";
$TEXT{'wizard_step_fs'} = "Sistema de arquivos";
$TEXT{'wizard_step_vol'} = "Volume";
$TEXT{'wizard_step_share'} = "Compartilhamento";
$TEXT{'wizard_step_done'} = "Concluído";
$TEXT{'wizard_back'} = "Voltar";
$TEXT{'wizard_skip'} = "Pular";
$TEXT{'wizard_exit'} = "Fechar o assistente";
$TEXT{'wizard_finish'} = "Concluir";
$TEXT{'wizard_skipped'} = "Pulado";
$TEXT{'wizard_use_this'} = "Usar";
$TEXT{'wizard_user_intro'} = "Primeiro, a conta que usará o compartilhamento. É com o nome e a senha dela que você entra a partir do seu computador.";
$TEXT{'wizard_user_help'} = "Um usuário comum: acessa seus compartilhamentos, não esta interface web. Você pode torná-lo administrador depois, na página Usuários.";
$TEXT{'wizard_user_create'} = "Criar o usuário";
$TEXT{'wizard_user_chosen'} = "Usuário: %s";
$TEXT{'wizard_or_existing_user'} = "Ou use um usuário existente:";
$TEXT{'wizard_pick_user'} = "Escolha um usuário da lista.";
$TEXT{'wizard_fs_intro'} = "Em seguida, um sistema de arquivos: os discos onde seus arquivos serão armazenados.";
$TEXT{'wizard_fs_disks'} = "Discos";
$TEXT{'wizard_fs_raid_help'} = "Um único disco é usado como está. Dois ou mais são espelhados: cada arquivo fica em dois discos, então um pode falhar sem perda (você aproveita cerca de metade do espaço total).";
$TEXT{'wizard_fs_name'} = "Nome do sistema de arquivos";
$TEXT{'wizard_fs_erase'} = "Apagar tudo nos discos selecionados";
$TEXT{'wizard_fs_create'} = "Apagar os discos e criar o sistema de arquivos";
$TEXT{'wizard_fs_chosen'} = "Sistema de arquivos: %s";
$TEXT{'wizard_confirm_erase'} = "Marque a caixa para confirmar que os discos selecionados podem ser apagados.";
$TEXT{'wizard_disk_not_free'} = "Um disco selecionado está em uso. Escolha entre os discos livres mostrados.";
$TEXT{'wizard_no_disks'} = "Não há discos livres: todos são do sistema ou já fazem parte de um sistema de arquivos. Adicione um disco ou use um sistema de arquivos existente.";
$TEXT{'wizard_or_existing_fs'} = "Ou use um sistema de arquivos existente:";
$TEXT{'wizard_pick_fs'} = "Escolha um sistema de arquivos da lista.";
$TEXT{'wizard_vol_intro'} = "Depois, um volume: uma pasta no sistema de arquivos para guardar os arquivos compartilhados.";
$TEXT{'wizard_vol_name'} = "Nome do volume";
$TEXT{'wizard_vol_fs'} = "No sistema de arquivos";
$TEXT{'wizard_vol_access'} = "Quem pode usar";
$TEXT{'wizard_vol_all'} = "Todos os usuários";
$TEXT{'wizard_vol_only'} = "Somente %s";
$TEXT{'wizard_vol_create'} = "Criar o volume";
$TEXT{'wizard_vol_chosen'} = "Volume: %s";
$TEXT{'wizard_no_fs'} = "Ainda não há sistema de arquivos. Volte um passo para criar um.";
$TEXT{'wizard_or_existing_vol'} = "Ou use um volume existente:";
$TEXT{'wizard_pick_vol'} = "Escolha um volume da lista.";
$TEXT{'wizard_share_intro'} = "Por último, compartilhe o volume na rede (Samba), para que computadores Windows, macOS e Linux possam abri-lo.";
$TEXT{'wizard_share_name'} = "Nome do compartilhamento";
$TEXT{'wizard_share_vol'} = "Volume";
$TEXT{'wizard_share_help'} = "O compartilhamento permite leitura e escrita e pede usuário e senha. O Samba é iniciado e configurado para iniciar com o sistema.";
$TEXT{'wizard_share_create'} = "Compartilhar";
$TEXT{'wizard_samba_missing'} = "O compartilhamento precisa do complemento Samba, que não está instalado ou é antigo demais para o assistente. Instale ou atualize-o na página Complementos e volte aqui.";
$TEXT{'wizard_open_addons'} = "Abrir Complementos";
$TEXT{'wizard_no_vol'} = "Ainda não há volume. Volte um passo para criar um.";
$TEXT{'wizard_done_intro'} = "Pronto. Isto foi configurado:";
$TEXT{'wizard_connect'} = "Para abrir o compartilhamento a partir de um computador:";
$TEXT{'wizard_connect_as'} = "Entre como %s com a senha dessa conta.";
$TEXT{'vol_bad_name'} = "O nome de um volume tem letras, dígitos, '.', '_' e '-', e começa com letra, dígito ou '_'.";
$TEXT{'vol_bad_owner'} = "O proprietário precisa ser um usuário e um grupo existentes.";
$TEXT{'vol_not_created'} = "O volume não foi criado. O sistema de arquivos está montado e o nome está livre?";
$TEXT{'fs_op_running'} = "Há uma operação em segundo plano neste sistema de arquivos; as configurações ficam bloqueadas até ela terminar";
$TEXT{'fs_op_ctl_failed'} = "Não foi possível iniciar a conversão.";
$TEXT{'fs_no_op'} = "Não há operação em andamento neste sistema de arquivos.";
$TEXT{'fs_op_no_pause'} = "Esta operação só pode ser interrompida, não pausada.";
$TEXT{'fs_op_ctl_done'} = "Concluído.";
$TEXT{'vol_not_saved'} = "O proprietário e as permissões do volume não foram alterados.";
$TEXT{'addons_none'} = "Nenhum complemento instalado.";
$TEXT{'addons_updates'} = "Atualizações";
$TEXT{'addons_update_all_confirm'} = "Atualizar todos os complementos agora?";
$TEXT{'addons_updating_all'} = "Atualizando todos";
$TEXT{'addons_update_all'} = "Atualizar todos";
$TEXT{'addons_updating_one'} = "Atualizando";
$TEXT{'addons_open'} = "Abrir";
$TEXT{'addons_delete_confirm'} = "Remover este complemento?";
$TEXT{'addons_installing'} = "Instalando";
$TEXT{'fs_pause'} = "Pausar";
$TEXT{'fs_stop'} = "Parar";
$TEXT{'fs_paused'} = "pausado";
$TEXT{'fs_op_working'} = "em andamento...";
$TEXT{'fs_op_locked'} = "As configurações do sistema de arquivos ficam bloqueadas até esta operação terminar.";
$TEXT{'logs_title'} = "Registros";
$TEXT{'logs_file'} = "Registro";
$TEXT{'logs_lines'} = "Linhas";
$TEXT{'logs_refresh'} = "Atualizar";
$TEXT{'logs_empty'} = "O registro está vazio.";
$TEXT{'settings_snapshots'} = "Snapshots de atualização a manter";
$TEXT{'settings_snapshots_na'} = "indisponível (sem snapshots)";
$TEXT{'settings_snapshots_help'} = "Quantos snapshots anteriores e posteriores a atualizações manter antes de remover os antigos.";
