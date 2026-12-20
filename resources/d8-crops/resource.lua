name 'd8-crops'
version '0.1.2'
author 'Steel Hull Studio'
description 'Live crop growth stage, percentage, and time-remaining HUD tooltip for vanilla and modded crops.'
min_core_version '0.7.156'
game_version '3.5'

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

shared_scripts {
    'shared/format.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
