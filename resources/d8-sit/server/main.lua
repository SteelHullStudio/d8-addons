-- d8-sit server controller: validates seat requests, places the player on the seat or bed (shared/furniture.lua),
-- tracks occupied seats, and drives Day8Core's pose natives (0.7.156+; real seated and lying poses in newer cores).

local warnedMissingApi = false
local checkedCore = false
local activeSeats = {}    -- source -> { key, pose, pos = {x,y,z}, yaw, blockName }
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

local function releaseSeat(source, silent)
    local seat = activeSeats[source]
    if not seat then return false end

    if occupiedByKey[seat.key] == source then
        occupiedByKey[seat.key] = nil
    end
    activeSeats[source] = nil

    if hasPoseNatives() then
        local clearPose = rawget(_G, 'ClearPlayerPose')
        pcall(clearPose, source)
    end

    TriggerClientEvent('d8-sit:poseState', source, { active = false })
    if not silent then
        notifyPlayer(source, 'Stood up.', 'info')
    end
    return true
end

local function getPlayerPos(source)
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

local function dist3(a, b)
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

-- Client requests to sit or lie on a targeted block.
local function poseAt(source, blockName, bx, by, bz, heading, preferredMode, shape)
    if not hasPoseNatives() then
        notifyPlayer(source, 'Seating requires Day8Core 0.7.156 or newer.', 'error')
        return
    end

    if preferredMode ~= nil and preferredMode ~= 'sit' and preferredMode ~= 'lie' then
        preferredMode = nil
    end
    bx, by, bz = math.floor(bx), math.floor(by), math.floor(bz)

    local ppos = getPlayerPos(source)
    local place, why = D8Sit.Place(blockName, { x = bx, y = by, z = bz }, checkedShape(blockName, bx, by, bz, shape),
        preferredMode, heading, ppos)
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
    if (not Config or Config.PreventDoubleOccupancy ~= false) then
        local holder = occupiedByKey[key]
        if holder and holder ~= source and GetPlayer(holder) then
            notifyPlayer(source, 'Someone is already using that spot.', 'error')
            return
        end
    end

    -- Clear any previous seat held by this player.
    if activeSeats[source] then
        local prev = activeSeats[source]
        if occupiedByKey[prev.key] == source then
            occupiedByKey[prev.key] = nil
        end
    end

    local setPose = rawget(_G, 'SetPlayerPose')
    -- options: the floor (the legs put the feet flat on it) and how far the upper body leans back (Day8Core 0.7.189+)
    local ok, res, err = pcall(setPose, source, place.pose, anchor, place.yaw, { floor = place.floor, lean = place.lean })
    if not ok or res == false then
        notifyPlayer(source, tostring(err or res or 'Could not apply pose.'), 'error')
        return
    end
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
    }
    occupiedByKey[key] = source

    TriggerClientEvent('d8-sit:poseState', source, {
        active = true,
        pose = place.pose,
        pos = anchor,
        yaw = place.yaw,
        blockName = blockName,
    })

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

-- Client requests to stand up.
RegisterNetEvent('d8-sit:requestStand', {
    rate = 5,
    burst = 8,
    maxBytes = 64,
    args = {},
}, function()
    local source = source
    releaseSeat(source, false)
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
    if src and activeSeats[src] then
        releaseSeat(src, true)
    end
end)

AddEventHandler('playerDied', function(player)
    local src = type(player) == 'table' and player.source or player
    if src and activeSeats[src] then
        releaseSeat(src, true)
    end
end)

-- The pose lives in Day8Core, not here: if this resource stops (live ensure) while
-- someone is seated, nobody would release it and the player stays stuck in the pose.
AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if not hasPoseNatives() then return end
    local clearPose = rawget(_G, 'ClearPlayerPose')
    for src in pairs(activeSeats) do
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

exports('ForceStand', function(source)
    return releaseSeat(source, true)
end)
