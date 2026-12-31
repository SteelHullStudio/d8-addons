-- d8-custom-hud-v3 settings (Military Field Ops / Telemetry HUD).
-- IMPORTANT: Only run ONE d8-custom-hud version (v1, v2, v3 or v4) on your server at a time.
-- Day8 copies this file to config.lua on the first start: edit config.lua, not this file.
-- An update replaces this file and keeps yours; any new setting falls back to the default here.
-- Top-level settings can also be set in day8.cfg, e.g.:  d8-custom-hud-v3.Theme hazard

Config = {
    -- 'hud'     = chamfered Military Field Ops HUD + optional matching vanilla menu colours (default)
    -- 'vanilla' = keep the game's own HUD and only recolour vanilla menus and stat bars
    Mode = 'hud',

    -- Built-in V3 colour preset:
    --   'phosphor'    tactical phosphor green & bunker olive (default)
    --   'amber_ops'   warm radar amber & dark gunmetal
    --   'hazard'      industrial caution yellow & blackened steel
    --   'crimson_ops' night-ops red & matte carbon
    --   'cobalt_tac'  naval radar cyan-blue & dark slate
    --   'sandstorm'   desert khaki-tan & dark earth
    Theme = 'phosphor',

    -- Optional per-colour overrides on top of the selected Theme preset.
    -- Leave any entry as nil to keep the preset colour. Accepts '#RRGGBB', '#RGB', or 'R,G,B'.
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

    -- Apply the chosen Theme / Colors to vanilla 7 Days to Die menus at server start.
    ThemeMenus = true,

    -- Subtle CRT field-monitor scanlines over the tactical HUD plates (true / false).
    Scanlines = true,

    -- Number of discrete LED segments in the main Health and Stamina bars (8 to 20).
    Segments = 12,

    -- Show live magazine bullet pips in the bottom-right ordnance panel for firearms (true / false).
    ShowBulletPips = true,

    -- Smooth GPU-accelerated CSS animations across all HUD widgets (false for instant updates).
    Animations = true,

    -- Vehicle dashboard speed unit: 'kmh' or 'mph'.
    SpeedUnit = 'kmh',

    -- HUD scale (0.75 to 1.40) and panel opacity (0.40 to 1.00).
    Scale = 1.0,
    Opacity = 0.94,

    -- Clock format: 24 (14:05) or 12 (2:05 PM).
    ClockFormat = 24,

    -- Temperature unit: 'C' or 'F'.
    TemperatureUnit = 'C',

    -- Fraction (0.05 to 0.50) below which vitals flash hazard alerts.
    LowVitalThreshold = 0.25,

    -- Toggle individual HUD widgets in 'hud' mode.
    Widgets = {
        Vitals = true,
        Stealth = true,
        StageBadges = true,
        Compass = true,
        DayTime = true,
        Location = true,
        ActiveWeapon = true,
        XpBar = true,
        Buffs = true,
        Toolbelt = true,
        Hitmarker = true,
        ActionTimer = true,
        VehicleHud = true,
        TargetBar = true,
        InteractionPrompt = true,
        Notifications = true,
        PickupFeed = true,
        CustomChat = true,
        Voice = true,
        Coords = true,       -- V3 shows compact tactical grid coordinates by default
    },

    -- Vanilla HUD parts kept visible when Mode = 'hud'.
    KeepVanilla = { 'questTracker', 'party' },

    -- Hide the vanilla game version stamp in the top-right corner.
    HideVersion = true,

    -- true = fade the custom HUD out while a vanilla game menu is open.
    HideInMenus = false,

    -- true = add a "Custom HUD v3" page in the Day8 pause menu (Resource settings).
    AllowPlayerOverrides = true,

    -- Keybind to hide or show the HUD (players can rebind under Controls -> Day8).
    ToggleKey = 'F6',

    -- Keybind to open the custom chat input when Widgets.CustomChat = true (false to disable).
    ChatKey = 'T',

    -- Chat command to toggle the HUD or switch preset (e.g. /hudv3 hazard, /hudv3 #39ff14, /hudv3 reset).
    ToggleCommand = 'hudv3',

    -- Conflict guard: only ONE HUD resource may run at a time.
    SkipWhenOtherHudRuns = true,
    OtherHudResources = { 'd8-hud', 'orp-hud', 'd8-custom-hud-v1', 'd8-custom-hud-v2', 'd8-custom-hud-v4' },
}
