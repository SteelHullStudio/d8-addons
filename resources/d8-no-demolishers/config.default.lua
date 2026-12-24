-- d8-no-demolishers settings.
-- Day8 copies this file to config.lua on first start: edit config.lua, not this file.
-- Restart the server after changing these settings.

Config = {
    -- 'remove'   : removes zombieDemolition from all entity groups so they never spawn.
    -- 'no_blast' : keeps Demolishers spawning, but sets their explosion block damage to 0.
    Mode = 'remove',

    -- When Mode = 'no_blast', whether their explosion also deals 0 damage to players/entities.
    ZeroEntityDamage = false,
}
