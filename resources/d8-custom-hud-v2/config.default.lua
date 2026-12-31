-- d8-custom-hud-v2 settings (Glass-Tech Floating Dock HUD).
-- IMPORTANT: Only run ONE d8-custom-hud version (v1, v2, v3 or v4) on your server at a time.
-- Day8 copies this file to config.lua on the first start: edit config.lua, not this file.
-- An update replaces this file and keeps yours; any new setting falls back to the default here.
-- Top-level settings can also be set in day8.cfg, e.g.:  d8-custom-hud-v2.Theme emerald

Config = {
    -- 'hud'     = frosted Glass-Tech HUD overlay + optional matching vanilla menu colours (default)
    -- 'vanilla' = keep the game's own HUD and only recolour vanilla menus and stat bars
    Mode = 'hud',

    -- Built-in V2 colour preset:
    --   'arctic'     crisp frost cyan & dark slate glass (default)
    --   'emerald'    biotech mint-emerald & deep pine glass
    --   'ember'      warm solar coral-orange & obsidian glass
    --   'cobalt'     deep electric blue & midnight glass
    --   'rose'       modern crimson-rose & smoked charcoal glass
    --   'monochrome' pure titanium white & matte black glass
    Theme = 'arctic',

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

    -- Where the Glass-Tech vitals dock sits:
    --   'center' = centred floating pill dock above the toolbelt (default, leaves bottom-left clear)
    --   'left'   = sleek glass card anchored in the bottom-left corner
    DockPosition = 'center',

    -- Corner roundness in pixels (0 = sharp, 12 = smooth rounded, 20 = pill).
    CornerRadius = 12,

    -- Subtle glowing accent sheen on glass edges (true / false).
    GlassGlow = true,

    -- Smooth GPU-accelerated CSS animations across all HUD widgets (false for instant updates).
    Animations = true,

    -- Vehicle dashboard speed unit: 'kmh' or 'mph'.
    SpeedUnit = 'kmh',

    -- HUD scale (0.75 to 1.40) and panel opacity (0.40 to 1.00).
    Scale = 1.0,
    Opacity = 0.90,

    -- Clock format: 24 (14:05) or 12 (2:05 PM).
    ClockFormat = 24,

    -- Temperature unit: 'C' or 'F'.
    TemperatureUnit = 'C',

    -- Fraction (0.05 to 0.50) below which a vital pulses with the warning colour.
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
        Coords = false,
    },

    -- Vanilla HUD parts kept visible when Mode = 'hud'.
    KeepVanilla = { 'questTracker', 'party' },

    -- Hide the vanilla game version stamp in the top-right corner.
    HideVersion = true,

    -- true = fade the custom HUD out while a vanilla game menu is open.
    HideInMenus = false,

    -- true = add a "Custom HUD v2" page in the Day8 pause menu (Resource settings).
    AllowPlayerOverrides = true,

    -- Keybind to hide or show the HUD (players can rebind under Controls -> Day8).
    ToggleKey = 'F6',

    -- Keybind to open the custom chat input when Widgets.CustomChat = true (false to disable).
    ChatKey = 'T',

    -- Chat command to toggle the HUD or switch preset (e.g. /hudv2 emerald, /hudv2 #00e5ff, /hudv2 reset).
    ToggleCommand = 'hudv2',

    -- Conflict guard: only ONE HUD resource may run at a time.
    SkipWhenOtherHudRuns = true,
    OtherHudResources = { 'd8-hud', 'orp-hud', 'd8-custom-hud-v1', 'd8-custom-hud-v3', 'd8-custom-hud-v4' },
}
