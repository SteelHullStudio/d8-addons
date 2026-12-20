-- d8-emotes server controller: loads JSON emote packs, stores per-player favourites
-- via SetPlayerData, syncs catalog and favourites to clients, and exposes PlayEmote/StopEmote.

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

RegisterNetEvent('d8-emotes:reportState', {
    rate = 8,
    burst = 16,
    maxBytes = 128,
    args = { 'string?' },
}, function(name)
    local source = source
    if name == nil or name == '' then
        activeByPlayer[source] = nil
        return
    end
    local key = D8Emotes.NormalizeName(name)
    if key and byName[key] then
        activeByPlayer[source] = key
    end
end)

-- =============================================================================
-- Server Exports
-- =============================================================================
exports('PlayEmote', function(source, name)
    if type(source) ~= 'number' then return false, 'invalid player source' end
    local key = D8Emotes.NormalizeName(name)
    if not key or not byName[key] then
        return false, 'unknown emote'
    end
    activeByPlayer[source] = key
    TriggerClientEvent('d8-emotes:play', source, key)
    return true
end)

exports('StopEmote', function(source)
    if type(source) ~= 'number' then return false end
    activeByPlayer[source] = nil
    TriggerClientEvent('d8-emotes:stop', source)
    return true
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
        activeByPlayer[src] = nil
        favCache[src] = nil
    end
end)
