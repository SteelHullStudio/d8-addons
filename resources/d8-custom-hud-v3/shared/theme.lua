-- d8-custom-hud-v3 shared theme presets, colour parser and config resolver.

D8CustomHudV3 = D8CustomHudV3 or {}

local PRESET_ORDER = { 'phosphor', 'amber_ops', 'hazard', 'crimson_ops', 'cobalt_tac', 'sandstorm' }

local PRESETS = {
    phosphor = {
        label = 'Phosphor',
        accent = '#4ade80',
        accentBright = '#86efac',
        accentDim = '#14532d',
        border = '#276b3f',
        panel = '#09110b',
        panelAlt = '#111d14',
        text = '#e6f7eb',
        muted = '#7da689',
        health = '#4ade80',
        stamina = '#38bdf8',
        food = '#eab308',
        water = '#22d3ee',
        stealth = '#a3e635',
        xp = '#4ade80',
        warning = '#ef4444',
    },
    amber_ops = {
        label = 'Amber Ops',
        accent = '#f59e0b',
        accentBright = '#fcd34d',
        accentDim = '#78350f',
        border = '#925416',
        panel = '#110d08',
        panelAlt = '#1c150c',
        text = '#fef3c7',
        muted = '#b09468',
        health = '#ef4444',
        stamina = '#f59e0b',
        food = '#fb923c',
        water = '#38bdf8',
        stealth = '#a3e635',
        xp = '#fcd34d',
        warning = '#ff3b30',
    },
    hazard = {
        label = 'Hazard',
        accent = '#eab308',
        accentBright = '#fef08a',
        accentDim = '#713f12',
        border = '#8a6b14',
        panel = '#10100d',
        panelAlt = '#1b1a14',
        text = '#f7f6eb',
        muted = '#9e9b82',
        health = '#dc2626',
        stamina = '#eab308',
        food = '#f97316',
        water = '#38bdf8',
        stealth = '#84cc16',
        xp = '#facc15',
        warning = '#ff2d20',
    },
    crimson_ops = {
        label = 'Crimson Ops',
        accent = '#ef4444',
        accentBright = '#fca5a5',
        accentDim = '#7f1d1d',
        border = '#992626',
        panel = '#120a0a',
        panelAlt = '#1e1111',
        text = '#fae8e8',
        muted = '#a67e7e',
        health = '#ef4444',
        stamina = '#60a5fa',
        food = '#f59e0b',
        water = '#38bdf8',
        stealth = '#86efac',
        xp = '#f87171',
        warning = '#ff1f1f',
    },
    cobalt_tac = {
        label = 'Cobalt Tac',
        accent = '#38bdf8',
        accentBright = '#bae6fd',
        accentDim = '#0c4a6e',
        border = '#1d668f',
        panel = '#081016',
        panelAlt = '#101c26',
        text = '#e6f4fc',
        muted = '#7ba1ba',
        health = '#f43f5e',
        stamina = '#38bdf8',
        food = '#f59e0b',
        water = '#22d3ee',
        stealth = '#4ade80',
        xp = '#7dd3fc',
        warning = '#fb7185',
    },
    sandstorm = {
        label = 'Sandstorm',
        accent = '#d6b078',
        accentBright = '#f0d7ae',
        accentDim = '#6b5333',
        border = '#876b43',
        panel = '#12100c',
        panelAlt = '#1e1a14',
        text = '#f5efe6',
        muted = '#a69884',
        health = '#d9483b',
        stamina = '#6ba8d9',
        food = '#d69c47',
        water = '#52b8d9',
        stealth = '#8ec97a',
        xp = '#e6c58a',
        warning = '#ff453a',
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
    Notifications = true, PickupFeed = true, CustomChat = true, Voice = true, Coords = true,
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

function D8CustomHudV3.ParseColor(raw)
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

function D8CustomHudV3.ToHex(r, g, b)
    return string.format('#%02x%02x%02x', clamp(math.floor(r + 0.5), 0, 255), clamp(math.floor(g + 0.5), 0, 255), clamp(math.floor(b + 0.5), 0, 255))
end

function D8CustomHudV3.ToRgbaString(hexOrRgb, alpha)
    local r, g, b = D8CustomHudV3.ParseColor(hexOrRgb)
    if not r then return nil end
    return string.format('%d,%d,%d,%d', r, g, b, clamp(math.floor((tonumber(alpha) or 255) + 0.5), 0, 255))
end

function D8CustomHudV3.MixColor(colA, colB, t)
    local r1, g1, b1 = D8CustomHudV3.ParseColor(colA)
    local r2, g2, b2 = D8CustomHudV3.ParseColor(colB)
    if not r1 or not r2 then return colA end
    local f = clamp(tonumber(t) or 0.5, 0, 1)
    return D8CustomHudV3.ToHex(r1 + (r2 - r1) * f, g1 + (g2 - g1) * f, b1 + (b2 - b1) * f)
end

function D8CustomHudV3.NormalizePresetName(name)
    if type(name) ~= 'string' then return nil end
    local key = trim(name):lower():gsub('[%s%-]+', '_')
    if PRESETS[key] then return key end
    return nil
end

function D8CustomHudV3.GetPresetNames()
    local copy = {}
    for i = 1, #PRESET_ORDER do copy[i] = PRESET_ORDER[i] end
    return copy
end

function D8CustomHudV3.GetPreset(name)
    local key = D8CustomHudV3.NormalizePresetName(name) or 'phosphor'
    local out = { id = key }
    for k, v in pairs(PRESETS[key]) do out[k] = v end
    return out
end

function D8CustomHudV3.ResolvePalette(themeName, colorOverrides, strict)
    local key = D8CustomHudV3.NormalizePresetName(themeName)
    if not key then
        if strict and themeName ~= nil then
            error("d8-custom-hud-v3: unknown Config.Theme '" .. tostring(themeName) .. "' (use phosphor, amber_ops, hazard, crimson_ops, cobalt_tac, or sandstorm)")
        end
        key = 'phosphor'
    end
    local pal = D8CustomHudV3.GetPreset(key)
    local overrides = type(colorOverrides) == 'table' and colorOverrides or {}
    local customAccent = nil
    for i = 1, #COLOR_KEYS do
        local entry = COLOR_KEYS[i]
        local raw = overrides[entry.cfg]
        if raw == nil then raw = overrides[entry.field] end
        if raw ~= nil and raw ~= '' then
            local r, g, b = D8CustomHudV3.ParseColor(raw)
            if not r then
                if strict then
                    error("d8-custom-hud-v3: invalid colour Config.Colors." .. entry.cfg .. " = '" .. tostring(raw) .. "'")
                end
            else
                local hex = D8CustomHudV3.ToHex(r, g, b)
                pal[entry.field] = hex
                if entry.field == 'accent' then customAccent = hex end
            end
        end
    end
    if customAccent then
        if overrides.AccentBright == nil and overrides.accentBright == nil then
            pal.accentBright = D8CustomHudV3.MixColor(customAccent, '#ffffff', 0.30)
        end
        if overrides.AccentDim == nil and overrides.accentDim == nil then
            pal.accentDim = D8CustomHudV3.MixColor(customAccent, '#000000', 0.50)
        end
        if overrides.Border == nil and overrides.border == nil then
            pal.border = D8CustomHudV3.MixColor(customAccent, '#000000', 0.34)
        end
    end
    return pal
end

function D8CustomHudV3.ResolveConfig(cfg, strict)
    cfg = type(cfg) == 'table' and cfg or {}
    local mode = trim(cfg.Mode or 'hud'):lower()
    if mode ~= 'hud' and mode ~= 'vanilla' then
        if strict then error("d8-custom-hud-v3: Config.Mode must be 'hud' or 'vanilla'") end
        mode = 'hud'
    end
    local segments = clamp(math.floor(tonumber(cfg.Segments) or 12), 8, 20)
    local scale = clamp(tonumber(cfg.Scale) or 1.0, 0.75, 1.40)
    local opacity = clamp(tonumber(cfg.Opacity) or 0.94, 0.40, 1.00)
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
    local rawOthers = type(cfg.OtherHudResources) == 'table' and cfg.OtherHudResources or { 'd8-hud', 'orp-hud', 'd8-custom-hud-v1', 'd8-custom-hud-v2', 'd8-custom-hud-v4' }
    for i = 1, #rawOthers do
        if type(rawOthers[i]) == 'string' and rawOthers[i] ~= '' then
            others[#others + 1] = rawOthers[i]
        end
    end

    local speedUnit = trim(cfg.SpeedUnit or 'kmh'):lower()
    if speedUnit ~= 'kmh' and speedUnit ~= 'mph' then speedUnit = 'kmh' end

    return {
        mode = mode,
        theme = D8CustomHudV3.NormalizePresetName(cfg.Theme) or 'phosphor',
        palette = D8CustomHudV3.ResolvePalette(cfg.Theme, cfg.Colors, strict),
        themeMenus = cfg.ThemeMenus ~= false,
        animations = cfg.Animations ~= false,
        speedUnit = speedUnit,
        scanlines = cfg.Scanlines ~= false,
        segments = segments,
        showBulletPips = cfg.ShowBulletPips ~= false,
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
        toggleCommand = cfg.ToggleCommand == false and false or (type(cfg.ToggleCommand) == 'string' and cfg.ToggleCommand or 'hudv3'),
        skipWhenOtherHudRuns = cfg.SkipWhenOtherHudRuns ~= false,
        otherHudResources = others,
    }
end
