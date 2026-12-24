name 'd8-lootbag-timer'
version '0.1.0'
author 'Steel Hull Studio'
description 'Changes how long zombie loot bags stay on the ground before despawning (default 3 hours, the game itself: 1 hour).'
min_core_version '0.7.206'
game_version '3.5+'

config 'config.lua'

content_scripts {
    'content/lootbag_timer.lua',
}
