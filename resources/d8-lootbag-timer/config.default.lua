-- d8-lootbag-timer settings.
-- Day8 copies this file to config.lua on first start: edit config.lua, not this file.
-- Restart the server after changing these settings.

Config = {
    -- Seconds a dropped zombie loot bag stays in the world before despawning.
    -- The game itself keeps them for 3600 seconds (1 hour). 60 to 86400.
    StaySeconds = 10800,

    -- Loot bag entity classes to update.
    Classes = {
        'EntityLootContainerRegular',
        'EntityLootContainerNurse',
        'EntityLootContainerLab',
        'EntityLootContainerUtility',
        'EntityLootContainerSoldier',
        'EntityLootContainerThug',
        'EntityLootContainerStrong',
        'EntityLootContainerBoss',
        'EntityLootContainerPlague',
    },
}
