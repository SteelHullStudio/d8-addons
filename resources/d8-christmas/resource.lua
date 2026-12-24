name 'd8-christmas'
version '0.1.5'
author 'Steel Hull Studio'
description 'Christmas for the whole server: presents to find and in containers, Santa\'s sleigh in place of the air drop plane, a welcome, friendly chat lines and jingles. Starts and ends by itself, every year.'
min_core_version '0.7.214'
game_version '3.5+'

config 'config.lua'
ui_page 'html/index.html'

files {
    'data/*.unity3d',
    'audio/*.ogg',
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/fonts/*',
    'data/cars/*.png',
}

-- What the game loads at the start of the server: the present, its loot, and the sleigh in place of the plane.
content_scripts {
    'shared/season.lua',
    'shared/decorations.lua',
    'content/*.lua',
}

shared_scripts {
    'shared/season.lua',
    'shared/parts.lua',
    'shared/decorations.lua',
    'shared/streets.lua',
    'shared/cars.lua',
}

server_scripts {
    'server/main.lua',
    'server/welcome.lua',
    'server/chat.lua',
    'server/presents.lua',
    'server/loot.lua',
    'server/santa.lua',
    'server/neighbours.lua',
    'server/decorations.lua',
    'server/streets.lua',
    'server/squares.lua',
    'server/hats.lua',
    'server/cars.lua',
}

client_scripts {
    'client/main.lua',
    'client/presents.lua',
    'client/decorations.lua',
    'client/streets.lua',
    'client/hats.lua',
    'client/cars.lua',
    'client/photos.lua',
}
