name 'd8-lootbags'
version '0.1.0'
author 'Steel Hull Studio'
description 'Zombies drop a loot bag more often: the chance in percent in config.lua (default 25 instead of 4 to 10).'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: config.lua steers it at server start (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it
-- from doubling an older loot bag mod.

config 'config.lua'

content_scripts {
    'content/lootbags.lua',
}
