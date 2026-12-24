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
local hasList = {}       -- source -> true once their game was sent the emote list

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

local sendZombies   -- the emotes zombies are doing now, for a player who joins (below)

local function syncClient(source)
    if not source then return end
    hasList[source] = true
    local favs = loadPlayerFavourites(source)
    TriggerClientEvent('d8-emotes:sync', source, {
        emotes = catalog,
        categories = categories,
        favourites = favs,
        maxSlots = maxSlots(),
        active = activeByPlayer[source] or false,
        down = isDown(source),
    })
    sendZombies(source)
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

-- The end of an emote: standing up straight for a moment, so the body is not left with an arm or the head in front of
-- the first-person camera (see restoreCamera in client/main.lua). It takes the place of the emote and blends out itself.
-- After an upper-body emote the legs are left alone: the player may be walking.
local function straighten(player, emote)
    local ok, played = pcall(PlayAnimation, player.entityId, RES_NAME .. ':anims/stand.json#stand',
        { loop = true, duration = 0.4, upperBody = emote.upperBody == true })
    return ok and played ~= false
end

local pairOf = {}          -- source -> the player they do an emote together with
local activeAnim = {}      -- source -> the clip playing on them
local stopFor

-- An emote together ends for both: when one stops or starts something else, the other one stops too.
local function leavePair(source)
    local other = pairOf[source]
    if not other then return end
    pairOf[source] = nil
    if pairOf[other] == source then
        pairOf[other] = nil
        stopFor(other)
    end
end

function stopFor(source, quiet)
    local had = activeByPlayer[source] ~= nil
    local emote = had and byName[activeByPlayer[source]] or nil
    local anim = activeAnim[source] or (emote and emote.anim)
    activeByPlayer[source] = nil
    activeAnim[source] = nil
    playSerial[source] = (playSerial[source] or 0) + 1
    removeProp(source)
    local player = GetPlayer(source)
    if emote and player and player.entityId then
        -- not over the downed pose or a dead body; then only the emote's own clip ends and anything else stays
        local down = quiet or deadPlayers[source] or downedPlayers[source] or isDown(source)
        if down or not straighten(player, emote) then
            pcall(StopAnimation, player.entityId, RES_NAME .. ':' .. anim)
        end
    end
    if had and not quiet then TriggerClientEvent('d8-emotes:state', source, false) end
    leavePair(source)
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
    local vehicle, prone, pose = native('GetPlayerVehicle'), native('IsPlayerProne'), native('GetPlayerPose')
    if deadPlayers[source] or isDown(source) then return 'not while you are down' end
    if vehicle and not cfg('AllowInVehicle', false) and vehicle(source) then return 'not in a vehicle' end
    if prone and prone(source) then return 'not while you are prone' end
    -- on a seat or bed only the upper body can move, so a dance or push-up would look broken
    if (emote.partner or not emote.upperBody) and pose and pose(source) then return 'stand up first' end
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

local lastSound = {}      -- source -> { serial, at (ms) } of the last sound of their emotes

-- An emote's sounds, at their moment in the clip, for every player near enough to hear them. Somebody who starts one
-- emote after another is heard once a second at most.
local function playSounds(source, emote, serial)
    if not emote.sounds or not cfg('Sounds', true) then return end
    for _, sound in ipairs(emote.sounds) do
        SetTimeout(math.floor(sound.at * 1000), function()
            local me = playSerial[source] == serial and GetPlayer(source) or nil
            if not me or not me.entityId then return end
            local t, before = GetGameTimer(), lastSound[source]
            if before and before.serial ~= serial and t - before.at < 1000 then return end
            lastSound[source] = { serial = serial, at = t }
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

-- anim: the clip to play when it is not the emote's own (the other player of an emote together)
-- asked: the player pressed it; their game may show it already (client/main.lua, showEmote), then it is not started again
local function start(source, player, emote, anim, silent, asked)
    anim = anim or emote.anim
    removeProp(source)
    local clip = RES_NAME .. ':' .. anim
    local ok, err = true, nil
    if not (asked and shownClip(player) == clip) then ok, err = pcall(PlayAnimation, player.entityId, clip, D8Emotes.PlayOptions(emote)) end
    if not ok then
        print('[d8-emotes] ' .. emote.name .. ': ' .. tostring(err))
        return false, 'this emote could not start'
    end
    leavePair(source)
    activeByPlayer[source] = emote.name
    activeAnim[source] = anim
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
                activeAnim[source] = nil
                pairOf[source] = nil
                removeProp(source)
                local p = GetPlayer(source)
                if p and p.entityId then straighten(p, emote) end
                TriggerClientEvent('d8-emotes:state', source, false)
            end
        end)
    end
    if not silent then playSounds(source, emote, serial) end
    TriggerClientEvent('d8-emotes:state', source, emote.name, false, anim)
    return true
end

-- =============================================================================
-- Emotes together: one player asks the nearest one, that one accepts, and they are put opposite each other
-- =============================================================================
local askedBy = {}      -- target -> { from, emote, id } the question they can still answer
local asking = {}       -- source -> the target of their open question
local lastAsk = {}      -- source -> when they last asked (ms)
local leftAlone = {}    -- 'from:target' -> { till (ms), why }: that player is not asked again yet
local placing = {}      -- source -> id while the two are being put in place
local askId = 0
local SETTLE_MS = 700   -- a teleport reaches the player's own game and comes back

local function now() return GetGameTimer() end

local function tell(source, text, kind)
    TriggerClientEvent('d8-emotes:tell', source, text, kind == 'success')
end

local function nameOf(source)
    local get = native('GetPlayerName')
    local ok, n = pcall(get or function() end, source)
    return ok and type(n) == 'string' and n ~= '' and n:sub(1, 40) or 'Someone'
end

local function leaveAlone(from, target, seconds, why)
    leftAlone[from .. ':' .. target] = { till = now() + seconds * 1000, why = why }
end

local function dropAsk(target)
    local ask = askedBy[target]
    askedBy[target] = nil
    if ask and asking[ask.from] == target then asking[ask.from] = nil end
    if ask then TriggerClientEvent('d8-emotes:asked', target, false) end
    return ask
end

local function flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end

-- plants and grass do not stand in the way
local function solidAt(x, y, z, low)
    local get = native('GetBlock')
    local ok, b = pcall(get or function() end, math.floor(x), math.floor(y), math.floor(z))
    local n = ok and type(b) == 'table' and type(b.name) == 'string' and b.name:lower() or 'air'
    -- the ground itself often ends inside a block at knee height (a slope, rubble)
    if low and n:find('^terr') then return false end
    return n ~= 'air' and n ~= '' and not n:find('grass', 1, true) and not n:find('plant', 1, true) and not n:find('^tree%a*shrub')
end

-- Where the one who asked is put: on their own side, opposite the other one, who only turns. Or nil and why not: nobody
-- may get through a wall or into furniture this way.
local function spotFor(a, b, emote)
    local range = tonumber(cfg('TogetherRange', 3)) or 3
    local d = flat(a, b)
    if d > range + 0.5 or math.abs(a.y - b.y) > 2 then return nil, 'too far away' end
    if math.abs(a.y - b.y) > 0.25 then return nil, 'stand on the same level first' end
    local dx, dz = 0, 1
    if d > 0.05 then dx, dz = (a.x - b.x) / d, (a.z - b.z) / d end
    local spot = { x = b.x + dx * emote.partner.distance, y = b.y, z = b.z + dz * emote.partner.distance }
    local steps = math.ceil(math.max(d, emote.partner.distance) / 0.2)
    for i = 0, steps do
        local f = math.max(d, emote.partner.distance) * i / steps
        if solidAt(b.x + dx * f, b.y + 1.2, b.z + dz * f) then return nil, 'something is in between' end
    end
    -- a step or slab the player stands on ends in the same block as their feet
    local knee = b.y + 0.6
    if math.floor(knee) == math.floor(b.y) and b.y % 1 > 0.1 then knee = b.y + 1 end
    if solidAt(spot.x, knee, spot.z, true) or solidAt(spot.x, b.y + 1.7, spot.z) then return nil, 'not enough room here' end
    -- something to stand on (skipped when the block cannot be read)
    local get = native('GetBlock')
    local ok, under = pcall(get or function() end, math.floor(spot.x), math.floor(b.y - 0.3), math.floor(spot.z))
    if ok and type(under) == 'table' and under.name == 'air' then return nil, 'not enough room here' end
    return spot, nil, dx, dz
end

-- degrees of a direction of length 1: 0 = north (+z), 90 = east (+x)
local function heading(dx, dz)
    local deg = math.deg(math.acos(math.max(-1, math.min(1, dz))))
    return dx < 0 and (360 - deg) % 360 or deg
end

-- Puts both in place and starts their clips at the same moment
local function together(from, target, emote)
    local a, b = GetPlayer(from), GetPlayer(target)
    if not (a and b and a.entityId and b.entityId and a.position and b.position) then return false, 'no player' end
    local why = refusal(from, emote)
    if why then return false, why end
    if refusal(target, emote) then return false, 'the other player cannot do that now' end
    if placing[from] or placing[target] then return false, 'busy' end
    local spot, reason, dx, dz = spotFor(a.position, b.position, emote)
    if not spot then return false, reason end
    local move = native('SetPlayerPosition')
    if not move then return false, 'this needs a newer Day8Core' end

    if activeByPlayer[from] then stopFor(from) end
    if activeByPlayer[target] then stopFor(target) end
    local stand = { x = b.position.x, y = b.position.y, z = b.position.z }
    move(from, vector3(spot.x, spot.y, spot.z), heading(-dx, -dz))
    move(target, vector3(stand.x, stand.y, stand.z), heading(dx, dz))
    askId = askId + 1
    local id = askId
    placing[from], placing[target] = id, id
    SetTimeout(SETTLE_MS, function()
        local mine = placing[from] == id and placing[target] == id
        if placing[from] == id then placing[from] = nil end
        if placing[target] == id then placing[target] = nil end
        if not mine then return end
        local p, q = GetPlayer(from), GetPlayer(target)
        local ready = p and q and p.position and q.position
            and flat(p.position, spot) < 0.35 and flat(q.position, stand) < 0.35 and math.abs(p.position.y - q.position.y) < 0.5
        if not ready or refusal(from, emote) or refusal(target, emote) then
            if p then tell(from, emote.label .. ': one of you moved away') end
            if q then tell(target, emote.label .. ': one of you moved away') end
            return
        end
        local draw = emote.partner.random
        if start(from, p, emote, draw and draw[math.random(#draw)]) then
            if start(target, q, emote, draw and draw[math.random(#draw)] or emote.partner.anim, true) then
                pairOf[from], pairOf[target] = target, from
            else
                stopFor(from)
            end
        end
    end)
    return true
end

-- Asks the nearest player who can do it
local function askNearest(source, emote)
    if not cfg('Together', true) then return false, 'emotes together are off on this server' end
    local why = refusal(source, emote)
    if why then return false, why end
    if placing[source] or pairOf[source] then return false, 'busy' end
    local t = now()
    if lastAsk[source] and t - lastAsk[source] < 1500 then return false, 'not so fast' end
    lastAsk[source] = t
    local me = GetPlayer(source)
    local range = tonumber(cfg('TogetherRange', 3)) or 3
    local best, bestDist, reason
    for _, src in ipairs(GetPlayers()) do
        local p = src ~= source and GetPlayer(src) or nil
        if p and p.entityId and p.position and me.position then
            local d = flat(me.position, p.position)
            if d <= range and math.abs(me.position.y - p.position.y) <= 2 then
                local spot, no = spotFor(me.position, p.position, emote)
                local rest = leftAlone[source .. ':' .. src]
                if refusal(src, emote) or placing[src] or pairOf[src] then no = nameOf(src) .. ' cannot do that now'
                elseif askedBy[src] and askedBy[src].from ~= source then no = nameOf(src) .. ' is already being asked'
                elseif rest and rest.till > t then no = nameOf(src) .. ' ' .. rest.why
                elseif spot and (not best or d < bestDist) then best, bestDist = src, d end
                reason = reason or no
            end
        end
    end
    if not best then return false, reason or 'nobody close enough' end

    -- they asked each other: that is a yes
    local mutual = askedBy[source]
    if mutual and mutual.from == best and mutual.emote == emote.name then
        dropAsk(source)
        return together(best, source, emote)
    end
    -- one question at a time: it stays on the other player's screen until it is answered or its time is over
    if asking[source] then return false, nameOf(asking[source]) .. ' has not answered yet' end
    askId = askId + 1
    local id, seconds = askId, math.max(3, math.min(30, tonumber(cfg('TogetherAskSeconds', 12)) or 12))
    askedBy[best] = { from = source, emote = emote.name, id = id }
    asking[source] = best
    TriggerClientEvent('d8-emotes:asked', best, nameOf(source), emote.label, seconds)
    tell(source, emote.label .. ': asked ' .. nameOf(best))
    SetTimeout(seconds * 1000, function()
        if askedBy[best] and askedBy[best].id == id then
            dropAsk(best)
            leaveAlone(source, best, 10, 'did not answer')
            tell(source, nameOf(best) .. ' did not answer')
        end
    end)
    return true
end

RegisterNetEvent('d8-emotes:answer', {
    rate = 4,
    burst = 8,
    maxBytes = 64,
    args = { 'boolean' },
}, function(yes)
    local source = source
    local ask = dropAsk(source)
    if not ask then return end
    local emote = byName[ask.emote]
    if not yes then
        leaveAlone(ask.from, source, 20, 'said no')
        return tell(ask.from, nameOf(source) .. ' said no')
    end
    local ok, why = together(ask.from, source, emote)
    if not ok then
        tell(source, emote.label .. ': ' .. why)
        tell(ask.from, emote.label .. ': ' .. why)
    end
end)

local function playFor(source, name, asked)
    local key = D8Emotes.NormalizeName(name)
    local emote = key and byName[key]
    if not emote then return false, 'unknown emote' end
    local player = GetPlayer(source)
    if not player or not player.entityId then return false, 'no player' end
    if emote.partner then return askNearest(source, emote) end
    local why = refusal(source, emote)
    if why then return false, why end
    placing[source] = nil   -- another emote instead of the one together
    return start(source, player, emote, nil, false, asked)
end

-- the player left, died or went down: their open questions go
local function forgetAsks(source)
    dropAsk(source)
    if asking[source] then dropAsk(asking[source]) end
    placing[source] = nil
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
    -- an emote for two was only asked for: what the player is doing goes on
    local emote = byName[D8Emotes.NormalizeName(name) or '']
    if emote and emote.partner then return tell(source, emote.label .. ': ' .. why) end
    -- refused: what the player's game started already stops, for everyone, and a looping emote from before goes on
    local was = byName[activeByPlayer[source] or '']
    if was and not was.loop then
        stopFor(source)
        was = nil
    end
    local player = GetPlayer(source)
    if player and player.entityId then
        local clip, own = shownClip(player), RES_NAME .. ':'
        if was then
            if clip ~= own .. activeAnim[source] then pcall(PlayAnimation, player.entityId, own .. activeAnim[source], D8Emotes.PlayOptions(was)) end
        elseif clip and clip:sub(1, #own) == own and not clip:find('#stand$') then
            pcall(StopAnimation, player.entityId, clip)
        end
    end
    TriggerClientEvent('d8-emotes:state', source, was and was.name or false, why, was and activeAnim[source] or nil)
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
-- Zombies: they have the player's skeleton, so they can do every emote for one player. The server's PlayAnimation only
-- takes players, so every game plays the clip itself. A full-body emote holds the zombie where it is.
-- =============================================================================
local zombies = {}      -- entityId -> { anim, loop, ends = ms, held, serial }
local zombieSerial = 0
local MAX_ZOMBIES = 40

function sendZombies(source)
    local t = now()
    for id, z in pairs(zombies) do
        -- a single emote that is already under way is not begun again
        if z.loop and z.ends > t then TriggerClientEvent('d8-emotes:zombie', source, id, z.anim, true) end
    end
end

local function stopZombie(id)
    local z = zombies[id]
    if not z then return false end
    zombies[id] = nil
    if z.held then pcall(FreezeEntity, id, false) end
    TriggerClientEvent('d8-emotes:zombie', -1, id, false)
    return true
end

-- options: { seconds = how long a looping emote goes on, hold = false to let the zombie walk on }
local function playZombie(id, name, options)
    if not cfg('Zombies', true) then return false, 'emotes for zombies are off on this server' end
    local key = D8Emotes.NormalizeName(name)
    local emote = key and byName[key]
    if type(id) ~= 'number' then return false, 'invalid entity' end
    if not emote then return false, 'unknown emote' end
    if emote.partner then return false, 'this emote is for two players' end
    options = type(options) == 'table' and options or {}
    local hold = options.hold
    if hold == nil then hold = not emote.upperBody end
    -- from one held emote to the next it stays held: let go for a moment, it hops and would hang in the air
    local before = zombies[id]
    if not (hold and before and before.held) then
        stopZombie(id)
        before = nil
    end
    if hold and not before then
        local freeze = native('FreezeEntity')
        local ok, held = pcall(freeze or function() end, id, true)
        if not ok or not held then return false, 'this zombie cannot be held' end
    end
    local seconds = emote.length
    if emote.loop then seconds = math.max(1, math.min(600, tonumber(options.seconds) or tonumber(cfg('ZombieSeconds', 30)) or 30)) end
    zombieSerial = zombieSerial + 1
    local serial = zombieSerial
    zombies[id] = { anim = emote.anim, loop = emote.loop, ends = now() + seconds * 1000, held = hold, serial = serial }
    TriggerClientEvent('d8-emotes:zombie', -1, id, emote.anim, emote.loop)
    SetTimeout(math.floor(seconds * 1000), function()
        if zombies[id] and zombies[id].serial == serial then stopZombie(id) end
    end)
    return true
end

-- Every zombie within so many metres of a place; returns how many
local function playZombies(pos, radius, name, options)
    local near = native('GetEntitiesInArea')
    if not near or not pos then return 0, 'this needs a newer Day8Core' end
    local ok, list = pcall(near, pos, math.max(1, math.min(100, tonumber(radius) or 20)), { 'zombie' })
    local n, reason = 0, nil
    for _, e in ipairs(ok and type(list) == 'table' and list or {}) do
        if n >= MAX_ZOMBIES then break end
        local done, why = playZombie(e.id, name, options)
        if done then n = n + 1 else reason = reason or why end
    end
    return n, reason or (n == 0 and 'no zombies near you' or nil)
end

AddEventHandler('entityKilled', function(victim)
    if type(victim) == 'table' and victim.entityId then stopZombie(victim.entityId) end
end)

RegisterCommand('zombies', function(source, args)
    local me = source and source > 0 and GetPlayer(source) or nil
    if not me or not me.position then return end
    local name = args and args[1]
    if not name then return tell(source, 'Usage: /zombies <emote> [metres], or /zombies c to stop') end
    if name == 'c' or name == 'cancel' then
        local ids = {}
        for id in pairs(zombies) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do stopZombie(id) end
        return tell(source, #ids .. ' zombie(s) stopped')
    end
    local n, why = playZombies(me.position, args[2], name)
    tell(source, n > 0 and (n .. ' zombie(s): ' .. name) or why, n > 0 and 'success' or nil)
end, { ace = 'd8-emotes.zombies', restricted = true, help = 'Zombies near you do an emote', params = { { name = 'emote', help = 'name, or c to stop' }, { name = 'metres', help = 'how far (20)' } } })

-- =============================================================================
-- Server Exports
-- =============================================================================
exports('PlayZombieEmote', playZombie)
exports('PlayZombieEmotes', playZombies)
exports('StopZombieEmote', stopZombie)

exports('PlayEmote', function(source, name)
    if type(source) ~= 'number' then return false, 'invalid player source' end
    return playFor(source, name)
end)

-- For a server script: these two do it at once, nobody is asked. They must stand near each other.
exports('PlayEmoteTogether', function(source, other, name)
    local key = D8Emotes.NormalizeName(name)
    local emote = key and byName[key]
    if type(source) ~= 'number' or type(other) ~= 'number' or source == other then return false, 'invalid player source' end
    if not emote or not emote.partner then return false, 'unknown emote' end
    return together(source, other, emote)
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
    if not src then return end
    deadPlayers[src] = nil
    -- a respawn and every teleport raise this too (an emote for two moves both players): the list goes over once
    if hasList[src] then TriggerClientEvent('d8-emotes:down', src, isDown(src)) else syncClient(src) end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        forgetAsks(src)
        stopFor(src, true)
        lastAsk[src] = nil
        for k in pairs(leftAlone) do
            local a, b = k:match('^(%d+):(%d+)$')
            if tonumber(a) == src or tonumber(b) == src then leftAlone[k] = nil end
        end
        favCache[src], hasList[src], lastSound[src] = nil, nil, nil
        deadPlayers[src] = nil
        playSerial[src] = nil
    end
end)

-- going down ends the emote (the prop too); Day8Core lays the player on the ground
AddEventHandler('playerDowned', function(player)
    local src = type(player) == 'table' and player.source or player
    if not src then return end
    TriggerClientEvent('d8-emotes:down', src, true)
    forgetAsks(src)
    if not activeByPlayer[src] then return end
    downedPlayers[src] = true   -- IsPlayerDowned may not say so yet
    stopFor(src)
    downedPlayers[src] = nil
end)

AddEventHandler('playerRevived', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then TriggerClientEvent('d8-emotes:down', src, false) end
end)

AddEventHandler('playerDied', function(player)
    local src = type(player) == 'table' and player.source or player
    if not src then return end
    deadPlayers[src] = true
    forgetAsks(src)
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
    local emote = pose and pose ~= 'none' and activeByPlayer[src] and byName[activeByPlayer[src]]
    if emote and not emote.upperBody then stopFor(src) end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES_NAME then return end
    -- the clips play on in every game until they are stopped; the client hears it too, so its camera and item come back
    local playing = {}
    for src in pairs(activeByPlayer) do playing[#playing + 1] = src end
    for _, src in ipairs(playing) do stopFor(src) end
    local ids = {}
    for id in pairs(zombies) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do stopZombie(id) end
end)
