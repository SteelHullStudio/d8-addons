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
local activeAnim = nil         -- its clip on this player: in an emote for two the other one has a clip of their own
local activeStartPos = nil
local activeLastPos = nil
local activeLastSampleAt = nil
local activeEndsAt = nil
local cameraSwitched = false   -- this resource put the player in third person
local putAwaySlot = nil         -- toolbelt slot this resource left for an empty one
local emptySlot = nil
local keysReleased = false      -- the attack and jump keys were up since the emote began
local synced = false
local down = false   -- lying downed: the server refuses every emote, so none is shown

local function cfg(key, default)
    local v = Config and Config[key]
    if v == nil then return default end
    return v
end

local function notifyLocal(text, ok, seconds)
    -- one message: Day8's own notification, or this page's toast on a version without it
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' and pcall(fn, text, { type = ok and 'success' or 'info', seconds = seconds or 4 }) then return end
    SendNUIMessage({ type = 'toast', text = text, ok = ok == true })
end

-- Day8Core 0.7.210 does not raise playerDied on the server for a death without an attacker, so the own health counts too
local function isDead()
    local fn = rawget(_G, 'GetPlayerStats')
    local stats = type(fn) == 'function' and fn() or nil
    return type(stats) == 'table' and type(stats.health) == 'number' and stats.health <= 0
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

-- In first person the player does not see their own emote and a prop hangs in front of the camera, so those emotes
-- play in third person. The server's camera setting still wins.
local function showInThirdPerson(emote)
    local mode = cfg('ThirdPerson', 'auto')
    if mode == false or (mode == 'auto' and emote.upperBody and not emote.prop) then return end
    if type(rawget(_G, 'SetCameraView')) ~= 'function' or GetCameraView() ~= 'first' then return end
    if SetCameraView('third') then cameraSwitched = true end
end

-- Back to first person a moment after the emote. The game leaves the (unseen) body as it is when the view changes; with
-- an arm or the head in front of the camera GetAimTarget would find only the player's own body, and the look-at keys of
-- every resource stop working. The server straightens the body first (anims/stand.json).
local function restoreCamera(now)
    if not cameraSwitched then return end
    local function back()
        if activeEmote or not cameraSwitched then return end
        cameraSwitched = false
        if GetCameraView() == 'third' then SetCameraView('first') end
    end
    if now then activeEmote = nil back() else SetTimeout(250, back) end
end

-- A held torch or weapon would share the hand with a prop, or stick through a push-up: go to an empty toolbelt slot
-- for as long as the emote plays. With a full toolbelt the item stays in hand.
local function putItemAway(emote)
    if putAwaySlot or not cfg('PutItemAway', true) or (emote.upperBody and not emote.prop) then return end
    local get, pick = rawget(_G, 'GetToolbelt'), rawget(_G, 'SelectToolbeltSlot')
    local belt = type(get) == 'function' and type(pick) == 'function' and get() or nil
    if type(belt) ~= 'table' or type(belt.slots) ~= 'table' or not belt.selected then return end
    local held = belt.slots[tostring(belt.selected)]
    if not held or not held.name then return end
    for i = 1, tonumber(belt.size) or 10 do
        local s = belt.slots[tostring(i)]
        if not s or not s.name then
            if pick(i) then putAwaySlot, emptySlot = belt.selected, i end
            return
        end
    end
end

local function takeItemBack()
    local slot, empty = putAwaySlot, emptySlot
    putAwaySlot, emptySlot = nil, nil
    if not slot then return end
    -- the player chose another slot meanwhile: leave that choice alone
    local belt = GetToolbelt()
    if belt and belt.selected == empty then SelectToolbeltSlot(slot) end
end

-- The drunk emotes also blur the screen of the player doing them; an effect the game started itself (beer) is left alone.
local screenEffect = nil
local function setScreen(emote)
    local want = emote and emote.screen and cfg('ScreenEffects', true) and emote.screen or nil
    if screenEffect and (not want or want.effect ~= screenEffect) then
        pcall(StopScreenEffect, screenEffect, 1.5)
        screenEffect = nil
    end
    if want and type(rawget(_G, 'PlayScreenEffect')) == 'function' then
        local ok, done = pcall(PlayScreenEffect, want.effect, want.strength, 0, 1.5)
        if ok and done then screenEffect = want.effect end
    end
end

local function clearActive()
    restoreCamera()
    setScreen(nil)
    takeItemBack()
    activeEmote, activeAnim = nil, nil
    activeStartPos = nil
    activeLastPos = nil
    activeLastSampleAt = nil
    activeEndsAt = nil
end

local function clipOf(emote) return RES_NAME .. ':' .. emote.anim end

-- ends the clip in this game at once; the server does it for everyone
local function stopClip(anim)
    if type(anim) == 'string' and type(rawget(_G, 'StopAnimation')) == 'function' then pcall(StopAnimation, PlayerPedId(), RES_NAME .. ':' .. anim) end
end

-- The emote starts at once in the player's own game when it has the clip (Day8Core plays it for everyone through the
-- server); the server leaves it running when it agrees and stops it when it does not. Without the clip, as with an
-- emote played for the first time, it starts with the server's answer, which brings the clip.
local function showEmote(emote)
    local loaded = rawget(_G, 'HasAnimationLoaded')
    if down or type(loaded) ~= 'function' or type(emote.anim) ~= 'string' or not loaded(clipOf(emote)) then return end
    -- where the server refuses every emote, none flashes up first
    local vehicle, prone = rawget(_G, 'GetPlayerVehicle'), rawget(_G, 'IsProne')
    if type(vehicle) == 'function' and not cfg('AllowInVehicle', false) and vehicle() then return end
    if type(prone) == 'function' and prone() then return end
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
    local wasActive, anim = activeEmote ~= nil, activeAnim
    clearActive()
    if wasActive then
        stopClip(anim)
        TriggerServerEvent('d8-emotes:stop')
        sendActiveUpdate()
    end
    return wasActive
end

-- An emote together: the question of another player, open until askedUntil
local askedUntil = nil
function AnswerAsk(yes)
    if not askedUntil or GetGameTimer() > askedUntil then
        askedUntil = nil
        return false
    end
    askedUntil = nil
    TriggerServerEvent('d8-emotes:answer', yes == true)
    return true
end

RegisterNetEvent('d8-emotes:asked', function(who, label, seconds)
    if type(who) ~= 'string' or type(label) ~= 'string' then askedUntil = nil return end
    seconds = tonumber(seconds) or 12
    askedUntil = GetGameTimer() + seconds * 1000
    local text = ('%s: %s? [%s] yes, [%s] no (or /e yes, /e no)'):format(who, label, cfg('AcceptKey', 'L'), cfg('CancelKey', 'X'))
    notifyLocal(text, true, seconds)
end)

RegisterNetEvent('d8-emotes:tell', function(text, ok)
    if type(text) == 'string' then notifyLocal(text, ok == true) end
end)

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
    if key == 'yes' or key == 'no' then return AnswerAsk(key == 'yes') end

    local emote = byName[key]
    if not emote then
        notifyLocal('Unknown emote: ' .. key, false)
        return false
    end

    if type(rawget(_G, 'PlayAnimation')) ~= 'function' then
        notifyLocal('Emotes need Day8Core 0.7.194 or newer', false)
        return false
    end

    if isDead() then return false end

    -- together with another player: the server asks them first, and 'd8-emotes:state' comes when it begins
    if emote.partner then
        TriggerServerEvent('d8-emotes:play', emote.name)
        return true
    end

    activeEmote, activeAnim = emote, emote.anim
    local pos = copyPos(GetEntityCoords(PlayerPedId()))
    activeStartPos = pos
    activeLastPos = pos
    activeLastSampleAt = GetGameTimer()
    keysReleased = false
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
        if activeEmote.upperBody then
            -- walking up a hill or stairs is no jump: only a real fall counts here (the jump key is checked apart)
            local dtSec = activeLastSampleAt and (nowMs - activeLastSampleAt) / 1000.0 or 0
            if activeLastPos and dtSec >= 0.05 and (activeLastPos.y - (pos.y or 0)) / dtSec > 7 then return true end
        else
            local dy = math.abs((pos.y or 0) - activeStartPos.y)
            local maxJump = tonumber(cfg('JumpCancelHeight', 0.35)) or 0.35
            if dy > maxJump then return true end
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
    if not AnswerAsk(false) then StopEmote() end
end, false)

RegisterCommand('d8_emotes_accept', function()
    AnswerAsk(true)
end, false)

local bindFn = rawget(_G, 'RegisterKeyMapping')
if type(bindFn) == 'function' then
    bindFn('d8_emotes_menu', 'Open Emote Menu', 'keyboard', cfg('MenuKey', 'F2'))
    bindFn('d8_emotes_cancel', 'Cancel Emote', 'keyboard', cfg('CancelKey', 'X'))
    bindFn('d8_emotes_accept', 'Accept an Emote Together', 'keyboard', cfg('AcceptKey', 'L'))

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

-- A sound of an emote, at the player who does it (this player or one nearby)
RegisterNetEvent('d8-emotes:sound', function(entityId, file)
    if type(entityId) ~= 'number' or type(file) ~= 'string' or not cfg('Sounds', true) then return end
    if type(rawget(_G, 'CreateAudioStream')) ~= 'function' then return end
    local ok, made, err = pcall(CreateAudioStream, 'emote' .. entityId, {
        url = file,
        entity = entityId,
        volume = math.max(0, math.min(1, tonumber(cfg('SoundVolume', 0.7)) or 0.7)),
        range = tonumber(cfg('SoundRange', 18)) or 18,
        channel = 'ambient',
    })
    if not ok or not made then print('[d8-emotes] sound ' .. file .. ': ' .. tostring(ok and err or made)) end
end)

-- A zombie does an emote (anim), or stops (false). The clip plays in this game only; the server tells every game.
local zombieClips = {}   -- entityId -> clip id
RegisterNetEvent('d8-emotes:zombie', function(entityId, anim, loop)
    if type(entityId) ~= 'number' then return end
    local id = type(anim) == 'string' and RES_NAME .. ':' .. anim or nil
    if id then
        -- a zombie this game has not loaded (too far away) cannot play it
        local ok, played = pcall(PlayAnimation, entityId, id, { loop = loop == true })
        zombieClips[entityId] = ok and played and id or nil
    elseif zombieClips[entityId] then
        pcall(StopAnimation, entityId, zombieClips[entityId])
        zombieClips[entityId] = nil
    end
end)

-- What the server did: name = the emote now playing (also one a server script started, or the one from before when the
-- new one was refused) and its clip, false = none; why = what it refused
RegisterNetEvent('d8-emotes:state', function(name, why, anim)
    if type(name) == 'string' then
        local emote = byName[name]
        if emote and activeEmote ~= emote then
            activeEmote = emote
            local pos = copyPos(GetEntityCoords(PlayerPedId()))
            activeStartPos, activeLastPos, activeLastSampleAt = pos, pos, GetGameTimer()
            keysReleased = false
            activeEndsAt = (not emote.loop and emote.length > 0) and (GetGameTimer() + math.floor(emote.length * 1000)) or nil
        end
        -- only now: the server may have refused it
        if emote then
            activeAnim = type(anim) == 'string' and anim or emote.anim
            showInThirdPerson(emote)
            putItemAway(emote)
            setScreen(emote)
        end
    else
        local clip = activeAnim
        clearActive()
        if why then stopClip(clip) end
    end
    if type(why) == 'string' and why ~= '' then notifyLocal(why, false) end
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

-- Left / right mouse (swing, shoot, aim) and jump end an emote. A key that was already down when the emote began
-- counts only after it was let go.
local function pressedToCancel()
    local attack = IsControlPressed(0, 24) or IsControlPressed(0, 25)
    local jump = IsControlPressed(0, 22)
    if not attack and not jump then
        keysReleased = true
        return false
    end
    if not keysReleased then return false end
    return (attack and cfg('CancelOnAttack', true)) or (jump and cfg('CancelOnJump', true))
end

CreateThread(function()
    local nextCheck = 0
    while true do
        if not activeEmote then
            Wait(150)
        else
            Wait(0)
            local nowMs = GetGameTimer()
            if not activeEmote then
                -- stopped during the wait
            elseif pressedToCancel() then
                StopEmote()
            elseif nowMs >= nextCheck then
                nextCheck = nowMs + 100
                if activeEndsAt and nowMs >= activeEndsAt + 500 then
                    -- the server ends a single emote by itself
                    clearActive()
                    sendActiveUpdate()
                elseif isDead() then
                    StopEmote()
                else
                    local pos = GetEntityCoords(PlayerPedId())
                    if pos and shouldCancelForPosition(pos, nowMs) then StopEmote() end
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
    for entityId, id in pairs(zombieClips) do pcall(StopAnimation, entityId, id) end
    restoreCamera(true) -- no timers after this
end)

-- =============================================================================
-- Client Exports
-- =============================================================================
exports('PlayEmote', PlayEmote)
exports('StopEmote', StopEmote)
exports('GetEmotes', function() return emotes end)
exports('GetActiveEmote', function() return activeEmote end)
