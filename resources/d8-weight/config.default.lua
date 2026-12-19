-- d8-weight default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.
-- All weights are kilograms per item (per unit of a stack).

Config = {
    -- Capacity of a player with nothing that raises it (kg).
    BaseCapacity = 40.0,

    -- Upper limit of the capacity, whatever raises it (kg).
    MaxCapacity = 200.0,

    -- Count what the player wears (armour, clothing, backpack). The worn items
    -- are reported by the player's game when the inventory changes.
    IncludeEquipment = true,

    -- Worn items weigh this share of their weight (they sit on the body).
    EquipmentFactor = 0.5,

    -- How the weight of an item is found, first match wins:
    --   1. ItemWeights   exact item name
    --   2. GroupWeights  case-insensitive part of the item name (in list order)
    --   3. the game's own Weight property of the item (UseGameWeight)
    --   4. ClassWeights  the start of the item name (the game's naming: gun, melee, ammo ...)
    --   5. DefaultItemKg
    ItemWeights = {
        drinkJarBoiledWater = 0.6,
        drinkJarRiverWater = 0.6,
        resourceRockSmall = 0.3,
        resourceConcreteMix = 2.0,
        resourceCement = 1.5,
        resourceForgedIron = 0.5,
        resourceForgedSteel = 0.5,
        gunHandgunT1Pistol = 1.0,
        gunRifleT1HuntingRifle = 3.8,
        meleeToolRepairT0StoneAxe = 1.2,
    },

    GroupWeights = {
        { match = 'ammo', kg = 0.02 },
        { match = 'gunpowder', kg = 0.01 },
        { match = 'casing', kg = 0.01 },
        { match = 'fragment', kg = 0.15 },
        { match = 'scrap', kg = 0.25 },
        { match = 'sandbag', kg = 4.0 },
        { match = 'brick', kg = 2.0 },
        { match = 'concrete', kg = 6.0 },
        { match = 'steel', kg = 3.0 },
        { match = 'wood', kg = 0.5 },
        { match = 'cobblestone', kg = 4.0 },
    },

    -- Use the game's own Weight property where an item has one (from items.xml).
    -- The game's Weight is the forge weight (how much it melts into), not kg, so it
    -- is scaled and capped here.
    UseGameWeight = true,
    GameWeightScale = 0.1,
    GameWeightMaxKg = 20.0,

    -- Defaults by the start of the item name (case-insensitive).
    ClassWeights = {
        gun = 2.5,
        melee = 1.5,
        ammo = 0.02,
        food = 0.3,
        drink = 0.5,
        medical = 0.1,
        drug = 0.05,
        resource = 0.2,
        armor = 3.0,
        apparel = 0.6,
        mod = 0.3,
        tool = 1.0,
        book = 0.3,
        schematic = 0.05,
        thrown = 0.5,
        vehicle = 15.0,
        cnt = 5.0,
    },

    -- Anything else (blocks, modded items).
    DefaultItemKg = 0.5,

    -- What raises the capacity (kg added).
    -- By equipment part: anything worn in that part (the game's parts are head, chest,
    -- hands, feet, backpack, clothingHead, clothingChest, clothingHands, clothingFeet).
    CapacityByPart = {
        backpack = 15.0,
    },
    -- By worn item name (on top of CapacityByPart).
    CapacityItems = {
        -- armorMilitaryOutfit = 5.0,
    },
    -- By buff the player has (the game's own, or one from a resource or perk buff).
    CapacityBuffs = {
        -- buffDrugSteroids = 10.0,
    },
    -- The game's own carry capacity in bag slots (raised by Pack Mule, pocket mods and
    -- backpacks). Needs Day8Core with GetLocalPlayerCVar (Wave 3A); without it this is
    -- ignored. Each slot above BaseSlots adds KgPerSlot. /weight shows your slots.
    GameCarrySlots = {
        Enabled = true,
        BaseSlots = 32,
        KgPerSlot = 0.75,
        MaxBonus = 40.0,
    },

    -- Thresholds as a share of the capacity, and what each tier does.
    -- Walk, Run, Jump: added to the speed (-0.2 = 20% slower).
    -- StaminaUse: added to the stamina actions cost (0.5 = 50% more).
    -- StaminaRegen: added to the stamina coming back (-0.3 = 30% slower).
    Tiers = {
        Heavy = {
            At = 0.8,
            Walk = -0.10,
            Run = -0.25,
            Jump = -0.10,
            StaminaUse = 0.25,
            StaminaRegen = -0.15,
        },
        Overloaded = {
            At = 1.0,
            Walk = -0.35,
            Run = -0.75,
            Jump = -0.5,
            StaminaUse = 0.75,
            StaminaRegen = -0.5,
        },
    },

    -- How the tiers are applied:
    --   'buff'     = the game buffs from content/buffs.lua (a buff icon in the game's list);
    --   'modifier' = Day8 stat modifiers (no icon).
    -- 'buff' falls back to 'modifier' by itself when the buffs are not loaded.
    Effect = 'buff',

    -- Buff icon in the game's buff list.
    BuffIcon = 'ui_game_symbol_pack_mule',

    -- Tell the player when the tier changes.
    NotifyOnTierChange = true,

    -- The small readout. Other resources can hide it with the export SetHudVisible.
    Hud = {
        Enabled = true,
        -- 'bottom-right', 'bottom-left', 'top-right', 'top-left'
        Position = 'bottom-right',
        -- Show the readout while light (false = only when heavy or overloaded).
        ShowWhenLight = true,
    },

    -- Chat command that prints your weight and the heaviest stacks.
    Command = 'weight',

    -- Recalculate at most this often per player (ms); inventory changes in between are merged.
    RecalcMinMs = 750,

    -- Recalculate everyone this often anyway (seconds), for players whose game does not
    -- report inventory changes. 0 = never.
    FallbackSeconds = 60,

    -- Outpost Roleplay: when orp-inventory runs, use its item weights (Weights,
    -- DefaultItemWeight) and its MaxWeight as the base capacity, so the number here is the
    -- one its inventory screen shows. Worn items then count in full, as orp-inventory does.
    RespectOrpInventory = true,
}
