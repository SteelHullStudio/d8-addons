name 'd8-stacks'
version '0.1.0'
author 'Steel Hull Studio'
description 'Bigger stacks: every item and block stacks to the game\'s own size times a number you choose, up to 65535.'
min_core_version '0.7.206'
game_version '3.5+'

-- Content only: the stack sizes are part of the game data Day8 builds at server start and gives every player.
-- config.lua steers it (Day8Core 0.7.190+); ResourceStarted (0.7.206+) keeps it from doubling an older stack mod.

config 'config.lua'

content_scripts {
    'content/game_stacks.lua',
    'content/stacks.lua',
}
