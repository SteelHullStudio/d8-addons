-- d8-emotes client: /e and /emotes commands, favourite keybinds, the emote menu, and cancelling an emote when the
-- player walks, jumps or uses an item. The server plays the emotes (so everyone sees them).

local RES_NAME = GetCurrentResourceName()

local menuOpen = false
local emotes = {}
local byName = {}
local categories = {}
local maxSlots = D8Emotes.MAX_SLOTS
local favourites = D8Emotes.EmptyFavourites(maxSlots)

local activeEmote = nil
local activeStartPos = nil
local activeLastPos = nil
local activeLastSampleAt = nil
local activeEndsAt = nil
local synced = false
local down = false   -- lying downed: the server refuses every emote, so none is shown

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

local function copyPos(pos)
    if type(pos) ~= 'table' and type(pos) ~= 'userdata' then return nil end
    return { x = tonumber(pos.x) or 0, y = tonumber(pos.y) or 0, z = tonumber(pos.z) or 0 }
end

local function sendActiveUpdate()
    SendNUIMessage({
        type = 'activeUpdated',
        active = activeEmote and activeEmote.name or false,
        label = activeEmote and activeEmote.label or '',
    })
end

local function clearActive()
    activeEmote = nil
    activeStartPos = nil
    activeLastPos = nil
    activeLastSampleAt = nil
    activeEndsAt = nil
end

local function clipOf(emote) return RES_NAME .. ':' .. emote.anim end

-- The emote starts at once in the player's own game when it has the clip (Day8Core plays it for everyone through the
-- server); the server leaves it running when it agrees and stops it when it does not. Without the clip, as with an
-- emote played for the first time, it starts with the server's answer, which brings the clip.
local function showEmote(emote)
    local loaded = rawget(_G, 'HasAnimationLoaded')
    if down or type(loaded) ~= 'function' or type(emote.anim) ~= 'string' or not loaded(clipOf(emote)) then return end
    pcall(PlayAnimation, PlayerPedId(), clipOf(emote), D8Emotes.PlayOptions(emote))
end

-- The favourites are the emotes behind a key: their clips are fetched beforehand.
local function fetchFavourites()
    local request = rawget(_G, 'RequestAnimation')
    if type(request) ~= 'function' or type(favourites.slots) ~= 'table' then return end
    for i = 1, D8Emotes.MAX_SLOTS do
        local emote = byName[favourites.slots[i] or '']
        if emote and type(emote.anim) == 'string' then pcall(request, clipOf(emote)) end
    end
end

-- The server plays the emote on this player for everyone (Day8Core PlayAnimation) and puts the prop in hand.
function StopEmote()
    local was = activeEmote
    local wasActive = was ~= nil
    clearActive()
    if wasActive then
        if type(was.anim) == 'string' and type(rawget(_G, 'StopAnimation')) == 'function' then pcall(StopAnimation, PlayerPedId(), clipOf(was)) end
        TriggerServerEvent('d8-emotes:stop')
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

    if type(rawget(_G, 'PlayAnimation')) ~= 'function' then
        notifyLocal('Emotes need Day8Core 0.7.194 or newer', false)
        return false
    end

    activeEmote = emote
    local pos = copyPos(GetEntityCoords(PlayerPedId()))
    activeStartPos = pos
    activeLastPos = pos
    activeLastSampleAt = GetGameTimer()
    if not emote.loop and emote.length and emote.length > 0 then
        activeEndsAt = activeLastSampleAt + math.floor(emote.length * 1000)
    else
        activeEndsAt = nil
    end

    showEmote(emote)   -- before the event: the server then finds it playing
    TriggerServerEvent('d8-emotes:play', emote.name)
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
    down = data.down == true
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
    fetchFavourites()

    if menuOpen then
        setMenuOpen(true)
    end
end)

RegisterNetEvent('d8-emotes:down', function(on) down = on == true end)

RegisterNetEvent('d8-emotes:favouritesUpdated', function(favs)
    if type(favs) ~= 'table' then return end
    favourites = favs
    fetchFavourites()
    SendNUIMessage({
        type = 'favouritesUpdated',
        favourites = favourites,
    })
end)

-- What the server did: name = the emote now playing (also one a server script started), false = none
RegisterNetEvent('d8-emotes:state', function(name, why)
    if type(name) == 'string' then
        local emote = byName[name]
        if emote and activeEmote ~= emote then
            activeEmote = emote
            local pos = copyPos(GetEntityCoords(PlayerPedId()))
            activeStartPos, activeLastPos, activeLastSampleAt = pos, pos, GetGameTimer()
            activeEndsAt = (not emote.loop and emote.length > 0) and (GetGameTimer() + math.floor(emote.length * 1000)) or nil
        end
    else
        local was = activeEmote
        clearActive()
        if was and type(was.anim) == 'string' and why then pcall(StopAnimation, PlayerPedId(), clipOf(was)) end
        if type(why) == 'string' and why ~= '' then notifyLocal(why, false) end
    end
    sendActiveUpdate()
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
    while true do
        if not activeEmote then
            Wait(250)
        else
            Wait(100)
            local nowMs = GetGameTimer()
            if activeEmote then
                if activeEndsAt and nowMs >= activeEndsAt + 500 then
                    -- the server ends a single emote by itself
                    clearActive()
                    sendActiveUpdate()
                else
                    local pos = GetEntityCoords(PlayerPedId())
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
