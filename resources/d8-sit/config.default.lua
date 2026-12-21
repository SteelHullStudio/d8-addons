-- d8-sit default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Maximum raycast distance (meters) from player camera to a seat/bed block.
    MaxDistance = 3.2,

    -- Maximum server-validated distance (meters) from player to the target seat block.
    MaxServerDistance = 4.5,

    -- Default keybind to toggle sit/stand on the targeted furniture block.
    DefaultKey = 'G',

    -- Distance (meters) the player can move from the seat before automatically standing up.
    AutoStandMoveDistance = 0.65,

    -- Prevent two players from occupying the exact same seat block at once.
    PreventDoubleOccupancy = true,

    -- Show subtle HUD notifications when sitting, lying down, or standing up.
    ShowNotifications = true,

    -- Words in a block name (case-insensitive) that allow sitting. A keyword matches a whole word of the name (its
    -- camelCase parts: 'officeChair01Black' has office, chair, 01, black), its plural and a few compounds (armchair,
    -- wheelchair, loveseat). The game's own furniture is measured in shared/furniture.lua (seat height, which way it
    -- faces, the seats of a sofa, the length of a bed); these keywords are for modded blocks, at offsetY above the floor.
    SitKeywords = {
        { keyword = 'chair',    offsetY = 0.45 },
        { keyword = 'sofa',     offsetY = 0.45 },
        { keyword = 'couch',    offsetY = 0.45 },
        { keyword = 'bench',    offsetY = 0.45 },
        { keyword = 'stool',    offsetY = 0.55 },
        { keyword = 'recliner', offsetY = 0.45 },
        { keyword = 'seat',     offsetY = 0.45 },
        { keyword = 'pew',      offsetY = 0.45 },
        { keyword = 'ottoman',  offsetY = 0.40 },
        { keyword = 'throne',   offsetY = 0.50 },
    },

    -- Words in a block name (case-insensitive) that allow lying down (daybed, sunbed and waterbed count as 'bed').
    LieKeywords = {
        { keyword = 'bed',      offsetY = 0.58 },
        { keyword = 'mattress', offsetY = 0.35 },
        { keyword = 'cot',      offsetY = 0.48 },
        { keyword = 'bunk',     offsetY = 0.55 },
        { keyword = 'lounger',  offsetY = 0.48 },
        { keyword = 'sleeping', offsetY = 0.25 },
    },

    -- Words that make a block never sittable/lieable (e.g. broken debris, frames). Folded, fallen and leaning chairs,
    -- piles, sofa arm pieces, a bench press and flipped seats are never seats either.
    ExcludeKeywords = {
        'broken',
        'destroyed',
        'debris',
        'rubble',
        'poster',
        'sign',
        'frame',
        'flowerbed',
        'bedrock',
        'bedroll',
    },

    -- With orp-target (0.3.3 or newer) running: Sit, Lie down and Stand up in its look-at menu (Left Alt) as well.
    EnableOrpTarget = true,
}
