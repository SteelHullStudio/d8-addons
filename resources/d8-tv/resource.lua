name 'd8-tv'
version '0.3.3'
author 'Steel Hull Studio'
description 'Synced in-world TV screens with channel pages, slideshows, server info and a Minimal Dark remote.'
min_core_version '0.7.156'
game_version '3.5'

-- World screens and channel audio use the CreateWorldScreen and
-- CreateAudioStream natives from Day8Core 0.7.159. On older cores the
-- resource still loads and tells the player once that screens are unavailable.

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/channels/channel.css',
    'html/channels/channel.js',
    'html/channels/clock.html',
    'html/channels/slides.html',
    'html/channels/info.html',
    'html/channels/img/*.jpg',
}

shared_scripts {
    'shared/models.lua',
    'shared/fit.lua',
    'shared/util.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
