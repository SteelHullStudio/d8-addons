-- d8-custom-hud-v3 client controller (Military Field Ops / Telemetry HUD).

local cfg = D8CustomHudV3.ResolveConfig(Config, false)
local active = (cfg.mode == 'hud')
local userVisible = true
local pageReady = false
local vanillaHidden = false
local nuiFeedsActive = false
local lastBuffSig = ''
local spotlightBy = nil
local menuHidden = false
local mapOpen = false

local function safeCall(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= 'function' then return false, nil end
    return pcall(fn, ...)
end

local function readClientSetting(key, defaultVal)
    if not cfg.allowPlayerOverrides then return defaultVal end
    local ok, val = safeCall('GetClientSetting', key, defaultVal)
    if ok and val ~= nil then return val end
    return defaultVal
end

local function buildEffectiveState()
    local themeChoice = readClientSetting('theme', 'server')
    local palette = (themeChoice == 'server' or themeChoice == '' or themeChoice == nil)
        and cfg.palette
        or D8CustomHudV3.ResolvePalette(themeChoice, nil, false)

    local customAccent = readClientSetting('accentColor', '')
    if type(customAccent) == 'string' and customAccent ~= '' then
        local r, g, b = D8CustomHudV3.ParseColor(customAccent)
        if r then
            local hex = D8CustomHudV3.ToHex(r, g, b)
            local merged = {}
            for k, v in pairs(palette) do merged[k] = v end
            merged.accent = hex
            merged.accentBright = D8CustomHudV3.MixColor(hex, '#ffffff', 0.30)
            merged.accentDim = D8CustomHudV3.MixColor(hex, '#000000', 0.50)
            merged.border = D8CustomHudV3.MixColor(hex, '#000000', 0.34)
            palette = merged
        end
    end

    local segments = tonumber(readClientSetting('segments', cfg.segments)) or cfg.segments
    if segments < 8 then segments = 8 elseif segments > 20 then segments = 20 end
    segments = math.floor(segments)

    local scale = tonumber(readClientSetting('scale', cfg.scale)) or cfg.scale
    if scale < 0.75 then scale = 0.75 elseif scale > 1.40 then scale = 1.40 end

    local opacity = tonumber(readClientSetting('opacity', cfg.opacity)) or cfg.opacity
    if opacity < 0.40 then opacity = 0.40 elseif opacity > 1.00 then opacity = 1.00 end

    local clockFormat = (tostring(readClientSetting('clockFormat', tostring(cfg.clockFormat))) == '12') and 12 or 24
    local tempUnit = (tostring(readClientSetting('temperatureUnit', cfg.temperatureUnit)):upper() == 'F') and 'F' or 'C'

    local widgets = {}
    for k, v in pairs(cfg.widgets) do widgets[k] = v end
    widgets.Compass = readClientSetting('showCompass', cfg.widgets.Compass) == true
    widgets.Location = readClientSetting('showLocation', cfg.widgets.Location) == true
    widgets.ActiveWeapon = readClientSetting('showActiveWeapon', cfg.widgets.ActiveWeapon) == true
    widgets.XpBar = readClientSetting('showXpBar', cfg.widgets.XpBar) == true
    widgets.Buffs = readClientSetting('showBuffs', cfg.widgets.Buffs) == true
    widgets.Hitmarker = readClientSetting('showHitmarker', cfg.widgets.Hitmarker) == true
    widgets.Coords = readClientSetting('showCoords', cfg.widgets.Coords) == true
    widgets.StageBadges = readClientSetting('showStageBadges', cfg.widgets.StageBadges) == true

    return {
        palette = palette,
        scanlines = readClientSetting('scanlines', cfg.scanlines) == true,
        segments = segments,
        showBulletPips = readClientSetting('showBulletPips', cfg.showBulletPips) == true,
        scale = scale,
        opacity = opacity,
        clockFormat = clockFormat,
        temperatureUnit = tempUnit,
        lowVitalThreshold = cfg.lowVitalThreshold,
        widgets = widgets,
    }
end

local function applyVanillaVisibility(shouldHide)
    if shouldHide and not vanillaHidden then
        local ok = safeCall('SetHudHidden', true)
        if not ok then return end
        vanillaHidden = true
        for i = 1, #cfg.keepVanilla do
            safeCall('SetHudComponentVisible', cfg.keepVanilla[i], true)
        end
        if cfg.widgets.Toolbelt then
            safeCall('SetHudComponentVisible', 'toolbelt', false)
        end
    elseif not shouldHide and vanillaHidden then
        safeCall('SetHudHidden', false)
        vanillaHidden = false
    end
end

local function setNuiFeeds(on)
    if on == nuiFeedsActive then return end
    nuiFeedsActive = on
    safeCall('SetNuiStats', on)
    safeCall('SetNuiLocation', on)
end

local function pushVisibility()
    if not pageReady then return end
    local show = active and userVisible and not menuHidden and not mapOpen
    SendNUIMessage({ type = 'visibility', visible = show })
end

local function pushConfig()
    local state = buildEffectiveState()
    if active then
        TriggerEvent('d8-custom-hud:themeChanged', state.palette)
    end
    if not pageReady then return end
    SendNUIMessage({ type = 'config', config = state })
    pushVisibility()
end

local function pushInitialSnapshot()
    if not pageReady or not active then return end
    local hasDirectStats = type(rawget(_G, 'SetNuiStats')) == 'function'
    local hasDirectLoc = type(rawget(_G, 'SetNuiLocation')) == 'function'
    if hasDirectStats or hasDirectLoc then setNuiFeeds(true) end
    if not hasDirectStats then
        local ok, stats = safeCall('GetPlayerStats')
        if ok and type(stats) == 'table' then SendNUIMessage({ type = 'day8:stats', stats = stats }) end
    end
    if cfg.widgets.ActiveWeapon then
        local ok, item = safeCall('GetActiveItemState')
        if ok then SendNUIMessage({ type = 'activeItem', item = item or false }) end
    end
    if cfg.widgets.Toolbelt then
        local ok, tb = safeCall('GetToolbelt')
        if ok and type(tb) == 'table' then SendNUIMessage({ type = 'toolbelt', toolbelt = tb }) end
    end
    if cfg.widgets.Buffs then
        local ok, buffs = safeCall('GetPlayerBuffs')
        if ok and type(buffs) == 'table' then SendNUIMessage({ type = 'buffs', buffs = buffs }) end
    end
    if cfg.widgets.ActionTimer then
        local ok, timer = safeCall('GetActionTimer')
        if ok and type(timer) == 'table' then SendNUIMessage({ type = 'actionTimer', timer = timer }) end
    end
end

local function applyActiveState(isActive)
    active = isActive == true
    applyVanillaVisibility(active and userVisible)
    if active then
        pushConfig()
        pushInitialSnapshot()
    else
        setNuiFeeds(false)
        pushVisibility()
    end
end

if cfg.allowPlayerOverrides and type(rawget(_G, 'RegisterClientSettings')) == 'function' then
    local presetOptions = { { value = 'server', label = 'Server default (' .. cfg.palette.label .. ')' } }
    local names = D8CustomHudV3.GetPresetNames()
    for i = 1, #names do
        local p = D8CustomHudV3.GetPreset(names[i])
        presetOptions[#presetOptions + 1] = { value = p.id, label = p.label }
    end

    safeCall('RegisterClientSettings', {
        title = 'Custom HUD v3',
        description = 'Personalise HUD v3 (Military Field Ops) colours, LED segments, CRT scanlines and bullet pips.',
        categories = {
            {
                id = 'appearance',
                label = 'Appearance',
                items = {
                    { key = 'theme', type = 'selector', label = 'Field colour preset', default = 'server', options = presetOptions, scope = 'global' },
                    { key = 'segments', type = 'slider', label = 'LED bar segments', min = 8, max = 20, step = 2, default = cfg.segments, scope = 'global' },
                    { key = 'scanlines', type = 'switch', label = 'Monitor scanlines', default = cfg.scanlines, scope = 'global' },
                    { key = 'showBulletPips', type = 'switch', label = 'Magazine bullet pips', default = cfg.showBulletPips, scope = 'global' },
                    { key = 'scale', type = 'slider', label = 'HUD scale', min = 0.75, max = 1.40, step = 0.05, unit = 'x', default = cfg.scale, scope = 'global' },
                    { key = 'opacity', type = 'slider', label = 'Panel opacity', min = 0.40, max = 1.00, step = 0.05, default = cfg.opacity, scope = 'global' },
                },
            },
            {
                id = 'units',
                label = 'Clock & Units',
                items = {
                    { key = 'clockFormat', type = 'selector', label = 'Clock format', default = tostring(cfg.clockFormat), options = {
                        { value = '24', label = '24-hour (14:05)' },
                        { value = '12', label = '12-hour (2:05 PM)' },
                    }, scope = 'global' },
                    { key = 'temperatureUnit', type = 'selector', label = 'Temperature unit', default = cfg.temperatureUnit, options = {
                        { value = 'C', label = 'Celsius (°C)' },
                        { value = 'F', label = 'Fahrenheit (°F)' },
                    }, scope = 'global' },
                },
            },
            {
                id = 'widgets',
                label = 'Widgets',
                items = {
                    { key = 'showCompass', type = 'switch', label = 'Bearing tape & clock', default = cfg.widgets.Compass, scope = 'global' },
                    { key = 'showLocation', type = 'switch', label = 'Sector & POI plate', default = cfg.widgets.Location, scope = 'global' },
                    { key = 'showActiveWeapon', type = 'switch', label = 'Ordnance & ammo panel', default = cfg.widgets.ActiveWeapon, scope = 'global' },
                    { key = 'showXpBar', type = 'switch', label = 'Segmented XP bar', default = cfg.widgets.XpBar, scope = 'global' },
                    { key = 'showBuffs', type = 'switch', label = 'Status buff tags', default = cfg.widgets.Buffs, scope = 'global' },
                    { key = 'showHitmarker', type = 'switch', label = 'Tactical hitmarker', default = cfg.widgets.Hitmarker, scope = 'global' },
                    { key = 'showStageBadges', type = 'switch', label = 'Loot stage & kills', default = cfg.widgets.StageBadges, scope = 'global' },
                    { key = 'showCoords', type = 'switch', label = 'Grid coordinates', default = cfg.widgets.Coords, scope = 'global' },
                },
            },
        },
    })
end

AddEventHandler('clientSettingChanged', function()
    if cfg.allowPlayerOverrides then pushConfig() end
end)

if type(rawget(_G, 'SetNuiStats')) ~= 'function' then
    AddEventHandler('playerStatsChanged', function(stats)
        if active and pageReady and type(stats) == 'table' then SendNUIMessage({ type = 'day8:stats', stats = stats }) end
    end)
end

if type(rawget(_G, 'SetNuiLocation')) ~= 'function' then
    AddEventHandler('playerLocationChanged', function(loc)
        if active and pageReady and type(loc) == 'table' then SendNUIMessage({ type = 'day8:location', location = loc }) end
    end)
end

if cfg.widgets.ActiveWeapon then
    AddEventHandler('activeItemChanged', function(item)
        if active and pageReady then SendNUIMessage({ type = 'activeItem', item = item or false }) end
    end)
end

if cfg.widgets.Toolbelt then
    AddEventHandler('toolbeltChanged', function(tb)
        if active and pageReady and type(tb) == 'table' then SendNUIMessage({ type = 'toolbelt', toolbelt = tb }) end
    end)
end

if cfg.widgets.Buffs then
    local function buffSignature(list)
        local parts = {}
        for i = 1, #list do
            local b = list[i]
            local sec = tonumber(b.secondsLeft)
            parts[i] = tostring(b.name or '') .. ':' .. tostring(sec and math.floor(sec / 2) or -1)
        end
        return table.concat(parts, '|')
    end

    AddEventHandler('buffsChanged', function(buffs)
        if not active or not pageReady or type(buffs) ~= 'table' then return end
        local sig = buffSignature(buffs)
        if sig == lastBuffSig then return end
        lastBuffSig = sig
        SendNUIMessage({ type = 'buffs', buffs = buffs })
    end)
end

if cfg.widgets.Hitmarker then
    AddEventHandler('localPlayerHit', function(hit)
        if active and pageReady and type(hit) == 'table' then
            SendNUIMessage({ type = 'hitmarker', headshot = hit.headshot == true, critical = hit.critical == true, killed = hit.killed == true })
        end
    end)
end

if cfg.widgets.ActionTimer then
    AddEventHandler('actionTimerChanged', function(timer)
        if active and pageReady then SendNUIMessage({ type = 'actionTimer', timer = timer or false }) end
    end)
end

if cfg.hideInMenus and type(rawget(_G, 'IsGameMenuOpen')) == 'function' then
    CreateThread(function()
        while true do
            Wait(200)
            if active and pageReady then
                local ok, open = safeCall('IsGameMenuOpen')
                local nextHidden = ok and open == true
                if nextHidden ~= menuHidden then
                    menuHidden = nextHidden
                    pushVisibility()
                end
            elseif menuHidden then
                menuHidden = false
                pushVisibility()
            end
        end
    end)
end

RegisterNetEvent('d8-custom-hud-v3:init', function(info)
    if type(info) ~= 'table' then return end
    applyActiveState(info.active == true)
end)

RegisterNUICallback('ready', function(_, cb)
    pageReady = true
    cb({ ok = true })
    if active then
        applyVanillaVisibility(userVisible)
        pushConfig()
        pushInitialSnapshot()
    else
        pushVisibility()
    end
    TriggerServerEvent('d8-custom-hud-v3:hello')
end)

local function toggleHud()
    if not active then return end
    userVisible = not userVisible
    applyVanillaVisibility(userVisible)
    pushVisibility()
end

if cfg.toggleKey ~= false then
    RegisterCommand('d8_custom_hud_v3_toggle', function()
        if type(rawget(_G, 'IsNuiFocused')) == 'function' and IsNuiFocused() then return end
        toggleHud()
    end, false)
    RegisterKeyMapping('d8_custom_hud_v3_toggle', 'Toggle Custom HUD v3', 'keyboard', (Config and Config.ToggleKey) or 'F6')
end

if cfg.toggleCommand ~= false then
    RegisterCommand(cfg.toggleCommand, function(_, args)
        local sub = type(args) == 'table' and args[1] or nil
        if not sub or sub == '' then toggleHud() return end
        if not cfg.allowPlayerOverrides then
            safeCall('Notify', 'HUD v3 theme is locked by the server config.')
            return
        end
        local lower = tostring(sub):lower()
        if lower == 'reset' or lower == 'server' then
            safeCall('SetClientSetting', 'theme', 'server')
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD v3 reset to server theme (' .. cfg.palette.label .. ').')
            return
        end
        local preset = D8CustomHudV3.NormalizePresetName(lower)
        if preset then
            safeCall('SetClientSetting', 'theme', preset)
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD v3 theme set to ' .. D8CustomHudV3.GetPreset(preset).label .. '.')
            return
        end
        local r, g, b = D8CustomHudV3.ParseColor(sub)
        if r then
            local hex = D8CustomHudV3.ToHex(r, g, b)
            safeCall('SetClientSetting', 'accentColor', hex)
            pushConfig()
            safeCall('Notify', 'HUD v3 accent colour set to ' .. hex .. '.')
            return
        end
        safeCall('Notify', 'Presets: phosphor, amber_ops, hazard, crimson_ops, cobalt_tac, sandstorm, reset, or #RRGGBB.')
    end, false)
end

AddEventHandler('d8-map:opened', function()
    if mapOpen then return end
    mapOpen = true
    pushVisibility()
end)

AddEventHandler('d8-map:closed', function()
    if not mapOpen then return end
    mapOpen = false
    pushVisibility()
end)

AddEventHandler('onClientResourceStop', function(name)
    if name == 'd8-map' and mapOpen then mapOpen = false; pushVisibility() end
    if spotlightBy ~= nil and name == spotlightBy then
        spotlightBy = nil
        if pageReady then SendNUIMessage({ type = 'spotlight', opts = false }) end
    end
    if name ~= GetCurrentResourceName() then return end
    setNuiFeeds(false)
    applyVanillaVisibility(false)
end)

exports('SetHudVisible', function(visible)
    userVisible = visible == true
    if active then applyVanillaVisibility(userVisible); pushVisibility() end
end)

exports('GetActiveTheme', function()
    return buildEffectiveState().palette
end)

exports('SetSpotlight', function(opts)
    if type(opts) ~= 'table' then opts = nil end
    spotlightBy = opts and opts.by or nil
    if pageReady then SendNUIMessage({ type = 'spotlight', opts = opts or false }) end
end)

if active then applyVanillaVisibility(true) end
