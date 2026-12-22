-- d8-emotes server: loads the emote list, keeps each player's favourites (SetPlayerData), plays an emote's Day8 clip
-- on the player for everyone (PlayAnimation) with its prop in hand, and exposes PlayEmote / StopEmote.

local RES_NAME = GetCurrentResourceName()

local catalog = {}       -- ordered array of normalized emote entries
local byName = {}        -- lowercase name -> emote entry
local categories = {}    -- sorted unique category names
local activeByPlayer = {} -- source -> emote name
local deadPlayers = {}    -- source -> true from dying until back in the world
local downedPlayers = {}  -- source -> true while the emote of a player who goes down is ended
local favCache = {}      -- source -> { slots = { [1..6] = name|false }, starred = { [name] = true } }

local function cfg(key, default)
    local v = Config and Config[key]
    if v == nil then return default end
    return v
end

local function maxSlots()
    return math.max(1, math.min(D8Emotes.MAX_SLOTS, tonumber(cfg('MaxFavouriteSlots', 6)) or 6))
end

local function loadEmoteCatalog()
    catalog = {}
    byName = {}
    categories = {}

    local files = cfg('EmoteFiles', { 'data/emotes.json' })
    if type(files) ~= 'table' then files = { 'data/emotes.json' } end

    local catSet = {}
    for _, relPath in ipairs(files) do
        if type(relPath) == 'string' and relPath ~= '' then
            local raw = LoadResourceFile(RES_NAME, relPath)
            if not raw or raw == '' then
                print('[d8-emotes] Warning: emote file not found or empty: ' .. relPath)
            else
                local ok, decoded = pcall(json.decode, raw)
                if not ok or type(decoded) ~= 'table' then
                    print('[d8-emotes] Warning: invalid JSON in ' .. relPath)
                else
                    local list = decoded.emotes or decoded
                    if type(list) == 'table' then
                        for _, item in ipairs(list) do
                            local entry = D8Emotes.NormalizeEntry(item)
                            if entry then
                                if byName[entry.name] then
                                    -- Later files override earlier entries with the same name.
                                    for i = 1, #catalog do
                                        if catalog[i].name == entry.name then
                                            catalog[i] = entry
                                            break
                                        end
                                    end
                                else
                                    catalog[#catalog + 1] = entry
                                end
                                byName[entry.name] = entry
                                catSet[entry.category] = true
                            end
                        end
                    end
                end
            end
        end
    end

    table.sort(catalog, function(a, b)
        if a.category ~= b.category then
            return a.category < b.category
        end
        return a.label < b.label
    end)

    for cat in pairs(catSet) do
        categories[#categories + 1] = cat
    end
    table.sort(categories)

    print(('[d8-emotes] Loaded %d emote(s) across %d category(s).'):format(#catalog, #categories))
end

local function sanitizeFavourites(raw)
    local out = D8Emotes.EmptyFavourites(maxSlots())
    if type(raw) ~= 'table' then return out end

    if type(raw.slots) == 'table' then
        for i = 1, #out.slots do
            local n = D8Emotes.NormalizeName(raw.slots[i])
            if n and byName[n] then
                out.slots[i] = n
            end
        end
    end

    if type(raw.starred) == 'table' then
        for k, v in pairs(raw.starred) do
            if v == true then
                local n = D8Emotes.NormalizeName(k)
                if n and byName[n] then
                    out.starred[n] = true
                end
            end
        end
    end

    return out
end

local function loadPlayerFavourites(source)
    if favCache[source] then return favCache[source] end
    local saved = nil
    local getFn = rawget(_G, 'GetPlayerData')
    if type(getFn) == 'function' then
        local ok, data = pcall(getFn, source, 'favourites')
        if ok then saved = data end
    end
    local favs = sanitizeFavourites(saved)
    favCache[source] = favs
    return favs
end

local function savePlayerFavourites(source, favs)
    favCache[source] = favs
    local setFn = rawget(_G, 'SetPlayerData')
    if type(setFn) == 'function' then
        pcall(setFn, source, 'favourites', favs)
    end
end

local function syncClient(source)
    if not source then return end
    local favs = loadPlayerFavourites(source)
    TriggerClientEvent('d8-emotes:sync', source, {
        emotes = catalog,
        categories = categories,
        favourites = favs,
        maxSlots = maxSlots(),
        active = activeByPlayer[source] or false,
    })
end

-- =============================================================================
-- Net Events (all net-guarded, source captured on line 1)
-- =============================================================================
RegisterNetEvent('d8-emotes:requestSync', {
    rate = 2,
    burst = 4,
    maxBytes = 64,
}, function()
    local source = source
    syncClient(source)
end)

RegisterNetEvent('d8-emotes:toggleStar', {
    rate = 8,
    burst = 16,
    maxBytes = 128,
    args = { 'string' },
}, function(name)
    local source = source
    local key = D8Emotes.NormalizeName(name)
    if not key or not byName[key] then return end

    local favs = loadPlayerFavourites(source)
    if favs.starred[key] then
        favs.starred[key] = nil
    else
        favs.starred[key] = true
    end
    savePlayerFavourites(source, favs)
    TriggerClientEvent('d8-emotes:favouritesUpdated', source, favs)
end)

RegisterNetEvent('d8-emotes:setSlot', {
    rate = 8,
    burst = 16,
    maxBytes = 128,
    args = { 'integer', 'string?' },
}, function(slot, name)
    local source = source
    local limit = maxSlots()
    if slot < 1 or slot > limit then return end

    local favs = loadPlayerFavourites(source)
    if name == nil or name == '' then
        favs.slots[slot] = false
    else
        local key = D8Emotes.NormalizeName(name)
        if not key or not byName[key] then return end
        -- Keep each emote bound to at most one quick-slot.
        for i = 1, limit do
            if favs.slots[i] == key then
                favs.slots[i] = false
            end
        end
        favs.slots[slot] = key
        favs.starred[key] = true
    end
    savePlayerFavourites(source, favs)
    TriggerClientEvent('d8-emotes:favouritesUpdated', source, favs)
end)

-- =============================================================================
-- Playing: the clip on the player's body for everyone (Day8Core PlayAnimation), the prop in their hand
-- =============================================================================
local propByPlayer = {}   -- source -> object handle
local playSerial = {}     -- source -> number (a newer emote wins over an older one's timer)

local function removeProp(source)
    local h = propByPlayer[source]
    propByPlayer[source] = nil
    if h then pcall(DeleteObject, h) end
end

-- The end of an emote: standing up straight for a moment, so the body is not left with an arm or the head in front of
-- the first-person camera (see restoreCamera in client/main.lua). It takes the place of the emote and blends out itself.
local function straighten(player)
    local ok, played = pcall(PlayAnimation, player.entityId, RES_NAME .. ':anims/stand.json#stand', { loop = true, duration = 0.4 })
    return ok and played ~= false
end

local function stopFor(source, quiet)
    local had = activeByPlayer[source] ~= nil
    local emote = had and byName[activeByPlayer[source]] or nil
    activeByPlayer[source] = nil
    playSerial[source] = (playSerial[source] or 0) + 1
    removeProp(source)
    local player = GetPlayer(source)
    if emote and player and player.entityId then
        -- not over the downed pose or a dead body; then only the emote's own clip ends and anything else stays
        local downed = rawget(_G, 'IsPlayerDowned')
        local down = quiet or deadPlayers[source] or downedPlayers[source] or (type(downed) == 'function' and downed(source))
        if down or not straighten(player) then
            pcall(StopAnimation, player.entityId, RES_NAME .. ':' .. emote.anim)
        end
    end
    if had and not quiet then TriggerClientEvent('d8-emotes:state', source, false) end
    return had
end

-- Day8Core native by name, or nil on a version without it
local function native(name)
    local fn = rawget(_G, name)
    return type(fn) == 'function' and fn or nil
end

-- why this player cannot do this emote now, or nil
local function refusal(source, emote)
    -- a downed player lies on the ground (Day8Core's downed pose); an emote would stand them up
    local downed, vehicle, prone, pose = native('IsPlayerDowned'), native('GetPlayerVehicle'), native('IsPlayerProne'), native('GetPlayerPose')
    if deadPlayers[source] or (downed and downed(source)) then return 'not while you are down' end
    if vehicle and not cfg('AllowInVehicle', false) and vehicle(source) then return 'not in a vehicle' end
    if prone and prone(source) then return 'not while you are prone' end
    -- on a seat or bed only the upper body can move, so a dance or push-up would look broken
    if not emote.upperBody and pose and pose(source) then return 'stand up first' end
    return nil
end

-- A sound of the game's own player voice ('vomit'): player1... is the man's, player2... the woman's
local function playVoice(source, me, voice)
    local near, play = native('GetEntitiesInArea'), native('PlayPlayerSound')
    if not play then return end
    local woman = false
    local ok, list = pcall(near or function() end, me.position, 3, { 'player' })
    for _, e in ipairs(ok and type(list) == 'table' and list or {}) do
        if e.id == me.entityId then woman = e.name == 'playerFemale' end
    end
    pcall(play, source, (woman and 'player2' or 'player1') .. voice, { nearby = true })
end

-- An emote's sounds, at their moment in the clip, for every player near enough to hear them
local function playSounds(source, emote, serial)
    if not emote.sounds or not cfg('Sounds', true) then return end
    for _, sound in ipairs(emote.sounds) do
        SetTimeout(math.floor(sound.at * 1000), function()
            local me = playSerial[source] == serial and GetPlayer(source) or nil
            if not me or not me.entityId then return end
            if sound.game then return playVoice(source, me, sound.game) end
            local file, range = sound.files[math.random(#sound.files)], tonumber(cfg('SoundRange', 18)) or 18
            for _, src in ipairs(GetPlayers()) do
                local p = GetPlayer(src)
                local a, b = me.position, p and p.position
                if a and b and (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 <= range * range then
                    TriggerClientEvent('d8-emotes:sound', src, me.entityId, file)
                end
            end
        end)
    end
end

local function playFor(source, name)
    local key = D8Emotes.NormalizeName(name)
    local emote = key and byName[key]
    if not emote then return false, 'unknown emote' end
    local player = GetPlayer(source)
    if not player or not player.entityId then return false, 'no player' end
    local why = refusal(source, emote)
    if why then return false, why end

    removeProp(source)
    -- only options that have a value: Day8Core refuses an option that is there but nil ("blendIn must be 0 to 10 seconds")
    local options = { loop = emote.loop, upperBody = emote.upperBody }
    local blendIn, blendOut = tonumber(cfg('DefaultBlendIn')), tonumber(cfg('DefaultBlendOut'))
    if blendIn then options.blendIn = blendIn end
    if blendOut then options.blendOut = blendOut end
    local ok, err = pcall(PlayAnimation, player.entityId, RES_NAME .. ':' .. emote.anim, options)
    if not ok then
        print('[d8-emotes] ' .. emote.name .. ': ' .. tostring(err))
        return false, 'this emote could not start'
    end
    activeByPlayer[source] = emote.name
    playSerial[source] = (playSerial[source] or 0) + 1
    local serial = playSerial[source]

    local prop = emote.prop
    if prop then
        local p = player.position or { x = 0, y = 0, z = 0 }
        local okc, handle = pcall(CreateObject, prop.model, vector3(p.x, p.y + 1, p.z), 0, { collision = false, scale = prop.scale or 1 })
        if okc and handle then
            local o, r = prop.offset, prop.rotation
            local oka = pcall(AttachObjectToEntity, handle, player.entityId, prop.bone,
                vector3(o[1], o[2], o[3]), { x = r[1], y = r[2], z = r[3] })
            if oka then propByPlayer[source] = handle else pcall(DeleteObject, handle) end
        else
            print('[d8-emotes] ' .. emote.name .. ': the prop ' .. prop.model .. ' could not be made: ' .. tostring(handle))
        end
    end

    -- a single emote ends by itself; its prop and state go with it
    if not emote.loop and emote.length > 0 then
        SetTimeout(math.floor(emote.length * 1000) + 100, function()
            if playSerial[source] == serial then
                activeByPlayer[source] = nil
                removeProp(source)
                local p = GetPlayer(source)
                if p and p.entityId then straighten(p) end
                TriggerClientEvent('d8-emotes:state', source, false)
            end
        end)
    end
    playSounds(source, emote, serial)
    TriggerClientEvent('d8-emotes:state', source, emote.name)
    return true
end

RegisterNetEvent('d8-emotes:play', {
    rate = 4,
    burst = 8,
    maxBytes = 128,
    args = { 'string' },
}, function(name)
    local source = source
    local ok, why = playFor(source, name)
    if not ok then TriggerClientEvent('d8-emotes:state', source, false, why) end
end)

RegisterNetEvent('d8-emotes:stop', {
    rate = 8,
    burst = 16,
    maxBytes = 64,
}, function()
    local source = source
    stopFor(source)
end)

-- =============================================================================
-- Server Exports
-- =============================================================================
exports('PlayEmote', function(source, name)
    if type(source) ~= 'number' then return false, 'invalid player source' end
    return playFor(source, name)
end)

exports('StopEmote', function(source)
    if type(source) ~= 'number' then return false end
    return stopFor(source)
end)

exports('GetActiveEmote', function(source)
    return activeByPlayer[source]
end)

exports('GetEmotes', function()
    return catalog
end)

exports('GetEmote', function(name)
    local key = D8Emotes.NormalizeName(name)
    return key and byName[key] or nil
end)

-- =============================================================================
-- Lifecycle
-- =============================================================================
loadEmoteCatalog()

AddEventHandler('playerSpawned', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        deadPlayers[src] = nil
        syncClient(src)
    end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        stopFor(src, true)
        favCache[src] = nil
        deadPlayers[src] = nil
        playSerial[src] = nil
    end
end)

-- going down ends the emote (the prop too); Day8Core lays the player on the ground
AddEventHandler('playerDowned', function(player)
    local src = type(player) == 'table' and player.source or player
    if not src or not activeByPlayer[src] then return end
    downedPlayers[src] = true   -- IsPlayerDowned may not say so yet
    stopFor(src)
    downedPlayers[src] = nil
end)

AddEventHandler('playerDied', function(player)
    local src = type(player) == 'table' and player.source or player
    if not src then return end
    deadPlayers[src] = true
    if activeByPlayer[src] then stopFor(src) end
end)

AddEventHandler('playerRespawned', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then deadPlayers[src] = nil end
end)

-- the player got into a vehicle, went prone, or sat or lay down: end what cannot go on there
AddEventHandler('vehicleEntered', function(player)
    local src = type(player) == 'table' and player.source or player
    if src and activeByPlayer[src] and not cfg('AllowInVehicle', false) then stopFor(src) end
end)

AddEventHandler('playerProneChanged', function(player, prone)
    local src = type(player) == 'table' and player.source or player
    if prone and src and activeByPlayer[src] then stopFor(src) end
end)

AddEventHandler('playerPoseChanged', function(src, pose)
    local emote = pose and activeByPlayer[src] and byName[activeByPlayer[src]]
    if emote and not emote.upperBody then stopFor(src) end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES_NAME then return end
    -- the clips play on in every game until they are stopped; the client hears it too, so its camera and item come back
    local playing = {}
    for src in pairs(activeByPlayer) do playing[#playing + 1] = src end
    for _, src in ipairs(playing) do stopFor(src) end
end)
