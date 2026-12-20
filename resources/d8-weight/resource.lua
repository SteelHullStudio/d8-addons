name 'd8-weight'
version '0.1.2'
author 'Steel Hull Studio'
description 'Encumbrance: carried weight from the bag, toolbelt and worn gear, with heavy and overloaded buffs that slow you down and cost stamina, and a small kg / capacity readout.'
min_core_version '0.7.156'
game_version '3.5'

-- The slow-down is a pair of real game buffs (content/buffs.lua) with the game's own
-- passive effects (WalkSpeed, RunSpeed, JumpStrength, StaminaLoss, StaminaChangeOT).
-- On Day8Core with GetLocalPlayerCVar (Wave 3A) the game's own carry capacity
-- (Pack Mule, pocket mods) can raise the weight capacity too; see GameCarrySlots.

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

content_scripts {
    'content/buffs.lua',
}

shared_scripts {
    'shared/weight.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
