name 'd8-buildassist'
version '0.1.1'
author 'Steel Hull Studio'
description 'Server-checked build helpers: repeat a block along a line, fill an area, bulk upgrade, rotate a selection and undo, paid like vanilla.'
min_core_version '0.7.156'
game_version '3.5'

-- Needs the Wave 3B block natives (GetBlockState, SetBlock, RotateBlock,
-- CanPlayerBuildAt and AddOutlineBox for the preview; docs/WAVE3B.md in Day8Core).
-- On an older core the resource loads, says so once and does nothing.

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

shared_scripts {
    'shared/geometry.lua',
}

server_scripts {
    'server/plan.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
