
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
$TEXT{'samba_workgroup'} = "Nome Grupo de Trabalho";
$TEXT{'samba_netbios'} = "Nome NetBios";
$TEXT{'samba_not_null'} = "Configurações do Samba não podem ser nulos";
$TEXT{'samba_name'} = "Nome Compartilhamento";
$TEXT{'samba_vol'} = "Nome Volume";
$TEXT{'samba_path'} = "Caminho";
$TEXT{'samba_on_off'} = "ON / OFF";
$TEXT{'samba_settings'} = "Configuraçõ";
$TEXT{'samba_delete'} = "Eliminar";
$TEXT{'samba_shared_vol'} = "Volumes Compartilhados";
$TEXT{'samba_delete_share'} = "Elimina Compartilhamento ?";
$TEXT{'samba_add_smb'} = "Adiciona Compartilhamento Samba";
$TEXT{'samba_share_name'} = "Nome Compartilhamento";
$TEXT{'samba_readonly'} = "Somente Leitura";
$TEXT{'samba_allow_guest'} = "Permissão Convidad";
$TEXT{'samba_browsable'} = "Navegável";
$TEXT{'samba_save'} = "Salvar";
$TEXT{'samba_reset'} = "Redefinir";
$TEXT{'samba_not_installed'} = "Samba não instalad"; 
$TEXT{'samba_missing_name'} = "Nome do compartilhamento não foi digitad";
$TEXT{'samba_share_exists'} = "Nome do compartilhamento já existe"; 
$TEXT{'samba_help'} = "O serviço SAMBA permite que você compartilhe volumes com sistemas Microsoft Windows.<br>
                       O serviço NMB permitirá compartilhar o nome do sistema com computadores Microsoft Windows
                       ON / OFF:<br>
                          SMB - Inicia ou para o serviço SAMBA<br>
                          NMB - Inicia ou para o serviço NMB<br><br>
                       Configurações:<br>
                         Nome do Grupo de Trabalho (Workgroup) - O nome da rede do Microsoft Windows.<br>
                         Nome Netbios - O nome EasyNAS na rede Microsoft Windows<br><br>
                        Volumes Compartilhados:<br>
                          Exibe e elimina os volumes que tem o compartilhamento SAMBA";

$TEXT{'samba_edit_smb'} = "Editar compartilhamento Samba";
$TEXT{'samba_edit'} = "Editar";
$TEXT{'samba_share_edited'} = "Compartilhamento atualizado.";
$TEXT{'samba_recycle'} = "Lixeira";
$TEXT{'samba_timemachine'} = "Time Machine (backups do Mac)";
$TEXT{'samba_timemachine_help'} = "Os Macs podem fazer backup neste compartilhamento com o Time Machine. No Mac, conecte-se a ele uma vez no Finder (Ir, Conectar ao Servidor, smb://<nome do NAS>/<compartilhamento>) e depois escolha-o nos ajustes do Time Machine. Um limite de tamanho no volume impede que os backups encham o disco. A lixeira fica desligada nesse compartilhamento.";
$TEXT{'samba_bad_name'} = "O nome de um compartilhamento tem letras, dígitos, '.', '_' e '-'; escolha um volume da lista.";
$TEXT{'samba_share_added'} = "Compartilhamento adicionado.";
$TEXT{'samba_share_failed'} = "Não foi possível salvar o compartilhamento.";
$TEXT{'samba_owner'} = "Proprietário";
$TEXT{'samba_owner_note'} = "O acesso segue o grupo proprietário do volume: altere nas configurações do volume e salve o compartilhamento novamente.";
