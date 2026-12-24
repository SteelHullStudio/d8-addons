-- d8-lootbags settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-lootbags.LootBagPercent 15
-- The chance is built when the server starts: restart the server after a change.

Config = {
    -- Chance in percent that a zombie drops a loot bag when it dies (0 - 100). The game uses 4 to 10.
    LootBagPercent = 25,

    -- Which zombies: every entity class whose name contains one of these (as the classic mod did),
    -- plus the classes in Extra by exact name.
    NameContains = { 'zombie', 'Radiated', 'Feral' },
    Extra = { 'zombieWightFeral' },

    -- When an older loot bag mod already runs on this server (in its Mods folder or as a resource),
    -- d8-lootbags changes nothing. false = d8-lootbags always sets the chance.
    SkipWhenOlderModRuns = true,
}
