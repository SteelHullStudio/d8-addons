-- d8-concrete default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- In-game hours from freshly poured to fully cured (24 = one in-game day).
    CureHours = 24,

    -- Strength over the cure. 'at' is the share of the cure (0 = just poured,
    -- 1 = cured), 'strength' the share of the block's full hit points it has
    -- from then on. The first stage must start at 0 and the last end at 1 with
    -- strength 1. Wet concrete without a stand-in block (see WetStandIns) gets
    -- its weakness as block damage, so it also shows cracks until it cures.
    -- paint: how the block looks in that stage, a paint of the game (painting.xml, as the paint brush has them;
    -- Day8Core 0.7.180 or newer), or 'wet' / 'drying' for the textures below. Wet concrete is dark, then it dries
    -- to grey, and cured concrete loses the paint and shows the block's own texture again.
    Stages = {
        { at = 0.0, strength = 0.25, label = 'Wet', paint = 'wet' },
        { at = 0.35, strength = 0.5, label = 'Setting', paint = 'drying' },
        { at = 0.7, strength = 0.8, label = 'Hardening', paint = 'drying' },
        { at = 1.0, strength = 1.0, label = 'Cured' },
    },

    -- Paint the stages (see paint above). Off: curing concrete keeps the block's own texture.
    PaintStages = true,

    -- The wet concrete texture: PNGs of this resource (512x512, colour, normal and specular), added to the game's
    -- block textures for every player (Day8Core 0.7.181). Without the files, or on an older Day8Core, the wet
    -- stage uses WetFallback, a paint of the game.
    WetTexture = {
        diffuse = 'textures/wet_concrete_d.png',
        normal = 'textures/wet_concrete_n.png',
        specular = 'textures/wet_concrete_s.png',
    },
    WetFallback = 'Concrete_dark_grey',

    -- Nearly dry concrete: the same grain, lighter (setting and hardening). Without the files: DryingFallback.
    DryingTexture = {
        diffuse = 'textures/drying_concrete_d.png',
        normal = 'textures/drying_concrete_n.png',
        specular = 'textures/drying_concrete_s.png',
    },
    DryingFallback = 'Concrete_grey',

    -- Wet concrete is weaker: true gives a block its stage's weakness as damage (it then also shows the game's
    -- cracks until it cures, over the paint). Off by default so the stages look clean; the cure still takes its time.
    WeaknessAsDamage = false,

    -- Which blocks are concrete. A block matches when its shape family
    -- (concreteShapes for concreteShapes:cube) is in Families, its exact name
    -- is in Blocks, or its name contains one of Keywords (case-insensitive),
    -- and no Exclude keyword is in its name. Use /concrete block while looking
    -- at a block to see its name and family.
    Families = { 'concreteShapes' },
    Blocks = {},
    Keywords = {},
    Exclude = { 'destroyed', 'pallet', 'terr' },

    -- Wet stand-in blocks: a family or block name -> the block (or family)
    -- used while the concrete is wet. When the stand-in exists in the game
    -- (an addon with weak "wet concrete" shapes, which can also hold less load),
    -- the block is swapped to it and back to the real concrete when cured; the
    -- shape is kept. The game itself has no wet concrete blocks, so this is
    -- empty and the weakness is applied as damage instead.
    -- Example: WetStandIns = { concreteShapes = 'wetConcreteShapes' },
    WetStandIns = {},

    -- Only concrete a player poured cures (placed, upgraded with concrete mix,
    -- or built with d8-buildassist). Concrete from prefabs, POI resets and other
    -- scripts stays as it is.
    OnlyPlayerPlacements = true,

    -- Rain slows curing of concrete that is open to the sky.
    Rain = {
        Enabled = true,
        CureRate = 0.5,        -- curing speed while it rains on the block (0 = stops, 1 = no effect)
        MinRain = 0.2,         -- biome rain value (0..1) from which it counts as raining
        MinSkyExposure = 0.3,  -- blocks with less sky above them (0..1) are sheltered
        SampleSeconds = 30,    -- how often the biome weather is read (real seconds)
    },

    -- Optional finishing tool (a "vibrator"): look at curing concrete while
    -- carrying one of Items and use /finish (or the key) to speed it up once.
    Finishing = {
        Enabled = true,
        Items = { 'meleeToolRepairT3Nailgun' },
        Consume = nil,          -- e.g. { item = 'resourceConcreteMix', count = 1 } taken per use
        Speedup = 0.5,          -- share of the remaining cure time that is skipped
        MaxDistance = 4.0,      -- metres between the player and the block
        Command = 'finish',
        Key = '',               -- e.g. 'Y'; empty = command only (players can bind it in the key settings)
    },

    -- The small curing tooltip when you look at curing concrete.
    Tooltip = {
        Enabled = true,
        MaxDistance = 5.0,
        PollIntervalMs = 400,
    },

    -- Scheduler. The cure queue is grouped in buckets of in-game minutes and
    -- only due blocks are visited, so thousands of curing blocks cost nothing
    -- between their stage changes.
    Tick = {
        IntervalMs = 3000,      -- how often due blocks are looked at (real ms)
        BucketMinutes = 10,     -- in-game minutes per queue bucket
        MaxPerTick = 200,       -- blocks handled per tick at most; the rest waits for the next tick
        RetryMinutes = 30,      -- in-game minutes before a block in an unloaded chunk is tried again
        SaveIntervalMs = 5000,  -- how often changed regions are written to the resource KVP
    },

    -- Limits that keep the saved data small (KVP: 64 KB per region of 16x16x16 blocks).
    MaxTracked = 40000,
    MaxPerRegion = 600,

    -- Admins (7DTD admins always) may use /concrete stats, /concrete cure and /concrete cureall.
    AdminAce = 'd8concrete.admin',
}
