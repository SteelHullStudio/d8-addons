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

    -- Block name substrings (case-insensitive) that allow sitting.
    -- Matches both vanilla and modded blocks automatically.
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

    -- Block name substrings (case-insensitive) that allow lying down.
    LieKeywords = {
        { keyword = 'bed',      offsetY = 0.58 },
        { keyword = 'mattress', offsetY = 0.35 },
        { keyword = 'cot',      offsetY = 0.48 },
        { keyword = 'bunk',     offsetY = 0.55 },
        { keyword = 'lounger',  offsetY = 0.48 },
        { keyword = 'sleeping', offsetY = 0.25 },
    },

    -- Substrings that should NEVER be treated as sittable/lieable (e.g. broken debris, frames).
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

    -- Optional orp-target integration if orp-target is running on the server.
    EnableOrpTarget = true,
}
