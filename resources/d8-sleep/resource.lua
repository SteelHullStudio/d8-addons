name 'd8-sleep'
version '0.1.0'
author 'Steel Hull Studio'
description 'Sleep through the night: hold the use key on a bed or bedroll at night. Alone the night passes at once; on a server a share of the players must sleep. /skipnight for admins.'
min_core_version '0.7.206'
game_version '3.5'

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

shared_scripts {
    'shared/sleep.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
