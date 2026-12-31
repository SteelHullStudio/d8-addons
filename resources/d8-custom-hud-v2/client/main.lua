-- d8-custom-hud-v2 client controller (Glass-Tech Floating Dock HUD).

local cfg = D8CustomHudV2.ResolveConfig(Config, false)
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
        or D8CustomHudV2.ResolvePalette(themeChoice, nil, false)

    local customAccent = readClientSetting('accentColor', '')
    if type(customAccent) == 'string' and customAccent ~= '' then
        local r, g, b = D8CustomHudV2.ParseColor(customAccent)
        if r then
            local hex = D8CustomHudV2.ToHex(r, g, b)
            local merged = {}
            for k, v in pairs(palette) do merged[k] = v end
            merged.accent = hex
            merged.accentBright = D8CustomHudV2.MixColor(hex, '#ffffff', 0.34)
            merged.accentDim = D8CustomHudV2.MixColor(hex, '#000000', 0.52)
            merged.border = D8CustomHudV2.MixColor(hex, '#000000', 0.36)
            palette = merged
        end
    end

    local dockPos = readClientSetting('dockPosition', cfg.dockPosition)
    if dockPos ~= 'center' and dockPos ~= 'left' then dockPos = cfg.dockPosition end

    local radius = tonumber(readClientSetting('cornerRadius', cfg.cornerRadius)) or cfg.cornerRadius
    if radius < 0 then radius = 0 elseif radius > 20 then radius = 20 end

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
        dockPosition = dockPos,
        cornerRadius = radius,
        glassGlow = readClientSetting('glassGlow', cfg.glassGlow) == true,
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
    local names = D8CustomHudV2.GetPresetNames()
    for i = 1, #names do
        local p = D8CustomHudV2.GetPreset(names[i])
        presetOptions[#presetOptions + 1] = { value = p.id, label = p.label }
    end

    safeCall('RegisterClientSettings', {
        title = 'Custom HUD v2',
        description = 'Personalise HUD v2 (Glass-Tech Dock) colours, dock position, corner radius and widgets.',
        categories = {
            {
                id = 'appearance',
                label = 'Appearance',
                items = {
                    { key = 'theme', type = 'selector', label = 'Colour preset', default = 'server', options = presetOptions, scope = 'global' },
                    { key = 'dockPosition', type = 'selector', label = 'Vitals dock', default = cfg.dockPosition, options = {
                        { value = 'center', label = 'Centred floating dock' },
                        { value = 'left', label = 'Bottom-left glass card' },
                    }, scope = 'global' },
                    { key = 'cornerRadius', type = 'slider', label = 'Corner radius', min = 0, max = 20, step = 2, unit = 'px', default = cfg.cornerRadius, scope = 'global' },
                    { key = 'glassGlow', type = 'switch', label = 'Accent edge glow', default = cfg.glassGlow, scope = 'global' },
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
                    { key = 'showCompass', type = 'switch', label = 'Compass pill & day/time', default = cfg.widgets.Compass, scope = 'global' },
                    { key = 'showLocation', type = 'switch', label = 'Biome & POI badge', default = cfg.widgets.Location, scope = 'global' },
                    { key = 'showActiveWeapon', type = 'switch', label = 'Weapon & ammo capsule', default = cfg.widgets.ActiveWeapon, scope = 'global' },
                    { key = 'showXpBar', type = 'switch', label = 'XP progress halo', default = cfg.widgets.XpBar, scope = 'global' },
                    { key = 'showBuffs', type = 'switch', label = 'Active buffs', default = cfg.widgets.Buffs, scope = 'global' },
                    { key = 'showHitmarker', type = 'switch', label = 'Hitmarker', default = cfg.widgets.Hitmarker, scope = 'global' },
                    { key = 'showStageBadges', type = 'switch', label = 'Loot stage & kills', default = cfg.widgets.StageBadges, scope = 'global' },
                    { key = 'showCoords', type = 'switch', label = 'World coordinates', default = cfg.widgets.Coords, scope = 'global' },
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

RegisterNetEvent('d8-custom-hud-v2:init', function(info)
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
    TriggerServerEvent('d8-custom-hud-v2:hello')
end)

local function toggleHud()
    if not active then return end
    userVisible = not userVisible
    applyVanillaVisibility(userVisible)
    pushVisibility()
end

if cfg.toggleKey ~= false then
    RegisterCommand('d8_custom_hud_v2_toggle', function()
        if type(rawget(_G, 'IsNuiFocused')) == 'function' and IsNuiFocused() then return end
        toggleHud()
    end, false)
    RegisterKeyMapping('d8_custom_hud_v2_toggle', 'Toggle Custom HUD v2', 'keyboard', (Config and Config.ToggleKey) or 'F6')
end

if cfg.toggleCommand ~= false then
    RegisterCommand(cfg.toggleCommand, function(_, args)
        local sub = type(args) == 'table' and args[1] or nil
        if not sub or sub == '' then toggleHud() return end
        if not cfg.allowPlayerOverrides then
            safeCall('Notify', 'HUD v2 theme is locked by the server config.')
            return
        end
        local lower = tostring(sub):lower()
        if lower == 'reset' or lower == 'server' then
            safeCall('SetClientSetting', 'theme', 'server')
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD v2 reset to server theme (' .. cfg.palette.label .. ').')
            return
        end
        local preset = D8CustomHudV2.NormalizePresetName(lower)
        if preset then
            safeCall('SetClientSetting', 'theme', preset)
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD v2 theme set to ' .. D8CustomHudV2.GetPreset(preset).label .. '.')
            return
        end
        local r, g, b = D8CustomHudV2.ParseColor(sub)
        if r then
            local hex = D8CustomHudV2.ToHex(r, g, b)
            safeCall('SetClientSetting', 'accentColor', hex)
            pushConfig()
            safeCall('Notify', 'HUD v2 accent colour set to ' .. hex .. '.')
            return
        end
        safeCall('Notify', 'Presets: arctic, emerald, ember, cobalt, rose, monochrome, reset, or #RRGGBB.')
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
