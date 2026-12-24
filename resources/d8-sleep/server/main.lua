-- d8-sleep server: who sleeps, whether the night may pass, and the jump to the morning.
--
-- What the skipped hours do: the clock jumps like the game's own settime command. Food, water and stamina run on
-- real time in the game, so a skipped night costs nothing; workstations (forges, campfires) and crafting queues run
-- on real time too, so they are not further either. Whatever counts world hours (the next air drop, crop growth)
-- sees the jump as hours that passed. Scripts that want a cost for sleeping listen to d8-sleep:nightSkipped.

local T = Config.Texts or {}
local sleepers = {}      -- source -> { x, y, z, bed, since }
local joinedAt = {}      -- source -> GetGameTimer() at the join
local blockers = {}      -- id -> reason, from BlockSkip (other resources)
local night = nil        -- the last state told to the players
local lastCounter = nil  -- the last counter told to the players
local skipping = false

local function text(key, values) return D8Sleep.Fill(T[key] or key, values) end
local function tell(source, key, kind, values) Notify(source, text(key, values), { type = kind or 'info', seconds = 4 }) end

local function bedKey(x, y, z) return ('bed:%d,%d,%d'):format(math.floor(x), math.floor(y), math.floor(z)) end

-- A large bed (bed02, bunkBed) fills several cells; its owner is stored under the base cell, where the game places it
-- and where blockPlaced and blockDestroyed report it. Any other cell of it is brought to that base cell.
local function baseCell(x, y, z)
    x, y, z = math.floor(x), math.floor(y), math.floor(z)
    local st = GetBlockState and GetBlockState(x, y, z)
    local p = type(st) == 'table' and st.parent
    if type(p) == 'table' and p.x then return math.floor(p.x), math.floor(p.y), math.floor(p.z) end
    return x, y, z
end

local function account(source)
    local p = GetPlayer(source)
    return p and (p.steamId or p.name) or nil
end

-- The players that count: in the world, not held, not just joined.
local function counted()
    local list = {}
    local now = GetGameTimer()
    local grace = (tonumber(Config.IgnoreJoinedSeconds) or 0) * 1000
    for _, src in ipairs(GetPlayers()) do
        local p = GetPlayer(src)
        if p and p.entityId and p.entityId >= 0 and (joinedAt[src] == nil or now - joinedAt[src] >= grace or sleepers[src]) then
            list[#list + 1] = src
        end
    end
    return list
end

local function countSleepers()
    local n = 0
    for _ in pairs(sleepers) do n = n + 1 end
    return n
end

local function firstBlocker()
    local ids = {}
    for id in pairs(blockers) do ids[#ids + 1] = id end
    table.sort(ids)
    if ids[1] then return blockers[ids[1]] end
    return nil
end

local function bloodMoonNow()
    if not Config.BlockOnBloodMoon then return false end
    local day, hour = GetWorldTime()
    return D8Sleep.BloodMoonNight(day, hour, IsBloodMoon(), GetBloodMoonDay())
end

local function enemyNear(pos)
    local r = tonumber(Config.EnemyRadius) or 0
    if r <= 0 then return false end
    local list = GetEntitiesInArea({ pos.x, pos.y, pos.z }, r, Config.EnemyKinds or { 'zombie' })
    return list ~= nil and #list > 0
end

local function isNightNow()
    local _, hour = GetWorldTime()
    return D8Sleep.IsNight(hour, Config.SleepFrom or 21, Config.SleepUntil or 4)
end

-- Why a player cannot lie down now (a text key), or nil.
local function whyNot()
    if not isNightNow() then return 'NotNight' end
    if bloodMoonNow() then return 'BloodMoon' end
    if firstBlocker() then return 'Blocked' end
    return nil
end

local function broadcastCounter(force)
    local players = #counted()
    local n = countSleepers()
    local needed = D8Sleep.Needed(players, Config.SleepShare)
    local key = n .. '/' .. needed .. '/' .. players
    if not force and key == lastCounter then return end
    lastCounter = key
    TriggerClientEvent('d8-sleep:counter', -1, n, needed, players)
end

local function wake(source, why)
    local s = sleepers[source]
    if not s then return end
    sleepers[source] = nil
    if Config.LieDown then ClearPlayerPose(source) end
    TriggerClientEvent('d8-sleep:sleeping', source, false)
    if why == 'woken' then tell(source, 'Woken', 'error') end
    TriggerEvent('d8-sleep:stopped', source, why or 'up')
end

local function wakeAll(why)
    local list = {}
    for src in pairs(sleepers) do list[#list + 1] = src end
    for _, src in ipairs(list) do wake(src, why) end
end

-- The jump to the morning, after the fade to black.
local function skip(reason, by)
    if skipping then return false end
    skipping = true
    local outMs = tonumber(Config.FadeOutMs) or 1500
    TriggerClientEvent('d8-sleep:fade', -1, outMs, tonumber(Config.FadeInMs) or 1500)
    SetTimeout(outMs, function()
        local day, hour, minute = GetWorldTime()
        local toDay, toHour = D8Sleep.WakeTime(day, hour, Config.WakeHour or 6)
        local wakeMinute = Config.WakeMinute or 0
        SetWorldTimeOfDay(toHour, wakeMinute, toDay)
        wakeAll('morning')
        local time = ('%02d:%02d'):format(toHour, wakeMinute)
        Notify(-1, text(by and 'SkippedBy' or 'Skipped', { time = time }), { type = 'success', seconds = 5 })
        TriggerClientEvent('d8-sleep:morning', -1, time)
        TriggerEvent('d8-sleep:nightSkipped', { fromDay = day, fromHour = hour, fromMinute = minute,
            toDay = toDay, toHour = toHour, toMinute = wakeMinute, reason = reason, by = by })
        skipping = false
        broadcastCounter(true)
    end)
    return true
end

local function checkSkip()
    if skipping then return end
    local n = countSleepers()
    if n == 0 then return end
    if whyNot() then return end
    if n >= D8Sleep.Needed(#counted(), Config.SleepShare) then skip('slept') end
end

-- A player asks to lie down on the bed at x, y, z.
local function lie(source, x, y, z)
    if sleepers[source] or skipping then return end
    local why = whyNot()
    if why then return tell(source, why, 'error', { reason = firstBlocker() }) end
    x, y, z = baseCell(x, y, z)
    local b = GetBlock(x, y, z)
    if not b or not D8Sleep.IsBed(b.name, Config.BedPrefixes, Config.ExtraBeds) then return end
    local p = GetPlayer(source)
    if not p then return end
    local dx, dy, dz = p.position.x - (x + 0.5), p.position.y - y, p.position.z - (z + 0.5)
    local reach = (tonumber(Config.MaxDistance) or 3) + 1
    if dx * dx + dy * dy + dz * dz > reach * reach then return tell(source, 'TooFar', 'error') end
    if Config.OwnBedOnly then
        local owner = GetResourceKvp(bedKey(x, y, z))
        if owner and owner ~= account(source) then return tell(source, 'NotYourBed', 'error') end
    end
    if enemyNear(p.position) then return tell(source, 'Enemies', 'error') end
    sleepers[source] = { x = x, y = y, z = z, bed = b.name, since = GetGameTimer() }
    if Config.LieDown then
        SetPlayerPose(source, 'lie', { x = x + 0.5, y = y + D8Sleep.LieHeight(b.name), z = z + 0.5 })
    end
    TriggerClientEvent('d8-sleep:sleeping', source, true)
    TriggerEvent('d8-sleep:started', source, { x = x, y = y, z = z, bed = b.name })
    broadcastCounter()
    checkSkip()
end

RegisterNetEvent('d8-sleep:lie', { rate = 2, burst = 4, maxBytes = 128, args = { 'number', 'number', 'number' } }, function(x, y, z)
    lie(source, x, y, z)
end)

RegisterNetEvent('d8-sleep:getUp', { rate = 2, burst = 4, maxBytes = 32, args = {} }, function()
    local src = source
    if sleepers[src] then wake(src, 'up'); broadcastCounter() end
end)

RegisterNetEvent('d8-sleep:hello', { rate = 1, burst = 3, maxBytes = 32, args = {} }, function()
    local src = source
    TriggerClientEvent('d8-sleep:night', src, night == true)
    lastCounter = nil
    broadcastCounter()
end)

-- Own beds: whoever places a bed while d8-sleep runs owns it; breaking it frees the place.
AddEventHandler('blockPlaced', function(src, block)
    if not Config.OwnBedOnly or type(block) ~= 'table' or not D8Sleep.IsBed(block.name, Config.BedPrefixes, Config.ExtraBeds) then return end
    local who = src and src > 0 and account(src)
    if who then SetResourceKvp(bedKey(baseCell(block.x, block.y, block.z)), who) end
end)

AddEventHandler('blockDestroyed', function(src, block)
    if type(block) == 'table' and D8Sleep.IsBed(block.name, Config.BedPrefixes, Config.ExtraBeds) then
        DeleteResourceKvp(bedKey(baseCell(block.x, block.y, block.z)))
    end
end)

AddEventHandler('playerJoined', function(player)
    local src = tonumber(type(player) == 'table' and player.source or player)
    if src then joinedAt[src] = GetGameTimer() end
end)

-- Killed in bed (or anywhere while counted as asleep): awake at once, not when the body moves.
AddEventHandler('playerDied', function(player)
    local src = tonumber(type(player) == 'table' and player.source or player)
    if not (src and sleepers[src]) then return end
    wake(src, 'died')
    broadcastCounter()
end)

AddEventHandler('playerDropped', function(player)
    local src = tonumber(type(player) == 'table' and player.source or player)
    if not src then return end
    joinedAt[src] = nil
    sleepers[src] = nil
    broadcastCounter()
    checkSkip()
end)

AddEventHandler('bloodMoonStarted', function()
    if Config.BlockOnBloodMoon then wakeAll('bloodmoon') end
end)

if Config.SkipCommand then
    RegisterCommand(Config.SkipCommand, function(src)
        if src > 0 and not IsPlayerAceAllowed(src, Config.SkipAce or 'd8sleep.skipnight') then
            return tell(src, 'Blocked', 'error', { reason = 'no permission' })
        end
        if not isNightNow() then
            if src > 0 then tell(src, 'NotNight', 'error') else print('[d8-sleep] it is not night') end
            return
        end
        local who = src > 0 and (GetPlayer(src) or {}).name or 'console'
        skip('command', who)
    end, { help = 'Skip the night for every player' })
end

-- Every two seconds: night or day, sleepers still in bed and safe, enough asleep. Nothing else runs.
CreateThread(function()
    while true do
        local now = isNightNow()
        if now ~= night then
            night = now
            if not now then wakeAll('day') end
            TriggerClientEvent('d8-sleep:night', -1, now)
        end
        if next(sleepers) then
            for src, s in pairs(sleepers) do
                local p = GetPlayer(src)
                if not p then
                    sleepers[src] = nil
                else
                    local dx, dz = p.position.x - (s.x + 0.5), p.position.z - (s.z + 0.5)
                    if dx * dx + dz * dz > 6.25 then wake(src, 'left')
                    elseif enemyNear(p.position) then wake(src, 'woken') end
                end
            end
            if Config.BlockOnBloodMoon and bloodMoonNow() then wakeAll('bloodmoon') end
            broadcastCounter()
            checkSkip()
        end
        Wait(2000)
    end
end)

-- For other scripts.
exports('IsNight', function() return isNightNow() end)
exports('IsSleeping', function(src) return sleepers[src] ~= nil end)
exports('GetSleepers', function()
    local list = {}
    for src in pairs(sleepers) do list[#list + 1] = src end
    table.sort(list)
    return list
end)
exports('GetNeeded', function() return D8Sleep.Needed(#counted(), Config.SleepShare) end)
exports('CanSleep', function() local why = whyNot(); return why == nil, why and text(why, { reason = firstBlocker() }) end)
exports('SkipNight', function(reason) return skip(reason or 'script', 'script') end)
exports('WakePlayer', function(src) wake(src, 'woken') end)
-- Another resource can keep the night from passing (d8-alwaysnight: there is no night to skip).
exports('BlockSkip', function(id, reason) blockers[tostring(id)] = tostring(reason or id); wakeAll('blocked') end)
exports('UnblockSkip', function(id) blockers[tostring(id)] = nil end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then
        blockers[name] = nil
        return
    end
    for src in pairs(sleepers) do if Config.LieDown then ClearPlayerPose(src) end end
end)
