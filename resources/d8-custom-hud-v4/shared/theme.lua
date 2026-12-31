-- d8-custom-hud-v4 shared theme presets, quality tier palette, colour parser and config resolver.

D8CustomHudV4 = D8CustomHudV4 or {}

local PRESET_ORDER = { 'horizon', 'amber', 'crimson', 'emerald', 'cobalt', 'violet' }

local PRESETS = {
    horizon = {
        label = 'Horizon',
        accent = '#e6eaf0',
        accentBright = '#ffffff',
        accentDim = '#4d5663',
        border = '#636d7a',
        panel = '#111418',
        panelAlt = '#1a1f26',
        text = '#f4f7fb',
        muted = '#98a3b3',
        health = '#d9363e',
        stamina = '#24b85e',
        food = '#e39c2b',
        water = '#36a7e8',
        stealth = '#d9c641',
        xp = '#b45ef0',
        warning = '#ff3842',
    },
    amber = {
        label = 'Amber',
        accent = '#e59a2e',
        accentBright = '#ffc466',
        accentDim = '#6e4512',
        border = '#8a5d22',
        panel = '#13110e',
        panelAlt = '#1e1a14',
        text = '#f7f1e6',
        muted = '#ab9e8a',
        health = '#d93836',
        stamina = '#2ab562',
        food = '#e8a238',
        water = '#3ca8e6',
        stealth = '#d4c84a',
        xp = '#f0b848',
        warning = '#ff3d36',
    },
    crimson = {
        label = 'Crimson',
        accent = '#e0343c',
        accentBright = '#ff666d',
        accentDim = '#661519',
        border = '#8c2328',
        panel = '#140d0e',
        panelAlt = '#201416',
        text = '#f7ecec',
        muted = '#b09193',
        health = '#eb2f38',
        stamina = '#26b368',
        food = '#e09434',
        water = '#3ea6e0',
        stealth = '#d9bd48',
        xp = '#f04f58',
        warning = '#ff2634',
    },
    emerald = {
        label = 'Emerald',
        accent = '#24c474',
        accentBright = '#66eba6',
        accentDim = '#115935',
        border = '#1f7d4d',
        panel = '#0c1410',
        panelAlt = '#13211a',
        text = '#eaf7f0',
        muted = '#89ad9a',
        health = '#db3b42',
        stamina = '#29cc72',
        food = '#e3a234',
        water = '#38b4e6',
        stealth = '#7ae06c',
        xp = '#3fe090',
        warning = '#ff4048',
    },
    cobalt = {
        label = 'Cobalt',
        accent = '#3b96f5',
        accentBright = '#7ec0ff',
        accentDim = '#184273',
        border = '#2963a3',
        panel = '#0c1118',
        panelAlt = '#141d29',
        text = '#ebf3fc',
        muted = '#8ba2bd',
        health = '#db3b48',
        stamina = '#28bd73',
        food = '#e3a036',
        water = '#45c0ff',
        stealth = '#6cd4a5',
        xp = '#59acff',
        warning = '#ff424c',
    },
    violet = {
        label = 'Violet',
        accent = '#a654f2',
        accentBright = '#cc94ff',
        accentDim = '#4d2375',
        border = '#6c36a1',
        panel = '#120e18',
        panelAlt = '#1c1526',
        text = '#f2ecfa',
        muted = '#a392b8',
        health = '#e03854',
        stamina = '#2abf78',
        food = '#e39c36',
        water = '#42b3ed',
        stealth = '#8ad476',
        xp = '#bf75ff',
        warning = '#ff3d5c',
    },
}

local DEFAULT_QUALITY_COLORS = {
    [0] = '#808080',
    [1] = '#f0f2f5',
    [2] = '#2ee64a',
    [3] = '#2b7fff',
    [4] = '#d938ff',
    [5] = '#ff7b1c',
    [6] = '#ff2a3c',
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
    Toolbelt = true,
    Compass = true,
    DayTime = true,
    Location = true,
    PlayerPanel = true,
    Buffs = true,
    Telemetry = true,
    ActiveWeapon = true,
    VehicleHud = true,
    TargetBar = true,
    Hitmarker = true,
    ActionTimer = true,
    InteractionPrompt = true,
    Notifications = true,
    PickupFeed = true,
    CustomChat = true,
    Voice = true,
    XpBar = true,
    Stealth = true,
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

function D8CustomHudV4.ParseColor(raw)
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

function D8CustomHudV4.ToHex(r, g, b)
    return string.format('#%02x%02x%02x', clamp(math.floor(r + 0.5), 0, 255), clamp(math.floor(g + 0.5), 0, 255), clamp(math.floor(b + 0.5), 0, 255))
end

function D8CustomHudV4.ToBareHex(hexOrRgb)
    local r, g, b = D8CustomHudV4.ParseColor(hexOrRgb)
    if not r then return nil end
    return string.format('%02X%02X%02X', r, g, b)
end

function D8CustomHudV4.ToRgbaString(hexOrRgb, alpha)
    local r, g, b = D8CustomHudV4.ParseColor(hexOrRgb)
    if not r then return nil end
    local a = clamp(math.floor((tonumber(alpha) or 255) + 0.5), 0, 255)
    return string.format('%d,%d,%d,%d', r, g, b, a)
end

function D8CustomHudV4.MixColor(colA, colB, t)
    local r1, g1, b1 = D8CustomHudV4.ParseColor(colA)
    local r2, g2, b2 = D8CustomHudV4.ParseColor(colB)
    if not r1 or not r2 then return colA end
    local f = clamp(tonumber(t) or 0.5, 0, 1)
    return D8CustomHudV4.ToHex(r1 + (r2 - r1) * f, g1 + (g2 - g1) * f, b1 + (b2 - b1) * f)
end

function D8CustomHudV4.NormalizePresetName(name)
    if type(name) ~= 'string' then return nil end
    local key = trim(name):lower():gsub('[%s%-]+', '_')
    if PRESETS[key] then return key end
    return nil
end

function D8CustomHudV4.GetPresetNames()
    local copy = {}
    for i = 1, #PRESET_ORDER do copy[i] = PRESET_ORDER[i] end
    return copy
end

function D8CustomHudV4.GetPreset(name)
    local key = D8CustomHudV4.NormalizePresetName(name) or 'horizon'
    local src = PRESETS[key]
    local out = { id = key }
    for k, v in pairs(src) do out[k] = v end
    return out
end

function D8CustomHudV4.ResolveQualityColors(overrides)
    local out = {}
    for tier = 0, 6 do
        local raw = type(overrides) == 'table' and (overrides[tier] or overrides[tostring(tier)]) or nil
        if raw then
            local r, g, b = D8CustomHudV4.ParseColor(raw)
            out[tier] = r and D8CustomHudV4.ToHex(r, g, b) or DEFAULT_QUALITY_COLORS[tier]
        else
            out[tier] = DEFAULT_QUALITY_COLORS[tier]
        end
    end
    return out
end

function D8CustomHudV4.ResolvePalette(themeName, colorOverrides, strict)
    local key = D8CustomHudV4.NormalizePresetName(themeName)
    if not key then
        if strict and themeName ~= nil then
            error("d8-custom-hud-v4: unknown Config.Theme '" .. tostring(themeName) .. "' (use horizon, amber, crimson, emerald, cobalt, or violet)")
        end
        key = 'horizon'
    end

    local pal = D8CustomHudV4.GetPreset(key)
    local overrides = type(colorOverrides) == 'table' and colorOverrides or {}
    local customAccent = nil

    for i = 1, #COLOR_KEYS do
        local entry = COLOR_KEYS[i]
        local raw = overrides[entry.cfg]
        if raw == nil then raw = overrides[entry.field] end
        if raw ~= nil and raw ~= '' then
            local r, g, b = D8CustomHudV4.ParseColor(raw)
            if not r then
                if strict then
                    error("d8-custom-hud-v4: invalid colour Config.Colors." .. entry.cfg .. " = '" .. tostring(raw) .. "'")
                end
            else
                local hex = D8CustomHudV4.ToHex(r, g, b)
                pal[entry.field] = hex
                if entry.field == 'accent' then customAccent = hex end
            end
        end
    end

    if customAccent then
        if overrides.AccentBright == nil and overrides.accentBright == nil then
            pal.accentBright = D8CustomHudV4.MixColor(customAccent, '#ffffff', 0.32)
        end
        if overrides.AccentDim == nil and overrides.accentDim == nil then
            pal.accentDim = D8CustomHudV4.MixColor(customAccent, '#000000', 0.50)
        end
        if overrides.Border == nil and overrides.border == nil then
            pal.border = D8CustomHudV4.MixColor(customAccent, '#000000', 0.34)
        end
    end

    return pal
end

function D8CustomHudV4.ResolveConfig(cfg, strict)
    cfg = type(cfg) == 'table' and cfg or {}

    local mode = trim(cfg.Mode or 'hud'):lower()
    if mode ~= 'hud' and mode ~= 'vanilla' then
        if strict then error("d8-custom-hud-v4: Config.Mode must be 'hud' or 'vanilla'") end
        mode = 'hud'
    end

    local speedUnit = trim(cfg.SpeedUnit or 'kmh'):lower()
    if speedUnit ~= 'kmh' and speedUnit ~= 'mph' then speedUnit = 'kmh' end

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
    local rawOthers = type(cfg.OtherHudResources) == 'table' and cfg.OtherHudResources
        or { 'd8-hud', 'orp-hud', 'd8-custom-hud-v1', 'd8-custom-hud-v2', 'd8-custom-hud-v3' }
    for i = 1, #rawOthers do
        if type(rawOthers[i]) == 'string' and rawOthers[i] ~= '' then
            others[#others + 1] = rawOthers[i]
        end
    end

    return {
        mode = mode,
        theme = D8CustomHudV4.NormalizePresetName(cfg.Theme) or 'horizon',
        palette = D8CustomHudV4.ResolvePalette(cfg.Theme, cfg.Colors, strict),
        themeMenus = cfg.ThemeMenus ~= false,
        themeQualityColors = cfg.ThemeQualityColors ~= false,
        qualityColors = D8CustomHudV4.ResolveQualityColors(cfg.QualityColors),
        animations = cfg.Animations ~= false,
        speedUnit = speedUnit,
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
        toggleCommand = cfg.ToggleCommand == false and false or (type(cfg.ToggleCommand) == 'string' and cfg.ToggleCommand or 'hudv4'),
        skipWhenOtherHudRuns = cfg.SkipWhenOtherHudRuns ~= false,
        otherHudResources = others,
    }
end
