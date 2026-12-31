-- d8-custom-hud-v4 settings (Apex Horizon HUD).
-- IMPORTANT: Only run ONE d8-custom-hud version (v1, v2, v3 or v4) on your server at a time.
-- Day8 copies this file to config.lua on the first start: edit config.lua, not this file.
-- An update replaces this file and keeps yours; any new setting falls back to the default here.
-- Top-level settings can also be set in day8.cfg, e.g.:  d8-custom-hud-v4.Theme crimson

Config = {
    -- 'hud'     = full Apex Horizon NUI HUD overlay + optional matching vanilla menu colours
    -- 'vanilla' = keep the game's own HUD and only recolour vanilla menus, stat bars and quality tiers
    Mode = 'hud',

    -- Built-in colour preset:
    --   'horizon'  signature charcoal, crisp white, crimson health & emerald stamina (default)
    --   'amber'    warm obsidian & burnt amber accents
    --   'crimson'  blood moon dark iron & crimson glow
    --   'emerald'  biohazard slate & neon emerald accents
    --   'cobalt'   frost steel & cyber cobalt blue
    --   'violet'   gunmetal & ultraviolet accents
    Theme = 'horizon',

    -- Optional per-colour overrides on top of the selected Theme preset (nil = keep preset).
    -- Accepts '#RRGGBB', '#RGB', or 'R,G,B'.
    Colors = {
        Accent = nil,
        AccentBright = nil,
        AccentDim = nil,
        Border = nil,
        Panel = nil,
        PanelAlt = nil,
        Text = nil,
        Muted = nil,
        Health = nil,
        Stamina = nil,
        Food = nil,
        Water = nil,
        Stealth = nil,
        Xp = nil,
        Warning = nil,
    },

    -- Recolour vanilla 7 Days to Die menus (Crafting, Inventory, Skills, Map, Quests,
    -- Looting, Traders, Top Bar) to match Theme / Colors at server start.
    ThemeMenus = true,

    -- Recolour item quality / durability tiers in qualityinfo.xml and on the custom toolbelt.
    -- Set ThemeQualityColors = false to keep vanilla 7 Days to Die tier colours.
    ThemeQualityColors = true,
    QualityColors = {
        [0] = '#808080', -- Broken
        [1] = '#f0f2f5', -- Tier 1 (Crisp White)
        [2] = '#2ee64a', -- Tier 2 (Bright Green)
        [3] = '#2b7fff', -- Tier 3 (Cobalt Blue)
        [4] = '#d938ff', -- Tier 4 (Magenta)
        [5] = '#ff7b1c', -- Tier 5 (Tactical Orange)
        [6] = '#ff2a3c', -- Tier 6 (Apex Crimson)
    },

    -- Smooth GPU-accelerated CSS transform/opacity animations across all HUD widgets.
    -- Set to false for instant updates on low-spec hardware.
    Animations = true,

    -- Speed unit for the vehicle dashboard: 'kmh' or 'mph'.
    SpeedUnit = 'kmh',

    -- HUD scale (0.75 to 1.40) and panel opacity (0.40 to 1.00).
    Scale = 1.0,
    Opacity = 0.94,

    -- Clock format: 24 (08:48) or 12 (8:48 AM).
    ClockFormat = 24,

    -- Temperature unit: 'C' or 'F'.
    TemperatureUnit = 'C',

    -- Fraction (0.05 to 0.50) below which health, stamina, food or water pulses.
    LowVitalThreshold = 0.25,

    -- Toggle individual HUD widgets & replaced screens in 'hud' mode.
    Widgets = {
        Vitals = true,            -- Bottom-centre split Health / twin-arc Food & Water / Stamina bridge
        Toolbelt = true,          -- Integrated 10-slot quality-glow toolbelt under the vitals bridge
        Compass = true,           -- Top-centre Day | Compass + Day/Night Timeline | Clock pill
        DayTime = true,           -- Day, clock, weather & day-cycle sun/moon bar
        Location = true,          -- Top-right Biome & POI pin badge
        PlayerPanel = true,       -- Top-left Level/XP bar + 4 compact stat chips (stage, bag, temp, carry)
        Buffs = true,             -- Top-left vertical Buffs & Debuffs list with live timers
        Telemetry = true,         -- Bottom-left 4 compact survival icons (kills, life, crafted, speed/dist)
        ActiveWeapon = true,      -- Bottom-right giant ammo readout, weapon name, durability & icon
        VehicleHud = true,        -- Circular speedometer, fuel bar, vehicle health, lights & elevation
        TargetBar = true,         -- Top-centre combat target / last-hit entity banner
        Hitmarker = true,         -- Animated crosshair hitmarker + floating damage confirmation
        ActionTimer = true,       -- Timed action progress bar (lockpick, consume, harvest)
        InteractionPrompt = true, -- Replaces Day8 interaction prompt with themed [E] + hold bar
        Notifications = true,     -- Replaces Day8 toasts with themed animated notification stack
        PickupFeed = true,        -- Subtle animated loot pickup pills on item pickup
        CustomChat = true,        -- Themed chat overlay (auto-steps aside if d8-chat is running)
        Voice = true,             -- Compact animated mic/radio badge when server voice is enabled
        XpBar = true,             -- XP progress bar inside the top-left player header
        Stealth = true,           -- Stealth eye gauge when crouched
        Coords = false,           -- Optional world X / Z / Elevation readout under compass
    },

    -- Vanilla HUD parts kept visible when Mode = 'hud'.
    -- Every other vanilla HUD part (toolbelt, statbars, itemStats, compass, location, xpBar,
    -- version, interactionPrompt, notifications, chat) is replaced cleanly by v4.
    KeepVanilla = { 'questTracker', 'party' },

    -- Hide the vanilla game version stamp in the top-right corner.
    HideVersion = true,

    -- Fade the HUD out while a vanilla game window (inventory, map, crafting) is open.
    HideInMenus = false,

    -- Let players personalise their own preset, animations, scale, units and widget toggles
    -- in the Day8 pause menu (Resource settings).
    AllowPlayerOverrides = true,

    -- Keybind to hide or show the HUD (false to disable).
    ToggleKey = 'F6',

    -- Keybind to open the custom chat input when Widgets.CustomChat = true (false to disable).
    ChatKey = 'T',

    -- Chat command to toggle HUD or switch preset (e.g. /hudv4, /hudv4 crimson, /hudv4 reset).
    ToggleCommand = 'hudv4',

    -- Conflict guard: only ONE HUD resource may run at a time.
    SkipWhenOtherHudRuns = true,
    OtherHudResources = { 'd8-hud', 'orp-hud', 'd8-custom-hud-v1', 'd8-custom-hud-v2', 'd8-custom-hud-v3' },
}
