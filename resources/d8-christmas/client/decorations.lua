-- d8-christmas client: draws the lights of the Christmas Decorations around the player. The blocks are in the world; which
-- light belongs to them is worked out here, so nothing has to be sent for it. Looks around every few seconds, and at once
-- when somebody near puts one down or takes one away. Only what changed is touched, a little per frame.
local figure, string_, remove, around = rawget(_G, 'AddLightFigure'), rawget(_G, 'AddLightString'), rawget(_G, 'RemoveLights'), rawget(_G, 'GetBlocksNamed')
if not figure or not string_ or not remove or not around then return end       -- an older Day8Core

local RADIUS, MOST, HOOKS = 110, 400, 200
local mode, look, night = nil, {}, false
local shown = {}            -- light id -> true
local fresh = {}            -- 'x,y,z' -> { name, x, y, z, rotation, till }: heard of, maybe not in the list of the game yet
local gone = {}             -- 'x,y,z' -> till: heard that it was taken away
local wake, nextLook = false, 0
local hooksWere, hookCount, strings = {}, 0, {}

-- Work is spread: after so many points the rest waits for the next frame.
local work = 0
local function did(points)
    work = work + points
    if work >= 30 then
        work = 0
        Wait(0)
    end
end

local function keyOf(x, y, z) return x .. ',' .. y .. ',' .. z end

-- What stands around: the game's list, and what we just heard.
local function blocks(now)
    local ok, list, ready = pcall(around, D8Xmas.DecorationBlocks, RADIUS)
    if not ok or type(list) ~= 'table' then return nil end
    local out, have = {}, {}
    for _, b in ipairs(list) do
        local key = keyOf(b.x, b.y, b.z)
        if #out >= MOST then break end
        did(2)
        if not gone[key] or gone[key] < now then
            local f = fresh[key]
            have[key] = true
            out[#out + 1] = { key = key, name = f and f.name or b.name, x = b.x, y = b.y, z = b.z, rotation = f and f.rotation or b.rotation }
        end
    end
    for key, f in pairs(fresh) do
        if f.till < now then fresh[key] = nil
        elseif not have[key] then out[#out + 1] = { key = key, name = f.name, x = f.x, y = f.y, z = f.z, rotation = f.rotation } end
    end
    for key, till in pairs(gone) do if till < now then gone[key] = nil end end
    return out, ready
end

local function dark()
    for id in pairs(shown) do pcall(remove, id) end
    shown, hooksWere, hookCount, strings = {}, {}, 0, {}
end

-- Strings: only worked out again when a hook came or went.
local function stringsOf(hooks)
    local same = #hooks == hookCount
    if same then
        for _, h in ipairs(hooks) do
            if not hooksWere[h.id] then
                same = false
                break
            end
        end
    end
    if same then return strings end
    local are, at, made = {}, {}, {}
    for i, h in ipairs(hooks) do
        local x, y, z = D8Xmas.HookPlace(h.x, h.y, h.z, h.rotation)
        are[h.id] = true
        at[i] = { x = x, y = y, z = z, id = h.id }
        did(2)
    end
    for _, p in ipairs(D8Xmas.HookPairs(at, function() Wait(0) end)) do
        local a, b = p[1], p[2]
        if b.id < a.id then a, b = b, a end
        local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
        -- an id has at most 64 characters
        made['s' .. a.id .. '/' .. b.id] = { from = { x = a.x, y = a.y, z = a.z }, to = { x = b.x, y = b.y, z = b.z }, long = math.sqrt(dx * dx + dy * dy + dz * dz) }
        did(3)
    end
    hooksWere, hookCount, strings = are, #hooks, made
    return strings
end

local function report(list)
    local seen = {}
    for i = 1, math.min(#list, 24) do seen[i] = { list[i].x, list[i].y, list[i].z } end
    if #seen > 0 then TriggerServerEvent('d8-christmas:decorationsSeen', seen) end
end

-- Returns after how many milliseconds to look again.
local function update()
    if mode ~= 'lit' and next(shown) then dark() end
    if mode ~= 'lit' and mode ~= 'gone' then return 60000 end
    local list, ready = blocks(GetGameTimer())
    if not list then return 10000 end
    if mode == 'gone' then
        report(list)
        return 5000
    end
    local want, hooks = {}, {}
    for _, b in ipairs(list) do
        local d = D8Xmas.DecorationOf[b.name]
        did(1)
        if d and d.hook then
            if #hooks < HOOKS then
                b.id = b.key .. ':' .. b.rotation
                hooks[#hooks + 1] = b
            end
        elseif d and (d.figure or d.lamps and night) then       -- the lamps of a model: from dusk to dawn
            local id = 'f' .. b.name .. ':' .. b.key .. ':' .. b.rotation
            want[id] = true
            if not shown[id] then
                local x, y, z, heading = nil, nil, nil, nil
                if d.lamps then x, y, z, heading = D8Xmas.LampsPlace(b.x, b.y, b.z, b.rotation)
                else x, y, z, heading = D8Xmas.FigurePlace(d, b.x, b.y, b.z, b.rotation) end
                shown[id] = true
                pcall(figure, id, { figure = d.lamps or d.figure, pos = { x = x, y = y, z = z }, heading = heading, scale = d.scale })
                did(6)
            end
        end
    end
    for id, s in pairs(stringsOf(hooks)) do
        want[id] = true
        did(1)
        if not shown[id] then
            shown[id] = true
            pcall(string_, id, {
                from = s.from, to = s.to, sag = s.long * (tonumber(look.Sag) or 0.07), spacing = tonumber(look.Spacing) or 0.3,
                bulb = tonumber(look.Bulb) or 0.06, colors = look.Colors, pattern = look.Pattern,
            })
            did(6)
        end
    end
    local old = {}
    for id in pairs(shown) do if not want[id] then old[#old + 1] = id end end
    for _, id in ipairs(old) do
        pcall(remove, id)
        shown[id] = nil
        did(3)
    end
    return ready and 4000 or 1500
end

RegisterNetEvent('d8-christmas:decorations', function(m, s, dark_)
    mode, look, night = m, type(s) == 'table' and s or {}, dark_ == true
    wake = true
end)

-- Somebody near put one down (with a name), or took one away (without).
RegisterNetEvent('d8-christmas:decoration', function(x, y, z, name, rotation)
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if not x or not y or not z then return end
    local key, till = keyOf(x, y, z), GetGameTimer() + 45000
    if name then
        gone[key] = nil
        fresh[key] = { name = name, x = x, y = y, z = z, rotation = tonumber(rotation) or 0, till = till }
    else
        fresh[key], gone[key] = nil, till
    end
    wake = true
end)

CreateThread(function()
    Wait(3500)
    TriggerServerEvent('d8-christmas:decorationsHello')
    while true do
        if wake or GetGameTimer() >= nextLook then
            wake = false
            local again = update()
            nextLook = GetGameTimer() + again
        end
        Wait(200)
    end
end)
