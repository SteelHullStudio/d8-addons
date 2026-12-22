-- d8-radio server controller: the single source of truth for which radio plays
-- which station since when. Clients only create and destroy their local audio
-- streams. Players get a radio's state when they come into range, and after
-- that only when it changes.

local radios = {}    -- key -> { key, kind, pos, block, entity, station, volume, range, startedAt, by }
local known = {}     -- source -> { [key] = true } radios this player has been sent
local sessions = {}  -- source -> { key, kind, block, entity, volume } tuner the player has open
local KVP_KEY = 'radios'
local KVP_CARS = 'carRadios'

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
        SendChatMessage(source, '[d8-radio] ' .. text)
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

-- Steam ids come as "Steam_7656..." or as the bare number; compare the digits.
local function steamDigits(id)
    if type(id) ~= 'string' then return nil end
    return id:match('(%d+)$')
end

local function isAdmin(source)
    local ace = cfg('AdminAce', 'd8radio.admin')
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

-- Returns the vehicle table when the player may tune its radio, or nil + reason.
local function checkCarAccess(source, entityId)
    local car = (Config and Config.CarRadio) or {}
    if car.Enabled == false then return nil, 'Car radios are disabled on this server.' end
    local fn = rawget(_G, 'GetPlayerVehicle')
    if type(fn) ~= 'function' then return nil, 'Car radios need vehicle natives on this server.' end
    local ok, vehicle, seat = pcall(fn, source)
    if not ok or type(vehicle) ~= 'table' or not vehicle.entityId then
        return nil, 'Look at a radio, or sit in a vehicle to use its radio.'
    end
    if entityId and vehicle.entityId ~= entityId then
        return nil, 'You left that vehicle.'
    end
    if isAdmin(source) then return vehicle end

    local who = car.Who or 'driver'
    if who == 'driver' and seat ~= 0 then
        return nil, 'Only the driver can tune the radio.'
    elseif who == 'owner' then
        local mine = steamDigits(GetPlayerSteamId(source))
        if not mine or mine ~= steamDigits(vehicle.owner) then
            return nil, 'Only the owner can tune this radio.'
        end
    end
    return vehicle
end

-- =============================================================================
-- State helpers
-- =============================================================================
local function radioPos(r)
    if r.kind == 'vehicle' then return r.lastPos end
    return r.pos
end

local function clientState(r)
    return {
        key = r.key,
        kind = r.kind,
        pos = r.pos,
        entity = r.entity,
        station = r.station,
        volume = r.volume,
        range = r.range,
        elapsed = math.max(0, (GetGameTimer() - r.startedAt) / 1000),
    }
end

local function panelState(key)
    local r = radios[key]
    if r then
        return { on = true, station = r.station, volume = r.volume }
    end
    return { on = false }
end

local function saveState()
    if cfg('PersistState', true) == false then return end
    local list = {}
    for _, r in pairs(radios) do
        if r.kind == 'block' then
            list[#list + 1] = { block = r.block, station = r.station, volume = r.volume, by = r.by }
        end
    end
    pcall(SetResourceKvp, KVP_KEY, list)
end

local function sendState(source, key)
    local r = radios[key]
    TriggerClientEvent('d8-radio:state', source, key, r and clientState(r) or nil)
end

-- Tell every player who knows this radio about its new state.
local function pushToKnowers(key)
    for src, set in pairs(known) do
        if set[key] then
            sendState(src, key)
            if not radios[key] then set[key] = nil end
        end
    end
end

-- Send a freshly started radio to everyone already in range (no wait for the sync loop).
local function pushToNearby(key)
    local r = radios[key]
    if not r then return end
    local pos = radioPos(r)
    if not pos then return end
    local reach = (r.range or 24) + (cfg('StreamMargin', 16))
    for _, src in ipairs(GetPlayers()) do
        local set = known[src] or {}
        known[src] = set
        local ppos = getPlayerPos(src)
        if set[key] or (ppos and D8Radio.Dist3(ppos, pos) <= reach) then
            set[key] = true
            sendState(src, key)
        end
    end
end

local function updatePanels(key)
    local st = panelState(key)
    for src, sess in pairs(sessions) do
        if sess.key == key then
            TriggerClientEvent('d8-radio:panelState', src, key, st)
        end
    end
end

local function stopRadio(key)
    if not radios[key] then return end
    local wasBlock = radios[key].kind == 'block'
    radios[key] = nil
    pushToKnowers(key)
    updatePanels(key)
    if wasBlock then saveState() end
end

local function countRadios()
    local n = 0
    for _ in pairs(radios) do n = n + 1 end
    return n
end

-- =============================================================================
-- Opening the tuner
-- =============================================================================
local function openTuner(source, sess, title)
    sessions[source] = sess
    local st = panelState(sess.key)
    if not st.on then st.volume = sess.volume end
    TriggerClientEvent('d8-radio:openPanel', source, {
        key = sess.key,
        mode = sess.kind,
        title = title,
        state = st,
        stations = D8Radio.StationMenu(),
        maxVolume = D8Radio.Clamp(cfg('MaxVolume', 1.0), 0.05, 1.0),
    })
end

local function openBlockRadio(source, x, y, z, knownName)
    local bx, by, bz = math.floor(x), math.floor(y), math.floor(z)
    local center = { x = bx + 0.5, y = by + 0.5, z = bz + 0.5 }

    local ppos = getPlayerPos(source)
    if not ppos or D8Radio.Dist3(ppos, center) > cfg('MaxServerDistance', 6.0) then
        notifyPlayer(source, 'Move closer to the radio.', 'error')
        return false
    end

    local block = safeGetBlock(bx, by, bz)
    local blockName = (block and block.name) or knownName
    if not D8Radio.IsRadioBlock(blockName) then
        return false
    end

    if not canControlBlock(source, bx, by, bz) then
        notifyPlayer(source, 'Only the owner can use this radio.', 'error')
        return true
    end

    local key = D8Radio.BlockKey(bx, by, bz)
    openTuner(source, {
        key = key,
        kind = 'block',
        block = { x = bx, y = by, z = bz },
        blockName = blockName,
        volume = D8Radio.Clamp(cfg('DefaultVolume', 0.6), 0, 1),
    }, blockName)
    return true
end

RegisterNetEvent('d8-radio:requestOpen', {
    rate = 2,
    burst = 4,
    maxBytes = 128,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    local source = source
    if not openBlockRadio(source, x, y, z, nil) then
        notifyPlayer(source, 'That block is not a radio.', 'info')
    end
end)

RegisterNetEvent('d8-radio:requestCarOpen', {
    rate = 2,
    burst = 4,
    maxBytes = 32,
    args = {},
}, function()
    local source = source
    local vehicle, reason = checkCarAccess(source, nil)
    if not vehicle then
        notifyPlayer(source, reason, 'info')
        return
    end
    openTuner(source, {
        key = D8Radio.VehicleKey(vehicle.entityId),
        kind = 'vehicle',
        entity = vehicle.entityId,
        volume = D8Radio.Clamp(cfg('DefaultVolume', 0.6), 0, 1),
    }, vehicle.class or 'Vehicle')
end)

AddEventHandler('blockActivated', function(player, block)
    if cfg('OpenOnBlockActivate', true) == false then return end
    if type(player) ~= 'table' or type(block) ~= 'table' then return end
    if not D8Radio.IsRadioBlock(block.name) then return end
    if openBlockRadio(player.source, block.x, block.y, block.z, block.name) then
        if cfg('CancelVanillaActivate', true) ~= false then return true end
    end
end)

RegisterNetEvent('d8-radio:closed', {
    rate = 4,
    burst = 6,
    maxBytes = 32,
    args = {},
}, function()
    sessions[source] = nil
end)

-- =============================================================================
-- Controls (power, station, volume)
-- =============================================================================
RegisterNetEvent('d8-radio:control', {
    rate = 5,
    burst = 10,
    maxBytes = 512,
    args = { { type = 'string', max = 64 }, 'table' },
}, function(key, action)
    local source = source
    local sess = sessions[source]
    if not sess or sess.key ~= key then return end

    -- Re-check access: the player may have walked away or left the vehicle.
    local pos
    if sess.kind == 'block' then
        local b = sess.block
        pos = { x = b.x + 0.5, y = b.y + 0.5, z = b.z + 0.5 }
        local ppos = getPlayerPos(source)
        if not ppos or D8Radio.Dist3(ppos, pos) > cfg('MaxServerDistance', 6.0) + 2 then
            notifyPlayer(source, 'You are too far from the radio.', 'error')
            sessions[source] = nil
            TriggerClientEvent('d8-radio:closePanel', source)
            return
        end
        if not canControlBlock(source, b.x, b.y, b.z) then return end
    else
        local vehicle, reason = checkCarAccess(source, sess.entity)
        if not vehicle then
            notifyPlayer(source, reason, 'error')
            sessions[source] = nil
            TriggerClientEvent('d8-radio:closePanel', source)
            return
        end
        pos = vehicle.position
    end

    local maxVol = D8Radio.Clamp(cfg('MaxVolume', 1.0), 0.05, 1.0)
    local r = radios[key]

    if action.volume ~= nil then
        sess.volume = D8Radio.Clamp(action.volume, 0, maxVol)
    end

    if action.power == false then
        stopRadio(key)
        return
    end

    local stationId = action.station
    if stationId ~= nil and not D8Radio.FindStation(stationId) then
        return
    end

    if not r and (action.power == true or stationId ~= nil) then
        if countRadios() >= cfg('MaxActiveRadios', 48) then
            notifyPlayer(source, 'Too many radios are playing right now.', 'error')
            return
        end
        stationId = stationId or sess.lastStation or D8Radio.FirstStationId()
        if not stationId then
            notifyPlayer(source, 'No stations are configured.', 'error')
            return
        end
        local range = sess.kind == 'vehicle'
            and ((Config and Config.CarRadio and Config.CarRadio.Range) or 14)
            or cfg('Range', 24)
        r = {
            key = key,
            kind = sess.kind,
            pos = sess.kind == 'block' and pos or nil,
            block = sess.block,
            entity = sess.entity,
            lastPos = pos,
            station = stationId,
            volume = sess.volume,
            range = range,
            startedAt = GetGameTimer(),
            by = GetPlayerSteamId(source),
        }
        radios[key] = r
        sess.lastStation = stationId
        pushToNearby(key)
        updatePanels(key)
        if r.kind == 'block' then saveState() end
        return
    end

    if not r then
        TriggerClientEvent('d8-radio:panelState', source, key, { on = false, volume = sess.volume })
        return
    end

    local changed = false
    if stationId and stationId ~= r.station then
        r.station = stationId
        r.startedAt = GetGameTimer()
        sess.lastStation = stationId
        changed = true
    end
    if action.volume ~= nil and sess.volume ~= r.volume then
        r.volume = sess.volume
        changed = true
    end
    if changed then
        pushToKnowers(key)
        updatePanels(key)
        if r.kind == 'block' then saveState() end
    end
end)

-- =============================================================================
-- Range sync: send state to players coming into range, forget it when they leave
-- =============================================================================
RegisterNetEvent('d8-radio:hello', {
    rate = 1,
    burst = 2,
    maxBytes = 32,
    args = {},
}, function()
    -- The client (re)started this resource and has no streams: resend on next sync.
    known[source] = {}
end)

CreateThread(function()
    local lastBlockCheck = 0
    while true do
        Wait(math.max(500, tonumber(cfg('SyncIntervalMs', 2000)) or 2000))
        local now = GetGameTimer()

        -- Follow vehicles, drop radios whose vehicle is gone.
        local getVehicle = rawget(_G, 'GetVehicle')
        for key, r in pairs(radios) do
            if r.kind == 'vehicle' then
                local ok, v = false, nil
                if type(getVehicle) == 'function' then ok, v = pcall(getVehicle, r.entity) end
                if ok and type(v) == 'table' and v.position then
                    r.lastPos = v.position
                else
                    stopRadio(key)
                end
            end
        end

        -- Drop block radios whose block was picked up or destroyed.
        local checkEvery = math.max(2, tonumber(cfg('BlockCheckSeconds', 10)) or 10) * 1000
        if now - lastBlockCheck >= checkEvery then
            lastBlockCheck = now
            for key, r in pairs(radios) do
                if r.kind == 'block' then
                    local b = safeGetBlock(r.block.x, r.block.y, r.block.z)
                    -- nil means the chunk is not loaded: keep the radio.
                    if b and not D8Radio.IsRadioBlock(b.name) then
                        stopRadio(key)
                    end
                end
            end
        end

        local margin = cfg('StreamMargin', 16)
        local forget = cfg('ForgetMargin', 8)
        for _, src in ipairs(GetPlayers()) do
            local ppos = getPlayerPos(src)
            local set = known[src] or {}
            known[src] = set
            if ppos then
                for key, r in pairs(radios) do
                    local pos = radioPos(r)
                    if pos then
                        local d = D8Radio.Dist3(ppos, pos)
                        local reach = (r.range or 24) + margin
                        if not set[key] and d <= reach then
                            set[key] = true
                            sendState(src, key)
                        elseif set[key] and d > reach + forget then
                            set[key] = nil
                            TriggerClientEvent('d8-radio:state', src, key, nil)
                        end
                    end
                end
            end
            for key in pairs(set) do
                if not radios[key] then set[key] = nil end
            end
        end
    end
end)

-- =============================================================================
-- Lifecycle
-- =============================================================================
-- Car radios are not saved with the block radios (vehicle ids do not survive a
-- server reboot); they are only carried over a live restart of this resource.
local function restoreCarRadios(restarted)
    local ok, list = pcall(GetResourceKvp, KVP_CARS)
    pcall(DeleteResourceKvp, KVP_CARS)
    if not restarted or not ok or type(list) ~= 'table' then return end
    local getVehicle = rawget(_G, 'GetVehicle')
    if type(getVehicle) ~= 'function' then return end
    for _, e in ipairs(list) do
        if type(e) == 'table' and tonumber(e.entity) and D8Radio.FindStation(e.station) then
            local okV, v = pcall(getVehicle, e.entity)
            if okV and type(v) == 'table' and v.position then
                local key = D8Radio.VehicleKey(e.entity)
                radios[key] = {
                    key = key,
                    kind = 'vehicle',
                    entity = e.entity,
                    lastPos = v.position,
                    station = e.station,
                    volume = D8Radio.Clamp(e.volume, 0, 1),
                    range = tonumber(e.range) or ((Config and Config.CarRadio and Config.CarRadio.Range) or 14),
                    startedAt = GetGameTimer(),
                    by = e.by,
                }
            end
        end
    end
end

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    local cars = {}
    for _, r in pairs(radios) do
        if r.kind == 'vehicle' then
            cars[#cars + 1] = { entity = r.entity, station = r.station, volume = r.volume, range = r.range, by = r.by }
        end
    end
    if #cars > 0 then pcall(SetResourceKvp, KVP_CARS, cars) end
end)

AddEventHandler('onResourceStart', function(name, restarted)
    if name ~= GetCurrentResourceName() then return end
    restoreCarRadios(restarted == true)
    if cfg('PersistState', true) == false then return end
    local ok, list = pcall(GetResourceKvp, KVP_KEY)
    if not ok or type(list) ~= 'table' then return end
    for _, e in ipairs(list) do
        if type(e) == 'table' and type(e.block) == 'table' and D8Radio.FindStation(e.station) then
            local b = e.block
            local key = D8Radio.BlockKey(b.x, b.y, b.z)
            radios[key] = {
                key = key,
                kind = 'block',
                pos = { x = b.x + 0.5, y = b.y + 0.5, z = b.z + 0.5 },
                block = { x = b.x, y = b.y, z = b.z },
                station = e.station,
                volume = D8Radio.Clamp(e.volume, 0, 1),
                range = cfg('Range', 24),
                startedAt = GetGameTimer(),
                by = e.by,
            }
        end
    end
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

AddEventHandler('vehicleExited', function(player, vehicle)
    local src = type(player) == 'table' and player.source or player
    local sess = src and sessions[src]
    if sess and sess.kind == 'vehicle' then
        sessions[src] = nil
        TriggerClientEvent('d8-radio:closePanel', src)
    end
end)

-- =============================================================================
-- Exports
-- =============================================================================
exports('GetActiveRadios', function()
    local out = {}
    for key, r in pairs(radios) do out[key] = clientState(r) end
    return out
end)

exports('StopRadio', function(key)
    stopRadio(key)
end)

exports('StopBlockRadio', function(x, y, z)
    stopRadio(D8Radio.BlockKey(x, y, z))
end)
