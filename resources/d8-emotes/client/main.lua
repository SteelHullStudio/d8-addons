-- d8-emotes client controller: handles /e and /emotes commands, favourite keybinds,
-- safe PlayAnimation/StopAnimation calls, movement/attack cancel, exports and Minimal Dark UI.

local RES_NAME = GetCurrentResourceName()

local menuOpen = false
local emotes = {}
local byName = {}
local categories = {}
local maxSlots = D8Emotes.MAX_SLOTS
local favourites = D8Emotes.EmptyFavourites(maxSlots)

local activeEmote = nil
local activePropHandle = nil
local activeStartPos = nil
local activeEndsAt = nil
local warnedMissingNatives = false
local synced = false

local function cfg(key, default)
    local v = Config and Config[key]
    if v == nil then return default end
    return v
end

local function notifyLocal(text, ok)
    SendNUIMessage({
        type = 'toast',
        text = text,
        ok = ok == true,
    })
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        pcall(fn, text)
    end
end

local function showMissingNativesOnce()
    if warnedMissingNatives then return end
    warnedMissingNatives = true
    notifyLocal('Emotes need a newer Day8', false)
end

local function cleanupProp()
    if activePropHandle then
        local delFn = rawget(_G, 'DeleteObject')
        if type(delFn) == 'function' then
            pcall(delFn, activePropHandle)
        end
        activePropHandle = nil
    end
end

local function attachEmoteProp(prop)
    cleanupProp()
    if type(prop) ~= 'table' or type(prop.model) ~= 'string' or prop.model == '' then return end

    local createFn = rawget(_G, 'CreateObject')
    local attachFn = rawget(_G, 'AttachObjectToEntity')
    local pedFn = rawget(_G, 'PlayerPedId')
    if type(createFn) ~= 'function' or type(attachFn) ~= 'function' or type(pedFn) ~= 'function' then
        return
    end

    local ped = pedFn()
    if not ped or ped == 0 then return end

    local pos = GetEntityCoords(ped) or vector3(0, 0, 0)
    local ok, handle = pcall(createFn, prop.model, pos, 0, { collision = false, networked = false })
    if not ok or not handle or handle == 0 then return end

    local off = prop.offset or { 0, 0, 0 }
    local rot = prop.rotation or { 0, 0, 0 }
    local okAttach = pcall(attachFn, handle, ped, prop.bone or 'RightHand', {
        offset = vector3(off[1] or 0, off[2] or 0, off[3] or 0),
        rotation = vector3(rot[1] or 0, rot[2] or 0, rot[3] or 0),
    })
    if okAttach then
        activePropHandle = handle
    else
        local delFn = rawget(_G, 'DeleteObject')
        if type(delFn) == 'function' then pcall(delFn, handle) end
    end
end

local function sendActiveUpdate()
    SendNUIMessage({
        type = 'activeUpdated',
        active = activeEmote and activeEmote.name or false,
        label = activeEmote and activeEmote.label or '',
    })
end

function StopEmote()
    local wasActive = activeEmote ~= nil
    cleanupProp()
    activeEmote = nil
    activeStartPos = nil
    activeEndsAt = nil

    local stopFn = rawget(_G, 'StopAnimation')
    if wasActive and type(stopFn) == 'function' then
        local pedFn = rawget(_G, 'PlayerPedId')
        local ped = type(pedFn) == 'function' and pedFn() or 0
        pcall(stopFn, ped, cfg('DefaultBlendOut', 0.2))
    end

    if wasActive then
        TriggerServerEvent('d8-emotes:reportState', nil)
        sendActiveUpdate()
    end
    return wasActive
end

function PlayEmote(name)
    local key = D8Emotes.NormalizeName(name)
    if not key then
        notifyLocal('Usage: /e <name> or /e c', false)
        return false
    end

    if key == 'c' or key == 'cancel' then
        StopEmote()
        return true
    end

    local emote = byName[key]
    if not emote then
        notifyLocal('Unknown emote: ' .. key, false)
        return false
    end

    local playFn = rawget(_G, 'PlayAnimation')
    if type(playFn) ~= 'function' then
        showMissingNativesOnce()
        return false
    end

    if activeEmote then
        StopEmote()
    end

    local pedFn = rawget(_G, 'PlayerPedId')
    local ped = type(pedFn) == 'function' and pedFn() or 0

    local ok = pcall(playFn, ped, emote.file, emote.name, {
        loop = emote.loop,
        upperBody = emote.upperBody,
        length = emote.length,
        blendIn = cfg('DefaultBlendIn', 0.2),
        blendOut = cfg('DefaultBlendOut', 0.2),
    })
    if not ok then
        return false
    end

    activeEmote = emote
    local coordsFn = rawget(_G, 'GetEntityCoords')
    activeStartPos = (type(coordsFn) == 'function' and ped ~= 0) and coordsFn(ped) or nil
    if not emote.loop and emote.length and emote.length > 0 then
        activeEndsAt = GetGameTimer() + math.floor(emote.length * 1000)
    else
        activeEndsAt = nil
    end

    if emote.prop then
        attachEmoteProp(emote.prop)
    end

    TriggerServerEvent('d8-emotes:reportState', emote.name)
    sendActiveUpdate()
    return true
end

local function setMenuOpen(open)
    menuOpen = open == true
    SetNuiFocus(menuOpen, menuOpen)
    local favKeys = cfg('FavouriteKeys', { 'NUMPAD1', 'NUMPAD2', 'NUMPAD3', 'NUMPAD4', 'NUMPAD5', 'NUMPAD6' })
    SendNUIMessage({
        type = 'setOpen',
        open = menuOpen,
        emotes = emotes,
        categories = categories,
        favourites = favourites,
        maxSlots = maxSlots,
        favouriteKeys = favKeys,
        active = activeEmote and activeEmote.name or false,
        nativesAvailable = type(rawget(_G, 'PlayAnimation')) == 'function',
    })
end

-- =============================================================================
-- Commands & Keybinds
-- =============================================================================
local function extractFirstArg(a, b)
    local args = type(b) == 'table' and b or (type(a) == 'table' and a or nil)
    if args and type(args[1]) == 'string' then
        return args[1]
    end
    return nil
end

RegisterCommand('e', function(sourceOrArgs, args)
    local name = extractFirstArg(sourceOrArgs, args)
    if not name or name == '' then
        notifyLocal('Usage: /e <name> or /e c to cancel.', false)
        return
    end
    PlayEmote(name)
end, false)

RegisterCommand('emotes', function()
    if not synced then
        TriggerServerEvent('d8-emotes:requestSync')
    end
    setMenuOpen(not menuOpen)
end, false)

RegisterCommand('d8_emotes_menu', function()
    if not synced then
        TriggerServerEvent('d8-emotes:requestSync')
    end
    setMenuOpen(not menuOpen)
end, false)

RegisterCommand('d8_emotes_cancel', function()
    StopEmote()
end, false)

local bindFn = rawget(_G, 'RegisterKeyMapping')
if type(bindFn) == 'function' then
    bindFn('d8_emotes_menu', 'Open Emote Menu', 'keyboard', cfg('MenuKey', 'F4'))
    bindFn('d8_emotes_cancel', 'Cancel Emote', 'keyboard', cfg('CancelKey', 'X'))

    local favKeys = cfg('FavouriteKeys', { 'NUMPAD1', 'NUMPAD2', 'NUMPAD3', 'NUMPAD4', 'NUMPAD5', 'NUMPAD6' })
    for i = 1, D8Emotes.MAX_SLOTS do
        local cmd = 'd8_emotes_fav_' .. i
        RegisterCommand(cmd, function()
            local name = favourites.slots and favourites.slots[i]
            if type(name) == 'string' and name ~= '' then
                PlayEmote(name)
            end
        end, false)
        local key = favKeys[i]
        if type(key) == 'string' and key ~= '' then
            bindFn(cmd, 'Play Favourite Emote ' .. i, 'keyboard', key)
        end
    end
end

-- =============================================================================
-- Server -> Client Events
-- =============================================================================
RegisterNetEvent('d8-emotes:sync', function(data)
    if type(data) ~= 'table' then return end
    synced = true
    emotes = type(data.emotes) == 'table' and data.emotes or {}
    categories = type(data.categories) == 'table' and data.categories or {}
    maxSlots = math.max(1, math.min(D8Emotes.MAX_SLOTS, tonumber(data.maxSlots) or D8Emotes.MAX_SLOTS))
    favourites = type(data.favourites) == 'table' and data.favourites or D8Emotes.EmptyFavourites(maxSlots)

    byName = {}
    for _, entry in ipairs(emotes) do
        if type(entry) == 'table' and entry.name then
            byName[entry.name] = entry
        end
    end

    if menuOpen then
        setMenuOpen(true)
    end
end)

RegisterNetEvent('d8-emotes:favouritesUpdated', function(favs)
    if type(favs) ~= 'table' then return end
    favourites = favs
    SendNUIMessage({
        type = 'favouritesUpdated',
        favourites = favourites,
    })
end)

RegisterNetEvent('d8-emotes:play', function(name)
    PlayEmote(name)
end)

RegisterNetEvent('d8-emotes:stop', function()
    StopEmote()
end)

-- =============================================================================
-- NUI Callbacks
-- =============================================================================
RegisterNUICallback('close', function(_, cb)
    setMenuOpen(false)
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('play', function(data, cb)
    if type(data) == 'table' and type(data.name) == 'string' then
        PlayEmote(data.name)
    end
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('stop', function(_, cb)
    StopEmote()
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('toggleStar', function(data, cb)
    if type(data) == 'table' and type(data.name) == 'string' then
        TriggerServerEvent('d8-emotes:toggleStar', data.name)
    end
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('setSlot', function(data, cb)
    if type(data) == 'table' and type(data.slot) == 'number' then
        TriggerServerEvent('d8-emotes:setSlot', math.floor(data.slot), data.name or '')
    end
    if cb then cb({ ok = true }) end
end)

-- =============================================================================
-- Movement / Jump / Attack Cancel Loop & Initial Sync
-- =============================================================================
CreateThread(function()
    Wait(500)
    if not synced then
        TriggerServerEvent('d8-emotes:requestSync')
    end
end)

CreateThread(function()
    -- Control ids from Day8 input natives:
    -- 32/33/34/35 = W/S/A/D, 22 = Space (jump), 24/25 = mouse left/right (attack).
    -- TODO: add gamepad stick/trigger cancel once analog control natives are exposed.
    local isPressed = rawget(_G, 'IsControlPressed')
    local isJustPressed = rawget(_G, 'IsControlJustPressed')
    local coordsFn = rawget(_G, 'GetEntityCoords')
    local pedFn = rawget(_G, 'PlayerPedId')

    while true do
        if not activeEmote then
            Wait(250)
        else
            Wait(50)
            local emote = activeEmote
            if emote then
                local cancel = false

                if activeEndsAt and GetGameTimer() >= activeEndsAt then
                    cancel = true
                end

                if not cancel and cfg('CancelOnJump', true) and type(isJustPressed) == 'function' then
                    if isJustPressed(0, 22) or isJustPressed(22) then
                        cancel = true
                    end
                end

                if not cancel and cfg('CancelOnAttack', true) and type(isJustPressed) == 'function' then
                    if isJustPressed(0, 24) or isJustPressed(24) or isJustPressed(0, 25) or isJustPressed(25) then
                        cancel = true
                    end
                end

                local checkWalk = cfg('CancelOnWalk', true) and not (emote.upperBody and cfg('AllowUpperBodyWalk', true))
                if not cancel and checkWalk then
                    if type(isPressed) == 'function' then
                        if isPressed(0, 32) or isPressed(0, 33) or isPressed(0, 34) or isPressed(0, 35)
                            or isPressed(32) or isPressed(33) or isPressed(34) or isPressed(35) then
                            cancel = true
                        end
                    end
                    if not cancel and activeStartPos and type(coordsFn) == 'function' and type(pedFn) == 'function' then
                        local pos = coordsFn(pedFn())
                        if pos then
                            local dx = (pos.x or 0) - (activeStartPos.x or 0)
                            local dz = (pos.z or 0) - (activeStartPos.z or 0)
                            local maxDist = tonumber(cfg('WalkCancelDistance', 0.4)) or 0.4
                            if (dx * dx + dz * dz) > (maxDist * maxDist) then
                                cancel = true
                            end
                        end
                    end
                end

                if cancel then
                    StopEmote()
                end
            end
        end
    end
end)

AddEventHandler('onClientResourceStop', function(name)
    if name ~= RES_NAME then return end
    if menuOpen then
        menuOpen = false
        SetNuiFocus(false, false)
    end
    StopEmote()
end)

-- =============================================================================
-- Client Exports
-- =============================================================================
exports('PlayEmote', PlayEmote)
exports('StopEmote', StopEmote)
exports('GetEmotes', function() return emotes end)
exports('GetActiveEmote', function() return activeEmote end)
