name 'd8-custom-hud-v3'
version '0.3.0'
author 'Steel Hull Studio'
description 'Military Field Ops HUD (v3) and matching menu theme for vanilla 7 Days to Die: chamfered tactical telemetry plates, segmented LED vital bars, magazine bullet pips, optional CRT scanlines, six field colour presets and pause-menu settings via config.lua.'
min_core_version '0.7.214'
game_version '3.5+'

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/screens.css',
    'html/app.js',
    'html/screens.js',
    'html/fx.js',
    'html/assets/*',
    'html/fonts/*',
}

content_scripts {
    'shared/theme.lua',
    'content/theme.lua',
}

shared_scripts {
    'shared/theme.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
