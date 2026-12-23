name 'd8-emotes'
version '0.5.0'
author 'Steel Hull Studio'
description 'Emote menu, favourites with keybinds and /e commands; the emotes are Day8 animation clips everyone sees.'
min_core_version '0.7.194'
game_version '3.5'

config 'config.lua'
ui_page 'html/index.html'

files {
    'data/*.json',
    'audio/*.wav',
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

shared_scripts {
    'shared/util.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
