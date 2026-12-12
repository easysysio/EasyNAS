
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

$TEXT{'virtualization'} = "Virtualização";
$TEXT{'lxc_name'} = "Nome";
$TEXT{'lxc_state'} = "Estado";
$TEXT{'lxc_ip'} = "IP";
$TEXT{'lxc_action'} = "Ação";
$TEXT{'lxc_create'} = "Criar novo sistema";
$TEXT{'lxc_start'} = "Iniciar";
$TEXT{'lxc_stop'} = "Parar";
$TEXT{'lxc_terminal'} = "Terminal";
$TEXT{'lxc_none'} = "Nenhum contêiner.";
$TEXT{'lxc_delete'} = "Excluir";
$TEXT{'lxc_delete_confirm'} = "Excluir este contêiner e tudo o que há nele? Isso não pode ser desfeito.";
$TEXT{'lxc_deleted'} = "Contêiner excluído.";
$TEXT{'lxc_dismiss'} = "Dispensar";
$TEXT{'lxc_autostart'} = "Iniciar com o sistema";
$TEXT{'lxc_autostart_on'} = "Iniciar com o sistema";
$TEXT{'lxc_autostart_off'} = "Não iniciar com o sistema";
$TEXT{'lxc_state_creating'} = "Criando...";
$TEXT{'lxc_state_failed'} = "A criação falhou (veja /var/log/easynas/lxc.log)";
$TEXT{'lxc_image'} = "Imagem";
$TEXT{'lxc_image_help'} = "Baixada de images.linuxcontainers.org para este equipamento";
$TEXT{'lxc_no_images'} = "Não foi possível obter a lista de imagens de images.linuxcontainers.org. O equipamento está on-line?";
$TEXT{'lxc_network'} = "Rede";
$TEXT{'lxc_network_nat'} = "Privada";
$TEXT{'lxc_network_nat_help'} = "um endereço em uma rede privada dentro do NAS (10.0.3.x). Ele acessa a internet; outros dispositivos da sua rede não o alcançam.";
$TEXT{'lxc_network_lan'} = "Sua rede";
$TEXT{'lxc_network_lan_help'} = "endereço próprio fornecido pelo seu roteador, como outro computador na rede. Outros dispositivos o alcançam; o próprio NAS não.";
$TEXT{'lxc_create_button'} = "Criar";
$TEXT{'lxc_cancel'} = "Cancelar";
$TEXT{'lxc_save'} = "Salvar";
$TEXT{'lxc_creating'} = "Baixando a imagem e criando o contêiner. Isso leva alguns minutos; a lista se atualiza sozinha.";
$TEXT{'lxc_bad_name'} = "Um nome tem letras, dígitos, '.', '_' e '-', e começa com letra ou dígito.";
$TEXT{'lxc_exists'} = "Já existe um contêiner com esse nome.";
$TEXT{'lxc_bad_image'} = "Escolha uma imagem da lista.";
$TEXT{'lxc_failed'} = "Não funcionou. Veja /var/log/easynas/lxc.log.";
$TEXT{'lxc_start_failed'} = "O contêiner não iniciou. O motivo está em /var/log/easynas/lxc.log.";
$TEXT{'lxc_terminal_connecting'} = "Conectando...";
$TEXT{'lxc_terminal_connected'} = "Conectado a";
$TEXT{'lxc_terminal_closed'} = "A sessão terminou. Recarregue a página para abrir outra.";
$TEXT{'lxc_terminal_noxterm'} = "Não foi possível carregar o terminal de cdn.jsdelivr.net. Este navegador precisa de acesso à internet para isso.";
$TEXT{'lxc_storage'} = "Armazenamento dos contêineres";
$TEXT{'lxc_storage_help'} = "Os contêineres ficam em um volume para sobreviver a atualizações de firmware, que apagam o disco do sistema. Os existentes são copiados; pare todos antes.";
$TEXT{'lxc_volume_help'} = "Os contêineres ficam em um volume (na pasta lxc) para sobreviver a atualizações de firmware, que apagam o disco do sistema. Este e todos os próximos vão para lá.";
$TEXT{'lxc_volume_set_help'} = "Todos os contêineres ficam neste volume. Para movê-los para outro, use Alterar na página de contêineres.";
$TEXT{'lxc_no_vol_create'} = "Os contêineres ficam em um volume, e ainda não há nenhum.";
$TEXT{'lxc_create_vol'} = "Crie um volume primeiro";
$TEXT{'lxc_pick_on_create'} = "Os contêineres ficam em um volume, escolhido ao criar o primeiro.";
$TEXT{'lxc_volume'} = "Volume";
$TEXT{'lxc_no_vol'} = "Nenhum volume disponível. Crie um volume primeiro.";
$TEXT{'lxc_bad_vol'} = "Escolha um volume.";
$TEXT{'lxc_storage_saved'} = "Armazenamento dos contêineres alterado.";
$TEXT{'lxc_storage_failed'} = "O armazenamento não foi alterado. Pare todos os contêineres primeiro; veja /var/log/easynas/lxc.log.";
$TEXT{'lxc_volume_unsafe'} = "O volume dos contêineres precisa pertencer ao root, e ninguém mais pode gravar nele. Na página Volumes, abra as configurações do volume e defina o proprietário como root, e o grupo e os outros como somente leitura. Os compartilhamentos nesse volume ficam somente leitura, por isso o melhor é um volume só para contêineres.";
$TEXT{'lxc_internal_warning'} = "Os contêineres estão no disco do sistema, que uma atualização de firmware apaga.";
$TEXT{'lxc_choose_volume'} = "Mantê-los em um volume";
$TEXT{'lxc_kept_on'} = "Os contêineres ficam em";
$TEXT{'lxc_change'} = "Alterar";
