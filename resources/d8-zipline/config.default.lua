-- d8-zipline default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- ---- building -------------------------------------------------------------------------------------------------

    -- The two blocks. Craft: false (only from the creative menu and other scripts), or a recipe.
    Anchor = {
        Craft = { count = 2, craft_time = 20, craft_area = 'workbench', ingredients = { { 'resourceForgedIron', 6 }, { 'resourceMechanicalParts', 2 } } },
        MaxDamage = 1500,
    },
    -- The winch is an anchor with a motor. Connected to power it draws riders up to it.
    WinchAnchor = {
        Craft = { count = 1, craft_time = 60, craft_area = 'workbench', ingredients = { { 'resourceForgedIron', 10 }, { 'resourceMechanicalParts', 6 }, { 'resourceElectricParts', 8 } } },
        MaxDamage = 1500,
        RequiredPower = 20, -- watts
    },

    Link = {
        MinLength = 6,          -- metres between the anchors
        MaxLength = 100,        -- metres, at most 120
        MaxSlope = 40,          -- degrees between the anchors
        PerAnchor = 2,          -- cables on one anchor
        PerPlayer = 10,         -- cables one player may build (0 = no limit)
        Reach = 4,              -- metres from an anchor to run a cable
        -- What a cable costs for every metre, rounded up. {} = nothing.
        Items = { { 'resourceForgedIron', 0.2 } },
        GiveBack = 0.5,         -- the part you get back when you take a cable down (0 to 1)
        GiveUpSeconds = 180,    -- a cable you run and do not fasten is dropped after this
        BuildRights = true,     -- both ends must be where the player may build (land claims, traders, protected areas)
    },

    Cable = {
        Sag = { PerMetre = 0.03, Min = 0.15, Max = 3 }, -- metres that the middle hangs through
        Height = 0.45,          -- metres above the floor of the anchor block where the cable is fastened
        Color = '#5b5f63',
        Width = 0.035,          -- metres
        Step = 1.5,             -- metres per straight bit: smaller = rounder
        ShowWithin = 250,       -- metres
    },

    -- What must be free under a cable: a rider hangs Hang metres under it.
    Way = {
        Hang = 2.15,            -- metres from the cable to the feet
        Width = 0.7,            -- metres
        MaxPlatform = 8,        -- metres of floor under the first and the last part of a cable
        MaxLift = 1.1,          -- metres that this floor may be closer to the cable than Hang (bent arms and knees)
        -- Blocks that nobody bumps into, by a part of their name. Only used before Day8Core can tell it by itself.
        Pass = { 'air', 'water', 'grass', 'plant', 'flower', 'decal', 'sign', 'shrub', 'weed', 'cobweb', 'cable' },
    },

    -- ---- riding ---------------------------------------------------------------------------------------------------

    Ride = {
        BuilderOnly = false,    -- true: only who built a cable rides it (admins always)
        BuildRights = false,    -- true: only who may build at an end of the cable rides it
        Reach = 1.3,            -- metres between the cable and the hands (2.1 m above the feet) to hang on anywhere along it
        Weight = 80,            -- kg of a player
        WeightPerSlot = 0.8,    -- kg for every filled slot of the backpack: heavier goes faster
        Friction = 0.025,       -- of the wheels: below this slope (0.025 = 2.5 in 100) nobody starts to slide
        AirDrag = 0.55,         -- the wind: higher = a lower top speed
        MaxSpeed = 20,          -- m/s; the trolley brakes by itself above it
        Brake = 8,              -- m/s2 of the brake key
        EndBrake = 5,           -- m/s2 of the buffer before the end, a wall and another rider
        PullPower = 3,          -- m/s2 with which arms and winch get going
        EndGap = 1.0,           -- metres before the anchor where the ride ends
        StopGap = 0.9,          -- metres before something that was built in the way
        RiderGap = 2.5,         -- metres between two riders
        StepOff = true,         -- step off by itself at an end with a floor
        LetGoWhenHit = 5,       -- a hit by somebody or something of at least this much damage throws the rider off; false = never
        KeepSpeed = 0.8,        -- the part of the speed that goes along when letting go (needs a newer Day8Core than 0.7.237)
    },

    -- Uphill by hand.
    Hand = {
        Enabled = true,
        Speed = 0.9,            -- m/s
        Stamina = 9,            -- a second
        MinStamina = 3,         -- below this the arms give up
    },

    -- Uphill with a winch anchor.
    Winch = {
        Enabled = true,
        Speed = 4.5,            -- m/s
        NeedsPower = true,      -- false: it runs without electricity
    },

    -- The view and the body.
    Look = {
        View = 'keep',          -- 'keep', 'first' or 'third'
        Lean = 7,               -- degrees the body swings at most when it speeds up or brakes (third person and others)
        Animation = 'd8-zipline:anims/zipline.json#hang', -- or an animation of another resource; false = none
        Trolley = { Color = '#8d3a22', Metal = '#777c80' },
    },

    Sound = {
        Volume = 0.7,           -- 0 = silent
        Range = 30,             -- metres
    },

    -- Default keys. Players change them in the game's own Controls settings, on the Day8 tab.
    Keys = {
        Pull = 'W', Brake = 'S', LetGo = 'Space',
        PadPull = 'rt', PadBrake = 'lt', PadLetGo = 'a',
    },

    -- ---- the server -----------------------------------------------------------------------------------------------

    Net = {
        Report = 250,           -- milliseconds between two messages of a rider
        ShowWithin = 220,       -- metres from the cable at which others see the riders
        Silence = 4,            -- seconds without a message before the server ends a ride
    },

    -- How much the server allows above what gravity gives. Too low hits players on a bad line.
    Check = {
        Speed = 1.5,            -- m/s
        Height = 0.5,           -- metres
        Metres = 3,
        Place = 9,              -- metres between where a rider says they hang and where the server sees them
        Strikes = 4,            -- wrong places in a row that end the ride; a wrong speed ends it at once
    },

    -- Who may use /zipline remove on every cable. Admins always may.
    AdminAce = 'd8-zipline.admin',

    -- ---- texts ----------------------------------------------------------------------------------------------------

    Text = {
        AnchorName = 'Zipline Anchor',
        AnchorDesc = 'Place two of these within 100 metres of each other and run a cable between them. A rider hangs 2 metres under the cable, so put it above a high floor: on a wall, a post or under a roof.',
        WinchName = 'Zipline Winch',
        WinchDesc = 'A zipline anchor with a motor. Connect it to power and it draws riders up to it.',

        PromptStart = 'Press {key} to run a cable from here',
        PromptEnd = 'Press {key} to fasten the cable here',
        PromptRide = 'Press {key} to hang on',

        Started = 'The cable is fastened. Go to the other anchor and fasten it there. /zipline stop drops it.',
        Stopped = 'You dropped the cable.',
        Linked = 'The zipline is ready: %d metres.',
        Removed = 'The cable is down.',
        Riding = '%s: let go   %s: brake, standing still: turn round   %s: pull yourself along',

        TooFar = 'Too far from the anchor.',
        NoAnchor = 'There is no zipline anchor here.',
        Same = 'That is the anchor you started from.',
        TooLong = 'The cable is too long: %d metres, at most %d.',
        TooShort = 'The anchors are too close together.',
        TooSteep = 'Too steep: %d degrees, at most %d.',
        InTheWay = 'Something is in the way, %d metres from where you started.',
        TooLow = 'The anchor %s is too close to the floor: riders need %s metres.',
        LowStart = 'you started from', LowEnd = 'here',
        NotLoaded = 'That end is too far away to check. Come closer to the middle and try again.',
        MayNotBuild = 'You may not build at one of the ends.',
        Full = 'No more cables fit on that anchor.',
        TooMany = 'You have built the most cables allowed here (%d).',
        AlreadyLinked = 'These two are already connected.',
        NeedItems = 'A cable this long takes %s.',
        NoCable = 'There is no cable of yours here.',

        Taken = 'Somebody hangs there.',
        NotYours = 'This zipline is not yours.',
        Refused = 'You could not hold on.',
        Broken = 'The cable is gone!',
        Hit = 'The hit made you let go.',
        Tired = 'Your arms are tired.',
        Usage = '/zipline start | stop | remove | list',
    },
}
