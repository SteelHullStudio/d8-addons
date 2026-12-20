name 'd8-emotes'
version '0.1.0'
author 'Steel Hull Studio'
description 'Emote menu, favourites with keybinds, /e commands and JSON emote packs with a Minimal Dark UI.'
min_core_version '0.7.156'
game_version '3.5'

config 'config.lua'
ui_page 'html/index.html'

files {
    'data/*.json',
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
