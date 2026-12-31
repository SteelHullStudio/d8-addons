name 'd8-custom-hud-v4'
version '0.2.0'
author 'Steel Hull Studio'
description 'Apex Horizon HUD (v4) and matching menu theme for vanilla 7 Days to Die: integrated bottom-centre split vitals over a quality-glow 10-slot toolbelt, twin food/water arcs, day-cycle compass, vehicle speedometer, combat target bar, prompts, toasts, chat, GPU-optimised animations and full config.lua colour control.'
min_core_version '0.7.214'
game_version '3.5+'

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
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
