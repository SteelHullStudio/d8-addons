-- d8-custom-hud-v2 shared theme presets, colour parser and config resolver.

D8CustomHudV2 = D8CustomHudV2 or {}

local PRESET_ORDER = { 'arctic', 'emerald', 'ember', 'cobalt', 'rose', 'monochrome' }

local PRESETS = {
    arctic = {
        label = 'Arctic',
        accent = '#38bdf8',
        accentBright = '#7dd3fc',
        accentDim = '#164e63',
        border = '#2c5b75',
        panel = '#0c131a',
        panelAlt = '#15202b',
        text = '#f0f7fc',
        muted = '#8ca6bd',
        health = '#f43f5e',
        stamina = '#38bdf8',
        food = '#f59e0b',
        water = '#22d3ee',
        stealth = '#34d399',
        xp = '#7dd3fc',
        warning = '#fb7185',
    },
    emerald = {
        label = 'Emerald',
        accent = '#10b981',
        accentBright = '#6ee7b7',
        accentDim = '#064e3b',
        border = '#1f6e54',
        panel = '#0a1411',
        panelAlt = '#12221d',
        text = '#ecfdf5',
        muted = '#88b3a2',
        health = '#ef4444',
        stamina = '#2dd4bf',
        food = '#eab308',
        water = '#38bdf8',
        stealth = '#34d399',
        xp = '#6ee7b7',
        warning = '#f87171',
    },
    ember = {
        label = 'Ember',
        accent = '#f97316',
        accentBright = '#fdba74',
        accentDim = '#7c2d12',
        border = '#9a4520',
        panel = '#140f0c',
        panelAlt = '#211813',
        text = '#fff7ed',
        muted = '#b89b88',
        health = '#ef4444',
        stamina = '#38bdf8',
        food = '#fb923c',
        water = '#38bdf8',
        stealth = '#86efac',
        xp = '#fbbf24',
        warning = '#ff4d4f',
    },
    cobalt = {
        label = 'Cobalt',
        accent = '#3b82f6',
        accentBright = '#93c5fd',
        accentDim = '#1e3a8a',
        border = '#2d56a8',
        panel = '#0b101d',
        panelAlt = '#131b30',
        text = '#eff6ff',
        muted = '#91a4cc',
        health = '#f43f5e',
        stamina = '#60a5fa',
        food = '#f59e0b',
        water = '#38bdf8',
        stealth = '#4ade80',
        xp = '#93c5fd',
        warning = '#fb7185',
    },
    rose = {
        label = 'Rose',
        accent = '#f43f5e',
        accentBright = '#fda4af',
        accentDim = '#881337',
        border = '#9f2848',
        panel = '#150d10',
        panelAlt = '#22151a',
        text = '#fff1f2',
        muted = '#ba929c',
        health = '#fb7185',
        stamina = '#60a5fa',
        food = '#f59e0b',
        water = '#38bdf8',
        stealth = '#6ee7b7',
        xp = '#fda4af',
        warning = '#ff2d55',
    },
    monochrome = {
        label = 'Monochrome',
        accent = '#d4d4d8',
        accentBright = '#ffffff',
        accentDim = '#3f3f46',
        border = '#52525b',
        panel = '#0d0d0f',
        panelAlt = '#18181b',
        text = '#fafafa',
        muted = '#a1a1aa',
        health = '#e11d48',
        stamina = '#e4e4e7',
        food = '#d4a359',
        water = '#7dd3fc',
        stealth = '#a3e635',
        xp = '#ffffff',
        warning = '#fb7185',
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
    Vitals = true, Stealth = true, StageBadges = true, Compass = true,
    DayTime = true, Location = true, ActiveWeapon = true, XpBar = true,
    Buffs = true, Toolbelt = true, Hitmarker = true, ActionTimer = true,
    VehicleHud = true, TargetBar = true, InteractionPrompt = true,
    Notifications = true, PickupFeed = true, CustomChat = true, Voice = true, Coords = false,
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

function D8CustomHudV2.ParseColor(raw)
    if type(raw) ~= 'string' then return nil end
    local s = trim(raw)
    if s == '' then return nil end
    local h6 = s:match('^#?(%x%x%x%x%x%x)$')
    if h6 then
        return tonumber(h6:sub(1, 2), 16), tonumber(h6:sub(3, 4), 16), tonumber(h6:sub(5, 6), 16)
    end
    local h3 = s:match('^#?(%x%x%x)$')
    if h3 then
        return tonumber(h3:sub(1, 1) .. h3:sub(1, 1), 16),
               tonumber(h3:sub(2, 2) .. h3:sub(2, 2), 16),
               tonumber(h3:sub(3, 3) .. h3:sub(3, 3), 16)
    end
    local sr, sg, sb = s:match('^(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
    if sr and sg and sb then
        local r, g, b = tonumber(sr), tonumber(sg), tonumber(sb)
        if r <= 255 and g <= 255 and b <= 255 then return r, g, b end
    end
    return nil
end

function D8CustomHudV2.ToHex(r, g, b)
    return string.format('#%02x%02x%02x', clamp(math.floor(r + 0.5), 0, 255), clamp(math.floor(g + 0.5), 0, 255), clamp(math.floor(b + 0.5), 0, 255))
end

function D8CustomHudV2.ToRgbaString(hexOrRgb, alpha)
    local r, g, b = D8CustomHudV2.ParseColor(hexOrRgb)
    if not r then return nil end
    return string.format('%d,%d,%d,%d', r, g, b, clamp(math.floor((tonumber(alpha) or 255) + 0.5), 0, 255))
end

function D8CustomHudV2.MixColor(colA, colB, t)
    local r1, g1, b1 = D8CustomHudV2.ParseColor(colA)
    local r2, g2, b2 = D8CustomHudV2.ParseColor(colB)
    if not r1 or not r2 then return colA end
    local f = clamp(tonumber(t) or 0.5, 0, 1)
    return D8CustomHudV2.ToHex(r1 + (r2 - r1) * f, g1 + (g2 - g1) * f, b1 + (b2 - b1) * f)
end

function D8CustomHudV2.NormalizePresetName(name)
    if type(name) ~= 'string' then return nil end
    local key = trim(name):lower():gsub('[%s%-]+', '_')
    if PRESETS[key] then return key end
    return nil
end

function D8CustomHudV2.GetPresetNames()
    local copy = {}
    for i = 1, #PRESET_ORDER do copy[i] = PRESET_ORDER[i] end
    return copy
end

function D8CustomHudV2.GetPreset(name)
    local key = D8CustomHudV2.NormalizePresetName(name) or 'arctic'
    local out = { id = key }
    for k, v in pairs(PRESETS[key]) do out[k] = v end
    return out
end

function D8CustomHudV2.ResolvePalette(themeName, colorOverrides, strict)
    local key = D8CustomHudV2.NormalizePresetName(themeName)
    if not key then
        if strict and themeName ~= nil then
            error("d8-custom-hud-v2: unknown Config.Theme '" .. tostring(themeName) .. "' (use arctic, emerald, ember, cobalt, rose, or monochrome)")
        end
        key = 'arctic'
    end
    local pal = D8CustomHudV2.GetPreset(key)
    local overrides = type(colorOverrides) == 'table' and colorOverrides or {}
    local customAccent = nil
    for i = 1, #COLOR_KEYS do
        local entry = COLOR_KEYS[i]
        local raw = overrides[entry.cfg]
        if raw == nil then raw = overrides[entry.field] end
        if raw ~= nil and raw ~= '' then
            local r, g, b = D8CustomHudV2.ParseColor(raw)
            if not r then
                if strict then
                    error("d8-custom-hud-v2: invalid colour Config.Colors." .. entry.cfg .. " = '" .. tostring(raw) .. "'")
                end
            else
                local hex = D8CustomHudV2.ToHex(r, g, b)
                pal[entry.field] = hex
                if entry.field == 'accent' then customAccent = hex end
            end
        end
    end
    if customAccent then
        if overrides.AccentBright == nil and overrides.accentBright == nil then
            pal.accentBright = D8CustomHudV2.MixColor(customAccent, '#ffffff', 0.34)
        end
        if overrides.AccentDim == nil and overrides.accentDim == nil then
            pal.accentDim = D8CustomHudV2.MixColor(customAccent, '#000000', 0.52)
        end
        if overrides.Border == nil and overrides.border == nil then
            pal.border = D8CustomHudV2.MixColor(customAccent, '#000000', 0.36)
        end
    end
    return pal
end

function D8CustomHudV2.ResolveConfig(cfg, strict)
    cfg = type(cfg) == 'table' and cfg or {}
    local mode = trim(cfg.Mode or 'hud'):lower()
    if mode ~= 'hud' and mode ~= 'vanilla' then
        if strict then error("d8-custom-hud-v2: Config.Mode must be 'hud' or 'vanilla'") end
        mode = 'hud'
    end
    local dockPos = trim(cfg.DockPosition or 'center'):lower()
    if dockPos ~= 'center' and dockPos ~= 'left' then
        if strict then error("d8-custom-hud-v2: Config.DockPosition must be 'center' or 'left'") end
        dockPos = 'center'
    end
    local radius = clamp(math.floor(tonumber(cfg.CornerRadius) or 12), 0, 20)
    local scale = clamp(tonumber(cfg.Scale) or 1.0, 0.75, 1.40)
    local opacity = clamp(tonumber(cfg.Opacity) or 0.90, 0.40, 1.00)
    local clock = tonumber(cfg.ClockFormat) == 12 and 12 or 24
    local tempUnit = trim(cfg.TemperatureUnit or 'C'):upper() == 'F' and 'F' or 'C'
    local lowVital = clamp(tonumber(cfg.LowVitalThreshold) or 0.25, 0.05, 0.50)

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
    local rawOthers = type(cfg.OtherHudResources) == 'table' and cfg.OtherHudResources or { 'd8-hud', 'orp-hud', 'd8-custom-hud-v1', 'd8-custom-hud-v3', 'd8-custom-hud-v4' }
    for i = 1, #rawOthers do
        if type(rawOthers[i]) == 'string' and rawOthers[i] ~= '' then
            others[#others + 1] = rawOthers[i]
        end
    end

    local speedUnit = trim(cfg.SpeedUnit or 'kmh'):lower()
    if speedUnit ~= 'kmh' and speedUnit ~= 'mph' then speedUnit = 'kmh' end

    return {
        mode = mode,
        theme = D8CustomHudV2.NormalizePresetName(cfg.Theme) or 'arctic',
        palette = D8CustomHudV2.ResolvePalette(cfg.Theme, cfg.Colors, strict),
        themeMenus = cfg.ThemeMenus ~= false,
        animations = cfg.Animations ~= false,
        speedUnit = speedUnit,
        dockPosition = dockPos,
        cornerRadius = radius,
        glassGlow = cfg.GlassGlow ~= false,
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
        toggleCommand = cfg.ToggleCommand == false and false or (type(cfg.ToggleCommand) == 'string' and cfg.ToggleCommand or 'hudv2'),
        skipWhenOtherHudRuns = cfg.SkipWhenOtherHudRuns ~= false,
        otherHudResources = others,
    }
end
