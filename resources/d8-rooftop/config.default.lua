-- d8-rooftop settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-rooftop.Satellites false
-- Recipes are built when the server starts: restart the server after a change.

Config = {
    -- The game's chimneys (cap, large, large with smoke) can be crafted.
    Chimneys = true,

    -- The game's satellite dishes (large, small on a wall, small on a floor) can be crafted.
    Satellites = true,

    -- Where they are crafted: 'workbench', 'chemistryStation', 'cementMixer', 'forge', or '' for the backpack.
    CraftArea = 'workbench',

    -- What each one costs: { item, count } pairs. Any item of the game works.
    Recipes = {
        capChimney = { { 'resourceElectricParts', 4 }, { 'resourceForgedIron', 5 }, { 'resourceGlue', 5 } },
        capChimneyLarge = { { 'resourceElectricParts', 8 }, { 'resourceForgedIron', 10 }, { 'resourceGlue', 5 } },
        capChimneyLargeSmoke = { { 'resourceElectricParts', 8 }, { 'resourceForgedIron', 10 }, { 'resourceGlue', 5 } },
        satelliteUnitLarge = { { 'resourceElectricParts', 8 }, { 'resourceForgedIron', 10 }, { 'resourceGlue', 5 } },
        satelliteUnitSmallWall = { { 'resourceElectricParts', 4 }, { 'resourceForgedIron', 5 }, { 'resourceGlue', 5 } },
        satelliteUnitSmallFloor = { { 'resourceElectricParts', 4 }, { 'resourceForgedIron', 5 }, { 'resourceGlue', 5 } },
    },

    -- When the older chimney or satellite mod already runs on this server (in its Mods folder or as a
    -- resource), d8-rooftop leaves that part to it. false = d8-rooftop always adds every recipe.
    SkipWhenOlderModRuns = true,
}
