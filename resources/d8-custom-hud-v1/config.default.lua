-- d8-custom-hud-v1 settings (Tactical Ring HUD).
-- IMPORTANT: Only run ONE d8-custom-hud version (v1, v2 or v3) on your server at a time.
-- Day8 copies this file to config.lua on the first start: edit config.lua, not this file.
-- An update replaces this file and keeps yours; any new setting falls back to the default here.
-- Top-level settings can also be set in day8.cfg, e.g.:  d8-custom-hud-v1.Theme blood_red
-- Changes to ThemeMenus or Mode (vanilla menu colours) apply on server restart; HUD layout and
-- colour changes apply immediately on resource restart.

Config = {
    -- 'hud'     = themed custom HUD overlay + optional matching vanilla menu colours (default)
    -- 'vanilla' = keep the game's own HUD and only recolour vanilla menus and stat bars
    Mode = 'hud',

    -- Built-in colour preset:
    --   'amber'     warm burnt amber & gold highlights (default)
    --   'steel'     cool brushed gunmetal & silver
    --   'blood_red' deep crimson & dark iron
    --   'verdigris' oxidized copper & teal-emerald
    --   'ice_blue'  frost cyan & tactical blue
    --   'violet'    dark amethyst & royal violet
    Theme = 'amber',

    -- Optional per-colour overrides on top of the selected Theme preset.
    -- Leave any entry as nil to keep the preset colour.
    -- Accepts '#RRGGBB', '#RGB', or 'R,G,B' (0-255).
    Colors = {
        Accent = nil,        -- Primary highlight, active border, compass centre tick, tabs
        AccentBright = nil,  -- Hover / bright highlight
        AccentDim = nil,     -- Subtle tint / secondary borders
        Border = nil,        -- Panel and slot frame lines
        Panel = nil,         -- Main dark panel backdrop
        PanelAlt = nil,      -- Secondary card / header backdrop
        Text = nil,          -- Primary text and icons
        Muted = nil,         -- Secondary labels and hints
        Health = nil,        -- Health ring / bar fill
        Stamina = nil,       -- Stamina ring / bar fill
        Food = nil,          -- Food indicator / bar fill
        Water = nil,         -- Water indicator / bar fill
        Stealth = nil,       -- Stealth indicator fill
        Xp = nil,            -- XP bar fill
        Warning = nil,       -- Low-vital pulse and warning colour
    },

    -- Apply the chosen Theme / Colors to vanilla 7 Days to Die menus (Crafting, Inventory,
    -- Skills, Map, Quests, Looting, Traders, Top Bar) at server start.
    ThemeMenus = true,

    -- Vitals layout in 'hud' mode:
    --   'ring' = circular dual-ring Health & Stamina gauge (bottom-left)
    --   'bars' = compact horizontal bars (bottom-left)
    VitalsStyle = 'ring',

    -- Food & Water layout when VitalsStyle = 'ring':
    --   'compact' = clean icon + number pills above the ring
    --   'bars'    = vertical side gauges beside the ring
    FoodWaterStyle = 'compact',

    -- HUD scale (0.75 to 1.40) and panel opacity (0.40 to 1.00).
    Scale = 1.0,
    Opacity = 0.92,

    -- Clock format: 24 (14:05) or 12 (2:05 PM).
    ClockFormat = 24,

    -- Temperature unit: 'C' or 'F'.
    TemperatureUnit = 'C',

    -- Fraction (0.05 to 0.50) below which health, stamina, food or water pulses as a warning.
    LowVitalThreshold = 0.25,

    -- Toggle individual HUD widgets in 'hud' mode.
    Widgets = {
        Vitals = true,       -- Health, stamina, food, water, level
        Stealth = true,      -- Stealth indicator above vitals
        StageBadges = true,  -- Loot stage and zombie kills strip under vitals
        Compass = true,      -- Top-centre cardinal compass bar
        DayTime = true,      -- Day, time and outside temperature under compass
        Location = true,     -- Biome and POI badge in the top-right corner
        ActiveWeapon = true, -- Bottom-right held weapon/tool icon, durability and ammo
        XpBar = true,        -- Slim XP progress bar at bottom-centre
        Buffs = true,        -- Active buffs and debuffs with countdown timers
        Toolbelt = false,    -- Custom 10-slot toolbelt (false keeps vanilla toolbelt)
        Hitmarker = true,    -- Subtle crosshair hit confirmation on damage dealt
        ActionTimer = true,  -- Timed-action progress bar (lockpicking, consuming, etc.)
        Coords = false,      -- Show X / Z / Elevation coordinates under the compass
    },

    -- Vanilla HUD parts kept visible when Mode = 'hud'.
    -- Available names: 'toolbelt', 'statbars', 'itemStats', 'compass', 'location',
    -- 'questTracker', 'party', 'tooltips', 'xpBar', 'version'.
    -- When Widgets.Toolbelt = true, 'toolbelt' is automatically hidden even if listed here.
    KeepVanilla = { 'toolbelt', 'questTracker', 'party' },

    -- true = fade the custom HUD out while a vanilla game window (inventory, map, crafting) is open.
    HideInMenus = false,

    -- true = add a "Custom HUD" tab in the Day8 pause menu (Resource settings) so players can
    -- choose their own HUD preset, layout, scale, clock format, temperature unit and toggles.
    -- false = lock every player to the server's config.lua settings.
    AllowPlayerOverrides = true,

    -- Keybind to hide or show the custom HUD (players can rebind it in Controls -> Day8).
    -- Set to false to disable the keybind. (F1, F8 and Escape are reserved by Day8.)
    ToggleKey = 'F6',

    -- Chat command to toggle the HUD or switch preset (e.g. /hudv1, /hudv1 steel, /hudv1 reset).
    -- Set to false to disable the command.
    ToggleCommand = 'hudv1',

    -- Conflict guard: only ONE HUD resource may run at a time. When another HUD resource
    -- (d8-hud, orp-hud, d8-custom-hud-v2 or d8-custom-hud-v3) is running on this server,
    -- d8-custom-hud-v1 steps aside and logs one notice instead of overlapping.
    SkipWhenOtherHudRuns = true,
    OtherHudResources = { 'd8-hud', 'orp-hud', 'd8-custom-hud-v2', 'd8-custom-hud-v3' },
}
