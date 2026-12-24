-- d8-lootbag-timer settings.
-- Day8 copies this file to config.lua on first start: edit config.lua, not this file.
-- Restart the server after changing these settings.

Config = {
    -- Seconds a dropped zombie loot bag stays in the world before despawning.
    -- Vanilla default is 1200 seconds (20 minutes). 3600 = 1 hour.
    StaySeconds = 3600,

    -- Loot bag entity classes to update.
    Classes = {
        'EntityLootContainerRegular',
        'EntityLootContainerStrong',
        'EntityLootContainerBoss',
    },
}
