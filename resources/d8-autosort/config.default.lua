-- d8-autosort default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Radius (meters) around the player to scan for nearby storage containers.
    ScanRadius = 10.0,

    -- Cooldown (seconds) between sort operations per player.
    CooldownSeconds = 2,

    -- Keybind: Shift+R by default (RequireShift prevents conflict with reload on R).
    DefaultKey = 'R',
    ModifierKey = 'LSHIFT',
    RequireShift = true,

    -- Default number of bag slots (from slot 1) to leave untouched when sorting.
    DefaultProtectedSlots = 0,

    -- Default sort mode: 'existing' | 'category' | 'both'
    DefaultMode = 'both',

    -- Items that are NEVER moved by autosort (case-insensitive exact or prefix match).
    ExcludeItems = {
        'casinoCoin',
        'oldCash',
        'medicalFirstAidBandage',
        'medicalFirstAidKit',
        'medicalBandage',
        'drinkJarPureMineralWater',
        'drinkJarBoiledWater',
        'resourceLockPick',
    },

    -- Category matching rules (used when mode is 'category' or 'both').
    CategoryRules = {
        ammo = {
            label = 'Ammo',
            prefixes = { 'ammo' },
        },
        medical = {
            label = 'Medical',
            prefixes = { 'medical', 'drug' },
        },
        food = {
            label = 'Food & Drink',
            prefixes = { 'food', 'drink' },
        },
        resources = {
            label = 'Resources',
            prefixes = { 'resource', 'terr', 'wood', 'scrap' },
        },
        tools = {
            label = 'Tools & Weapons',
            prefixes = { 'melee', 'gun', 'tool', 'thrown' },
        },
        mods = {
            label = 'Mods & Books',
            prefixes = { 'mod', 'book', 'schematic' },
        },
    },
}
