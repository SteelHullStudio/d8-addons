name 'd8-showcase'
version '0.3.6'
author 'Steel Hull Studio'
description 'Admin screenshot showcase: runs scripted scenes (place, time of day, weather, props, demo screens of other resources, a cinematic camera) and saves clean screenshots plus a manifest in the admin\'s own game.'
min_core_version '0.7.170'
game_version '3.5'

config 'config.lua'

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
