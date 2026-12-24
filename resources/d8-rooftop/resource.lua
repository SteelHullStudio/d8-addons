name 'd8-rooftop'
version '0.1.0'
author 'Steel Hull Studio'
description 'Craft the game\'s chimneys and satellite dishes at the workbench, to finish a roof.'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: config.lua steers it at server start (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it
-- from doubling the older chimney and satellite mods.

config 'config.lua'

content_scripts {
    'content/rooftop.lua',
}
