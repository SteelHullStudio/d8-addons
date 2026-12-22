-- d8-tv server controller: the single source of truth for which TV shows which
-- channel since when, on which face, and at which slide. Clients only create
-- and destroy their local world screens. Players get a TV's state when they
-- come into range, and after that only when it changes.

local tvs = {}       -- key -> { key, block, blockName, face, channel, startedAt, slideOffset, volume, width, height, by }
local known = {}     -- source -> { [key] = true } TVs this player has been sent
local sessions = {}  -- source -> { key, block, blockName, volume } remote the player has open
local KVP_KEY = 'tvs'

local function cfg(name, default)
    local v = Config and Config[name]
    if v == nil then return default end
    return v
end

local function notifyPlayer(source, text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(source, text, { type = kind or 'info', seconds = 4 })
    else
        SendChatMessage(source, '[d8-tv] ' .. text)
    end
end

-- GetPlayer's position; nil before the player has spawned (all zero). Servers have no GetEntityCoords to ask.
local function getPlayerPos(source)
    local p = GetPlayer(source)
    if p and p.position and (p.position.x ~= 0 or p.position.y ~= 0 or p.position.z ~= 0) then
        return p.position
    end
    return nil
end

local function steamDigits(id)
    if type(id) ~= 'string' then return nil end
    return id:match('(%d+)$')
end

local function isAdmin(source)
    local ace = cfg('AdminAce', 'd8tv.admin')
    if type(ace) == 'string' and ace ~= '' then
        local ok, allowed = pcall(IsPlayerAceAllowed, source, ace)
        if ok and allowed then return true end
    end
    local p = GetPlayer(source)
    return p ~= nil and p.isAdmin == true
end

local function safeGetBlock(x, y, z)
    local fn = rawget(_G, 'GetBlock')
    if type(fn) ~= 'function' then return nil end
    local ok, b = pcall(fn, x, y, z)
    if ok then return b end
    return nil
end

local function canControlBlock(source, x, y, z)
    if isAdmin(source) then return true end
    if cfg('Permission', 'owner') == 'anyone' then return true end

    local ownerFn = rawget(_G, 'GetBlockOwner')
    if type(ownerFn) ~= 'function' then
        return cfg('AllowUnowned', true) ~= false
    end
    local ok, owner = pcall(ownerFn, x, y, z)
    if not ok or owner == nil then
        return cfg('AllowUnowned', true) ~= false
    end
    local ownerId = type(owner) == 'table' and owner.steamId or owner
    if ownerId == nil or ownerId == '' then
        return cfg('AllowUnowned', true) ~= false
    end
    local mine = steamDigits(GetPlayerSteamId(source))
    return mine ~= nil and mine == steamDigits(ownerId)
end

local function center(block)
    return { x = block.x + 0.5, y = block.y + 0.5, z = block.z + 0.5 }
end

-- A TV of several blocks (a 2x2 TV) is one TV: its first (parent) block stands for it, whichever part was used.
local function parentBlock(x, y, z)
    local fn = rawget(_G, 'GetBlockState')
    if type(fn) ~= 'function' then return x, y, z end
    local ok, st = pcall(fn, x, y, z)
    if ok and type(st) == 'table' and st.isChild and type(st.parent) == 'table' then
        local px, py, pz = tonumber(st.parent.x), tonumber(st.parent.y), tonumber(st.parent.z)
        if px and py and pz then return math.floor(px), math.floor(py), math.floor(pz) end
    end
    return x, y, z
end

-- =============================================================================
-- State helpers
-- =============================================================================
local function clientState(t)
    return {
        key = t.key,
        block = t.block,
        blockName = t.blockName,
        face = t.face,
        channel = t.channel,
        elapsed = math.max(0, (GetGameTimer() - t.startedAt) / 1000),
        slideOffset = t.slideOffset,
        volume = t.volume,
        width = t.width,
        height = t.height,
    }
end

local function remoteState(key)
    local t = tvs[key]
    if t then
        return { on = true, channel = t.channel, volume = t.volume, face = t.face }
    end
    return { on = false }
end

local function serverInfo()
    local day, hour, minute
    local timeFn = rawget(_G, 'GetWorldTime')
    if type(timeFn) == 'function' then
        local ok, d, h, m = pcall(timeFn)
        if ok then day, hour, minute = d, h, m end
    end
    local name, maxPlayers = '', nil
    local convar = rawget(_G, 'GetConvar')
    if type(convar) == 'function' then
        local ok1, n = pcall(convar, 'sv_hostname', '')
        if ok1 then name = n end
        local ok2, m = pcall(convar, 'sv_maxclients', '')
        if ok2 then maxPlayers = tonumber(m) end
    end
    return {
        name = name,
        players = #GetPlayers(),
        maxPlayers = maxPlayers,
        day = day,
        hour = hour,
        minute = minute,
    }
end

local function saveState()
    if cfg('PersistState', true) == false then return end
    local list = {}
    for _, t in pairs(tvs) do
        list[#list + 1] = {
            block = t.block,
            blockName = t.blockName,
            face = t.face,
            channel = t.channel,
            slideOffset = t.slideOffset,
            volume = t.volume,
            by = t.by,
            -- Kept so a restart continues the programme instead of starting it over.
            elapsed = math.max(0, (GetGameTimer() - t.startedAt) / 1000),
        }
    end
    pcall(SetResourceKvp, KVP_KEY, list)
end

local function sendState(source, key)
    local t = tvs[key]
    TriggerClientEvent('d8-tv:state', source, key, t and clientState(t) or nil)
end

local function pushToKnowers(key)
    for src, set in pairs(known) do
        if set[key] then
            sendState(src, key)
            if not tvs[key] then set[key] = nil end
        end
    end
end

local function pushToNearby(key)
    local t = tvs[key]
    if not t then return end
    local pos = center(t.block)
    local reach = cfg('StreamDistance', 40)
    local info
    for _, src in ipairs(GetPlayers()) do
        local set = known[src] or {}
        known[src] = set
        local ppos = getPlayerPos(src)
        if set[key] or (ppos and D8Tv.Dist3(ppos, pos) <= reach) then
            if next(set) == nil then
                info = info or serverInfo()
                TriggerClientEvent('d8-tv:info', src, info)
            end
            set[key] = true
            sendState(src, key)
        end
    end
end

local function updateRemotes(key)
    local st = remoteState(key)
    for src, sess in pairs(sessions) do
        if sess.key == key then
            TriggerClientEvent('d8-tv:remoteState', src, key, st)
        end
    end
end

local function stopTv(key)
    if not tvs[key] then return end
    tvs[key] = nil
    pushToKnowers(key)
    updateRemotes(key)
    saveState()
end

local function countTvs()
    local n = 0
    for _ in pairs(tvs) do n = n + 1 end
    return n
end

-- =============================================================================
-- Opening the remote
-- =============================================================================
local function openRemote(source, x, y, z, knownName)
    local bx, by, bz = parentBlock(math.floor(x), math.floor(y), math.floor(z))
    local block = { x = bx, y = by, z = bz }

    local ppos = getPlayerPos(source)
    if not ppos or D8Tv.Dist3(ppos, center(block)) > cfg('MaxServerDistance', 7.0) then
        notifyPlayer(source, 'Move closer to the TV.', 'error')
        return false
    end

    local b = safeGetBlock(bx, by, bz)
    local blockName = (b and b.name) or knownName
    if not D8Tv.IsTvBlock(blockName) then
        return false
    end

    if not canControlBlock(source, bx, by, bz) then
        notifyPlayer(source, 'Only the owner can use this TV.', 'error')
        return true
    end

    local key = D8Tv.BlockKey(bx, by, bz)
    local sess = {
        key = key,
        block = block,
        blockName = blockName,
        volume = D8Tv.Clamp(cfg('DefaultVolume', 0.6), 0, 1),
    }
    sessions[source] = sess

    local st = remoteState(key)
    if not st.on then st.volume = sess.volume end
    TriggerClientEvent('d8-tv:openRemote', source, {
        key = key,
        title = blockName,
        -- the screen sits on the TV's measured glass: there is no side to turn it to
        fitted = D8Tv.IsFitted(blockName),
        state = st,
        channels = D8Tv.ChannelMenu(),
        maxVolume = D8Tv.Clamp(cfg('MaxVolume', 1.0), 0.05, 1.0),
    })
    return true
end

RegisterNetEvent('d8-tv:requestOpen', {
    rate = 2,
    burst = 4,
    maxBytes = 128,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    local source = source
    if not openRemote(source, x, y, z, nil) then
        notifyPlayer(source, 'That block is not a TV.', 'info')
    end
end)

AddEventHandler('blockActivated', function(player, block)
    if cfg('OpenOnBlockActivate', true) == false then return end
    if type(player) ~= 'table' or type(block) ~= 'table' then return end
    if not D8Tv.IsTvBlock(block.name) then return end
    if openRemote(player.source, block.x, block.y, block.z, block.name) then
        if cfg('CancelVanillaActivate', true) ~= false then return true end
    end
end)

RegisterNetEvent('d8-tv:closed', {
    rate = 4,
    burst = 6,
    maxBytes = 32,
    args = {},
}, function()
    sessions[source] = nil
end)

-- =============================================================================
-- Remote controls (power, channel, volume, slide, rotate)
-- =============================================================================
RegisterNetEvent('d8-tv:control', {
    rate = 5,
    burst = 10,
    maxBytes = 512,
    args = { { type = 'string', max = 64 }, 'table' },
}, function(key, action)
    local source = source
    local sess = sessions[source]
    if not sess or sess.key ~= key then return end

    local b = sess.block
    local ppos = getPlayerPos(source)
    if not ppos or D8Tv.Dist3(ppos, center(b)) > cfg('MaxServerDistance', 7.0) + 2 then
        notifyPlayer(source, 'You are too far from the TV.', 'error')
        sessions[source] = nil
        TriggerClientEvent('d8-tv:closeRemote', source)
        return
    end
    if not canControlBlock(source, b.x, b.y, b.z) then return end

    local maxVol = D8Tv.Clamp(cfg('MaxVolume', 1.0), 0.05, 1.0)
    if action.volume ~= nil then
        sess.volume = D8Tv.Clamp(action.volume, 0, maxVol)
    end

    if action.power == false then
        stopTv(key)
        return
    end

    local channelId = action.channel
    if channelId ~= nil and not D8Tv.FindChannel(channelId) then return end

    local t = tvs[key]
    if not t and (action.power == true or channelId ~= nil) then
        if countTvs() >= cfg('MaxActiveTvs', 32) then
            notifyPlayer(source, 'Too many TVs are switched on right now.', 'error')
            return
        end
        channelId = channelId or sess.lastChannel or D8Tv.FirstChannelId()
        if not channelId then
            notifyPlayer(source, 'No channels are configured.', 'error')
            return
        end
        local w, h = D8Tv.ScreenSize(sess.blockName)
        tvs[key] = {
            key = key,
            block = b,
            blockName = sess.blockName,
            face = D8Tv.FaceTowards(b, ppos),
            channel = channelId,
            startedAt = GetGameTimer(),
            slideOffset = 0,
            volume = sess.volume,
            width = w,
            height = h,
            by = GetPlayerSteamId(source),
        }
        sess.lastChannel = channelId
        pushToNearby(key)
        updateRemotes(key)
        saveState()
        return
    end

    if not t then
        TriggerClientEvent('d8-tv:remoteState', source, key, { on = false, volume = sess.volume })
        return
    end

    local changed = false
    if channelId and channelId ~= t.channel then
        t.channel = channelId
        t.startedAt = GetGameTimer()
        t.slideOffset = 0
        sess.lastChannel = channelId
        changed = true
    end
    if action.volume ~= nil and sess.volume ~= t.volume then
        t.volume = sess.volume
        changed = true
    end
    if action.slide == 1 or action.slide == -1 then
        t.slideOffset = (t.slideOffset or 0) + action.slide
        changed = true
    end
    if action.rotate == true and not D8Tv.IsFitted(t.blockName) then
        t.face = D8Tv.NextFace(t.face)
        changed = true
    end
    if changed then
        pushToKnowers(key)
        updateRemotes(key)
        saveState()
    end
end)

-- =============================================================================
-- Range sync and info refresh
-- =============================================================================
RegisterNetEvent('d8-tv:hello', {
    rate = 1,
    burst = 2,
    maxBytes = 32,
    args = {},
}, function()
    known[source] = {}
end)

CreateThread(function()
    local lastBlockCheck, lastInfo = 0, 0
    while true do
        Wait(math.max(500, tonumber(cfg('SyncIntervalMs', 2000)) or 2000))
        local now = GetGameTimer()

        local checkEvery = math.max(2, tonumber(cfg('BlockCheckSeconds', 10)) or 10) * 1000
        if now - lastBlockCheck >= checkEvery then
            lastBlockCheck = now
            for key, t in pairs(tvs) do
                local b = safeGetBlock(t.block.x, t.block.y, t.block.z)
                -- nil means the chunk is not loaded: keep the TV.
                if b and not D8Tv.IsTvBlock(b.name) then
                    stopTv(key)
                end
            end
        end

        local reach = cfg('StreamDistance', 40)
        local forget = cfg('ForgetMargin', 8)
        local info
        for _, src in ipairs(GetPlayers()) do
            local ppos = getPlayerPos(src)
            local set = known[src] or {}
            known[src] = set
            if ppos then
                for key, t in pairs(tvs) do
                    local d = D8Tv.Dist3(ppos, center(t.block))
                    if not set[key] and d <= reach then
                        if next(set) == nil then
                            info = info or serverInfo()
                            TriggerClientEvent('d8-tv:info', src, info)
                        end
                        set[key] = true
                        sendState(src, key)
                    elseif set[key] and d > reach + forget then
                        set[key] = nil
                        TriggerClientEvent('d8-tv:state', src, key, nil)
                    end
                end
            end
            for key in pairs(set) do
                if not tvs[key] then set[key] = nil end
            end
        end

        -- Small periodic snapshot (players online, world time) for the info and clock pages.
        local refresh = math.max(10, tonumber(cfg('InfoRefreshSeconds', 60)) or 60) * 1000
        if now - lastInfo >= refresh then
            lastInfo = now
            for src, set in pairs(known) do
                if next(set) ~= nil then
                    info = info or serverInfo()
                    TriggerClientEvent('d8-tv:info', src, info)
                end
            end
        end
    end
end)

-- =============================================================================
-- Lifecycle
-- =============================================================================
AddEventHandler('onResourceStart', function(name)
    if name ~= GetCurrentResourceName() then return end
    if cfg('PersistState', true) == false then return end
    local ok, list = pcall(GetResourceKvp, KVP_KEY)
    if not ok or type(list) ~= 'table' then return end
    for _, e in ipairs(list) do
        if type(e) == 'table' and type(e.block) == 'table' and D8Tv.FindChannel(e.channel) then
            local b = { x = e.block.x, y = e.block.y, z = e.block.z }
            local key = D8Tv.BlockKey(b.x, b.y, b.z)
            local w, h = D8Tv.ScreenSize(e.blockName)
            tvs[key] = {
                key = key,
                block = b,
                blockName = e.blockName,
                face = e.face or 'north',
                channel = e.channel,
                startedAt = GetGameTimer() - math.floor((tonumber(e.elapsed) or 0) * 1000),
                slideOffset = tonumber(e.slideOffset) or 0,
                volume = D8Tv.Clamp(e.volume, 0, 1),
                width = w,
                height = h,
                by = e.by,
            }
        end
    end
end)

-- The saved list is only written on changes; refresh it so the elapsed time is current.
AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then saveState() end
end)

AddEventHandler('playerSpawned', function(player, how)
    local src = type(player) == 'table' and player.source or player
    if src and (how == 'JoinMultiplayer' or how == 'EnterMultiplayer') then
        known[src] = {}
    end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        known[src] = nil
        sessions[src] = nil
    end
end)

-- =============================================================================
-- Exports
-- =============================================================================
exports('GetActiveTvs', function()
    local out = {}
    for key, t in pairs(tvs) do out[key] = clientState(t) end
    return out
end)

exports('SetTvChannel', function(x, y, z, channelId)
    local t = tvs[D8Tv.BlockKey(x, y, z)]
    if not t or not D8Tv.FindChannel(channelId) then return false end
    t.channel = channelId
    t.startedAt = GetGameTimer()
    t.slideOffset = 0
    pushToKnowers(t.key)
    updateRemotes(t.key)
    saveState()
    return true
end)

exports('StopTv', function(x, y, z)
    stopTv(D8Tv.BlockKey(x, y, z))
end)
