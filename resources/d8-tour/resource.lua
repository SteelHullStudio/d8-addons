name 'd8-tour'
version '0.1.1'
author 'Steel Hull Studio'
description 'A guided tour for a showcase server: every visitor is held from the moment they join and sees the server\'s scenes through a cinematic camera with a short story, one after the other or picked from a menu. Nobody plays freely; admins can step out with /tour leave.'
min_core_version '0.7.205'
game_version '3.5'

-- The stops are d8-showcase scenes (their places, props, demo screens and camera moves). The server builds each stop
-- for the visitor who watches it; a game only asks for a stop by its number.
dependencies { 'd8-showcase' }

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/fonts/SairaStencilOne-Regular.woff',
    'html/fonts/BarlowCondensed-Medium.woff',
    'html/fonts/BarlowCondensed-SemiBold.woff',
    'html/fonts/BarlowCondensed-Bold.woff',
    'html/fonts/OFL-SairaStencilOne.txt',
    'html/fonts/OFL-BarlowCondensed.txt',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
