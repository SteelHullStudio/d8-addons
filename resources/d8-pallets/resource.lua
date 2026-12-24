name 'd8-pallets'
version '0.1.0'
author 'Steel Hull Studio'
description 'Pallets, bags, bricks, lumber, pipes, tyres and other stacks of goods can be looted for what they show.'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: config.lua steers it at server start (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it
-- from doubling the older lootable pallets mod.

config 'config.lua'

content_scripts {
    'content/pallet_data.lua',
    'content/pallets.lua',
}
