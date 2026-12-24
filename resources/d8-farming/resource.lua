name 'd8-farming'
version '0.1.0'
author 'Steel Hull Studio'
description 'Indoor farming: grow trays under a roof with the game\'s seeds, lamps, water, food, warmth, sickness and quality; a powered dew collector waters the trays by itself.'
min_core_version '0.7.214'
game_version '3.5'

-- Uses the block natives and events (GetBlock, SetBlock, blockPlaced, blockDestroyed), IsUnderRoof, GetSkyExposure,
-- GetBiomeWeather, the power natives (AddPowerNode, LinkPower, GetPowerNodesNear, GetPowerNode), the container natives
-- (TakeContainerItem, AddContainerItem, GetNearbyContainers), TakeItem, GiveItem, RegisterRecipe and the client's
-- aim (GetAimBlock where the core has it, else GetAimTarget) with an interaction point. All are in Day8Core 0.7.214.
-- The pump reaches the water in a dew collector only with Day8Core 0.7.243 or newer (collectors in the container
-- natives); on an older core all the rest works and the tray page says the pump needs a newer Day8.

config 'config.lua'
ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

-- seeds may be planted in the dark (Config.PlantInDark); built once at server start
content_scripts { 'content/indoor.lua' }

shared_scripts {
    'shared/rules.lua',
}

server_scripts {
    'server/queue.lua',
    'server/grow.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}
