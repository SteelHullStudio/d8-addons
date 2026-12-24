-- d8-sit client controller: raycast seat detection, keybind, commands,
-- auto-stand on movement, and optional orp-target hook.

local currentSeat = nil -- { pose, pos = {x,y,z}, yaw, blockName, index, count, back = {x,y,z} }
local satAt = 0
local keysReleased = false -- the movement keys were up since the player sat down
local restOn = false
local arrived = false      -- the player's body got to the seat

local function stopRest()
    if not restOn then return end
    restOn = false
    local fn = rawget(_G, 'ClearStatModifier')
    if type(fn) == 'function' then
        for _, id in ipairs({ 'd8-sit:health', 'd8-sit:food', 'd8-sit:water' }) do pcall(fn, id) end
    end
end

local function localNotify(text, kind)
    if Config and Config.ShowNotifications == false then return end
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(text, { type = kind or 'info', seconds = 3 })
    end
end

-- The player stands at once, beside the furniture as the server will have it (putBack in server/main.lua). From a seat the
-- server has not given yet, Day8Core itself goes back to where they stood.
-- away = the player is somewhere else already (staff teleported them): they stay there.
local function standUp(away)
    if not currentSeat then return false end
    local seat = currentSeat
    currentSeat = nil
    stopRest()
    TriggerServerEvent('d8-sit:requestStand', away == true)
    local predict = rawget(_G, 'PredictPlayerPose')
    if type(predict) == 'function' then
        if not away and seat.back then predict('sit', seat.back, seat.yaw, { floor = seat.back.y }) end
        predict('none')
    end
    return true
end

-- The player sits at once; the server's answer (the same place, worked out by the same code) changes nothing on screen.
-- When it refuses, Day8Core puts the player back where they stood. Day8Core 0.7.231+; an older one waits for the server.
local function showSeat(blockName, bp, preferredMode, heading, shape)
    local predict = rawget(_G, 'PredictPlayerPose')
    if type(predict) ~= 'function' then return end
    local ped = PlayerPedId()
    local from = ped and GetEntityCoords(ped)
    if not from then return end
    local place = D8Sit.Place(blockName, { x = math.floor(bp.x), y = math.floor(bp.y), z = math.floor(bp.z) }, shape, preferredMode, heading, from)
    if not place then return end
    local dx, dy, dz = place.x - from.x, place.y - from.y, place.z - from.z
    if math.sqrt(dx * dx + dy * dy + dz * dz) > ((Config and Config.MaxServerDistance) or 4.5) then return end
    local pos = { x = place.x, y = place.y, z = place.z }
    if not predict(place.pose, pos, place.yaw, { floor = place.floor, lean = place.lean }) then return end
    -- the key stands the player up again right away; the server's poseState puts its own seat in the place of this one
    local expected = { pose = place.pose, pos = pos, yaw = place.yaw, blockName = blockName }
    currentSeat = expected
    keysReleased, satAt, arrived = false, GetGameTimer(), false
    local after = rawget(_G, 'AfterServer')   -- as old as PredictPlayerPose
    if type(after) == 'function' then
        after(function()
            if currentSeat ~= expected then return end
            currentSeat = nil
            stopRest()
        end)
    end
end

-- The block's real extent and rotation (multi-block sofas and beds), as plain numbers for the server.
local function shapeAt(x, y, z)
    local fn = rawget(_G, 'GetBlockBounds')
    if type(fn) ~= 'function' then return nil end
    x, y, z = math.floor(x), math.floor(y), math.floor(z)
    local ok, b = pcall(fn, x, y, z)
    if not ok then return nil end
    -- the drawn model: on terrain the game lifts or lowers it, the seat goes with it
    local model
    local mfn = rawget(_G, 'GetBlockModelBounds')
    if type(mfn) == 'function' then
        local mok, m = pcall(mfn, x, y, z)
        if mok then model = m end
    end
    return D8Sit.ShapeFromBounds(b, model)
end

local function myHeading()
    local ped = PlayerPedId()
    return (ped and GetEntityHeading(ped)) or 0
end

local function canUse(blockName, preferredMode)
    local f = D8Sit.FindFurniture(blockName)
    if f then
        if f.none then return false end
        if preferredMode == 'lie' and not f.beds and not f.lie then return false, 'That is too short to lie down on.' end
        return true
    end
    return D8Sit.MatchBlock(blockName, preferredMode) ~= nil
end

-- Sit or lie down on the block at bp (a hit's blockPos). The server places the player from the block itself: the seat
-- faces away from its backrest, a bed lies along its length. The heading only matters for stools and blocks the
-- furniture table does not know.
local function sitOn(blockName, bp, preferredMode)
    local ok, why = canUse(blockName, preferredMode)
    if not ok then
        localNotify(why or 'That block is not sittable.', 'info')
        return false
    end
    if type(bp) ~= 'table' or type(bp.x) ~= 'number' or type(bp.y) ~= 'number' or type(bp.z) ~= 'number' then return false end
    local heading, shape = myHeading(), shapeAt(bp.x, bp.y, bp.z)
    TriggerServerEvent('d8-sit:requestPose', blockName, bp.x, bp.y, bp.z, heading, preferredMode, shape)
    showSeat(blockName, bp, preferredMode, heading, shape)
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

    return sitOn(hit.block or hit.name or '', hit.blockPos or hit.pos, preferredMode)
end

-- Server confirms pose state.
RegisterNetEvent('d8-sit:poseState', function(state)
    if type(state) ~= 'table' or not state.active then
        currentSeat = nil
        stopRest()
        return
    end
    if not currentSeat then keysReleased = false end
    satAt = GetGameTimer()
    arrived = false
    currentSeat = {
        pose = state.pose,
        pos = state.pos,
        yaw = state.yaw,
        blockName = state.blockName,
        index = state.index,
        count = state.count,
        back = type(state.back) == 'table' and state.back or nil,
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

-- /seat: the next free seat of the sofa, table or bed; /seat 2: that seat
RegisterCommand('seat', function(a, b)
    local args = type(b) == 'table' and b or (type(a) == 'table' and a or {})
    if not currentSeat then
        localNotify('You are not sitting.', 'info')
        return
    end
    TriggerServerEvent('d8-sit:changeSeat', math.max(0, math.floor(tonumber(args[1]) or 0)))
end, false)

RegisterCommand('+d8_sit', function()
    trySit(nil)
end, false)

RegisterKeyMapping('+d8_sit', 'Sit / Stand on targeted furniture', 'keyboard', (Config and Config.DefaultKey) or 'G')

-- W, A, S, D or jump: the pose holds the player in place, so walking away is read from the keys.
local MOVE_KEYS = { 32, 33, 34, 35, 22 }
local function moveKeyPressed()
    if Config and Config.StandOnMove == false then return false end
    for _, k in ipairs(MOVE_KEYS) do
        if IsControlPressed(0, k) then return keysReleased end
    end
    keysReleased = true
    return false
end

local function myStats()
    local fn = rawget(_G, 'GetPlayerStats')
    local s = type(fn) == 'function' and fn() or nil
    return type(s) == 'table' and s or nil
end

local function isDead()
    local s = myStats()
    return s ~= nil and type(s.health) == 'number' and s.health <= 0
end

-- Resting heals slowly and costs food and water, as long as there is enough of both.
local toldResting = true
local nextInjuryReport = 0
local function updateRest()
    local rest = Config and Config.Rest
    local setMod = rawget(_G, 'SetStatModifier')
    if not currentSeat or type(rest) ~= 'table' or not rest.Enabled or type(setMod) ~= 'function' then return stopRest() end
    local s = myStats()
    if not s then return stopRest() end
    local fed = (s.food or 100) >= (rest.MinFood or 0) and (s.water or 100) >= (rest.MinWater or 0)
    if fed ~= toldResting then
        toldResting = fed
        TriggerServerEvent('d8-sit:resting', fed)
    end
    local cvar = rawget(_G, 'GetLocalPlayerCVar')
    if type(cvar) == 'function' and GetGameTimer() >= nextInjuryReport then
        nextInjuryReport = GetGameTimer() + 5000
        -- the seconds left of a hurt leg and arm, as the game shows them
        local okLeg, leg = pcall(cvar, '.legHurtDurationDisplay')
        local okArm, arm = pcall(cvar, '.armHurtDurationDisplay')
        TriggerServerEvent('d8-sit:injuries', okLeg and tonumber(leg) or 0, okArm and tonumber(arm) or 0)
    end
    local hurt = (s.health or 0) < (s.maxHealth or 100) - 0.5
    local want = fed and hurt and GetGameTimer() - satAt >= (rest.Delay or 0) * 1000
    if want == restOn then return end
    if not want then return stopRest() end
    restOn = true
    local add = currentSeat.pose == 'lie' and rest.HealthLie or rest.HealthSit
    pcall(setMod, 'd8-sit:health', 'HealthChangeOT', 1, 0, tonumber(add) or 0)
    pcall(setMod, 'd8-sit:food', 'FoodChangeOT', 1, 0, -(tonumber(rest.FoodPerMinute) or 0) / 60)
    pcall(setMod, 'd8-sit:water', 'WaterChangeOT', 1, 0, -(tonumber(rest.WaterPerMinute) or 0) / 60)
end

-- Monitor player movement to auto-stand when moving/jumping away from the seat.
CreateThread(function()
    local nextCheck = 0
    while true do
        if currentSeat and currentSeat.pos then
            Wait(0)
            if not currentSeat then
                -- stood up during the wait
            elseif moveKeyPressed() then
                standUp()
            end
        else
            Wait(200)
        end
        if currentSeat and currentSeat.pos and GetGameTimer() >= nextCheck then
            nextCheck = GetGameTimer() + 250
            if isDead() then
                currentSeat = nil
                stopRest()
                TriggerServerEvent('d8-sit:died')
            end
            updateRest()
            local ped = PlayerPedId()
            local c = ped and GetEntityCoords(ped)
            if c and currentSeat and currentSeat.pos then
                local dx = c.x - currentSeat.pos.x
                local dy = c.y - currentSeat.pos.y
                local dz = c.z - currentSeat.pos.z
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                local threshold = (Config and Config.AutoStandMoveDistance) or 0.65
                -- the body needs a moment to get to the seat: only leaving it after that counts
                if dist <= threshold then
                    arrived = true
                elseif arrived or GetGameTimer() - satAt > 3000 then
                    standUp(true)
                end
            end
        end
    end
end)

-- orp-target, when it runs: Sit, Lie down and Stand up in its look-at menu (Left Alt), on every block d8-sit can use.
-- orp-target 0.3.3+ has the option on every block (AddGlobalBlockOption); without it, or an older one, d8-sit works
-- as it always does. Added again whenever orp-target starts (its options with functions do not survive an ensure of
-- it); orp-target drops them itself when d8-sit stops, as their ids start with 'd8-sit:'.
local function hitBlock(hit)
    if type(hit) ~= 'table' or hit.kind ~= 'block' then return nil end
    local name = hit.block or hit.name
    return type(name) == 'string' and name ~= '' and name or nil
end

local function targetOptions()
    local reach = (Config and Config.MaxDistance) or 3.2
    local function menuSit(mode)
        return function(hit)
            local name = hitBlock(hit)
            if name and not currentSeat then sitOn(name, hit.blockPos or hit.pos, mode) end
        end
    end
    local function can(mode)
        return function(hit)
            local name = hitBlock(hit)
            return currentSeat == nil and name ~= nil and canUse(name, mode) == true
        end
    end
    return {
        { id = 'd8-sit:sit', label = 'Sit', icon = 'S', distance = reach, canInteract = can('sit'), action = menuSit('sit') },
        { id = 'd8-sit:lie', label = 'Lie down', icon = 'L', distance = reach, canInteract = can('lie'), action = menuSit('lie') },
        { id = 'd8-sit:stand', label = 'Stand up', icon = 'U', distance = 100,
          canInteract = function() return currentSeat ~= nil end, action = function() standUp() end },
    }
end

local warnedOldTarget = false
local function addTargetOptions()
    if Config and Config.EnableOrpTarget == false then return false end
    local ok, err = pcall(function()
        local target = exports['orp-target']
        for _, opt in ipairs(targetOptions()) do target:AddGlobalBlockOption(opt) end
    end)
    if not ok and not warnedOldTarget and tostring(err):find('AddGlobalBlockOption', 1, true) and tostring(err):find('no export', 1, true) then
        warnedOldTarget = true
        print('[d8-sit] orp-target runs but is older than 0.3.3 (no AddGlobalBlockOption): Sit is not in its menu. G, /sit and /lie work.')
    end
    return ok
end

AddEventHandler('onClientResourceStart', function(name)
    if name == 'orp-target' or name == GetCurrentResourceName() then addTargetOptions() end
end)

-- Seats the player on a given block without aiming (scripts, tutorials, the showcase):
-- TriggerEvent('d8-sit:sitAt', { x, y, z }, 'sit' | 'lie' | nil, yaw) or exports['d8-sit']:SitAt(x, y, z, mode, yaw).
-- The game's own furniture places the player itself (facing away from the backrest, along the bed); yaw (degrees,
-- where the player faces) is used for stools and for blocks d8-sit does not know. Without it the player faces back
-- towards where they stand.
local function sitAt(x, y, z, mode, yaw)
    if type(x) ~= 'number' or type(y) ~= 'number' or type(z) ~= 'number' then return false end
    if mode ~= nil and mode ~= 'sit' and mode ~= 'lie' then mode = nil end
    local heading = type(yaw) == 'number' and ((yaw + 180.0) % 360.0) or myHeading()
    TriggerServerEvent('d8-sit:requestPoseAt', x, y, z, heading, mode, shapeAt(x, y, z))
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

exports('ChangeSeat', function(number)
    if not currentSeat then return false end
    TriggerServerEvent('d8-sit:changeSeat', math.max(0, math.floor(tonumber(number) or 0)))
    return true
end)

exports('StandUp', function()
    return standUp()
end)
