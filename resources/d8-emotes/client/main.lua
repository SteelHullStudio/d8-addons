-- d8-emotes client controller: handles /e and /emotes commands, favourite keybinds,
-- safe PlayAnimation/StopAnimation calls, position/event cancel, exports and Minimal Dark UI.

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
local activeLastPos = nil
local activeLastSampleAt = nil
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
        pcall(fn, text, { type = ok and 'success' or 'info', seconds = 4 })
    end
end

local function showMissingNativesOnce()
    if warnedMissingNatives then return end
    warnedMissingNatives = true
    notifyLocal('Emotes need a newer Day8', false)
end

local function copyPos(pos)
    if type(pos) ~= 'table' and type(pos) ~= 'userdata' then return nil end
    return { x = tonumber(pos.x) or 0, y = tonumber(pos.y) or 0, z = tonumber(pos.z) or 0 }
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
    local coordsFn = rawget(_G, 'GetEntityCoords')
    if type(createFn) ~= 'function' or type(attachFn) ~= 'function' or type(pedFn) ~= 'function' then
        return
    end

    local ped = pedFn()
    if not ped or ped == 0 then return end

    local pos = (type(coordsFn) == 'function' and coordsFn(ped)) or vector3(0, 0, 0)
    local ok, handle = pcall(createFn, prop.model, pos, 0, { collision = false, networked = false })
    if not ok or not handle or handle == 0 then return end

    local off = prop.offset or { 0, 0, 0 }
    local rot = prop.rotation or { 0, 0, 0 }
    local okAttach = pcall(
        attachFn,
        handle,
        ped,
        prop.bone or 'RightHand',
        vector3(off[1] or 0, off[2] or 0, off[3] or 0),
        { x = rot[1] or 0, y = rot[2] or 0, z = rot[3] or 0 }
    )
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
    activeLastPos = nil
    activeLastSampleAt = nil
    activeEndsAt = nil

    local stopFn = rawget(_G, 'StopAnimation')
    if wasActive and type(stopFn) == 'function' then
        local pedFn = rawget(_G, 'PlayerPedId')
        local ped = type(pedFn) == 'function' and pedFn() or 0
        pcall(stopFn, ped)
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
    local animId = RES_NAME .. ':' .. emote.file .. '#' .. emote.name

    local ok = pcall(playFn, ped, animId, {
        loop = emote.loop,
        upperBody = emote.upperBody,
        blendIn = cfg('DefaultBlendIn', 0.2),
        blendOut = cfg('DefaultBlendOut', 0.2),
        duration = (not emote.loop and emote.length and emote.length > 0) and emote.length or nil,
    })
    if not ok then
        return false
    end

    activeEmote = emote
    local coordsFn = rawget(_G, 'GetEntityCoords')
    local pos = (type(coordsFn) == 'function' and ped ~= 0) and copyPos(coordsFn(ped)) or nil
    activeStartPos = pos
    activeLastPos = pos
    activeLastSampleAt = GetGameTimer()
    if not emote.loop and emote.length and emote.length > 0 then
        activeEndsAt = activeLastSampleAt + math.floor(emote.length * 1000)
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

local function shouldCancelForPosition(pos, nowMs)
    if not activeEmote or not pos then return false end

    if not activeStartPos then
        activeStartPos = copyPos(pos)
        activeLastPos = activeStartPos
        activeLastSampleAt = nowMs
        return false
    end

    if cfg('CancelOnJump', true) then
        local dy = math.abs((pos.y or 0) - activeStartPos.y)
        local maxJump = tonumber(cfg('JumpCancelHeight', 0.35)) or 0.35
        if dy > maxJump then
            return true
        end
    end

    local checkWalk = cfg('CancelOnWalk', true) and not (activeEmote.upperBody and cfg('AllowUpperBodyWalk', true))
    if checkWalk then
        local dx = (pos.x or 0) - activeStartPos.x
        local dz = (pos.z or 0) - activeStartPos.z
        local maxDist = tonumber(cfg('WalkCancelDistance', 0.4)) or 0.4
        if (dx * dx + dz * dz) > (maxDist * maxDist) then
            return true
        end

        if activeLastPos and activeLastSampleAt then
            local dtSec = (nowMs - activeLastSampleAt) / 1000.0
            if dtSec >= 0.05 then
                local sdx = (pos.x or 0) - activeLastPos.x
                local sdz = (pos.z or 0) - activeLastPos.z
                local speed = math.sqrt(sdx * sdx + sdz * sdz) / dtSec
                local maxSpeed = tonumber(cfg('WalkCancelSpeed', 0.8)) or 0.8
                if speed > maxSpeed then
                    return true
                end
            end
        end
    end

    activeLastPos = copyPos(pos)
    activeLastSampleAt = nowMs
    return false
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
    bindFn('d8_emotes_menu', 'Open Emote Menu', 'keyboard', cfg('MenuKey', 'F2'))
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
-- Movement / Jump / Item-Use Cancel & Initial Sync
-- =============================================================================
-- Day8 client events for movement and item use.
-- TODO: cancel on bare-hand/weapon melee swing or gun fire once Day8 exposes a client playerAttacked event.
AddEventHandler('playerLocationChanged', function(loc)
    if not activeEmote or type(loc) ~= 'table' or type(loc.pos) ~= 'table' then return end
    if shouldCancelForPosition(loc.pos, GetGameTimer()) then
        StopEmote()
    end
end)

AddEventHandler('itemUsed', function()
    if activeEmote and cfg('CancelOnAttack', true) then
        StopEmote()
    end
end)

CreateThread(function()
    Wait(500)
    if not synced then
        TriggerServerEvent('d8-emotes:requestSync')
    end
end)

CreateThread(function()
    local coordsFn = rawget(_G, 'GetEntityCoords')
    local pedFn = rawget(_G, 'PlayerPedId')

    while true do
        if not activeEmote then
            Wait(250)
        else
            Wait(100)
            local nowMs = GetGameTimer()
            if activeEmote then
                if activeEndsAt and nowMs >= activeEndsAt then
                    StopEmote()
                elseif type(coordsFn) == 'function' and type(pedFn) == 'function' then
                    local ped = pedFn()
                    local pos = ped and ped ~= 0 and coordsFn(ped) or nil
                    if pos and shouldCancelForPosition(pos, nowMs) then
                        StopEmote()
                    end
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
