-- d8-custom-hud client controller: drives the customizable NUI HUD overlay from config.lua
-- with optional per-player overrides in the Day8 pause menu (Resource settings).
-- Event-driven with zero per-frame polling; uses SetNuiStats / SetNuiLocation on newer Day8Core
-- and falls back to playerStatsChanged / playerLocationChanged on Day8Core 0.7.214+.

local cfg = D8CustomHud.ResolveConfig(Config, false)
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

-- Effective player preferences: server config.lua defaults merged with local client settings
-- (only when Config.AllowPlayerOverrides is true).
local function readClientSetting(key, defaultVal)
    if not cfg.allowPlayerOverrides then return defaultVal end
    local ok, val = safeCall('GetClientSetting', key, defaultVal)
    if ok and val ~= nil then return val end
    return defaultVal
end

local function buildEffectiveState()
    local themeChoice = readClientSetting('theme', 'server')
    local palette = nil
    if themeChoice == 'server' or themeChoice == '' or themeChoice == nil then
        palette = cfg.palette
    else
        palette = D8CustomHud.ResolvePalette(themeChoice, nil, false)
    end

    local customAccent = readClientSetting('accentColor', '')
    if type(customAccent) == 'string' and customAccent ~= '' then
        local r, g, b = D8CustomHud.ParseColor(customAccent)
        if r then
            local hex = D8CustomHud.ToHex(r, g, b)
            local merged = {}
            for k, v in pairs(palette) do merged[k] = v end
            merged.accent = hex
            merged.accentBright = D8CustomHud.MixColor(hex, '#ffffff', 0.30)
            merged.accentDim = D8CustomHud.MixColor(hex, '#000000', 0.48)
            merged.border = D8CustomHud.MixColor(hex, '#000000', 0.34)
            palette = merged
        end
    end

    local vitalsStyle = readClientSetting('vitalsStyle', cfg.vitalsStyle)
    if vitalsStyle ~= 'ring' and vitalsStyle ~= 'bars' then vitalsStyle = cfg.vitalsStyle end

    local foodWaterStyle = readClientSetting('foodWaterStyle', cfg.foodWaterStyle)
    if foodWaterStyle ~= 'compact' and foodWaterStyle ~= 'bars' then foodWaterStyle = cfg.foodWaterStyle end

    local scale = tonumber(readClientSetting('scale', cfg.scale)) or cfg.scale
    if scale < 0.75 then scale = 0.75 elseif scale > 1.40 then scale = 1.40 end

    local opacity = tonumber(readClientSetting('opacity', cfg.opacity)) or cfg.opacity
    if opacity < 0.40 then opacity = 0.40 elseif opacity > 1.00 then opacity = 1.00 end

    local clockPref = readClientSetting('clockFormat', tostring(cfg.clockFormat))
    local clockFormat = (tostring(clockPref) == '12') and 12 or 24

    local tempPref = readClientSetting('temperatureUnit', cfg.temperatureUnit)
    local tempUnit = (tostring(tempPref):upper() == 'F') and 'F' or 'C'
    local speedUnit = (tostring(readClientSetting('speedUnit', cfg.speedUnit)):lower() == 'mph') and 'mph' or 'kmh'
    local animations = readClientSetting('animations', cfg.animations) == true

    local widgets = {}
    for k, v in pairs(cfg.widgets) do
        widgets[k] = v
    end
    widgets.Toolbelt = readClientSetting('showToolbelt', cfg.widgets.Toolbelt) == true
    widgets.Compass = readClientSetting('showCompass', cfg.widgets.Compass) == true
    widgets.Location = readClientSetting('showLocation', cfg.widgets.Location) == true
    widgets.ActiveWeapon = readClientSetting('showActiveWeapon', cfg.widgets.ActiveWeapon) == true
    widgets.VehicleHud = readClientSetting('showVehicleHud', cfg.widgets.VehicleHud) == true
    widgets.TargetBar = readClientSetting('showTargetBar', cfg.widgets.TargetBar) == true
    widgets.XpBar = readClientSetting('showXpBar', cfg.widgets.XpBar) == true
    widgets.Buffs = readClientSetting('showBuffs', cfg.widgets.Buffs) == true
    widgets.Hitmarker = readClientSetting('showHitmarker', cfg.widgets.Hitmarker) == true
    widgets.PickupFeed = readClientSetting('showPickupFeed', cfg.widgets.PickupFeed) == true
    widgets.Coords = readClientSetting('showCoords', cfg.widgets.Coords) == true
    widgets.StageBadges = readClientSetting('showStageBadges', cfg.widgets.StageBadges) == true
    if isExternalChatRunning() then widgets.CustomChat = false end

    return {
        palette = palette,
        animations = animations,
        speedUnit = speedUnit,
        vitalsStyle = vitalsStyle,
        foodWaterStyle = foodWaterStyle,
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
        local st = buildEffectiveState()
        safeCall('SetHudComponentVisible', 'toolbelt', not st.widgets.Toolbelt)
        if cfg.hideVersion then safeCall('SetHudComponentVisible', 'version', false) end
        if st.widgets.InteractionPrompt then safeCall('SetHudComponentVisible', 'interactionPrompt', false) end
        if st.widgets.Notifications then safeCall('SetHudComponentVisible', 'notifications', false) end
        if st.widgets.CustomChat then safeCall('SetHudComponentVisible', 'chat', false) end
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
    end
    if not pageReady then return end
    SendNUIMessage({ type = 'config', config = state })
    pushVisibility()
end

local function pushInitialSnapshot()
    if not pageReady or not active then return end
    local hasDirectStats = type(rawget(_G, 'SetNuiStats')) == 'function'
    local hasDirectLoc = type(rawget(_G, 'SetNuiLocation')) == 'function'
    if hasDirectStats or hasDirectLoc then
        setNuiFeeds(true)
    end
    if not hasDirectStats then
        local ok, stats = safeCall('GetPlayerStats')
        if ok and type(stats) == 'table' then
            SendNUIMessage({ type = 'day8:stats', stats = stats })
        end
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

-- Register pause-menu settings page when server allows player overrides.
if cfg.allowPlayerOverrides and type(rawget(_G, 'RegisterClientSettings')) == 'function' then
    local presetOptions = { { value = 'server', label = 'Server default (' .. cfg.palette.label .. ')' } }
    local names = D8CustomHud.GetPresetNames()
    for i = 1, #names do
        local p = D8CustomHud.GetPreset(names[i])
        presetOptions[#presetOptions + 1] = { value = p.id, label = p.label }
    end

    safeCall('RegisterClientSettings', {
        title = 'Custom HUD v1',
        description = 'Personalise HUD v1 (Tactical Ring) colours, layout, scale and visible widgets.',
        categories = {
            {
                id = 'appearance',
                label = 'Appearance',
                items = {
                    { key = 'theme', type = 'selector', label = 'Colour preset', default = 'server', options = presetOptions, scope = 'global' },
                    { key = 'vitalsStyle', type = 'selector', label = 'Vitals layout', default = cfg.vitalsStyle, options = {
                        { value = 'ring', label = 'Circular ring' },
                        { value = 'bars', label = 'Horizontal bars' },
                    }, scope = 'global' },
                    { key = 'foodWaterStyle', type = 'selector', label = 'Food & water (ring mode)', default = cfg.foodWaterStyle, options = {
                        { value = 'compact', label = 'Compact numbers' },
                        { value = 'bars', label = 'Side bars' },
                    }, scope = 'global' },
                    { key = 'scale', type = 'slider', label = 'HUD scale', min = 0.75, max = 1.40, step = 0.05, unit = 'x', default = cfg.scale, scope = 'global' },
                    { key = 'opacity', type = 'slider', label = 'Panel opacity', min = 0.40, max = 1.00, step = 0.05, default = cfg.opacity, scope = 'global' },
                    { key = 'animations', type = 'switch', label = 'Smooth HUD animations', default = cfg.animations, scope = 'global' },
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
                    { key = 'speedUnit', type = 'selector', label = 'Vehicle speed unit', default = cfg.speedUnit, options = {
                        { value = 'kmh', label = 'km/h' },
                        { value = 'mph', label = 'mph' },
                    }, scope = 'global' },
                },
            },
            {
                id = 'widgets',
                label = 'Widgets',
                items = {
                    { key = 'showToolbelt', type = 'switch', label = 'Custom 10-slot toolbelt', default = cfg.widgets.Toolbelt, scope = 'global' },
                    { key = 'showCompass', type = 'switch', label = 'Compass & day/time', default = cfg.widgets.Compass, scope = 'global' },
                    { key = 'showLocation', type = 'switch', label = 'Biome & POI badge', default = cfg.widgets.Location, scope = 'global' },
                    { key = 'showActiveWeapon', type = 'switch', label = 'Active weapon & ammo', default = cfg.widgets.ActiveWeapon, scope = 'global' },
                    { key = 'showVehicleHud', type = 'switch', label = 'Vehicle speedometer', default = cfg.widgets.VehicleHud, scope = 'global' },
                    { key = 'showTargetBar', type = 'switch', label = 'Combat target banner', default = cfg.widgets.TargetBar, scope = 'global' },
                    { key = 'showXpBar', type = 'switch', label = 'XP progress bar', default = cfg.widgets.XpBar, scope = 'global' },
                    { key = 'showBuffs', type = 'switch', label = 'Active buffs', default = cfg.widgets.Buffs, scope = 'global' },
                    { key = 'showHitmarker', type = 'switch', label = 'Hitmarker & damage pop', default = cfg.widgets.Hitmarker, scope = 'global' },
                    { key = 'showPickupFeed', type = 'switch', label = 'Loot pickup feed', default = cfg.widgets.PickupFeed, scope = 'global' },
                    { key = 'showStageBadges', type = 'switch', label = 'Loot stage & kills', default = cfg.widgets.StageBadges, scope = 'global' },
                    { key = 'showCoords', type = 'switch', label = 'World coordinates', default = cfg.widgets.Coords, scope = 'global' },
                },
            },
        },
    })
end

-- Event handlers (only active while mode == 'hud').
AddEventHandler('clientSettingChanged', function()
    if cfg.allowPlayerOverrides then
        pushConfig()
    end
end)

-- Fallback events for Day8Core versions before SetNuiStats / SetNuiLocation.
if type(rawget(_G, 'SetNuiStats')) ~= 'function' then
    AddEventHandler('playerStatsChanged', function(stats)
        if active and pageReady and type(stats) == 'table' then
            SendNUIMessage({ type = 'day8:stats', stats = stats })
        end
    end)
end

if type(rawget(_G, 'SetNuiLocation')) ~= 'function' then
    AddEventHandler('playerLocationChanged', function(loc)
        if active and pageReady and type(loc) == 'table' then
            SendNUIMessage({ type = 'day8:location', location = loc })
        end
    end)
end

if cfg.widgets.ActiveWeapon then
    AddEventHandler('activeItemChanged', function(item)
        if active and pageReady then
            SendNUIMessage({ type = 'activeItem', item = item or false })
        end
    end)
end

if cfg.widgets.Toolbelt then
    AddEventHandler('toolbeltChanged', function(tb)
        if active and pageReady and type(tb) == 'table' then
            SendNUIMessage({ type = 'toolbelt', toolbelt = tb })
        end
    end)
end

if cfg.widgets.Buffs then
    local function buffSignature(list)
        local parts = {}
        for i = 1, #list do
            local b = list[i]
            local sec = tonumber(b.secondsLeft)
            local bucket = sec and math.floor(sec / 2) or -1
            parts[i] = tostring(b.name or '') .. ':' .. tostring(bucket)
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
            })
        end
    end)
end

if cfg.widgets.ActionTimer then
    AddEventHandler('actionTimerChanged', function(timer)
        if active and pageReady then
            SendNUIMessage({ type = 'actionTimer', timer = timer or false })
        end
    end)
end

if cfg.widgets.InteractionPrompt then
    AddEventHandler('interactionShown', function(id, text, holdMs)
        if active and pageReady then
            SendNUIMessage({ type = 'interactionShown', id = id, text = text, holdMs = tonumber(holdMs) or 0, holding = false })
        end
    end)
    AddEventHandler('interactionHidden', function(id)
        if active and pageReady then SendNUIMessage({ type = 'interactionHidden', id = id }) end
    end)
    AddEventHandler('interactionHold', function(id, holding)
        if active and pageReady then SendNUIMessage({ type = 'interactionHold', id = id, holding = holding == true }) end
    end)
end

if cfg.widgets.Notifications then
    AddEventHandler('notifyReceived', function(text, options)
        if active and pageReady then
            local opts = type(options) == 'table' and options or {}
            SendNUIMessage({ type = 'notify', text = tostring(text or ''), title = opts.title, kind = opts.type or 'info', seconds = tonumber(opts.seconds) or 4.5 })
        end
    end)
end

if cfg.widgets.PickupFeed then
    AddEventHandler('itemPickedUp', function(itemName, count, quality)
        if active and pageReady and itemName then
            local label = tostring(itemName)
            local ok, info = safeCall('GetItemInfo', itemName)
            if ok and type(info) == 'table' and type(info.label) == 'string' and info.label ~= '' then label = info.label end
            SendNUIMessage({ type = 'pickup', name = tostring(itemName), label = label, count = tonumber(count) or 1, quality = tonumber(quality) or 0 })
        end
    end)
end

if cfg.widgets.Voice then
    AddEventHandler('voiceStateChanged', function(state)
        if active and pageReady and type(state) == 'table' then SendNUIMessage({ type = 'voiceState', voice = state }) end
    end)
    AddEventHandler('voiceTalking', function(entityId, talking, channel)
        if active and pageReady then
            local ok, myId = safeCall('PlayerPedId')
            if ok and entityId == myId then SendNUIMessage({ type = 'voiceTalking', talking = talking == true, channel = channel }) end
        end
    end)
end

if cfg.widgets.CustomChat then
    AddEventHandler('chatLineReceived', function(line)
        if active and pageReady and not isExternalChatRunning() and type(line) == 'table' then
            SendNUIMessage({ type = 'chatLine', author = line.author, text = tostring(line.text or ''), channel = line.channel or 'global' })
        end
    end)
    RegisterNUICallback('chatSubmit', function(data, cb)
        chatOpen = false
        safeCall('SetNuiFocus', false, false)
        local text = type(data) == 'table' and tostring(data.text or '') or ''
        text = text:gsub('^%s+', ''):gsub('%s+$', '')
        if text ~= '' then safeCall('SendChatLine', text) end
        cb({ ok = true })
    end)
    RegisterNUICallback('chatClose', function(_, cb)
        chatOpen = false
        safeCall('SetNuiFocus', false, false)
        cb({ ok = true })
    end)
    if cfg.chatKey ~= false then
        RegisterCommand('d8_custom_hud_v1_chat', function()
            if not active or not pageReady or chatOpen or isExternalChatRunning() then return end
            if type(rawget(_G, 'IsNuiFocused')) == 'function' and IsNuiFocused() then return end
            if type(rawget(_G, 'IsGameMenuOpen')) == 'function' and IsGameMenuOpen() then return end
            chatOpen = true
            safeCall('SetNuiFocus', true, true)
            SendNUIMessage({ type = 'chatOpen' })
        end, false)
        RegisterKeyMapping('d8_custom_hud_v1_chat', 'Open Custom HUD v1 Chat', 'keyboard', cfg.chatKey)
    end
end

-- Low-overhead background watcher for menu hide & vehicle dashboard (150ms while driving, 500ms idle).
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

-- Server conflict & mode handshake.
RegisterNetEvent('d8-custom-hud-v1:init', function(info)
    if type(info) ~= 'table' then return end
    applyActiveState(info.active == true)
end)

-- NUI handshake.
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
    TriggerServerEvent('d8-custom-hud-v1:hello')
end)

-- Toggle HUD visibility & quick preset switching.
local function toggleHud()
    if not active then return end
    userVisible = not userVisible
    applyVanillaVisibility(userVisible)
    pushVisibility()
end

if cfg.toggleKey ~= false then
    RegisterCommand('d8_custom_hud_v1_toggle', function()
        if type(rawget(_G, 'IsNuiFocused')) == 'function' and IsNuiFocused() then return end
        toggleHud()
    end, false)
    RegisterKeyMapping('d8_custom_hud_v1_toggle', 'Toggle Custom HUD v1', 'keyboard', (Config and Config.ToggleKey) or 'F6')
end

if cfg.toggleCommand ~= false then
    RegisterCommand(cfg.toggleCommand, function(_, args)
        local sub = type(args) == 'table' and args[1] or nil
        if not sub or sub == '' then
            toggleHud()
            return
        end
        if not cfg.allowPlayerOverrides then
            safeCall('Notify', 'HUD theme is locked by the server config.')
            return
        end
        local lower = tostring(sub):lower()
        if lower == 'reset' or lower == 'server' then
            safeCall('SetClientSetting', 'theme', 'server')
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD reset to server theme (' .. cfg.palette.label .. ').')
            return
        end
        local preset = D8CustomHud.NormalizePresetName(lower)
        if preset then
            safeCall('SetClientSetting', 'theme', preset)
            safeCall('SetClientSetting', 'accentColor', '')
            pushConfig()
            safeCall('Notify', 'HUD theme set to ' .. D8CustomHud.GetPreset(preset).label .. '.')
            return
        end
        local r, g, b = D8CustomHud.ParseColor(sub)
        if r then
            local hex = D8CustomHud.ToHex(r, g, b)
            safeCall('SetClientSetting', 'accentColor', hex)
            pushConfig()
            safeCall('Notify', 'HUD accent colour set to ' .. hex .. '.')
            return
        end
        safeCall('Notify', 'Presets: amber, steel, blood_red, verdigris, ice_blue, violet, reset, or #RRGGBB.')
    end, false)
end

-- Coordinate cleanly with d8-map: hide the HUD while the full-screen world map is open.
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

-- Restore vanilla HUD and stop NUI feeds cleanly when this resource stops.
AddEventHandler('onClientResourceStop', function(name)
    if name == 'd8-map' and mapOpen then
        mapOpen = false
        pushVisibility()
    end
    if spotlightBy ~= nil and name == spotlightBy then
        spotlightBy = nil
        if pageReady then SendNUIMessage({ type = 'spotlight', opts = false }) end
    end
    if name ~= GetCurrentResourceName() then return end
    if chatOpen then safeCall('SetNuiFocus', false, false) end
    setNuiFeeds(false)
    applyVanillaVisibility(false)
end)

-- Client exports for integrations and showcase films (d8-tour).
exports('SetHudVisible', function(visible)
    userVisible = visible == true
    if active then
        applyVanillaVisibility(userVisible)
        pushVisibility()
    end
end)

exports('GetActiveTheme', function()
    return buildEffectiveState().palette
end)

exports('SetSpotlight', function(opts)
    if type(opts) ~= 'table' then opts = nil end
    spotlightBy = opts and opts.by or nil
    if pageReady then
        SendNUIMessage({ type = 'spotlight', opts = opts or false })
    end
end)

-- Initial activation (also confirmed by server handshake once NUI is ready).
if active then
    applyVanillaVisibility(true)
end
