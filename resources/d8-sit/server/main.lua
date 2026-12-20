-- d8-sit server controller: validates seat requests, tracks occupied seats,
-- and drives Day8Core 0.7.156+ pose natives safely.

local warnedMissingApi = false
local activeSeats = {}    -- source -> { key, pose, pos = {x,y,z}, yaw, blockName }
local occupiedByKey = {}  -- seatKey -> source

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
    if p and p.entityId then
        return GetEntityCoords(p.entityId)
    end
    return nil
end

local function dist3(a, b)
    local dx = (a.x or 0) - (b.x or 0)
    local dy = (a.y or 0) - (b.y or 0)
    local dz = (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Client requests to sit or lie on a targeted block.
local function poseAt(source, blockName, bx, by, bz, yaw, preferredMode)
    if not hasPoseNatives() then
        notifyPlayer(source, 'Seating requires Day8Core 0.7.156 or newer.', 'error')
        return
    end

    if preferredMode ~= nil and preferredMode ~= 'sit' and preferredMode ~= 'lie' then
        preferredMode = nil
    end

    local pose, offsetY = D8Sit.MatchBlock(blockName, preferredMode)
    if not pose then
        notifyPlayer(source, 'You cannot sit or lie on that block.', 'error')
        return
    end

    local ppos = getPlayerPos(source)
    local maxDist = (Config and Config.MaxServerDistance) or 4.5
    local targetCenter = { x = math.floor(bx) + 0.5, y = math.floor(by) + offsetY, z = math.floor(bz) + 0.5 }
    if ppos and dist3(ppos, targetCenter) > maxDist then
        notifyPlayer(source, 'Move closer to use that seat.', 'error')
        return
    end

    local key = D8Sit.SeatKey(bx, by, bz)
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

    local cleanYaw = (type(yaw) == 'number' and yaw == yaw) and (yaw % 360) or 0
    local setPose = rawget(_G, 'SetPlayerPose')
    local ok, res, err = pcall(setPose, source, pose, targetCenter, cleanYaw)
    if not ok or res == false then
        notifyPlayer(source, tostring(err or 'Could not apply pose.'), 'error')
        return
    end

    activeSeats[source] = {
        key = key,
        pose = pose,
        pos = targetCenter,
        yaw = cleanYaw,
        blockName = blockName,
    }
    occupiedByKey[key] = source

    TriggerClientEvent('d8-sit:poseState', source, {
        active = true,
        pose = pose,
        pos = targetCenter,
        yaw = cleanYaw,
        blockName = blockName,
    })

    notifyPlayer(source, pose == 'lie' and 'Lying down.' or 'Sitting down.', 'success')
end

RegisterNetEvent('d8-sit:requestPose', {
    rate = 3,
    burst = 6,
    maxBytes = 512,
    args = { 'string', 'number', 'number', 'number', 'number', 'string?' },
}, function(blockName, bx, by, bz, yaw, preferredMode)
    poseAt(source, blockName, bx, by, bz, yaw, preferredMode)
end)

-- A seat chosen by a script instead of by aiming (exports SitAt on the client): the server reads the block itself.
RegisterNetEvent('d8-sit:requestPoseAt', {
    rate = 3,
    burst = 6,
    maxBytes = 256,
    args = { 'number', 'number', 'number', 'number', 'string?' },
}, function(bx, by, bz, yaw, preferredMode)
    local source = source
    local getBlock = rawget(_G, 'GetBlock')
    local b = type(getBlock) == 'function' and getBlock(math.floor(bx), math.floor(by), math.floor(bz)) or nil
    if not b or type(b.name) ~= 'string' then
        notifyPlayer(source, 'There is no seat there.', 'error')
        return
    end
    poseAt(source, b.name, bx, by, bz, yaw, preferredMode)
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
