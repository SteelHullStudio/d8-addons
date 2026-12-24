name 'd8-alwaysnight'
version '0.1.0'
author 'Steel Hull Studio'
description 'The sun is gone: zombies always behave as at night, from dusk to pitch dark. Days, traders, quests and the blood moon go on.'
min_core_version '0.7.206'
game_version '3.5'

config 'config.lua'

shared_scripts {
    'shared/night.lua',
}

server_scripts {
    'server/main.lua',
}
