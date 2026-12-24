name 'd8-starterkit'
version '0.1.1'
author 'Steel Hull Studio'
description 'New characters pick one of 15 starter classes, each a kit of the same value, on top of the game\'s own start items.'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: config.lua steers it at server start (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it
-- from doubling the older starter kit mod. The icons are the game's own item icons, tinted per class.

config 'config.lua'

content_scripts {
    'content/texts.lua',
    'content/starterkit.lua',
}
