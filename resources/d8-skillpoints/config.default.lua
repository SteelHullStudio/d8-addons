-- d8-skillpoints settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-skillpoints.SkillPointsPerLevel 5
-- The levels are built when the server starts: restart the server after a change.

Config = {
    -- Skill points a player gets per level-up. The game gives 1.
    SkillPointsPerLevel = 3,

    -- The highest level a player can reach. nil = the game's own (300).
    MaxLevel = nil,

    -- When an older skill point mod already runs on this server (in its Mods folder or as a resource),
    -- d8-skillpoints changes nothing. false = d8-skillpoints always sets the points.
    SkipWhenOlderModRuns = true,
}
