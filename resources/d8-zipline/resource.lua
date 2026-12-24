name 'd8-zipline'
version '0.1.0'
author 'Steel Hull Studio'
description 'Cables between two points that you ride hanging from a trolley: build two anchors, run a cable, hang on and slide. By hand or with a powered winch back up.'
min_core_version '0.7.214'
game_version '3.5+'

config 'config.lua'

files {
    'audio/*.ogg',
}

-- What the game loads at the start of the server: the two anchors and how they are made.
content_scripts {
    'content/*.lua',
}

shared_scripts {
    'shared/cable.lua',
    'shared/ride.lua',
}

server_scripts {
    'server/main.lua',
    'server/rides.lua',
}

client_scripts {
    'client/look.lua',
    'client/others.lua',
    'client/main.lua',
}
