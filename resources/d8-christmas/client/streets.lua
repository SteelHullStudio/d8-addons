-- d8-christmas client: garlands and figures on the lamp posts of the towns. What hangs where is worked out here
-- (shared/streets.lua), the server only says on or off. Looks for posts every few seconds, touches only what changed, and
-- does a little per frame.
local figure, string_, set, remove, around = rawget(_G, 'AddLightFigure'), rawget(_G, 'AddLightString'), rawget(_G, 'SetLights'), rawget(_G, 'RemoveLights'), rawget(_G, 'GetBlocksNamed')
if not figure or not string_ or not set or not remove or not around then return end       -- an older Day8Core

local KEEP = 25                 -- what hangs stays this much longer than it takes to come: no coming and going at the edge
local SQUARE, BEAT = 128, 900   -- lights in one square of 128 metres are one drawing: they change together, in two halves
local mode, more, distance, most, real = 'gone', false, 100, 90, true
local shown = {}                -- id -> { beat, on, thing }
local plan = D8Xmas.NewStreets()
local wake, wave, first = false, nil, 0

local work = 0
local function did(n)
    work = work + n
    if work >= 30 then
        work = 0
        Wait(0)
    end
end

-- Takes down and hangs up, a few in a frame, one straight after the other: every change makes its square anew.
local function change(old, new)
    local n = 0
    local function count()
        n = n + 1
        if n % 4 == 0 then Wait(0) end
    end
    for _, id in ipairs(old) do
        pcall(remove, 'street:' .. id)
        local iron = shown[id].thing.iron
        shown[id] = nil
        count()
        if iron then
            pcall(remove, 'iron:' .. id)
            count()
        end
    end
    for _, t in ipairs(new) do
        local lit = mode == 'on' and not wave
        local o = t.string or t.figure
        o.on, o.light = lit, real
        pcall(t.string and string_ or figure, 'street:' .. t.id, o)
        if t.iron then             -- the arm gives no light and stays as it is, day and night
            t.iron.light = false
            pcall(figure, 'iron:' .. t.id, t.iron)
            count()
        end
        -- which half of which square: the lights run over the town from the south-west to the north-east
        local sx, sz = math.floor(t.x / SQUARE), math.floor(t.z / SQUARE)
        local half = (t.x - sx * SQUARE) + (t.z - sz * SQUARE) >= SQUARE and 1 or 0
        shown[t.id] = { beat = (sx + sz) * 2 + half, on = lit, thing = t }
        count()
    end
end

local function clear()
    local old = {}
    for id in pairs(shown) do old[#old + 1] = id end
    change(old, {})
    plan = D8Xmas.NewStreets()
end

-- Looks which posts are around the player. Only the new ones are worked out.
local function look()
    local at = GetEntityCoords(PlayerPedId())
    if not at then return 3000 end
    local ax, az = at.x, at.z
    -- a post knows its street when all within two times the reach are known
    local radius = distance + KEEP + D8Xmas.StreetReach * 2
    local ok, list, ready = pcall(around, D8Xmas.StreetPostNames, radius)
    if not ok or type(list) ~= 'table' then return 10000 end
    Wait(0)
    local fresh, here = {}, {}
    for i, b in ipairs(list) do
        local key = b.x .. ',' .. b.y .. ',' .. b.z
        here[key] = true
        if not plan.posts[key] then
            b.key = key
            fresh[#fresh + 1] = b
        end
        did(1)
    end
    if plan.count + #fresh > #list then
        local far, broken = {}, false
        for key, p in pairs(plan.posts) do
            if not here[key] then
                local dx, dz = p.x - ax, p.z - az
                if dx * dx + dz * dz < (radius - 25) * (radius - 25) then broken = true end
                far[#far + 1] = p
            end
            did(1)
        end
        if broken then              -- a post is gone from the middle of the town: that is rare, work it all out again
            plan, fresh = D8Xmas.NewStreets(), list
            for _, b in ipairs(list) do b.key = b.x .. ',' .. b.y .. ',' .. b.z end
        else
            for _, p in ipairs(far) do D8Xmas.StreetForget(plan, p) end
        end
    end
    if #fresh > 0 then D8Xmas.StreetAdd(plan, fresh, did) end

    local want, new, old, count = {}, {}, {}, 0
    local near, far = distance * distance, (distance + KEEP) * (distance + KEEP)
    local reach = (distance + KEEP + 20) * (distance + KEEP + 20)
    for _, p in pairs(plan.posts) do
        local dx, dz = p.x - ax, p.z - az
        if dx * dx + dz * dz <= reach then
            for _, t in ipairs(D8Xmas.StreetThings(p, more)) do
                dx, dz = t.x - ax, t.z - az
                local d, is = dx * dx + dz * dz, shown[t.id]
                if d <= (is and far or near) then
                    count = count + 1
                    want[t.id] = d
                    if not is then new[#new + 1] = t end
                end
                did(1)
            end
        end
        did(1)
    end
    if count > most then            -- too many: the nearest ones
        local all = {}
        for id, d in pairs(want) do all[#all + 1] = { id = id, d = d } end
        table.sort(all, function(a, b) return a.d < b.d end)
        for i = most + 1, #all do want[all[i].id] = nil end
        for i = #new, 1, -1 do if not want[new[i].id] then table.remove(new, i) end end
    end
    for id in pairs(shown) do if not want[id] then old[#old + 1] = id end end
    if #old > 0 or #new > 0 then change(old, new) end
    return ready and (#list > 0 and 2500 or 5000) or 1500
end

-- One beat of the lights going on or off over the town: a half of each square in one go.
local function ripple()
    local now, busy = math.floor((GetGameTimer() - wave) / BEAT), false
    local on = mode == 'on'
    if now < 0 then return end
    for id, s in pairs(shown) do
        if s.on ~= on then
            if s.beat - first <= now then
                s.on = on
                pcall(set, 'street:' .. id, { on = on })
            else busy = true end
        end
    end
    if not busy then wave = nil end
end

local function begin()
    wave, first = GetGameTimer(), math.huge
    for _, s in pairs(shown) do first = math.min(first, s.beat) end
end

RegisterNetEvent('d8-christmas:streets', function(is, plenty, far, many, light)
    local was = mode
    mode = is
    distance, most, real = math.max(30, math.min(200, tonumber(far) or 100)), math.max(0, math.min(300, tonumber(many) or 90)), light ~= false
    if (plenty == true) ~= more then more, wake = plenty == true, true end
    if (was == 'on' and is == 'off') or (was == 'off' and is == 'on') then begin() end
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
