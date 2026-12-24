name 'd8-no-demolishers'
version '0.1.0'
author 'Steel Hull Studio'
description 'Removes zombie Demolishers from entity spawn groups, or disables their block explosion damage via config.lua.'
min_core_version '0.7.206'
game_version '3.5+'

config 'config.lua'

content_scripts {
    'content/demolishers.lua',
}
