name 'd8-autoroof'
version '0.1.0'
author 'Steel Hull Studio'
description 'A roof over the walls you point at, in one go: flat, shed, gable, hip or pyramid, with a preview and the cost first, built a few blocks per tick, undone with the material back.'
min_core_version '0.7.206'
game_version '3.5'

-- Builds through d8-buildassist (0.1.7 or newer): its checks, payment and undo.
dependencies { 'd8-buildassist' }

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

shared_scripts {
    'shared/roof.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
