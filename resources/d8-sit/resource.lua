name 'd8-sit'
version '0.2.2'
author 'Steel Hull Studio'
description 'Sit or lie down on any vanilla or modded chair, bench, stool, sofa, or bed: on the seat, facing away from the backrest, along the bed.'
min_core_version '0.7.189'
game_version '3.5'

config 'config.lua'

shared_scripts {
    'shared/matcher.lua',
    'shared/furniture.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
