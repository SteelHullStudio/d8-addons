-- d8-custom-hud shared theme presets, colour parser and config resolver.
-- Runs in content_scripts (server start), server_scripts and client_scripts with zero external dependencies.

D8CustomHud = D8CustomHud or {}

local PRESET_ORDER = { 'amber', 'steel', 'blood_red', 'verdigris', 'ice_blue', 'violet' }

local PRESETS = {
    amber = {
        label = 'Amber',
        accent = '#d98a2b',
        accentBright = '#f4b459',
        accentDim = '#7a4d19',
        border = '#8a5c28',
        panel = '#121110',
        panelAlt = '#1c1916',
        text = '#f2ece1',
        muted = '#a39887',
        health = '#c9322b',
        stamina = '#2b85d9',
        food = '#d6932e',
        water = '#3daee0',
        stealth = '#7ec868',
        xp = '#e6b83a',
        warning = '#ff4036',
    },
    steel = {
        label = 'Steel',
        accent = '#8fa3b8',
        accentBright = '#c2d2e3',
        accentDim = '#455260',
        border = '#5b6a7a',
        panel = '#101317',
        panelAlt = '#191e24',
        text = '#ecf1f6',
        muted = '#8f9aa6',
        health = '#c93b3b',
        stamina = '#3f8fd6',
        food = '#c49a45',
        water = '#4cb4dc',
        stealth = '#78c488',
        xp = '#b5c7d9',
        warning = '#ff4a40',
    },
    blood_red = {
        label = 'Blood Red',
        accent = '#c82829',
        accentBright = '#f05152',
        accentDim = '#6e1718',
        border = '#8c2426',
        panel = '#140e0e',
        panelAlt = '#1f1515',
        text = '#f4eaea',
        muted = '#a88e8e',
        health = '#e02f2f',
        stamina = '#3b82d6',
        food = '#d98938',
        water = '#42a8dc',
        stealth = '#80c276',
        xp = '#e04c4c',
        warning = '#ff2e2e',
    },
    verdigris = {
        label = 'Verdigris',
        accent = '#2fa88f',
        accentBright = '#5cd6bd',
        accentDim = '#1a5c4e',
        border = '#2b7868',
        panel = '#0d1514',
        panelAlt = '#14211f',
        text = '#e7f3f0',
        muted = '#87a69f',
        health = '#cc3b3b',
        stamina = '#34a8d9',
        food = '#d49a3a',
        water = '#3fc4d6',
        stealth = '#5fd4a5',
        xp = '#45c9ad',
        warning = '#ff4a3d',
    },
    ice_blue = {
        label = 'Ice Blue',
        accent = '#3c99e6',
        accentBright = '#78c2ff',
        accentDim = '#1f517a',
        border = '#2d6ea3',
        panel = '#0d131a',
        panelAlt = '#141d28',
        text = '#e9f2fa',
        muted = '#89a1b8',
        health = '#d13b45',
        stamina = '#47b5ff',
        food = '#d99e3d',
        water = '#4dc8f5',
        stealth = '#6ed19c',
        xp = '#5eb3f7',
        warning = '#ff4a45',
    },
    violet = {
        label = 'Violet',
        accent = '#934cd9',
        accentBright = '#bd82fa',
        accentDim = '#4f2775',
        border = '#6e38a3',
        panel = '#130f18',
        panelAlt = '#1d1626',
        text = '#f1ebf7',
        muted = '#a191b3',
        health = '#d93855',
        stamina = '#478ef0',
        food = '#d9973e',
        water = '#4bb8e8',
        stealth = '#76cc8f',
        xp = '#b06ef2',
        warning = '#ff4258',
    },
}

local COLOR_KEYS = {
    { cfg = 'Accent', field = 'accent' },
    { cfg = 'AccentBright', field = 'accentBright' },
    { cfg = 'AccentDim', field = 'accentDim' },
    { cfg = 'Border', field = 'border' },
    { cfg = 'Panel', field = 'panel' },
    { cfg = 'PanelAlt', field = 'panelAlt' },
    { cfg = 'Text', field = 'text' },
    { cfg = 'Muted', field = 'muted' },
    { cfg = 'Health', field = 'health' },
    { cfg = 'Stamina', field = 'stamina' },
    { cfg = 'Food', field = 'food' },
    { cfg = 'Water', field = 'water' },
    { cfg = 'Stealth', field = 'stealth' },
    { cfg = 'Xp', field = 'xp' },
    { cfg = 'Warning', field = 'warning' },
}

local DEFAULT_WIDGETS = {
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
}

local function clamp(n, lo, hi)
    if n < lo then return lo end
    if n > hi then return hi end
    return n
end

local function trim(s)
    if type(s) ~= 'string' then return '' end
    return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

-- Parses '#RRGGBB', '#RGB', or 'R,G,B' / 'R,G,B,A' into (r, g, b) 0-255, or nil if invalid.
function D8CustomHud.ParseColor(raw)
    if type(raw) ~= 'string' then return nil end
    local s = trim(raw)
    if s == '' then return nil end

    local h6 = s:match('^#?(%x%x%x%x%x%x)$')
    if h6 then
        local r = tonumber(h6:sub(1, 2), 16)
        local g = tonumber(h6:sub(3, 4), 16)
        local b = tonumber(h6:sub(5, 6), 16)
        return r, g, b
    end

    local h3 = s:match('^#?(%x%x%x)$')
    if h3 then
        local r = tonumber(h3:sub(1, 1) .. h3:sub(1, 1), 16)
        local g = tonumber(h3:sub(2, 2) .. h3:sub(2, 2), 16)
        local b = tonumber(h3:sub(3, 3) .. h3:sub(3, 3), 16)
        return r, g, b
    end

    local sr, sg, sb = s:match('^(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
    if sr and sg and sb then
        local r, g, b = tonumber(sr), tonumber(sg), tonumber(sb)
        if r <= 255 and g <= 255 and b <= 255 then
            return r, g, b
        end
    end

    return nil
end

function D8CustomHud.ToHex(r, g, b)
    return string.format('#%02x%02x%02x', clamp(math.floor(r + 0.5), 0, 255), clamp(math.floor(g + 0.5), 0, 255), clamp(math.floor(b + 0.5), 0, 255))
end

function D8CustomHud.ToRgbaString(hexOrRgb, alpha)
    local r, g, b = D8CustomHud.ParseColor(hexOrRgb)
    if not r then return nil end
    local a = clamp(math.floor((tonumber(alpha) or 255) + 0.5), 0, 255)
    return string.format('%d,%d,%d,%d', r, g, b, a)
end

-- Linearly blends two hex/rgb colours: t=0 -> a, t=1 -> b.
function D8CustomHud.MixColor(colA, colB, t)
    local r1, g1, b1 = D8CustomHud.ParseColor(colA)
    local r2, g2, b2 = D8CustomHud.ParseColor(colB)
    if not r1 or not r2 then return colA end
    local f = clamp(tonumber(t) or 0.5, 0, 1)
    return D8CustomHud.ToHex(r1 + (r2 - r1) * f, g1 + (g2 - g1) * f, b1 + (b2 - b1) * f)
end

function D8CustomHud.NormalizePresetName(name)
    if type(name) ~= 'string' then return nil end
    local key = trim(name):lower():gsub('[%s%-]+', '_')
    if PRESETS[key] then return key end
    return nil
end

function D8CustomHud.GetPresetNames()
    local copy = {}
    for i = 1, #PRESET_ORDER do
        copy[i] = PRESET_ORDER[i]
    end
    return copy
end

function D8CustomHud.GetPreset(name)
    local key = D8CustomHud.NormalizePresetName(name) or 'amber'
    local src = PRESETS[key]
    local out = { id = key }
    for k, v in pairs(src) do
        out[k] = v
    end
    return out
end

function D8CustomHud.ResolvePalette(themeName, colorOverrides, strict)
    local key = D8CustomHud.NormalizePresetName(themeName)
    if not key then
        if strict and themeName ~= nil then
            error("d8-custom-hud: unknown Config.Theme '" .. tostring(themeName) .. "' (use amber, steel, blood_red, verdigris, ice_blue, or violet)")
        end
        key = 'amber'
    end

    local pal = D8CustomHud.GetPreset(key)
    local overrides = type(colorOverrides) == 'table' and colorOverrides or {}
    local customAccent = nil

    for i = 1, #COLOR_KEYS do
        local entry = COLOR_KEYS[i]
        local raw = overrides[entry.cfg]
        if raw == nil then raw = overrides[entry.field] end
        if raw ~= nil and raw ~= '' then
            local r, g, b = D8CustomHud.ParseColor(raw)
            if not r then
                if strict then
                    error("d8-custom-hud: invalid colour Config.Colors." .. entry.cfg .. " = '" .. tostring(raw) .. "' (use '#RRGGBB' or 'R,G,B')")
                end
            else
                local hex = D8CustomHud.ToHex(r, g, b)
                pal[entry.field] = hex
                if entry.field == 'accent' then customAccent = hex end
            end
        end
    end

    -- When the user sets only Colors.Accent, derive bright/dim/border automatically unless explicitly set.
    if customAccent then
        if overrides.AccentBright == nil and overrides.accentBright == nil then
            pal.accentBright = D8CustomHud.MixColor(customAccent, '#ffffff', 0.30)
        end
        if overrides.AccentDim == nil and overrides.accentDim == nil then
            pal.accentDim = D8CustomHud.MixColor(customAccent, '#000000', 0.48)
        end
        if overrides.Border == nil and overrides.border == nil then
            pal.border = D8CustomHud.MixColor(customAccent, '#000000', 0.34)
        end
    end

    return pal
end

function D8CustomHud.ResolveConfig(cfg, strict)
    cfg = type(cfg) == 'table' and cfg or {}

    local mode = trim(cfg.Mode or 'hud'):lower()
    if mode ~= 'hud' and mode ~= 'vanilla' then
        if strict then error("d8-custom-hud: Config.Mode must be 'hud' or 'vanilla'") end
        mode = 'hud'
    end

    local vitalsStyle = trim(cfg.VitalsStyle or 'ring'):lower()
    if vitalsStyle ~= 'ring' and vitalsStyle ~= 'bars' then
        if strict then error("d8-custom-hud: Config.VitalsStyle must be 'ring' or 'bars'") end
        vitalsStyle = 'ring'
    end

    local foodWaterStyle = trim(cfg.FoodWaterStyle or 'compact'):lower()
    if foodWaterStyle ~= 'compact' and foodWaterStyle ~= 'bars' then
        if strict then error("d8-custom-hud: Config.FoodWaterStyle must be 'compact' or 'bars'") end
        foodWaterStyle = 'compact'
    end

    local scale = tonumber(cfg.Scale)
    if scale == nil then scale = 1.0 end
    scale = clamp(scale, 0.75, 1.40)

    local opacity = tonumber(cfg.Opacity)
    if opacity == nil then opacity = 0.92 end
    opacity = clamp(opacity, 0.40, 1.00)

    local clock = tonumber(cfg.ClockFormat) == 12 and 12 or 24
    local tempUnit = trim(cfg.TemperatureUnit or 'C'):upper() == 'F' and 'F' or 'C'

    local lowVital = tonumber(cfg.LowVitalThreshold)
    if lowVital == nil then lowVital = 0.25 end
    lowVital = clamp(lowVital, 0.05, 0.50)

    local widgets = {}
    local cfgWidgets = type(cfg.Widgets) == 'table' and cfg.Widgets or {}
    for k, def in pairs(DEFAULT_WIDGETS) do
        local v = cfgWidgets[k]
        if v == nil then widgets[k] = def else widgets[k] = v == true end
    end

    local keepVanilla = {}
    local rawKeep = type(cfg.KeepVanilla) == 'table' and cfg.KeepVanilla or { 'questTracker', 'party' }
    for i = 1, #rawKeep do
        local part = rawKeep[i]
        if type(part) == 'string' and part ~= '' then
            if not (part == 'toolbelt' and widgets.Toolbelt) then
                keepVanilla[#keepVanilla + 1] = part
            end
        end
    end

    local others = {}
    local rawOthers = type(cfg.OtherHudResources) == 'table' and cfg.OtherHudResources or { 'd8-hud', 'orp-hud', 'd8-custom-hud-v2', 'd8-custom-hud-v3', 'd8-custom-hud-v4' }
    for i = 1, #rawOthers do
        if type(rawOthers[i]) == 'string' and rawOthers[i] ~= '' then
            others[#others + 1] = rawOthers[i]
        end
    end

    local speedUnit = trim(cfg.SpeedUnit or 'kmh'):lower()
    if speedUnit ~= 'kmh' and speedUnit ~= 'mph' then speedUnit = 'kmh' end

    return {
        mode = mode,
        theme = D8CustomHud.NormalizePresetName(cfg.Theme) or 'amber',
        palette = D8CustomHud.ResolvePalette(cfg.Theme, cfg.Colors, strict),
        themeMenus = cfg.ThemeMenus ~= false,
        animations = cfg.Animations ~= false,
        speedUnit = speedUnit,
        vitalsStyle = vitalsStyle,
        foodWaterStyle = foodWaterStyle,
        scale = scale,
        opacity = opacity,
        clockFormat = clock,
        temperatureUnit = tempUnit,
        lowVitalThreshold = lowVital,
        widgets = widgets,
        keepVanilla = keepVanilla,
        hideVersion = cfg.HideVersion ~= false,
        hideInMenus = cfg.HideInMenus == true,
        allowPlayerOverrides = cfg.AllowPlayerOverrides ~= false,
        toggleKey = cfg.ToggleKey == false and false or (type(cfg.ToggleKey) == 'string' and cfg.ToggleKey or 'F6'),
        chatKey = cfg.ChatKey == false and false or (type(cfg.ChatKey) == 'string' and cfg.ChatKey or 'T'),
        toggleCommand = cfg.ToggleCommand == false and false or (type(cfg.ToggleCommand) == 'string' and cfg.ToggleCommand or 'hudv1'),
        skipWhenOtherHudRuns = cfg.SkipWhenOtherHudRuns ~= false,
        otherHudResources = others,
    }
end
