-- d8-wildlife settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A setting can also be set in day8.cfg, for example:  d8-wildlife.Bears false
-- The animals are built when the server starts: restart the server after a change.
--
-- true = that animal is gone from the world: no world spawns, POI sleepers and Twitch events spawn a hostile chicken
-- instead, and the challenges for it count hostile chickens. false = the game's own.

Config = {
    -- Bear, small bear and zombie bear.
    Bears = true,

    -- Boar, zombie boar and Grace (the boss boar).
    Boars = true,

    -- Zombie dogs.
    Dogs = true,

    -- Snakes.
    Snakes = true,

    -- Zombie vultures, normal and radiated.
    Vultures = true,
    -- true = only the radiated vultures go; the normal zombie vultures stay. Needs Vultures = true.
    RadiatedVulturesOnly = false,

    -- Wolves, dire wolves and coyotes.
    Wolves = true,

    -- The fly swarms Rancher zombies spit at you (also the feral, radiated, charged and infernal ones).
    InsectSwarms = true,

    -- The bee swarms when you take honey from a tree stump or an apiary without a smoker.
    BeeSwarms = true,

    -- When an older remove mod already runs on this server (in its Mods folder or as a resource), d8-wildlife
    -- leaves those animals to it and patches nothing twice. false = d8-wildlife always does every switch.
    SkipWhenOlderModRuns = true,
}
