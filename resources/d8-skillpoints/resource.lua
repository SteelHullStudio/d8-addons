name 'd8-skillpoints'
version '0.1.0'
author 'Steel Hull Studio'
description 'More skill points per level: the number in config.lua (default 3 instead of 1).'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: config.lua steers it at server start (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it
-- from doubling an older skill point mod.

config 'config.lua'

content_scripts {
    'content/skillpoints.lua',
}
