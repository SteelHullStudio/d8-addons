name 'd8-concrete'
version '0.1.6'
author 'Steel Hull Studio'
description 'Classic concrete curing: freshly poured concrete starts wet and weak and cures to full strength over in-game time.'
min_core_version '0.7.156'
game_version '3.5'

-- Curing uses the Wave 3B block natives (GetBlockState, SetBlock, SetBlockDamage
-- and the blockPlaced / blockDestroyed events, docs/WAVE3B.md in Day8Core).
-- On an older core the resource loads, says so once in the server log and does nothing.

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    -- the wet and drying concrete textures (RegisterBlockTexture, Day8Core 0.7.181), made by tools/concrete-textures/make.js;
    -- without them those stages use a game paint
    'textures/*.png',
}

shared_scripts {
    'shared/rules.lua',
}

server_scripts {
    'server/queue.lua',
    'server/cure.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
