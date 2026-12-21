name 'd8-showcase'
version '0.4.1'
author 'Steel Hull Studio'
description 'Screenshots of your server and your resources, taken by the game: /showcase here shoots golden hour, a clear day, an aerial view, the weather and a sky-studio product shot where you stand, on any world. Scripted scenes place props, open other resources\' screens with demo data and fly a cinematic camera; clean pictures plus a manifest are saved in the admin\'s own game and the world is put back afterwards.'
min_core_version '0.7.176'
game_version '3.5'

config 'config.lua'

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
