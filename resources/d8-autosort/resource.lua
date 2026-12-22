name 'd8-autosort'
version '0.1.2'
author 'Steel Hull Studio'
description 'Quick-sort bag items into nearby unlocked/owned storage containers with configurable rules and Minimal Dark filter UI.'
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
    'shared/rules.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
