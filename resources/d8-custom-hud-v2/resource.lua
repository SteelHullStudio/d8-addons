name 'd8-custom-hud-v2'
version '0.3.0'
author 'Steel Hull Studio'
description 'Glass-Tech Dock HUD (v2) and matching menu theme for vanilla 7 Days to Die: frosted dark-glass floating vitals dock, six modern colour presets, hex overrides, rounded corners, compass pill, ammo capsule and pause-menu settings via config.lua.'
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
