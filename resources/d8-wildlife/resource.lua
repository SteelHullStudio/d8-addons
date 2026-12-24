name 'd8-wildlife'
version '0.1.0'
author 'Steel Hull Studio'
description 'Choose which animals your world has: bears, boars, zombie dogs, snakes, zombie vultures, wolves and coyotes, insect and bee swarms, one switch each.'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: what it changes is part of the game data Day8 builds at server start and gives every player.
-- config.lua steers it (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it from doubling an older remove mod.

config 'config.lua'

content_scripts {
    'content/wildlife.lua',
    'content/bears.lua',
    'content/boars.lua',
    'content/dogs.lua',
    'content/snakes.lua',
    'content/vultures.lua',
    'content/wolves.lua',
    'content/swarms.lua',
}
