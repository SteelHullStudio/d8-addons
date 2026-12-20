-- d8-sit client controller: raycast seat detection, keybind, commands,
-- auto-stand on movement, and optional orp-target hook.

local currentSeat = nil -- { pose, pos = {x,y,z}, yaw, blockName }

local function localNotify(text, kind)
    if Config and Config.ShowNotifications == false then return end
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(text, { type = kind or 'info', seconds = 3 })
    end
end

local function standUp()
    if not currentSeat then return false end
    currentSeat = nil
    TriggerServerEvent('d8-sit:requestStand')
    return true
end

local function trySit(preferredMode)
    if currentSeat then
        standUp()
        return true
    end

    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) ~= 'function' then
        localNotify('GetAimTarget is unavailable on this client.', 'error')
        return false
    end

    local maxDist = (Config and Config.MaxDistance) or 3.2
    local hit = aimFn(maxDist)
    if not hit or hit.kind ~= 'block' then
        localNotify('Look at a chair, bench, sofa, or bed.', 'info')
        return false
    end

    local blockName = hit.block or hit.name or ''
    local pose = D8Sit.MatchBlock(blockName, preferredMode)
    if not pose then
        localNotify('That block is not sittable.', 'info')
        return false
    end

    local bp = hit.blockPos or hit.pos
    if not bp then return false end

    local ped = PlayerPedId()
    local heading = (ped and GetEntityHeading(ped)) or 0
    -- Face away from the backrest (reverse player approach heading)
    local seatYaw = (heading + 180.0) % 360.0

    TriggerServerEvent('d8-sit:requestPose', blockName, bp.x, bp.y, bp.z, seatYaw, preferredMode)
    return true
end

-- Server confirms pose state.
RegisterNetEvent('d8-sit:poseState', function(state)
    if type(state) ~= 'table' or not state.active then
        currentSeat = nil
        return
    end
    currentSeat = {
        pose = state.pose,
        pos = state.pos,
        yaw = state.yaw,
        blockName = state.blockName,
    }
end)

-- Commands & keybind
RegisterCommand('sit', function()
    trySit('sit')
end, false)

RegisterCommand('lie', function()
    trySit('lie')
end, false)

RegisterCommand('stand', function()
    if not standUp() then
        localNotify('You are not sitting.', 'info')
    end
end, false)

RegisterCommand('+d8_sit', function()
    trySit(nil)
end, false)

RegisterKeyMapping('+d8_sit', 'Sit / Stand on targeted furniture', 'keyboard', (Config and Config.DefaultKey) or 'G')

-- Monitor player movement to auto-stand when moving/jumping away from the seat.
CreateThread(function()
    while true do
        if currentSeat and currentSeat.pos then
            Wait(150)
            local ped = PlayerPedId()
            local c = ped and GetEntityCoords(ped)
            if c and currentSeat and currentSeat.pos then
                local dx = c.x - currentSeat.pos.x
                local dy = c.y - currentSeat.pos.y
                local dz = c.z - currentSeat.pos.z
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                local threshold = (Config and Config.AutoStandMoveDistance) or 0.65
                if dist > threshold then
                    standUp()
                end
            end
        else
            Wait(400)
        end
    end
end)

-- Optional orp-target integration when orp-target is running.
CreateThread(function()
    Wait(1500)
    if Config and Config.EnableOrpTarget == false then return end
    local getState = rawget(_G, 'GetResourceState')
    if type(getState) ~= 'function' or getState('orp-target') ~= 'started' then return end

    pcall(function()
        exports['orp-target']:AddGlobalBlockOption({
            name = 'd8_sit_interact',
            label = 'Sit / Lie Down',
            distance = (Config and Config.MaxDistance) or 3.2,
            canInteract = function(hit)
                if currentSeat then return false end
                local name = hit and (hit.block or hit.name)
                return D8Sit.MatchBlock(name, nil) ~= nil
            end,
            onSelect = function()
                trySit(nil)
            end,
        })
    end)
end)

-- Seats the player on a given block without aiming (scripts, tutorials, the showcase):
-- TriggerEvent('d8-sit:sitAt', { x, y, z }, 'sit' | 'lie' | nil, yaw) or exports['d8-sit']:SitAt(x, y, z, mode, yaw).
-- yaw is where the player faces (degrees); without it the player faces back towards where they stand.
local function sitAt(x, y, z, mode, yaw)
    if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then return false end
    if mode ~= nil and mode ~= 'sit' and mode ~= 'lie' then mode = nil end
    if type(yaw) ~= 'number' then
        local ped = PlayerPedId()
        yaw = (((ped and GetEntityHeading(ped)) or 0) + 180.0) % 360.0
    end
    TriggerServerEvent('d8-sit:requestPoseAt', x, y, z, yaw, mode)
    return true
end

AddEventHandler('d8-sit:sitAt', function(pos, mode, yaw)
    if type(pos) == 'table' then sitAt(tonumber(pos.x), tonumber(pos.y), tonumber(pos.z), mode, tonumber(yaw)) end
end)

exports('SitAt', sitAt)

-- Public client exports
exports('IsSitting', function()
    return currentSeat ~= nil
end)

exports('TrySit', function(mode)
    return trySit(mode)
end)

exports('StandUp', function()
    return standUp()
end)
