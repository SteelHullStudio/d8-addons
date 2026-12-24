-- d8-christmas, Christmas cars: /christmas car and /christmas cars, who may, what it costs, the patterns and the lights on
-- each kind of vehicle, and that it stays on (a restart, a garage, far away and back) and goes after the season; also on
-- an older Day8Core. Stand-in natives with a clock of their own. Run from the repository root:
--   luajit tests/christmas_cars_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-christmas/'
local out = print
table.unpack = table.unpack or unpack

if not io.open(R .. 'server/cars.lua', 'r') then
    out('FAIL christmas cars: there is no server/cars.lua')
    out(('christmas_cars_test: %d passed, %d failed'):format(0, 1))
    os.exit(1)
end

-- ---------------------------------------------------------------------------------------------------------------
-- A small stand-in for the server
-- ---------------------------------------------------------------------------------------------------------------
local clock, threads = 0, {}
local date = { year = 2026, month = 12, day = 24, hour = 12, min = 0, sec = 0 }
local realTime = os.time
os.time = function(t) if t then return realTime(t) end return realTime({ year = date.year, month = date.month, day = date.day, hour = date.hour, min = date.min, sec = date.sec }) + math.floor(clock / 1000) end

local logs, handlers, net, client, chat, kvp, commands = {}, {}, {}, {}, {}, {}, {}
local players, vehicles, wraps, textures, lights, objects, taken = {}, {}, {}, {}, {}, {}, {}
local core = {}          -- what this Day8Core has: wraps, lights, unloaded (a wrap comes off a vehicle far away)
local costOk = true

print = function(...) logs[#logs + 1] = table.concat({ ... }, ' ') end
local function on(name, fn) handlers[name] = handlers[name] or {}; table.insert(handlers[name], fn) end
local function raise(name, ...) for _, fn in ipairs(handlers[name] or {}) do fn(...) end end
local function run(ms)
    local till = clock + ms
    while true do
        local best
        for _, t in ipairs(threads) do if t.at <= till and (not best or t.at < best.at) then best = t end end
        if not best then break end
        clock = math.max(clock, best.at)
        local ok, wait = coroutine.resume(best.co)
        if not ok then error(wait .. '\n' .. debug.traceback(best.co)) end
        if coroutine.status(best.co) == 'dead' then
            for i, t in ipairs(threads) do if t == best then table.remove(threads, i) break end end
        else
            best.at = clock + math.max(1, wait or 1)
        end
    end
    clock = till
end

local function copy(t) if type(t) ~= 'table' then return t end local c = {} for k, v in pairs(t) do c[k] = copy(v) end return c end
local function here() local l = {} for id, v in pairs(vehicles) do if not v.away then l[#l + 1] = copy(v) end end table.sort(l, function(a, b) return a.entityId < b.entityId end) return l end

local function natives()
    for _, n in ipairs({ 'SetVehicleWrap', 'GetVehicleWrap', 'RegisterTexture', 'AddLightString', 'AddLightFigure', 'RemoveLights', 'TakeItem' }) do _G[n] = nil end
    _G.GetCurrentResourceName = function() return 'd8-christmas' end
    _G.AddEventHandler = on
    _G.TriggerEvent = function(name, ...) raise(name, ...) end
    _G.RegisterNetEvent = function(name, opts, fn) net[name] = { opts = opts, fn = fn } end
    _G.TriggerClientEvent = function(name, src, ...) client[#client + 1] = { name = name, src = src, args = { ... } } end
    _G.CreateThread = function(fn) threads[#threads + 1] = { co = coroutine.create(fn), at = clock } end
    _G.Wait = function(ms) coroutine.yield(ms) end
    _G.SetTimeout = function(ms, fn) threads[#threads + 1] = { co = coroutine.create(function() coroutine.yield(ms) fn() end), at = clock } end
    _G.GetGameTimer = function() return clock end
    _G.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
    _G.GetPlayers = function() local l = {} for src in pairs(players) do l[#l + 1] = src end table.sort(l) return l end
    _G.GetPlayer = function(src) return players[src] and copy(players[src]) end
    _G.GetPlayerName = function(src) return players[src] and players[src].name end
    _G.IsPlayerAceAllowed = function(src, ace) return players[src] and players[src].ace == ace end
    _G.SendChatMessage = function(src, text) chat[#chat + 1] = { src = src, text = text } end
    _G.Notify = function() end
    _G.SetPlayerData = function() end
    _G.GetPlayerData = function() end
    _G.SetResourceKvp = function(k, v) kvp[k] = copy(v) end
    _G.GetResourceKvp = function(k) return copy(kvp[k]) end
    _G.RegisterCommand = function(name, fn) commands[name] = fn end
    _G.GetResourceState = function() return 'missing' end
    _G.exports = setmetatable({}, { __call = function() end, __index = function() return nil end })
    _G.GetVehicles = function() return here() end
    _G.GetVehicle = function(id) local v = vehicles[id] return v and not v.away and copy(v) or nil end
    _G.GetPlayerVehicle = function(src) local p = players[src] local v = p and p.inVehicle and vehicles[p.inVehicle] return v and copy(v) or nil, v and 0 or nil end
    _G.CreateObject = function(model, pos, rot, opts) objects[#objects + 1] = { model = model, opts = opts } return #objects end
    _G.AttachObjectToEntity = function(h, id, bone, offset) objects[h].to, objects[h].offset = id, offset return true end
    _G.DeleteObject = function(h) objects[h] = false return true end
    if core.wraps then
        _G.RegisterTexture = function(name, o)
            local f = io.open(R .. o.file, 'rb')
            if not f then return false, o.file .. ' is not in this resource' end
            f:close()
            textures[name] = o.file
            return true
        end
        _G.SetVehicleWrap = function(id, w)
            local v = vehicles[id]
            if w == nil and (core.unloaded or (v and not v.away)) then wraps[id] = nil return true end
            if not v or v.away then return false, 'SetVehicleWrap: entity ' .. id .. ' is not a vehicle' end
            assert(textures[w.texture], 'not registered: ' .. tostring(w.texture))
            wraps[id] = copy(w)
            return true
        end
        _G.GetVehicleWrap = function(id) return copy(wraps[id]) end
    end
    if core.lights then
        _G.AddLightString = function(id, o) assert(o.from and o.to and o.attach, 'from, to, attach') lights[id] = { kind = 'string', o = copy(o) } return true end
        _G.AddLightFigure = function(id, o) assert(o.figure and o.attach, 'figure, attach') lights[id] = { kind = 'figure', o = copy(o) } return true end
        _G.RemoveLights = function(id) lights[id] = nil return true end
    end
    _G.TakeItem = function(src, item, count, cb) taken[#taken + 1] = { src = src, item = item, count = count } cb(costOk, costOk and count or 'not enough items') end
end

local function start(opts)
    opts = opts or {}
    core = { wraps = opts.wraps ~= false, lights = opts.lights ~= false, unloaded = opts.unloaded ~= false }
    clock, threads, logs, handlers, net, client, chat, commands, lights, objects, taken = 0, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
    D8Xmas, Xmas, Config = nil, nil, nil
    natives()
    assert(loadfile(R .. 'config.default.lua'))()
    for k, v in pairs(opts.cars or {}) do Config.Cars[k] = v end
    for _, f in ipairs({ 'shared/season.lua', 'shared/parts.lua', 'shared/decorations.lua', 'shared/cars.lua', 'server/main.lua', 'server/cars.lua' }) do assert(loadfile(R .. f))() end
    D8Xmas.CarTree.ready = opts.tree == true   -- both: the model, and the tree of lights without it
    raise('onResourceStart', 'd8-christmas')
    run(10)
end
local function stop() raise('onResourceStop', 'd8-christmas') end

local function player(src, more)
    local p = { source = src, entityId = 100 + src, name = 'Player' .. src, steamId = 'Steam_7656119800000000' .. src, isAdmin = false, position = { x = 0, y = 61, z = 0 } }
    for k, v in pairs(more or {}) do p[k] = v end
    players[src] = p
    return p
end
local function vehicle(id, class, owner, more)
    local v = { entityId = id, class = class, owner = owner and ('7656119800000000' .. owner) or nil, locked = true, allowed = {}, position = { x = id % 50, y = 61, z = 3 } }
    for k, x in pairs(more or {}) do v[k] = x end
    vehicles[id] = v
    return v
end
local function say(src, ...) chat = {}; commands.christmas(src, { ... }) end
local function said() return chat[#chat] and chat[#chat].text or '' end
local function lamps(id) local n, l = 0, {} for k, x in pairs(lights) do if x.o.attach and x.o.attach.entity == id then n = n + 1; l[k] = x end end return n, l end
local function wrapOf(id) return wraps[id] and wraps[id].texture end
local function aim(src, id) for i = #client, 1, -1 do local m = client[i] if m.name == 'd8-christmas:carAim' and m.src == src then source = src; net['d8-christmas:carAim'].fn(id); source = nil; return true end end return false end

-- ---------------------------------------------------------------------------------------------------------------
-- The looks and their pictures
-- ---------------------------------------------------------------------------------------------------------------
start()
check(#D8Xmas.CarLooks >= 4 and #D8Xmas.CarLooks <= 6, 'four to six looks')
for _, l in ipairs(D8Xmas.CarLooks) do
    local f = io.open(R .. D8Xmas.CarFile(l.id), 'rb')
    local head = f and f:read(24) or ''
    if f then f:close() end
    local w = #head == 24 and head:byte(17) * 16777216 + head:byte(18) * 65536 + head:byte(19) * 256 + head:byte(20) or 0
    local h = #head == 24 and head:byte(21) * 16777216 + head:byte(22) * 65536 + head:byte(23) * 256 + head:byte(24) or 0
    check(head:sub(1, 8) == '\137PNG\r\n\26\n' and (w == 512 or w == 1024) and w == h, l.id .. ': a square picture of 512 or 1024 (' .. w .. ' x ' .. h .. ')')
    check(textures[D8Xmas.CarTexture(l.id)] == D8Xmas.CarFile(l.id), l.id .. ': registered as a live texture')
    check(D8Xmas.CarLookOfTexture(D8Xmas.CarTexture(l.id)) == l, l.id .. ': found again from the name of its pattern')
end
local manifest = io.open(R .. 'resource.lua'):read('*a')
check(manifest:find("'data/cars/*.png'", 1, true) and manifest:find("'server/cars.lua'", 1, true) and manifest:find("'client/cars.lua'", 1, true) and manifest:find("'shared/cars.lua'", 1, true),
    'the pictures are in the files players get, and the scripts are in the manifest')
check(D8Xmas.PartOf('cars') ~= nil and Xmas.on('cars'), 'a part of the page /christmas, on in the season')

-- ---------------------------------------------------------------------------------------------------------------
-- /christmas car
-- ---------------------------------------------------------------------------------------------------------------
player(1, { inVehicle = 500 })
player(2)
player(3, { isAdmin = true })
vehicle(500, 'vehicle4x4Truck', 1)
vehicle(501, 'vehicleMotorcycle', 2)
vehicle(502, 'vehicleBicycle', 2, { locked = false })
vehicle(503, 'vehicleMinibike', 2, { allowed = { '76561198000000001' } })

say(1, 'car')
check(wrapOf(500) == 'xmas_car_snowflakes', 'the first time: the first look (' .. tostring(wrapOf(500)) .. ')')
local n, l = lamps(500)
check(n == 7, 'a 4x4: two sills, three roof edges, a wreath and a tree (' .. n .. ')')
check(l.car500l and l.car500l.o.from.x < 0 and l.car500r.o.from.x > 0 and l.car500l.o.from.y == l.car500l.o.to.y and l.car500l.o.to.z > l.car500l.o.from.z, 'the sills run from the back to the front on both sides')
check(l.car500w and l.car500w.o.figure == 'wreath' and l.car500w.o.pos.z > 2, 'a wreath of light on the front')
check(l.car500t and l.car500t.o.figure == 'tree' and l.car500t.o.pos.y > 2, 'a tree of lights on the roof until the model is in the bundle')
check(l.car500l.o.light == false, 'the lamps light nothing around them unless the settings say so')
check(said():find('Snowflakes on red (1 of 6)', 1, true) ~= nil, 'the chat says which look and how to go on (' .. said() .. ')')

say(1, 'car')
check(wrapOf(500) == 'xmas_car_candy' and lamps(500) == 7 and lights.car500l.o.pattern == 'chase', 'again: the next look, its own lights')
for _ = 1, 4 do say(1, 'car') end
check(wrapOf(500) == 'xmas_car_frost' and lights.car500rl.o.drop == 0.14, 'frost has icicles along the roof')
say(1, 'car')
check(wrapOf(500) == nil and lamps(500) == 0 and said():find('off', 1, true), 'after the last one: off')
say(1, 'car', 'gingerbread')
check(wrapOf(500) == 'xmas_car_gingerbread', '/christmas car gingerbread: that one')
say(1, 'car', '2')
check(wrapOf(500) == 'xmas_car_candy', '/christmas car 2: the second one')
say(1, 'car', 'tinsel')
check(wrapOf(500) == 'xmas_car_candy' and said():find('Looks: snowflakes', 1, true), 'a look that does not exist: the list of looks')
say(1, 'car', 'off')
check(wrapOf(500) == nil and lamps(500) == 0, '/christmas car off')

-- looking at a vehicle instead of sitting in it
say(2, 'car')
check(aim(2, 502), 'not in a vehicle: the game is asked which one the player looks at')
check(wrapOf(502) == 'xmas_car_snowflakes', 'an unlocked vehicle of somebody else: yes')
local nb, lb = lamps(502)
check(nb == 2 and lb.car502m and lb.car502m.o.from.x == 0 and lb.car502w, 'on two wheels: one string down the middle and a wreath, no roof and no tree (' .. nb .. ')')
say(1, 'car')
players[1].inVehicle = nil
say(1, 'car')
aim(1, 501)
check(wrapOf(501) == nil and said():find('locked', 1, true), 'a locked vehicle of somebody else: no')
say(1, 'car')
aim(1, 503)
check(wrapOf(503) == 'xmas_car_snowflakes', 'a locked vehicle you have a key of: yes')
say(1, 'car')
aim(1, 0)
check(said():find('look at one close by', 1, true) ~= nil, 'looking at nothing: what to do')
say(3, 'car')
aim(3, 501)
check(wrapOf(501) == 'xmas_car_snowflakes', 'an admin may dress any vehicle')

-- ---------------------------------------------------------------------------------------------------------------
-- /christmas cars
-- ---------------------------------------------------------------------------------------------------------------
say(2, 'cars')
check(said():find('Only admins', 1, true) ~= nil, '/christmas cars is for admins')
say(3, 'cars')
local looksOn = {}
for id in pairs(vehicles) do if wrapOf(id) then looksOn[wrapOf(id)] = true end end
check(wrapOf(500) and wrapOf(501) and wrapOf(502) and wrapOf(503) and lamps(500) == 7, 'every vehicle in the world is dressed')
local kinds = 0 for _ in pairs(looksOn) do kinds = kinds + 1 end
check(kinds == 4, 'one look after the other (' .. kinds .. ' looks on 4 vehicles)')
say(3, 'cars', 'frost')
check(wrapOf(500) == 'xmas_car_frost' and wrapOf(503) == 'xmas_car_frost', '/christmas cars frost: all of them in frost')
say(3, 'cars', 'off')
check(not next(wraps) and not next(lights), '/christmas cars off: it all comes off')
commands.christmas(0, { 'cars' })
check(wrapOf(500) ~= nil, 'from the console too')

-- ---------------------------------------------------------------------------------------------------------------
-- It stays on
-- ---------------------------------------------------------------------------------------------------------------
stop()
lights = {}
start()
run(5000)
check(wrapOf(500) ~= nil and lamps(500) == 7 and lamps(503) > 0, 'after a restart: the lights are back on every dressed vehicle')
-- stored in a garage and taken out again: the core moves the pattern to the new vehicle
local look500 = wrapOf(500)
wraps[600] = wraps[500]; wraps[500] = nil
vehicles[500] = nil
vehicle(600, 'vehicle4x4Truck', 1)
run(5000)
check(lamps(500) == 0 and lamps(600) == 7 and wrapOf(600) == look500, 'stored and taken out again: the lights come along with the pattern')
-- far away and back
vehicles[600].away = true
run(5000)
check(lamps(600) == 0 and wrapOf(600) == look500, 'far away: its lights go (they cost nothing there), its pattern stays')
vehicles[600].away = nil
run(5000)
check(lamps(600) == 7, 'back: its lights again')
-- another script gives it its own pattern
textures.other = 'x.png'
wraps[600] = { texture = 'other' }
run(5000)
check(lamps(600) == 0 and wrapOf(600) == 'other', 'another script gave it its own pattern: ours gives way')

-- ---------------------------------------------------------------------------------------------------------------
-- After the season
-- ---------------------------------------------------------------------------------------------------------------
say(3, 'cars', 'snowflakes')
vehicles[503].away = true
date.month, date.day = 1, 10
Xmas.refresh()
run(40000)
check(not Xmas.on('cars') and wrapOf(500) == nil and wrapOf(501) == nil and not next(lights), 'after the season every look goes')
check(wrapOf(503) == nil, 'also from a vehicle far away')
vehicles[503].away = nil
check(not kvp.cars or #kvp.cars.dressed == 0, 'and nothing is kept for next year')

-- the same on a Day8Core that cannot take a pattern off a vehicle far away: when it comes back
date.month, date.day = 12, 24
vehicles[600] = nil
vehicle(500, 'vehicle4x4Truck', 1)
wraps = {}
start({ unloaded = false })
say(3, 'cars', 'candy')
vehicles[503].away = true
date.month, date.day = 1, 10
Xmas.refresh()
run(40000)
check(wrapOf(503) == 'xmas_car_candy', 'an older Day8Core: the pattern stays on a vehicle far away for now')
vehicles[503].away = nil
run(40000)
check(wrapOf(503) == nil, '... and comes off when it is here again')

-- AfterSeason = 'stay'
date.month, date.day = 12, 24
wraps = {}
start({ cars = { AfterSeason = 'stay' } })
say(3, 'cars', 'jumper')
date.month, date.day = 1, 10
Xmas.refresh()
run(40000)
check(wrapOf(500) == 'xmas_car_jumper' and lamps(500) == 7, "AfterSeason = 'stay': they keep their look")

-- ---------------------------------------------------------------------------------------------------------------
-- The settings
-- ---------------------------------------------------------------------------------------------------------------
date.month, date.day = 12, 24
wraps = {}
players[1].inVehicle = 500
start({ cars = { Looks = { 'candy', 'frost' } } })
say(1, 'car') say(1, 'car')
check(wrapOf(500) == 'xmas_car_frost' and said():find('(2 of 2)', 1, true), 'Looks: only those, in turn')
wraps, kvp = {}, {}
start({ cars = { Cost = { item = 'casinoCoin', count = 25 } } })
say(1, 'car')
check(wrapOf(500) == 'xmas_car_snowflakes' and taken[1] and taken[1].item == 'casinoCoin' and taken[1].count == 25, 'Cost: it is taken')
costOk = false
say(1, 'car')
check(wrapOf(500) == 'xmas_car_snowflakes' and said():find('costs 25 casinoCoin', 1, true), 'Cost: not enough, no new look')
costOk = true
players[3].inVehicle = 501
say(3, 'car')
check(#taken == 2 and wrapOf(501) ~= nil, 'admins never pay')
start({ cars = { Who = 'admins' } })
say(2, 'car')
check(said():find('Only admins', 1, true) ~= nil, "Who = 'admins': a player may not")
start({ cars = { Lights = false } })
say(3, 'car', 'candy')
check(wrapOf(501) == 'xmas_car_candy' and lamps(501) == 0, 'Lights = false: the pattern only')
wraps = {}
start({ cars = { MaxLit = 2 } })
say(3, 'cars')
local litCars = 0 for id in pairs(vehicles) do if lamps(id) > 0 then litCars = litCars + 1 end end
check(litCars == 2 and wrapOf(503) ~= nil, 'MaxLit: lights on that many, the pattern on all')
wraps = {}
start({ tree = true })
say(1, 'car')
local tree
for _, o in ipairs(objects) do if o and o.model:find('Deco_TreeSmall', 1, true) then tree = o end end
check(tree and tree.to == 500 and tree.offset.y > 2 and not lights.car500t, 'the tree model on the roof once it is in the bundle')

-- ---------------------------------------------------------------------------------------------------------------
-- An older Day8Core
-- ---------------------------------------------------------------------------------------------------------------
wraps = {}
start({ wraps = false })
say(1, 'car')
check(lamps(500) == 7 and said():find('No patterns on this server: they need Day8Core 0.7.236', 1, true), 'without patterns: the lights, and the chat says so')
check(D8Xmas.PartOf('cars').text:find('0.7.236', 1, true) ~= nil, '... and so does the page')
start({ lights = false })
say(1, 'car')
check(wrapOf(500) ~= nil and lamps(500) == 0 and said():find('No lights on this server', 1, true), 'without lights: the pattern, and the chat says so')
start({ wraps = false, lights = false })
check(not Xmas.on('cars') and Xmas.missing('cars'):find('0.7.235', 1, true), 'without both: the part stays off and says what it needs')
say(1, 'car')
check(said():find('cannot be on here', 1, true) ~= nil, '... and so does /christmas car')

out(('christmas_cars_test: %d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
