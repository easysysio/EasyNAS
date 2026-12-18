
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

$TEXT{'iscsi'} = "iSCSI";
$TEXT{'iscsi_on_off'} = "LIGA/DESLIGA";
$TEXT{'iscsi_target'} = "Nome do destino iSCSI";
$TEXT{'iscsi_targets'} = "Destinos iSCSI";
$TEXT{'iscsi_size'} = "Tamanho do disco";
$TEXT{'iscsi_actions'} = "Ações";
$TEXT{'iscsi_vol'} = "Volume";
$TEXT{'iscsi_save'} = "Salvar";
$TEXT{'iscsi_reset'} = "Limpar";
$TEXT{'iscsi_failed_delete'} = "Falha ao excluir o destino iSCSI";
$TEXT{'iscsi_failed_create_lun'} = "Falha ao criar a LUN iSCSI";
$TEXT{'iscsi_service_off'} = "O serviço iSCSI está desligado, então o destino não foi adicionado. Ligue o serviço e adicione o destino novamente.";
$TEXT{'iscsi_volume_unsafe'} = "O volume %s deve pertencer ao root, e ninguém mais pode gravar nele, ou alguém poderia trocar seus arquivos de disco. Escolha um volume próprio para o iSCSI, ou corrija, como root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_unsafe'} = "O sistema de arquivos %s deve pertencer ao root, e ninguém mais pode gravar nele, ou alguém poderia trocar seus arquivos de disco. Para corrigir, como root: chown root:root %s; chmod 755 %s";
$TEXT{'iscsi_fs_not_mounted'} = "O sistema de arquivos %s não está montado.";
$TEXT{'iscsi_group_own'} = "Um volume próprio (iscsi), criado em";
$TEXT{'iscsi_group_vols'} = "Um dos seus volumes";
$TEXT{'iscsi_bad_input'} = "Parâmetros do destino inválidos.";
$TEXT{'iscsi_disk'} = "Armazenamento";
$TEXT{'iscsi_delete'} = "Excluir o destino? Os computadores conectados a ele serão desconectados.";
$TEXT{'iscsi_add'} = "Adicionar destino";
$TEXT{'iscsi_disk_name'} = "Nome do arquivo de disco";
$TEXT{'iscsi_acl'} = "IP do iniciador permitido (vazio = todos)";
$TEXT{'iscsi_nocow'} = "Sem copy-on-write (mais rápido para discos de máquinas virtuais)";
$TEXT{'iscsi_nocow_help'} = "O Btrfs normalmente grava as alterações em um novo lugar, o que deixa lento um arquivo de disco reescrito o tempo todo. Sem isso, o disco fica mais rápido, mas o Btrfs não verifica mais danos neste arquivo, não o repara a partir de uma segunda cópia e não o comprime. Os snapshots do volume continuam funcionando.";
