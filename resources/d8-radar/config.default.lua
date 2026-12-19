-- d8-radar default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Default visibility on spawn.
    VisibleByDefault = false,

    -- Default theme: 'dark' (DAY8 Minimal Dark) | 'amber' | 'emerald' | 'ice'
    DefaultTheme = 'dark',

    -- Default corner: 'top-right' | 'top-left' | 'bottom-right' | 'bottom-left'
    DefaultPosition = 'top-right',

    -- Voxel scan radius and height levels passed to GetRadarVoxels(radius, heightLevels).
    Radius = 18,
    HeightLevels = 3,

    -- Voxel refresh interval in milliseconds.
    RefreshIntervalMs = 250,

    -- Default radar canvas size in pixels (180 - 320).
    DefaultSize = 236,

    -- Rotate radar with player heading by default.
    DefaultRotate = true,

    -- Enable procedural sweep line animation.
    SweepAnimation = true,

    -- Keybind to toggle the Lidar radar HUD.
    ToggleKey = 'N',
}
