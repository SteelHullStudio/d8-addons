-- d8-christmas client: garlands and figures on the lamp posts of the towns. What hangs where is worked out here
-- (shared/streets.lua), the server only says on or off. Looks for posts every few seconds, touches only what changed, and
-- does a little per frame.
local figure, string_, set, remove, around = rawget(_G, 'AddLightFigure'), rawget(_G, 'AddLightString'), rawget(_G, 'SetLights'), rawget(_G, 'RemoveLights'), rawget(_G, 'GetBlocksNamed')
if not figure or not string_ or not set or not remove or not around then return end       -- an older Day8Core

local KEEP = 25                 -- what hangs stays this much longer than it takes to come: no coming and going at the edge
local WALK = 40                 -- the lights go on along the street this fast, in metres a second
local STEPS = { 0.35, 1 }       -- softly on: two steps
local mode, more, distance, most, real = 'gone', false, 100, 90, true
local shown = {}                -- id -> { along, x, z, is }: is = how many steps it is on
local known, knownCount = {}, 0 -- the posts of the last plan
local plan = {}
local wake, wave = false, nil

local work = 0
local function did(n)
    work = work + n
    if work >= 30 then
        work = 0
        Wait(0)
    end
end

local function clear()
    for id in pairs(shown) do
        pcall(remove, 'street:' .. id)
        did(3)
    end
    shown, known, knownCount, plan = {}, {}, 0, {}
end

local function put(t)
    local lit = mode == 'on' and not wave
    local o = t.string or t.figure
    o.on, o.brightness, o.light = lit, 1, real
    pcall(t.string and string_ or figure, 'street:' .. t.id, o)
    shown[t.id] = { along = t.along, x = t.x, z = t.z, is = lit and #STEPS or 0 }
end

-- Posts around the player, and the plan for them: made again only when posts came or went.
local function look()
    local at = GetEntityCoords(PlayerPedId())
    if not at then return 3000 end
    local ok, list, ready = pcall(around, D8Xmas.StreetPostNames, distance + KEEP + D8Xmas.StreetReach)
    if not ok or type(list) ~= 'table' then return 10000 end
    Wait(0)
    local now, same = {}, #list == knownCount
    for _, b in ipairs(list) do
        b.key = b.x .. ',' .. b.y .. ',' .. b.z
        now[b.key] = true
        if same and not known[b.key] then same = false end
        did(2)
    end
    if not same then
        plan = D8Xmas.StreetPlan(list, more, most * 3, function() Wait(0) end)
        known, knownCount = now, #list
    end
    local want, count = {}, 0
    local near, far = distance * distance, (distance + KEEP) * (distance + KEEP)
    for _, t in ipairs(plan) do
        local dx, dz = t.x - at.x, t.z - at.z
        local d = dx * dx + dz * dz
        if count < most and d <= (shown[t.id] and far or near) then
            count = count + 1
            want[t.id] = true
            if not shown[t.id] then
                put(t)
                did(15)
            end
        end
        did(1)
    end
    local old = {}
    for id in pairs(shown) do if not want[id] then old[#old + 1] = id end end
    for _, id in ipairs(old) do
        pcall(remove, 'street:' .. id)
        shown[id] = nil
        did(10)
    end
    return ready and (#list > 0 and 2500 or 5000) or 1500
end

-- One step of the lights going on or off along the street. Everything whose turn it is changes in one go.
local function ripple()
    local since, busy, n = (GetGameTimer() - wave) / 1000, false, 0
    for id, s in pairs(shown) do
        local mine = since - (s.along % 320) / WALK
        local to = mine < 0 and 0 or mine < 0.4 and 1 or #STEPS
        if mode ~= 'on' then to = mine < 0 and #STEPS or mine < 0.4 and 1 or 0 end
        -- only one way: what already is further stays
        if (mode == 'on' and to > s.is) or (mode ~= 'on' and to < s.is) then
            s.is = to
            pcall(set, 'street:' .. id, { on = to > 0, brightness = STEPS[math.max(1, to)] })
            n = n + 1
        end
        if s.is ~= (mode == 'on' and #STEPS or 0) then busy = true end
    end
    if not busy then wave = nil end
    return n
end

RegisterNetEvent('d8-christmas:streets', function(is, plenty, far, many, light)
    local was = mode
    mode = is
    distance, most, real = math.max(30, math.min(200, tonumber(far) or 100)), math.max(0, math.min(300, tonumber(many) or 90)), light ~= false
    if (plenty == true) ~= more then more, knownCount = plenty == true, -1 end
    if (was == 'on' and is == 'off') or (was == 'off' and is == 'on') then wave = GetGameTimer() end
    if was == 'gone' or is == 'gone' then wake, wave = true, nil end
end)

CreateThread(function()
    Wait(4500)
    TriggerServerEvent('d8-christmas:streetsHello')
    local nextLook = 0
    while true do
        if mode == 'gone' then
            if next(shown) then clear() end
            Wait(1000)
        else
            if wave then ripple() end
            if wake or GetGameTimer() >= nextLook then
                wake = false
                nextLook = GetGameTimer() + look()
            end
            Wait(250)
        end
    end
end)
