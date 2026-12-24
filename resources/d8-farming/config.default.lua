-- d8-farming default configuration.
-- Copy to config.lua in this folder to change it without editing the defaults.
-- Time is the game's own time (in-game minutes): growth follows the day length and stops while the server is down.

Config = {
    -- A farm plot of the game is a grow tray. A seed of the game planted on one grows the d8-farming way.
    Trays = {
        'farmPlotBlockPlayer', 'farmPlotBlockPlayerRaised', 'farmPlotBlockPlayerCornerRound',
        'farmPlotBlock', 'farmPlotBlockRaised', 'farmPlotBlockCornerRound',
    },
    -- Only a tray under a roof (inside a building) is a grow tray; outside, the game's own farming goes on.
    NeedRoof = true,
    -- Water a tray holds, in units (a jar of water is 1), and what a new plant starts with
    TrayWater = 4,
    StartWater = 1,
    StartFood = 0.5,

    -- How a plant grows. Days are in-game days.
    Grow = {
        StepMinutes = 30,          -- growth is computed in steps of this many in-game minutes
        CheckMinutes = 360,        -- a growing plant is looked at at least this often, also when nobody is near
        MinDueMinutes = 10,
        BucketMinutes = 10,        -- the wake-up queue keeps plants in buckets of this many minutes
        WaterGood = 0.3,           -- above this part of a full tray the plant has all the water it wants
        FoodGood = 0.4,            -- above this much food (1 = a full tray) it has all it wants
        FoodMin = 0.35,            -- speed with no food at all
        TempSpan = 12,             -- degrees C outside its range where it stops growing
        SickSpeed = 0.5,           -- a sick plant grows at this speed
        HealPerDay = 0.5,          -- health it gets back a day when nothing is wrong
        DryDamagePerDay = 0.8,     -- health lost a day with no water at all
        TempDamagePerDay = 0.6,    -- at the end of its range (TempSpan out), less in between
        SickDamagePerDay = 0.35,
        SickChancePerHour = 0.04,  -- chance an hour to get sick at full stress (dry, hungry, cold or hot)
        HeatThirst = 0.25,         -- extra water per 10 degrees C above 20
        PumpBelow = 0.6,           -- a pump tops a tray up when it is below this part
    },

    -- Quality follows the care over the plant's life (0 to 1); yield is the game's harvest times this
    Quality = {
        { name = 'Poor', from = 0, yield = 0.5 },
        { name = 'Fair', from = 0.4, yield = 0.8 },
        { name = 'Good', from = 0.6, yield = 1.0 },
        { name = 'Great', from = 0.8, yield = 1.5 },
        { name = 'Perfect', from = 0.93, yield = 2.0 },
    },
    -- Harvested the game's way (hitting the ripe plant), it gives the game's crops; good care adds the difference.
    -- Only a player's harvest gets it: a ripe plant broken by a zombie, an explosion or a script gives no bonus.
    HarvestBonus = true,

    -- The game only lets a seed be planted (and grow) where the sun shines on it. The content script
    -- content/indoor.lua sets that to 0 for the stages of every crop below, so seeds can be planted in a dark room.
    -- Changing this needs a server restart.
    PlantInDark = true,
    -- A seed planted under a roof that is not on a tray (a fertile block missing from Trays) would grow in the dark
    -- by the game's own rules, without care. true: it is refused and the seed goes back to the player.
    RefuseOtherIndoorSeeds = true,

    -- Light: the best lit lamp within Side blocks around and Above blocks over the plant; sky through a window by day
    -- (where the lamps are is looked up again after RescanMinutes in-game minutes, or when a block near it changes)
    Light = { Above = 3, Side = 1, SkyLight = 0.6, DayHours = 14, RescanMinutes = 360 },
    -- light 0..1 (1 = all a plant can use), heat in degrees C; noPower = it gives light without power (a torch)
    Lamps = {
        spotlightPlayer = { light = 1.0, heat = 4, label = 'Spotlight' },
        industrialLight01_player = { light = 0.85, heat = 3, label = 'Industrial light' },
        industrialLight02_player = { light = 0.85, heat = 3, label = 'Industrial light' },
        ceilingLight01_player = { light = 0.6, heat = 2, label = 'Ceiling light' },
        ceilingLight07_player = { light = 0.6, heat = 2, label = 'Ceiling light' },
        lanternDecorLightWhite_player = { light = 0.35, heat = 1, label = 'Lantern' },
        wallTorchLightPlayer = { light = 0.25, heat = 3, noPower = true, label = 'Wall torch' },
        candleWallLightPlayer = { light = 0.1, heat = 1, noPower = true, label = 'Candle' },
        candleTableLightPlayer = { light = 0.1, heat = 1, noPower = true, label = 'Candle' },
    },
    -- Warmth: the biome's weather, moved toward IndoorTemp inside (IndoorBlend 0 = like outside, 1 = always IndoorTemp)
    Warmth = { IndoorTemp = 18, IndoorBlend = 0.6, Fahrenheit = true, MaxLampHeat = 8 },

    -- What a player gives a tray from the bag (in this order); back = the empty container they get back
    Water = {
        { item = 'drinkJarRiverWater', units = 1, back = 'drinkJarEmpty', label = 'a jar of murky water' },
        { item = 'drinkJarBoiledWater', units = 1, back = 'drinkJarEmpty', label = 'a jar of boiled water' },
        { item = 'bucketRiverWater', units = 4, back = 'bucketEmpty', label = 'a bucket of murky water' },
    },
    Food = {
        { item = 'foodRottingFlesh', amount = 0.5, label = 'rotting flesh' },
        { item = 'resourcePotassiumNitratePowder', amount = 0.25, label = 'nitrate powder' },
    },
    Cures = {
        { item = 'medicalAloeCream', health = 0.2, label = 'aloe cream' },
        { item = 'drugHerbalAntibiotics', health = 0.35, label = 'herbal antibiotics' },
    },

    -- Automatic watering: a tank within Reach of a tray pumps its water items into it (the empty ones go back).
    -- The pump is a node on the Day8 power grid (Watts) that links itself to the nearest feed within LinkReach.
    Pump = {
        Tanks = { 'cntDewCollector' },
        Reach = 6,
        Watts = 30,
        NeedsPower = true,         -- false: pumps without power; a server without the power grid always does
        LinkReach = 12,
        EmptiesBack = false,       -- put the empty jars back in the tank (a dew collector fills its slots itself; empty
                                   -- jars in them would only take its room)
        Feeds = { 'relay', 'generator', 'source', 'battery', 'solar', 'switch' },
    },

    -- Recipes added to the game while the resource runs (RegisterRecipe): the spotlight is the grow lamp
    Recipes = {
        { item = 'spotlightPlayer', count = 1, craft_area = 'workbench', craft_time = 30,
          ingredients = { resourceElectricParts = 3, resourceScrapPolymers = 4, resourceForgedIron = 2 } },
    },

    Client = {
        AimMs = 400,               -- how often the player's aim is looked at
        Reach = 4,                 -- metres to a plant to get its prompt
        PromptRadius = 3,          -- the prompt stays while the player stands this close
    },
    Server = {
        TickSeconds = 5,
        MaxPerTick = 20,           -- plants computed a tick at most (the rest wait for the next tick)
        SaveSeconds = 30,          -- what players did, stages, sickness, deaths and pumped water are saved this soon
        StaleSaveSeconds = 300,    -- plants that only grew further (it is computed again from the last save anyway)
        RegionSize = 64,           -- plants are saved in one KVP entry per square of this many metres
    },

    -- Crops: stages from seed to ripe (blocks of the game), the dead plant, the harvest, in-game days to ripe with
    -- perfect care, water (units a day), food (a day, 1 = a full tray), light it wants (0..1), warmth in degrees C
    Crops = {
        corn = { label = 'Corn', stages = { 'plantedCorn1', 'plantedCorn2', 'plantedCorn3HarvestPlayer' }, dead = 'plantedCornDead',
            harvest = 'foodCropCorn', yield = 2, days = 2, water = 2, food = 0.3, light = 0.8, temp = { 12, 32 } },
        potato = { label = 'Potato', stages = { 'plantedPotato1', 'plantedPotato2', 'plantedPotato3HarvestPlayer' }, dead = 'plantedPotatoDead',
            harvest = 'foodCropPotato', yield = 2, days = 2, water = 1.5, food = 0.3, light = 0.6, temp = { 8, 26 } },
        blueberry = { label = 'Blueberry', stages = { 'plantedBlueberry1', 'plantedBlueberry2', 'plantedBlueberry3HarvestPlayer' }, dead = 'plantedBlueberryDead',
            harvest = 'foodCropBlueberries', yield = 2, days = 2.5, water = 2, food = 0.25, light = 0.6, temp = { 5, 26 } },
        mushroom = { label = 'Mushroom', stages = { 'plantedMushroom1', 'plantedMushroom2', 'plantedMushroom3HarvestPlayer' }, dead = 'plantShrubDead',
            harvest = 'foodCropMushrooms', yield = 2, days = 1.5, water = 1.5, food = 0.2, light = 0.05, temp = { 8, 24 } },
        yucca = { label = 'Yucca', stages = { 'plantedYucca1', 'plantedYucca2', 'plantedYucca3HarvestPlayer' }, dead = 'plantedYuccaDead',
            harvest = 'foodCropYuccaFruit', yield = 2, days = 2.5, water = 0.8, food = 0.15, light = 0.9, temp = { 18, 40 } },
        cotton = { label = 'Cotton', stages = { 'plantedCotton1', 'plantedCotton2', 'plantedCotton3HarvestPlayer' }, dead = 'plantedCottonDead',
            harvest = 'resourceCropCottonPlant', yield = 2, days = 2, water = 1.5, food = 0.25, light = 0.8, temp = { 15, 35 } },
        coffee = { label = 'Coffee', stages = { 'plantedCoffee1', 'plantedCoffee2', 'plantedCoffee3HarvestPlayer' }, dead = 'plantedCoffeeDead',
            harvest = 'resourceCropCoffeeBeans', yield = 2, days = 2.5, water = 1.8, food = 0.3, light = 0.6, temp = { 15, 30 } },
        goldenrod = { label = 'Goldenrod', stages = { 'plantedGoldenrod1', 'plantedGoldenrod2', 'plantedGoldenrod3HarvestPlayer' }, dead = 'plantShrubDead',
            harvest = 'resourceCropGoldenrodPlant', yield = 2, days = 1.5, water = 1.2, food = 0.2, light = 0.7, temp = { 8, 30 } },
        aloe = { label = 'Aloe', stages = { 'plantedAloe1', 'plantedAloe2', 'plantedAloe3HarvestPlayer' }, dead = 'plantedAloeDead',
            harvest = 'resourceCropAloeLeaf', yield = 2, days = 2, water = 0.8, food = 0.15, light = 0.9, temp = { 15, 38 } },
        chrysanthemum = { label = 'Chrysanthemum', stages = { 'plantedChrysanthemum1', 'plantedChrysanthemum2', 'plantedChrysanthemum3HarvestPlayer' }, dead = 'plantShrubDead',
            harvest = 'resourceCropChrysanthemumPlant', yield = 2, days = 1.5, water = 1.2, food = 0.2, light = 0.6, temp = { 8, 28 } },
        hop = { label = 'Hop', stages = { 'plantedHop1', 'plantedHop2', 'plantedHop3HarvestPlayer' }, dead = 'plantedHopDead',
            harvest = 'resourceCropHopsFlower', yield = 2, days = 2, water = 1.5, food = 0.25, light = 0.7, temp = { 10, 28 } },
        pumpkin = { label = 'Pumpkin', stages = { 'plantedPumpkin1', 'plantedPumpkin2', 'plantedPumpkin3HarvestPlayer' }, dead = 'plantShrubDead',
            harvest = 'foodCropPumpkin', yield = 2, days = 3, water = 2.5, food = 0.35, light = 0.8, temp = { 12, 32 } },
        gracecorn = { label = 'Super corn', stages = { 'plantedGraceCorn1', 'plantedGraceCorn2', 'plantedGraceCorn3HarvestPlayer' }, dead = 'plantedCornDead',
            harvest = 'foodCropGraceCorn', yield = 2, days = 3, water = 2.5, food = 0.4, light = 0.9, temp = { 12, 32 } },
    },

    -- Every text a player reads
    Text = {
        Stages = { 'Seedling', 'Growing', 'Ripe' },   -- by stage; with more stages the middle name repeats
        Dead = 'Dead',
        Prompt = '%s: %s',                            -- crop, what it needs most (the game adds the use key)
        Head = {
            ripe = 'ripe, harvest it', dead = 'dead, pull it up', dry = 'dry, water it', thirsty = 'thirsty',
            sick = 'sick, cure it', dark = 'too dark', cold = 'too cold', hot = 'too hot', hungry = 'hungry', fine = 'doing well',
        },
        Water = { ok = 'Watered', warn = 'Thirsty', bad = 'Dry' },
        Food = { ok = 'Fed', warn = 'Hungry', bad = 'Starving' },
        Light = { ok = 'Bright', warn = 'Dim', bad = 'Dark' },
        Warmth = { ok = 'Comfortable', cold = 'Cold', hot = 'Hot' },
        Health = { ok = 'Healthy', warn = 'Weak', bad = 'Sick' },
        WaterTip = 'Give it %s.',
        PumpTip = 'The %s %d m away keeps it watered.',
        PumpOff = 'The %s %d m away has no power: water it yourself.',
        FoodTip = 'Feed it %s.',
        FoodOk = 'It has food for a while.',
        LampTip = '%s %d m above: good light.',
        LampWeak = '%s %d m above: a spotlight gives more.',
        NoLamp = 'Put a powered lamp above it: a spotlight is the grow lamp.',
        DarkLoving = 'It likes the dark.',
        WarmTip = '%d °C. %s grows best between %d and %d °C.',
        SickTip = 'Leaf rot: cure it with %s.',
        WeakTip = 'Keep it watered, fed and warm: it heals by itself.',
        HealthyTip = 'Nothing wrong with it.',
        RipeIn = 'Ripe in about %s at this rate.',
        RipeNow = 'Ripe: hit it to harvest, as always.',
        NotGrowing = 'Not growing now: %s.',
        DeadTip = 'It died (%s). Pull it up and plant a new seed.',
        Causes = { dry = 'no water', sick = 'leaf rot', cold = 'too cold', hot = 'too hot', neglect = 'neglect' },
        Yield = 'About %d %s when ripe.',
        YieldBonus = 'About %d %s when ripe: %d more for good care.',
        TankName = 'dew collector',
        -- the words on the tray page itself
        Page = { water = 'Water', food = 'Food', light = 'Light', warmth = 'Warmth', health = 'Health', quality = 'Harvest',
                 pump = 'Pump', growth = 'Grown', doWater = 'Water', doFeed = 'Feed', doCure = 'Treat', doPull = 'Pull up',
                 close = 'Close', notYours = 'Only the builder of this spot can tend it.', pullSure = 'Pull it up? The plant is lost.',
                 pullRipe = 'Pull it up? The ripe crop is lost too: hit it to harvest instead.' },
        Pump = { on = 'Pump on', off = 'No power', empty = 'Tank empty', none = 'No pump' },
        PumpInfo = '%s %d m away: %d water left.',
        PumpPower = 'Power from a %s %d m away.',
        PumpNoGrid = 'This server has no power grid: the pump runs by itself.',
        PumpNoFeed = 'No power: put a relay, generator or battery within %d m of it.',
        PumpNone = 'A %s within %d m with power waters this tray by itself.',
        PumpOldCore = 'The pump cannot reach the water in the %s: that needs Day8Core 0.7.243 or newer on this server.',
        SeedRefused = 'Seeds grow indoors only in a farm plot. The seed is back in your bag.',
        Day = 'day', Days = 'days', Hour = 'hour', Hours = 'hours',
        NeedItem = 'You need %s.',
        Or = ' or ',
        NotYours = 'You may not change this tray.',
        Bonus = '%d more %s for good care (%s).',
        Watered = 'Watered.', Fed = 'Fed.', Cured = 'Cured.', Pulled = 'Pulled up.',
    },
}
