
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
$TEXT{'mariadb_on_off'} = "LIGA/DESLIGA";
$TEXT{'mariadb_version'} = "Versão";
$TEXT{'mariadb_port'} = "Porta";
$TEXT{'mariadb_databases'} = "Bancos de dados";
$TEXT{'mariadb_database'} = "Banco de dados";
$TEXT{'mariadb_root_pw'} = "Senha do root";
$TEXT{'mariadb_new_db'} = "Nome do novo banco de dados";
$TEXT{'mariadb_create'} = "Criar";
$TEXT{'mariadb_no_db'} = "Ainda não há bancos de dados.";
$TEXT{'mariadb_not_running'} = "Inicie o serviço MariaDB para gerenciar os bancos de dados.";
$TEXT{'mariadb_delete_confirm'} = "Excluir este banco de dados? Todos os dados serão perdidos.";
$TEXT{'mariadb_db_created'} = "Banco de dados criado.";
$TEXT{'mariadb_db_deleted'} = "Banco de dados excluído.";
$TEXT{'mariadb_db_failed'} = "A operação no banco de dados falhou.";
$TEXT{'mariadb_bad_dbname'} = "Nome de banco de dados inválido (use A-Z a-z 0-9 _ , máx. 64).";
$TEXT{'mariadb_root_pw_help'} = "Defina a senha do root do MariaDB usada pelos clientes de banco de dados. A administração local do equipamento continua funcionando.";
$TEXT{'mariadb_new_pw'} = "Nova senha";
$TEXT{'mariadb_confirm_pw'} = "Confirmar senha";
$TEXT{'mariadb_set_pw'} = "Definir senha";
$TEXT{'mariadb_pw_changed'} = "Senha do root alterada.";
$TEXT{'mariadb_pw_failed'} = "Falha ao alterar a senha do root.";
$TEXT{'mariadb_pw_empty'} = "A senha não pode ficar vazia.";
$TEXT{'mariadb_pw_mismatch'} = "As senhas não coincidem.";
$TEXT{'mariadb_pw_invalid'} = "A senha contém caracteres inválidos.";
$TEXT{'mariadb_storage'} = "Armazenamento";
$TEXT{'mariadb_storage_help'} = "Os bancos de dados ficam em um volume: um próprio, mariadb, que o EasyNAS cria no sistema de arquivos que você escolher, ou um dos seus. Escolher outro lugar os move para lá. Um volume próprio é criado sem copy-on-write, como o openSUSE faz com os próprios bancos de dados: assim os arquivos dos bancos continuam rápidos.";
$TEXT{'mariadb_current_storage'} = "Local atual";
$TEXT{'mariadb_not_chosen'} = "Ainda não escolhido";
$TEXT{'mariadb_pick_volume'} = "Escolha um sistema de arquivos para os bancos de dados na aba Armazenamento. O MariaDB inicia assim que tiver um.";
$TEXT{'mariadb_on_system_disk'} = "Os bancos de dados estão no disco do sistema, que uma atualização de firmware apaga. Escolha um sistema de arquivos para eles na aba Armazenamento.";
$TEXT{'mariadb_save'} = "Salvar";
$TEXT{'mariadb_storage_confirm'} = "Mover o banco de dados agora? O serviço será reiniciado.";
$TEXT{'mariadb_storage_saved'} = "Os bancos de dados estão em %s.";
$TEXT{'mariadb_storage_failed'} = "Não foi possível mover os bancos de dados. O motivo está no log do sistema (journalctl -u easynas).";
$TEXT{'mariadb_bad_vol'} = "Escolha um sistema de arquivos ou um volume.";
$TEXT{'mariadb_fs_not_mounted'} = "O sistema de arquivos %s não está montado.";
$TEXT{'mariadb_fs_not_root'} = "O sistema de arquivos %s deve pertencer ao root, e ninguém mais pode gravar nele, senão alguém poderia trocar o volume dos bancos de dados. Para corrigir, como root: chown root:root %s; chmod 755 %s";
$TEXT{'mariadb_move'} = "Movê-los para lá";
$TEXT{'mariadb_filesystems_page'} = "Sistema de arquivos";
$TEXT{'mariadb_no_fs'} = "Ainda não há um sistema de arquivos para eles. Crie um primeiro:";
$TEXT{'mariadb_location'} = "Mantê-los em";
$TEXT{'mariadb_group_own'} = "Um volume próprio, criado em";
$TEXT{'mariadb_group_vols'} = "Um dos seus volumes";
$TEXT{'mariadb_nowhere'} = "Ainda não há outro lugar para movê-los. Crie outro volume ou sistema de arquivos primeiro:";
$TEXT{'mariadb_volumes_page'} = "Volumes";
$TEXT{'mariadb_vol_not_root'} = "O volume %s deve pertencer ao root, e ninguém mais pode gravar nele, ou alguém poderia trocar o diretório dos bancos de dados. Para corrigir, como root: chown root:root %s; chmod 755 %s";
