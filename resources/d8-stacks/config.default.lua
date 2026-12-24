-- d8-stacks settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level number can also be set in day8.cfg, for example:  d8-stacks.Multiplier 100
-- Stack sizes are built when the server starts: restart the server after a change.

Config = {
    -- Every stack is the game's own size times this number. 30000 makes almost everything stack to Max
    -- (a torch of 50 becomes 65535) and gives single items such as tools a stack of 30000.
    -- 1 = the game's own sizes. Smaller steps: 10, 100, 1000.
    Multiplier = 30000,

    -- The largest stack, whatever the multiplier gives. 65535 is the most the game can save.
    -- The world option "Stack Size" (in the game's settings) caps stacks at 30000 when it is not 100%:
    -- set Max = 30000 on such a world, or the forge can stop with a bigger stack in it.
    Max = 65535,

    -- Exact sizes for single items or blocks; they win over Multiplier and Max (still at most 65535).
    -- Items = { resourceWood = 5000 },  Blocks = { cobblestoneShapes = 1000 }
    Items = {},
    Blocks = {},

    -- Items and blocks that keep the game's own size, by name: Keep = { 'meleeToolRepairT3Nailgun' }
    Keep = {},

    -- When an older stack mod already runs on this server (in its Mods folder or as a resource), d8-stacks
    -- leaves the stacks to it and changes nothing. false = d8-stacks always sets them.
    SkipWhenOlderModRuns = true,
}
