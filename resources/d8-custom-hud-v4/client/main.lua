-- d8-custom-hud-v4 client controller (Apex Horizon HUD).
-- Replaces all available vanilla Day8 HUD screens with GPU-optimised animations,
-- zero per-frame Lua loops, automatic vehicle telemetry and d8-map / d8-chat coordination.

local cfg = D8CustomHudV4.ResolveConfig(Config, false)
local active = (cfg.mode == 'hud')
local userVisible = true
local pageReady = false
local vanillaHidden = false
local nuiFeedsActive = false
local lastBuffSig = ''
local spotlightBy = nil
local menuHidden = false
local mapOpen = false
local chatOpen = false
local inVehicle = false

local function safeCall(name, ...)
    local fn = rawget(_G, name)
    if type(fn) ~= 'function' then return false, nil end
    return pcall(fn, ...)
end

local function isExternalChatRunning()
    local ok, st = safeCall('GetResourceState', 'd8-chat')
    return ok and (st == 'started' or st == 'starting')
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
        or D8CustomHudV4.ResolvePalette(themeChoice, nil, false)

    local customAccent = readClientSetting('accentColor', '')
    if type(customAccent) == 'string' and customAccent ~= '' then
        local r, g, b = D8CustomHudV4.ParseColor(customAccent)
        if r then
            local hex = D8CustomHudV4.ToHex(r, g, b)
            local merged = {}
            for k, v in pairs(palette) do merged[k] = v end
            merged.accent = hex
            merged.accentBright = D8CustomHudV4.MixColor(hex, '#ffffff', 0.32)
            merged.accentDim = D8CustomHudV4.MixColor(hex, '#000000', 0.50)
            merged.border = D8CustomHudV4.MixColor(hex, '#000000', 0.34)
            palette = merged
        end
    end

    local scale = tonumber(readClientSetting('scale', cfg.scale)) or cfg.scale
    if scale < 0.75 then scale = 0.75 elseif scale > 1.40 then scale = 1.40 end

    local opacity = tonumber(readClientSetting('opacity', cfg.opacity)) or cfg.opacity
    if opacity < 0.40 then opacity = 0.40 elseif opacity > 1.00 then opacity = 1.00 end

    local clockFormat = (tostring(readClientSetting('clockFormat', tostring(cfg.clockFormat))) == '12') and 12 or 24
    local tempUnit = (tostring(readClientSetting('temperatureUnit', cfg.temperatureUnit)):upper() == 'F') and 'F' or 'C'
    local speedUnit = (tostring(readClientSetting('speedUnit', cfg.speedUnit)):lower() == 'mph') and 'mph' or 'kmh'
    local animations = readClientSetting('animations', cfg.animations) == true

    local widgets = {}
    for k, v in pairs(cfg.widgets) do widgets[k] = v end
    widgets.Toolbelt = readClientSetting('showToolbelt', cfg.widgets.Toolbelt) == true
    widgets.Compass = readClientSetting('showCompass', cfg.widgets.Compass) == true
    widgets.Location = readClientSetting('showLocation', cfg.widgets.Location) == true
    widgets.PlayerPanel = readClientSetting('showPlayerPanel', cfg.widgets.PlayerPanel) == true
    widgets.ActiveWeapon = readClientSetting('showActiveWeapon', cfg.widgets.ActiveWeapon) == true
    widgets.VehicleHud = readClientSetting('showVehicleHud', cfg.widgets.VehicleHud) == true
    widgets.TargetBar = readClientSetting('showTargetBar', cfg.widgets.TargetBar) == true
    widgets.Buffs = readClientSetting('showBuffs', cfg.widgets.Buffs) == true
    widgets.Telemetry = readClientSetting('showTelemetry', cfg.widgets.Telemetry) == true
    widgets.Hitmarker = readClientSetting('showHitmarker', cfg.widgets.Hitmarker) == true
    widgets.PickupFeed = readClientSetting('showPickupFeed', cfg.widgets.PickupFeed) == true
    widgets.Coords = readClientSetting('showCoords', cfg.widgets.Coords) == true
    if isExternalChatRunning() then
        widgets.CustomChat = false
    end

    return {
        palette = palette,
        qualityColors = cfg.qualityColors,
        animations = animations,
        speedUnit = speedUnit,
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
        local state = buildEffectiveState()
        safeCall('SetHudComponentVisible', 'toolbelt', not state.widgets.Toolbelt)
        if cfg.hideVersion then
            safeCall('SetHudComponentVisible', 'version', false)
        end
        if state.widgets.InteractionPrompt then
            safeCall('SetHudComponentVisible', 'interactionPrompt', false)
        end
        if state.widgets.Notifications then
            safeCall('SetHudComponentVisible', 'notifications', false)
        end
        if state.widgets.CustomChat then
            safeCall('SetHudComponentVisible', 'chat', false)
        end
    elseif not shouldHide and vanillaHidden then
        safeCall('SetHudHidden', false)
        safeCall('SetHudComponentVisible', 'interactionPrompt', true)
        safeCall('SetHudComponentVisible', 'notifications', true)
        safeCall('SetHudComponentVisible', 'chat', true)
        safeCall('SetHudComponentVisible', 'version', true)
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
        if vanillaHidden then
            safeCall('SetHudComponentVisible', 'toolbelt', not state.widgets.Toolbelt)
        end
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
    if cfg.widgets.InteractionPrompt then
        local ok, list = safeCall('GetShownInteractions')
        if ok and type(list) == 'table' and list[1] then
            local p = list[1]
            SendNUIMessage({ type = 'interactionShown', id = p.id, text = p.text, holdMs = p.hold or 0, holding = p.holding == true })
        end
    end
    if cfg.widgets.Voice then
        local ok, voice = safeCall('GetVoiceState')
        if ok and type(voice) == 'table' then SendNUIMessage({ type = 'voiceState', voice = voice }) end
    end
    if cfg.widgets.VehicleHud then
        local ok, veh = safeCall('GetPlayerVehicle')
        inVehicle = ok and type(veh) == 'table'
        SendNUIMessage({ type = 'vehicle', vehicle = inVehicle and veh or false })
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
    local names = D8CustomHudV4.GetPresetNames()
    for i = 1, #names do
        local p = D8CustomHudV4.GetPreset(names[i])
        presetOptions[#presetOptions + 1] = { value = p.id, label = p.label }
    end

    safeCall('RegisterClientSettings', {
        title = 'Custom HUD v4',
        description = 'Personalise HUD v4 (Apex Horizon) colours, animations, scale, units and visible screens.',
        categories = {
            {
                id = 'appearance',
                label = 'Appearance',
                items = {
                    { key = 'theme', type = 'selector', label = 'Colour preset', default = 'server', options = presetOptions, scope = 'global' },
                    { key = 'animations', type = 'switch', label = 'Smooth HUD animations', default = cfg.animations, scope = 'global' },
                    { key = 'scale', type = 'slider', label = 'HUD scale', min = 0.75, max = 1.40, step = 0.05, unit = 'x', default = cfg.scale, scope = 'global' },
                    { key = 'opacity', type = 'slider', label = 'Panel opacity', min = 0.40, max = 1.00, step = 0.05, default = cfg.opacity, scope = 'global' },
                },
            },
            {
                id = 'units',
                label = 'Clock & Units',
                items = {
                    { key = 'clockFormat', type = 'selector', label = 'Clock format', default = tostring(cfg.clockFormat), options = {
                        { value = '24', label = '24-hour (08:48)' },
                        { value = '12', label = '12-hour (8:48 AM)' },
                    }, scope = 'global' },
                    { key = 'temperatureUnit', type = 'selector', label = 'Temperature unit', default = cfg.temperatureUnit, options = {
                        { value = 'C', label = 'Celsius (°C)' },
                        { value = 'F', label = 'Fahrenheit (°F)' },
                    }, scope = 'global' },
                    { key = 'speedUnit', type = 'selector', label = 'Vehicle speed unit', default = cfg.speedUnit, options = {
                        { value = 'kmh', label = 'km/h' },
                        { value = 'mph', label = 'mph' },
                    }, scope = 'global' },
                },
            },
            {
                id = 'widgets',
                label = 'Widgets & Screens',
                items = {
                    { key = 'showToolbelt', type = 'switch', label = 'Quality-glow 10-slot toolbelt', default = cfg.widgets.Toolbelt, scope = 'global' },
                    { key = 'showCompass', type = 'switch', label = 'Compass & day-cycle bar', default = cfg.widgets.Compass, scope = 'global' },
                    { key = 'showLocation', type = 'switch', label = 'Biome & POI pin', default = cfg.widgets.Location, scope = 'global' },
                    { key = 'showPlayerPanel', type = 'switch', label = 'Top-left level & stat chips', default = cfg.widgets.PlayerPanel, scope = 'global' },
                    { key = 'showActiveWeapon', type = 'switch', label = 'Weapon & ammo counter', default = cfg.widgets.ActiveWeapon, scope = 'global' },
                    { key = 'showVehicleHud', type = 'switch', label = 'Vehicle speedometer dashboard', default = cfg.widgets.VehicleHud, scope = 'global' },
                    { key = 'showTargetBar', type = 'switch', label = 'Combat target banner', default = cfg.widgets.TargetBar, scope = 'global' },
                    { key = 'showBuffs', type = 'switch', label = 'Active buffs & debuffs', default = cfg.widgets.Buffs, scope = 'global' },
                    { key = 'showTelemetry', type = 'switch', label = 'Bottom-left survival stats', default = cfg.widgets.Telemetry, scope = 'global' },
                    { key = 'showHitmarker', type = 'switch', label = 'Hitmarker & damage pop', default = cfg.widgets.Hitmarker, scope = 'global' },
                    { key = 'showPickupFeed', type = 'switch', label = 'Loot pickup feed', default = cfg.widgets.PickupFeed, scope = 'global' },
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
        if active and pageReady and type(tb) == 'table' then
            SendNUIMessage({ type = 'toolbelt', toolbelt = tb })
            if cfg.widgets.VehicleHud and tb.vehicle ~= nil then
                inVehicle = tb.vehicle == true
            end
        end
    end)
end

if cfg.widgets.Buffs then
    local function pushBuffs(buffs)
        if not active or not pageReady or type(buffs) ~= 'table' then return end
        local parts = {}
        for i = 1, #buffs do
            local b = buffs[i]
            local sec = tonumber(b.secondsLeft)
            parts[i] = tostring(b.name or '') .. ':' .. tostring(sec and math.floor(sec / 2) or -1)
        end
        local sig = table.concat(parts, '|')
        if sig == lastBuffSig then return end
        lastBuffSig = sig
        SendNUIMessage({ type = 'buffs', buffs = buffs })
    end
    AddEventHandler('buffListChanged', pushBuffs)
    AddEventHandler('buffsChanged', pushBuffs)
end

if cfg.widgets.Hitmarker or cfg.widgets.TargetBar then
    AddEventHandler('localPlayerHit', function(hit)
        if active and pageReady and type(hit) == 'table' then
            SendNUIMessage({
                type = 'hitmarker',
                entityId = hit.entityId,
                entityClass = hit.entityClass,
                damage = hit.damage or 0,
                headshot = hit.headshot == true,
                critical = hit.critical == true,
                killed = hit.killed == true,
                distance = hit.distance,
            })
        end
    end)
end

if cfg.widgets.ActionTimer then
    AddEventHandler('actionTimerChanged', function(timer)
        if active and pageReady then SendNUIMessage({ type = 'actionTimer', timer = timer or false }) end
    end)
end

if cfg.widgets.InteractionPrompt then
    AddEventHandler('interactionShown', function(id, text, holdMs)
        if active and pageReady then
            SendNUIMessage({ type = 'interactionShown', id = id, text = text, holdMs = tonumber(holdMs) or 0, holding = false })
        end
    end)
    AddEventHandler('interactionHidden', function(id)
        if active and pageReady then
            SendNUIMessage({ type = 'interactionHidden', id = id })
        end
    end)
    AddEventHandler('interactionHold', function(id, holding)
        if active and pageReady then
            SendNUIMessage({ type = 'interactionHold', id = id, holding = holding == true })
        end
    end)
end

if cfg.widgets.Notifications then
    AddEventHandler('notifyReceived', function(text, options)
        if active and pageReady then
            local opts = type(options) == 'table' and options or {}
            SendNUIMessage({
                type = 'notify',
                text = tostring(text or ''),
                title = opts.title,
                kind = opts.type or 'info',
                seconds = tonumber(opts.seconds) or 4.5,
            })
        end
    end)
end

if cfg.widgets.PickupFeed then
    AddEventHandler('itemPickedUp', function(itemName, count, quality)
        if active and pageReady and itemName then
            local label = tostring(itemName)
            local icon = tostring(itemName)
            local ok, info = safeCall('GetItemInfo', itemName)
            if ok and type(info) == 'table' then
                if type(info.label) == 'string' and info.label ~= '' then label = info.label end
                if type(info.icon) == 'string' and info.icon ~= '' then icon = info.icon end
            end
            SendNUIMessage({
                type = 'pickup',
                name = tostring(itemName),
                label = label,
                icon = icon,
                count = tonumber(count) or 1,
                quality = tonumber(quality) or 0,
            })
        end
    end)
end

if cfg.widgets.Voice then
    AddEventHandler('voiceStateChanged', function(state)
        if active and pageReady and type(state) == 'table' then
            SendNUIMessage({ type = 'voiceState', voice = state })
        end
    end)
    AddEventHandler('voiceTalking', function(entityId, talking, channel)
        if active and pageReady then
            local ok, myId = safeCall('PlayerPedId')
            if ok and entityId == myId then
                SendNUIMessage({ type = 'voiceTalking', talking = talking == true, channel = channel })
            end
        end
    end)
end

if cfg.widgets.CustomChat then
    AddEventHandler('chatLineReceived', function(line)
        if active and pageReady and not isExternalChatRunning() and type(line) == 'table' then
            SendNUIMessage({
                type = 'chatLine',
                author = line.author,
                text = tostring(line.text or ''),
                channel = line.channel or 'global',
            })
        end
    end)

    RegisterNUICallback('chatSubmit', function(data, cb)
        chatOpen = false
        safeCall('SetNuiFocus', false, false)
        local text = type(data) == 'table' and tostring(data.text or '') or ''
        text = text:gsub('^%s+', ''):gsub('%s+$', '')
        if text ~= '' then
            safeCall('SendChatLine', text)
        end
        cb({ ok = true })
    end)

    RegisterNUICallback('chatClose', function(_, cb)
        chatOpen = false
        safeCall('SetNuiFocus', false, false)
        cb({ ok = true })
    end)

    if cfg.chatKey ~= false then
        RegisterCommand('d8_custom_hud_v4_chat', function()
            if not active or not pageReady or isExternalChatRunning() then return end
            if chatOpen then return end
            if type(rawget(_G, 'IsNuiFocused')) == 'function' and IsNuiFocused() then return end
            if type(rawget(_G, 'IsGameMenuOpen')) == 'function' and IsGameMenuOpen() then return end
            chatOpen = true
            safeCall('SetNuiFocus', true, true)
            SendNUIMessage({ type = 'chatOpen' })
        end, false)
        RegisterKeyMapping('d8_custom_hud_v4_chat', 'Open Custom HUD v4 Chat', 'keyboard', cfg.chatKey)
    end
end

-- Low-overhead background watcher: polls vehicle telemetry at 150ms ONLY while driving (750ms idle)
-- and menu visibility when HideInMenus is enabled. Zero per-frame ticks.
if (cfg.widgets.VehicleHud and type(rawget(_G, 'GetPlayerVehicle')) == 'function')
    or (cfg.hideInMenus and type(rawget(_G, 'IsGameMenuOpen')) == 'function') then
    CreateThread(function()
        local lastVehSent = false
        while true do
            Wait(inVehicle and 150 or 500)
            if active and pageReady then
                if cfg.hideInMenus and type(rawget(_G, 'IsGameMenuOpen')) == 'function' then
                    local ok, open = safeCall('IsGameMenuOpen')
                    local nextHidden = ok and open == true
                    if nextHidden ~= menuHidden then
                        menuHidden = nextHidden
                        pushVisibility()
                    end
                end
                if cfg.widgets.VehicleHud and type(rawget(_G, 'GetPlayerVehicle')) == 'function' then
                    local ok, veh = safeCall('GetPlayerVehicle')
                    if ok and type(veh) == 'table' then
                        inVehicle = true
                        lastVehSent = true
                        SendNUIMessage({ type = 'vehicle', vehicle = veh })
                    elseif lastVehSent then
                        inVehicle = false
                        lastVehSent = false
                        SendNUIMessage({ type = 'vehicle', vehicle = false })
                    else
                        inVehicle = false
                    end
                end
            elseif menuHidden then
                menuHidden = false
                pushVisibility()
            end
        end
    end)
end

RegisterNetEvent('d8-custom-hud-v4:init', function(info)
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
    TriggerServerEvent('d8-custom-hud-v4:hello')
end)

local function toggleHud()
    if not active then return end
    userVisible = not userVisible
    applyVanillaVisibility(userVisible)
    pushVisibility()
end

if cfg.toggleKey ~= false then
    RegisterCommand('d8_custom_hud_v4_toggle', function()
        if type(rawget(_G, 'IsNuiFocused')) == 'function' and IsNuiFocused() then return end
        toggleHud()
    end, false)
    RegisterKeyMapping('d8_custom_hud_v4_toggle', 'Toggle Custom HUD v4', 'keyboard', (Config and Config.ToggleKey) or 'F6')
end

if cfg.toggleCommand ~= false then
    RegisterCommand(cfg.toggleCommand, function(_, args)
        local sub = type(args) == 'table' and args[1] or nil
        if not sub or sub == '' then toggleHud() return end
        if not cfg.allowPlayerOverrides then
            safeCall('Notify', 'HUD v4 theme is locked by the server config.')
            return
        end
        local lower = tostring(sub):lower()
        if lower == 'reset' or lower == 'server' then
            safeCall('SetClientSetting', 'theme', 'server')
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD v4 reset to server theme (' .. cfg.palette.label .. ').')
            return
        end
        local preset = D8CustomHudV4.NormalizePresetName(lower)
        if preset then
            safeCall('SetClientSetting', 'theme', preset)
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD v4 theme set to ' .. D8CustomHudV4.GetPreset(preset).label .. '.')
            return
        end
        local r, g, b = D8CustomHudV4.ParseColor(sub)
        if r then
            local hex = D8CustomHudV4.ToHex(r, g, b)
            safeCall('SetClientSetting', 'accentColor', hex)
            pushConfig()
            safeCall('Notify', 'HUD v4 accent colour set to ' .. hex .. '.')
            return
        end
        safeCall('Notify', 'Presets: horizon, amber, crimson, emerald, cobalt, violet, reset, or #RRGGBB.')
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
    if chatOpen then safeCall('SetNuiFocus', false, false) end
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
