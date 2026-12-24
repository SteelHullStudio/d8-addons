-- d8-sit server controller: validates seat requests, places the player on the seat or bed (shared/furniture.lua),
-- tracks occupied seats, and drives Day8Core's pose natives (0.7.156+; real seated and lying poses in newer cores).

local warnedMissingApi = false
local checkedCore = false
local activeSeats = {}    -- source -> { key, pose, pos = {x,y,z}, yaw, blockName, back, request, ... }
local occupiedByKey = {}  -- seat key (one per seat of a sofa, per sleeping place of a bed) -> source

local function hasPoseNatives()
    local setPose = rawget(_G, 'SetPlayerPose')
    local clearPose = rawget(_G, 'ClearPlayerPose')
    if type(setPose) ~= 'function' or type(clearPose) ~= 'function' then
        if not warnedMissingApi then
            warnedMissingApi = true
            print('[d8-sit] Warning: SetPlayerPose/ClearPlayerPose natives not found. Requires Day8Core 0.7.156+.')
        end
        return false
    end
    return true
end

local function notifyPlayer(source, text, kind)
    if Config and Config.ShowNotifications == false then return end
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(source, text, { type = kind or 'info', seconds = 3 })
    else
        SendChatMessage(source, '[d8-sit] ' .. text)
    end
end

local getPlayerPos, dist3

-- The game stops moving the body of a player in first person: it stays (unseen) in the pose of that moment. Straight
-- out of a seat that can be with the head in front of the camera, and then GetAimTarget finds only the player's own body:
-- G and every other look-at key stop working until the next pose. Standing up straight for a moment prevents it.
local function straighten(source)
    local play = rawget(_G, 'PlayAnimation')
    local p = GetPlayer(source)
    if type(play) ~= 'function' or not p or not p.entityId then return end
    -- not over an emote that goes on (a coffee started on the sofa)
    local ok, emote = pcall(function() return exports['d8-emotes']:GetActiveEmote(source) end)
    if ok and emote then return end
    pcall(play, p.entityId, 'd8-sit:anims/stand.json#stand', { loop = true, duration = 0.4 })
end

-- Where standing up puts the player: where they stood before sitting, a spot beside the furniture instead of on it. Or
-- nil: they stay at the seat.
local function backOf(seat)
    if not seat.back or (Config and Config.StandBack == false) then return nil end
    if dist3(seat.back, seat.pos) > ((Config and Config.StandBackDistance) or 4.5) then return nil end
    return { x = seat.back.x, y = seat.back.y, z = seat.back.z }
end

-- The pose's own anchor moves them: a teleport (SetPlayerPosition) would raise playerSpawned for every resource. The
-- player's own game does the same in the frame of the key (standUp in client/main.lua).
local function putBack(source, seat)
    local back = backOf(seat)
    if back then pcall(rawget(_G, 'SetPlayerPose'), source, 'sit', back, seat.yaw, { floor = back.y }) end
end

-- how: nil = back beside the furniture; 'moved' = they are somewhere else already (a teleport) and stay there;
-- 'gone' = they died or left the game
local function releaseSeat(source, silent, how)
    local seat = activeSeats[source]
    if not seat then return false end

    if occupiedByKey[seat.key] == source then
        occupiedByKey[seat.key] = nil
    end
    activeSeats[source] = nil

    if hasPoseNatives() then
        if how ~= 'gone' then straighten(source) end
        if not how then putBack(source, seat) end
        local clearPose = rawget(_G, 'ClearPlayerPose')
        pcall(clearPose, source)
    end

    TriggerClientEvent('d8-sit:poseState', source, { active = false })
    if not silent then
        notifyPlayer(source, 'Stood up.', 'info')
    end
    return true
end

function getPlayerPos(source)
    local p = GetPlayer(source)
    if p and p.position then
        return p.position
    end
    -- GetEntityCoords is a client native; only use it where a server has it
    local coords = rawget(_G, 'GetEntityCoords')
    if p and p.entityId and type(coords) == 'function' then
        return coords(p.entityId)
    end
    return nil
end

function dist3(a, b)
    local dx = (a.x or 0) - (b.x or 0)
    local dy = (a.y or 0) - (b.y or 0)
    local dz = (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- The shape info from the client (GetBlockBounds as numbers) is only used when the server can confirm it: the parent
-- block carries the same name and the aimed block lies inside the bounds. The rotation itself only turns the seat.
local function checkedShape(blockName, bx, by, bz, shape)
    if type(shape) ~= 'table' then return nil end
    local getBlock = rawget(_G, 'GetBlock')
    local px, py, pz = tonumber(shape.px), tonumber(shape.py), tonumber(shape.pz)
    if not px or not py or not pz then return nil end
    if type(getBlock) == 'function' then
        local parent = getBlock(math.floor(px), math.floor(py), math.floor(pz))
        if not parent or parent.name ~= blockName then return nil end
    end
    local sx, sz, sy = tonumber(shape.sx) or 1, tonumber(shape.sz) or 1, tonumber(shape.sy) or 1
    -- the game's largest seat is a 3-block sofa; a bigger "shape" would let a game seat itself metres away
    if sx > 4 or sz > 4 or sy > 3 or sx <= 0 or sz <= 0 then return nil end
    local cx, cz = tonumber(shape.cx), tonumber(shape.cz)
    if not cx or not cz then return nil end
    if math.abs((bx + 0.5) - cx) > sx / 2 + 0.01 or math.abs((bz + 0.5) - cz) > sz / 2 + 0.01 then return nil end
    local floor = tonumber(shape.floor) or by
    if math.abs(floor - by) > 2 then floor = by end
    local mminy = tonumber(shape.mminy)
    if mminy and math.abs(mminy - floor) > 1 then mminy = nil end
    return {
        rot = tonumber(shape.rot) or 0, cx = cx, cz = cz, floor = floor,
        sx = sx, sy = sy, sz = sz, px = px, py = py, pz = pz, mminy = mminy,
    }
end

-- A test for D8Sit.Place: is someone else at that seat (or in its way)?
local function takenFor(source)
    return function(key)
        if Config and Config.PreventDoubleOccupancy == false then return false end
        for held, holder in pairs(occupiedByKey) do
            if holder ~= source and D8Sit.KeysClash(held, key) and GetPlayer(holder) then return true end
        end
        return false
    end
end

-- Client requests to sit or lie on a targeted block.
local function poseAt(source, blockName, bx, by, bz, heading, preferredMode, shape, seatNo)
    if not hasPoseNatives() then
        notifyPlayer(source, 'Seating requires Day8Core 0.7.156 or newer.', 'error')
        return
    end

    if preferredMode ~= nil and preferredMode ~= 'sit' and preferredMode ~= 'lie' then
        preferredMode = nil
    end
    bx, by, bz = math.floor(bx), math.floor(by), math.floor(bz)

    -- someone who changes seats still stands up where they first came from
    local ppos = getPlayerPos(source)
    local prev = activeSeats[source]
    local back = prev and prev.back or (ppos and { x = ppos.x, y = ppos.y, z = ppos.z }) or nil

    local taken = takenFor(source)
    local checked = checkedShape(blockName, bx, by, bz, shape)
    local opts = { taken = taken, seat = seatNo }
    if not seatNo and Config and Config.UseNextFreeSeat == false then opts.taken = nil end
    local place, why = D8Sit.Place(blockName, { x = bx, y = by, z = bz }, checked, preferredMode, heading, back or ppos, opts)
    if place and not opts.taken and taken(place.key) then place, why = nil, 'taken' end
    if not place and why == 'taken' then
        notifyPlayer(source, 'Someone is already using that spot.', 'error')
        return
    end
    if not place and why == 'no such seat' then
        notifyPlayer(source, 'This furniture has no seat with that number.', 'error')
        return
    end
    if not place then
        notifyPlayer(source, why == 'too short to lie down on' and 'That is too short to lie down on.' or 'You cannot sit or lie on that block.', 'error')
        return
    end

    local maxDist = (Config and Config.MaxServerDistance) or 4.5
    local anchor = { x = place.x, y = place.y, z = place.z }
    -- The seat must belong to the block the server found: never a spot metres away (through a wall or a floor).
    local hx, hz = anchor.x - (bx + 0.5), anchor.z - (bz + 0.5)
    if hx * hx + hz * hz > 2.6 * 2.6 or anchor.y < by - 2.5 or anchor.y > by + 2.5 then
        notifyPlayer(source, 'You cannot sit or lie on that block.', 'error')
        return
    end
    if not ppos or dist3(ppos, anchor) > maxDist then
        notifyPlayer(source, 'Move closer to use that seat.', 'error')
        return
    end

    local key = place.key
    local setPose = rawget(_G, 'SetPlayerPose')
    -- options: the floor (the legs put the feet flat on it) and how far the upper body leans back (Day8Core 0.7.189+);
    -- only what has a value, as some natives refuse an option that is there but nil
    local options = { floor = place.floor }
    if place.lean then options.lean = place.lean end
    local ok, res, err = pcall(setPose, source, place.pose, anchor, place.yaw, options)
    if not ok or res == false then
        notifyPlayer(source, tostring(err or res or 'Could not apply pose.'), 'error')
        return
    end
    -- the seat this player had before is free again
    if prev and occupiedByKey[prev.key] == source then occupiedByKey[prev.key] = nil end
    -- Only Day8Core 0.7.189+ keeps options.lean (the fitted seated pose: feet on the floor, hands on the thighs);
    -- an older core still seats the player, less well. Say so once in the server log.
    if not checkedCore and place.pose == 'sit' and place.lean ~= nil then
        checkedCore = true
        local getPose = rawget(_G, 'GetPlayerPose')
        local got = type(getPose) == 'function' and getPose(source) or nil
        if type(got) == 'table' and got.lean == nil then
            print('[d8-sit] This Day8Core is older than 0.7.189: players do not sit as well as they could. Update Day8Core for the fitted poses.')
        end
    end

    activeSeats[source] = {
        key = key,
        pose = place.pose,
        pos = anchor,
        yaw = place.yaw,
        blockName = blockName,
        back = back,
        index = place.index,
        count = place.count,
        since = os.time(),
        resting = true,
        request = { bx, by, bz, heading, place.pose, shape },
    }
    occupiedByKey[key] = source

    TriggerClientEvent('d8-sit:poseState', source, {
        active = true,
        pose = place.pose,
        pos = anchor,
        yaw = place.yaw,
        blockName = blockName,
        index = place.index,
        count = place.count,
        back = backOf(activeSeats[source]),
    })

    if prev then return end
    notifyPlayer(source, place.pose == 'lie' and 'Lying down.' or 'Sitting down.', 'success')
end

RegisterNetEvent('d8-sit:requestPose', {
    rate = 3,
    burst = 6,
    maxBytes = 1024,
    args = { 'string', 'number', 'number', 'number', 'number', 'string?', { type = 'table', max = 12, optional = true } },
}, function(blockName, bx, by, bz, heading, preferredMode, shape)
    local source = source
    -- the block must really be there (the client only says what it aimed at)
    local getBlock = rawget(_G, 'GetBlock')
    if type(getBlock) == 'function' then
        local b = getBlock(math.floor(bx), math.floor(by), math.floor(bz))
        if not b or b.name ~= blockName then
            notifyPlayer(source, 'There is no seat there.', 'error')
            return
        end
    end
    poseAt(source, blockName, bx, by, bz, heading, preferredMode, shape)
end)

-- A seat chosen by a script instead of by aiming (exports SitAt on the client): the server reads the block itself.
RegisterNetEvent('d8-sit:requestPoseAt', {
    rate = 3,
    burst = 6,
    maxBytes = 1024,
    args = { 'number', 'number', 'number', 'number', 'string?', { type = 'table', max = 12, optional = true } },
}, function(bx, by, bz, heading, preferredMode, shape)
    local source = source
    local getBlock = rawget(_G, 'GetBlock')
    local b = type(getBlock) == 'function' and getBlock(math.floor(bx), math.floor(by), math.floor(bz)) or nil
    if not b or type(b.name) ~= 'string' then
        notifyPlayer(source, 'There is no seat there.', 'error')
        return
    end
    poseAt(source, b.name, bx, by, bz, heading, preferredMode, shape)
end)

-- Another seat of the same furniture: its number, or 0 for the next free one.
local function changeSeat(source, number)
    local seat = activeSeats[source]
    if not seat then
        notifyPlayer(source, 'You are not sitting.', 'info')
        return false
    end
    local r = seat.request
    local count = seat.count or 1
    local taken = takenFor(source)
    if number > 0 then
        if number == seat.index then return true end
        poseAt(source, seat.blockName, r[1], r[2], r[3], r[4], r[5], r[6], number)
        return activeSeats[source] ~= seat
    end
    for step = 1, count - 1 do
        local try = (seat.index - 1 + step) % count + 1
        -- quietly past the taken ones
        local place = D8Sit.Place(seat.blockName, { x = r[1], y = r[2], z = r[3] }, checkedShape(seat.blockName, r[1], r[2], r[3], r[6]),
            r[5], r[4], seat.back, { seat = try, taken = taken })
        if place then
            poseAt(source, seat.blockName, r[1], r[2], r[3], r[4], r[5], r[6], try)
            return activeSeats[source] ~= seat
        end
    end
    notifyPlayer(source, 'There is no other free seat here.', 'info')
    return false
end

RegisterNetEvent('d8-sit:changeSeat', {
    rate = 3,
    burst = 6,
    maxBytes = 64,
    args = { 'integer' },
}, function(number)
    local source = source
    if number < 0 or number > 32 then return end
    changeSeat(source, number)
end)

-- The player's game says whether resting does something now (enough food and water).
RegisterNetEvent('d8-sit:resting', {
    rate = 2,
    burst = 4,
    maxBytes = 32,
    args = { 'boolean' },
}, function(on)
    local source = source
    if activeSeats[source] then activeSeats[source].resting = on == true end
end)

-- Timed injuries (a sprain, a break) heal faster at rest: every second of rest counts extra, and the injury goes when
-- the time gained is as long as what is left of it. The game keeps the time left in counters only the client can read
-- (GetLocalPlayerCVar), so the client reports them; the rest itself is counted here.
local REST_STEP = 5
local credit = {} -- [source] = { [buff] = seconds gained }, kept when they stand up for a moment
local injuryLeft = {} -- [source] = { leg = seconds, arm = seconds }

RegisterNetEvent('d8-sit:injuries', {
    rate = 1,
    burst = 3,
    maxBytes = 64,
    args = { 'number', 'number' },
}, function(leg, arm)
    local source = source
    if not activeSeats[source] then return end
    local before, now = injuryLeft[source] or {}, {}
    for part, left in pairs({ leg = leg, arm = arm }) do
        if left > 0 and left < 86400 then
            now[part] = left
            -- much longer than before: a new injury, which starts from nothing
            if left > (before[part] or 0) + 60 and credit[source] then
                for name in pairs(credit[source]) do
                    if name:lower():find('^buff' .. part) then credit[source][name] = nil end
                end
            end
        end
    end
    injuryLeft[source] = now
end)

local function injurySecondsLeft(source, buff)
    local left = tonumber(buff.secondsLeft)
    if left then return left end
    local part = tostring(buff.name):lower():match('^buff(leg)') or tostring(buff.name):lower():match('^buff(arm)')
    return part and injuryLeft[source] and injuryLeft[source][part]
end

CreateThread(function()
    while true do
        Wait(REST_STEP * 1000)
        local rest = Config and Config.Rest
        local buffsFn, removeFn = rawget(_G, 'GetPlayerBuffs'), rawget(_G, 'RemovePlayerBuff')
        if type(rest) == 'table' and rest.Enabled and type(buffsFn) == 'function' and type(removeFn) == 'function' then
            for source, seat in pairs(activeSeats) do
                local factor = tonumber(seat.pose == 'lie' and rest.InjuryLie or rest.InjurySit) or 0
                if factor > 0 and seat.resting and os.time() - seat.since >= (tonumber(rest.Delay) or 0) then
                    local ok, buffs = pcall(buffsFn, source)
                    local gained = credit[source] or {}
                    credit[source] = gained
                    for _, b in ipairs(ok and type(buffs) == 'table' and buffs or {}) do
                        local left = b.kind == 'injury' and injurySecondsLeft(source, b)
                        if left and left > 0 then
                            gained[b.name] = (gained[b.name] or 0) + REST_STEP * factor
                            if gained[b.name] >= left then
                                gained[b.name] = nil
                                pcall(removeFn, source, b.name)
                                notifyPlayer(source, (b.label or 'Your injury') .. ' has healed while resting.', 'success')
                            end
                        end
                    end
                end
            end
        end
    end
end)

-- The furniture was picked up or destroyed: nobody stays sitting in the air.
CreateThread(function()
    while true do
        Wait(1000)
        local getBlock = rawget(_G, 'GetBlock')
        if type(getBlock) == 'function' then
            local gone = {}
            for source, seat in pairs(activeSeats) do
                local r = seat.request
                local ok, b = pcall(getBlock, r[1], r[2], r[3])
                if ok and (not b or b.name ~= seat.blockName) then gone[#gone + 1] = source end
            end
            for _, source in ipairs(gone) do releaseSeat(source, true) end
        end
    end
end)

-- Client requests to stand up. away = the player is not at the seat any more (staff teleported them): not back to it.
RegisterNetEvent('d8-sit:requestStand', {
    rate = 5,
    burst = 8,
    maxBytes = 64,
    args = { 'boolean?' },
}, function(away)
    local source = source
    releaseSeat(source, false, away == true and 'moved' or nil)
end)

-- The player died on the seat (their own game says so: not every death raises playerDied)
RegisterNetEvent('d8-sit:died', { rate = 1, burst = 2, maxBytes = 32, args = {} }, function()
    local source = source
    releaseSeat(source, true, 'gone')
end)

-- Sync with core pose change event (e.g. if player jumped or another resource cleared pose).
AddEventHandler('playerPoseChanged', function(src, pose)
    if not src then return end
    if (pose == nil or pose == '' or pose == 'stand' or pose == 'none') and activeSeats[src] then
        local seat = activeSeats[src]
        if occupiedByKey[seat.key] == src then
            occupiedByKey[seat.key] = nil
        end
        activeSeats[src] = nil
        TriggerClientEvent('d8-sit:poseState', src, { active = false })
    end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then credit[src], injuryLeft[src] = nil, nil end
    if src and activeSeats[src] then
        releaseSeat(src, true, 'gone')
    end
end)

AddEventHandler('playerDied', function(player)
    local src = type(player) == 'table' and player.source or player
    if src and activeSeats[src] then
        releaseSeat(src, true, 'gone')
    end
end)

-- The pose lives in Day8Core, not here: if this resource stops (live ensure) while
-- someone is seated, nobody would release it and the player stays stuck in the pose.
AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if not hasPoseNatives() then return end
    local clearPose = rawget(_G, 'ClearPlayerPose')
    for src, seat in pairs(activeSeats) do
        putBack(src, seat)
        pcall(clearPose, src)
    end
end)

-- Public server exports
exports('GetPlayerSeat', function(source)
    return activeSeats[source]
end)

exports('IsPlayerSitting', function(source)
    return activeSeats[source] ~= nil
end)

exports('ChangeSeat', function(source, number)
    return changeSeat(source, math.max(0, math.floor(tonumber(number) or 0)))
end)

exports('ForceStand', function(source)
    return releaseSeat(source, true)
end)
