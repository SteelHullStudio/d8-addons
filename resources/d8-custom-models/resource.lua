name 'd8-custom-models'
version '0.1.0'
author 'Steel Hull Studio'
description 'Load .fbx, .glb and .obj models directly in Lua without Unity: attach armor pieces to player bones and tweak scale, color and metal finish live.'
min_core_version '0.7.253'
game_version '3.5+'

config 'config.lua'

files {
    'models/knight_helm.fbx',
    'models/knight_pauldron.obj',
    'models/knight_pauldron.mtl',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
