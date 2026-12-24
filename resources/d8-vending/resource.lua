name 'd8-vending'
version '0.1.0'
author 'Steel Hull Studio'
description 'Vending machines in towns sell their own kind of goods: juices and teas, energy drinks, or water, restocked every day.'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: config.lua steers it at server start (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it
-- from doubling the older themed vending mod.

config 'config.lua'

content_scripts {
    'content/vending.lua',
}
