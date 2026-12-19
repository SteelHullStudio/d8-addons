name 'd8-sit'
version '0.1.1'
author 'Steel Hull Studio'
description 'Sit or lie down on any vanilla or modded chair, bench, stool, sofa, or bed.'
min_core_version '0.7.156'
game_version '3.5'

config 'config.lua'

shared_scripts {
    'shared/matcher.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
