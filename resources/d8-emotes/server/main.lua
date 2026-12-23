-- d8-emotes server: loads the emote list, keeps each player's favourites (SetPlayerData), plays an emote's Day8 clip
-- on the player for everyone (PlayAnimation) with its prop in hand, and exposes PlayEmote / StopEmote.

local RES_NAME = GetCurrentResourceName()

local catalog = {}       -- ordered array of normalized emote entries
local byName = {}        -- lowercase name -> emote entry
local categories = {}    -- sorted unique category names
local activeByPlayer = {} -- source -> emote name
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

local function isDown(source)
    local fn = rawget(_G, 'IsPlayerDowned')
    return type(fn) == 'function' and fn(source) == true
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
        down = isDown(source),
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

local function shownClip(player)
    local fn = rawget(_G, 'GetPlayingAnimation')
    return type(fn) == 'function' and fn(player.entityId) or nil
end

local function removeProp(source)
    local h = propByPlayer[source]
    propByPlayer[source] = nil
    if h then pcall(DeleteObject, h) end
end

local function stopFor(source, quiet)
    local had = activeByPlayer[source] ~= nil
    local emote = had and byName[activeByPlayer[source]] or nil
    activeByPlayer[source] = nil
    playSerial[source] = (playSerial[source] or 0) + 1
    removeProp(source)
    local player = GetPlayer(source)
    -- only the emote's own clip: anything else on the player (the downed pose, another resource's clip) stays
    if emote and player and player.entityId then pcall(StopAnimation, player.entityId, RES_NAME .. ':' .. emote.anim) end
    if had and not quiet then TriggerClientEvent('d8-emotes:state', source, false) end
    return had
end

-- asked: the player pressed it; their game may show it already (client/main.lua, showEmote), then it is not started again
local function playFor(source, name, asked)
    local key = D8Emotes.NormalizeName(name)
    local emote = key and byName[key]
    if not emote then return false, 'unknown emote' end
    local player = GetPlayer(source)
    if not player or not player.entityId then return false, 'no player' end
    -- a downed player lies on the ground (Day8Core's downed pose); an emote would stand them up
    if isDown(source) then return false, 'not while you are down' end

    removeProp(source)
    local clip = RES_NAME .. ':' .. emote.anim
    local ok, err = true, nil
    if not (asked and shownClip(player) == clip) then ok, err = pcall(PlayAnimation, player.entityId, clip, D8Emotes.PlayOptions(emote)) end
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
        local okc, handle = pcall(CreateObject, prop.model, vector3(p.x, p.y + 1, p.z), 0, { collision = false })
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
                TriggerClientEvent('d8-emotes:state', source, false)
            end
        end)
    end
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
    local ok, why = playFor(source, name, true)
    if ok then return end
    -- refused: what the player's game started already stops, for everyone
    local player = GetPlayer(source)
    local clip = player and player.entityId and shownClip(player)
    if clip and clip:sub(1, #RES_NAME + 1) == RES_NAME .. ':' then pcall(StopAnimation, player.entityId, clip) end
    TriggerClientEvent('d8-emotes:state', source, false, why)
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
    if src then syncClient(src) end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        stopFor(src, true)
        favCache[src] = nil
        playSerial[src] = nil
    end
end)

-- going down ends the emote (the prop too); Day8Core lays the player on the ground
AddEventHandler('playerDowned', function(player)
    local src = type(player) == 'table' and player.source or player
    if src and activeByPlayer[src] then stopFor(src) end
    if src then TriggerClientEvent('d8-emotes:down', src, true) end
end)

AddEventHandler('playerRevived', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then TriggerClientEvent('d8-emotes:down', src, false) end
end)

AddEventHandler('playerDied', function(player)
    local src = type(player) == 'table' and player.source or player
    if src and activeByPlayer[src] then stopFor(src) end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES_NAME then return end
    for src in pairs(propByPlayer) do removeProp(src) end
end)
