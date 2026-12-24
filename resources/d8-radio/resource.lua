name 'd8-radio'
version '0.2.0'
author 'Steel Hull Studio'
description 'Synced 3D block radios, car radios and a personal walkman with a Minimal Dark tuner panel.'
min_core_version '0.7.156'
game_version '3.5'

-- Audio playback uses the CreateAudioStream natives from Day8Core 0.7.159.
-- On older cores the resource still loads and tells the player once that
-- playback is unavailable.

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'audio/*.ogg',
}

shared_scripts {
    'shared/util.lua',
    'shared/music.lua',
    'shared/songs.lua',
    'shared/speakers.lua',
}

server_scripts {
    'server/main.lua',
    'server/speakers.lua',
}

client_scripts {
    'client/main.lua',
    'client/speakers.lua',
}
