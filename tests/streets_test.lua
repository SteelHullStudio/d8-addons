-- d8-christmas, lights in the streets: which posts get what, on and off along the street, and the work it takes
-- (stub natives). Run from the repository root: luajit tests/streets_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-christmas/'
local function load_(f) return assert(loadfile(R .. f))() end
print = function() end
load_('shared/season.lua'); load_('shared/streets.lua')
local X = D8Xmas

local function post(name, x, z, rotation, y) y = y or 69; return { name = name, x = x, y = y, z = z, rotation = rotation, key = x .. ',' .. y .. ',' .. z } end
local function plan(posts, more, most) return X.StreetPlan(posts, more, most or 9999) end
local function count(list, letter) local n = 0; for _, t in ipairs(list) do if t.id:sub(1, 1) == letter then n = n + 1 end end; return n end
local function has(list, id) for _, t in ipairs(list) do if t.id == id then return t end end end

-- A street along z, 13 metres wide, a post on both sides every 25 metres, as the game's own towns have them.
-- The lamp of a post turned 0 reaches to the west, turned 2 to the east.
local function street(n)
    local t = {}
    for i = 0, n - 1 do
        t[#t + 1] = post('streetLight01', 68, 9 + i * 25, 2)
        t[#t + 1] = post('streetLight01', 81, 9 + i * 25, 0)
    end
    return t
end
local eight = plan(street(8))
check(count(eight, 's') == 4 and count(eight, 'm') == 4, 'garlands over the street, at every second pair of posts')
check(count(eight, 'p') == 4, 'the pairs in between have a figure on one of the two posts')
local kind = nil
for _, t in ipairs(eight) do if t.figure then check(kind == nil or kind == t.figure.figure, 'one kind of figure in one street'); kind = t.figure.figure end end
local str, mid = eight[1].string, eight[2].figure
check(str.from.x == 68.5 and str.to.x == 81.5 and str.from.z == str.to.z, 'the string goes from pole to pole, straight over the street')
check(mid.pos.x == 75 and (mid.heading == 0 or mid.heading == 180), 'the figure hangs in the middle and looks along the street')
local ground = 69 - 9
check(mid.pos.y - 1.1 * 1.3 > ground + 4.5, 'high enough for a truck')
local full = plan(street(8), true)
check(count(full, 's') == 8 and count(full, 'm') == 4, 'the last days before Christmas: a garland over every pair, a figure in every second one')
check(has(full, eight[1].id) ~= nil, 'and what hung already stays')

-- the same for everybody, wherever they stand
local back = {}
for i, p in ipairs(street(8)) do table.insert(back, 1, p) end
local same = plan(back)
local all = #same == #eight
for _, t in ipairs(eight) do
    local o = has(same, t.id)
    all = all and o ~= nil and (not o.string or (o.string.from.x == t.string.from.x and o.string.colors[1] == t.string.colors[1])) and (not o.figure or o.figure.figure == t.figure.figure)
end
check(all, 'in another order of posts: the same street')
local far = {}
for _, p in ipairs(street(20)) do if p.z > 100 then far[#far + 1] = p end end
for _, t in ipairs(plan(far)) do if t.z > 140 then all = all and has(plan(street(20)), t.id) ~= nil end end
check(all, 'who sees only a part of the street sees that part the same')

check(count(plan({ post('streetLight01', 68, 0, 2), post('streetLight01', 81, 0, 0, 75) }), 's') == 0, 'no string between posts at very different heights')
check(count(plan({ post('streetLight01', 68, 0, 0), post('streetLight01', 81, 0, 2) }), 's') == 0, 'no string between posts that turn their back on each other')
check(count(plan({ post('streetLight01', 68, 0, 2), post('streetLight01', 104, 0, 0) }), 's') == 0, 'nor when they stand too far apart')
local row = {}
for i = 0, 7 do row[#row + 1] = post('streetLight01', 30 + i * 20, 5, 1) end
local one = plan(row)
check(count(one, 's') >= 2 and count(one, 's') <= 5 and one[1] ~= nil, 'posts on one side only: garlands along the street, not everywhere')
for _, t in ipairs(one) do if t.string then check(math.abs(t.string.to.x - t.string.from.x) == 20 and t.string.to.z == t.string.from.z, 'from one post to the next one') end end
local crossing = plan({ post('streetLight01', 65, 69, 25), post('streetLight01', 84, 69, 24), post('streetLight01', 65, 89, 26), post('streetLight01', 84, 89, 27) })
check(count(crossing, 's') == 2 and count(crossing, 'm') == 1, 'a crossing: two strings that cross, one star in the middle')
check(count(plan({ post('streetLight01', 68, 59, 25) }, false), 'p') == 0, 'a corner post alone stays bare')
local classic = plan({ post('streetLightClassic', 100, 2, 0, 60), post('streetLightClassic', 100, 12, 1, 60) })
for _, t in ipairs(classic) do if t.string then check(t.string.from.y - t.string.sag > 60 + 4, 'a string between classic posts stays above heads and roofs of cars') end end
local broken = {}
for i = 0, 7 do broken[#broken + 1] = post(i % 2 == 0 and 'streetLightBroken' or 'streetLight01', 68, 9 + i * 25, 2); broken[#broken + 1] = post('streetLight01', 81, 9 + i * 25, 0) end
local flick = 0
for _, t in ipairs(plan(broken)) do if t.string and t.string.pattern == 'broken' then flick = flick + 1 end end
check(flick > 0, 'a broken lamp post has a broken garland')
check(#plan(street(30), true, 40) <= 40, 'never more than asked')
check(X.StreetNight(22, 20, 6) and X.StreetNight(3, 20, 6) and not X.StreetNight(12, 20, 6) and not X.StreetNight(6, 20, 6), 'from dusk to dawn')

-- ---- the server --------------------------------------------------------------------------------------------------
load_('config.default.lua')
local sent, net, hour, part, on, date = {}, {}, 12, nil, true, 1201
Xmas = { now = { date = 1201 }, on = function() return on end, native = function(n) return rawget(_G, n) end, part = function(id, p) if id == 'lights' then part = p end end }
RegisterNetEvent = function(n, o, f) net[n] = f or o end
TriggerClientEvent = function(n, to, ...) sent[#sent + 1] = { to, ... } end
GetWorldTime = function() return 5, hour, 0 end
local thread
CreateThread = function(f) thread = coroutine.create(f) end
Wait = function(ms) coroutine.yield(ms) end
load_('server/streets.lua')
check(part.missing() == 'needs Day8Core 0.7.235', 'an older Day8Core: the page says why it is off')
part.start()
check(#sent == 1 and sent[1][1] == -1 and sent[1][2] == 'off', 'by day: off')
coroutine.resume(thread); coroutine.resume(thread); coroutine.resume(thread)
check(#sent == 1, 'nothing is sent as long as nothing changes')
hour = 20; coroutine.resume(thread)
check(#sent == 2 and sent[2][2] == 'on' and sent[2][3] == false, 'at dusk one message: on')
Xmas.now.date = 1220; coroutine.resume(thread)
check(#sent == 3 and sent[3][3] == true, 'from 18 December: more of them')
source = 7; net['d8-christmas:streetsHello'](); check(sent[4][1] == 7 and sent[4][4] == 100, 'who joins hears how it is')
on = false; part.stop(); check(sent[5][2] == 'gone', 'switched off on the page, or after the season: gone')

-- ---- a player's game ---------------------------------------------------------------------------------------------
local lights, calls, clock, me, longest = {}, 0, 0, { x = 75, y = 60, z = 400 }, 0
AddLightFigure = function(id, o) assert(#id <= 64); lights[id] = { on = o.on, b = o.brightness, at = clock }; calls = calls + 1 end
AddLightString = AddLightFigure
SetLights = function(id, o) assert(lights[id]).on = o.on; lights[id].b = o.brightness; lights[id].at = clock; calls = calls + 1 end
RemoveLights = function(id) lights[id] = nil; calls = calls + 1 end
local world = street(60)
GetBlocksNamed = function(_, r)
    local t = {}
    for _, p in ipairs(world) do
        local dx, dz = p.x - me.x, p.z - me.z
        if dx * dx + dz * dz <= r * r then t[#t + 1] = { name = p.name, x = p.x, y = p.y, z = p.z, rotation = p.rotation } end
    end
    return t, true
end
PlayerPedId = function() return 1 end
GetEntityCoords = function() return me end
GetGameTimer = function() return clock end
TriggerServerEvent = function() end
load_('client/streets.lua')
local function run(ms, speed)
    local till = clock + ms
    while clock < till do
        local before = calls
        local ok, wait = coroutine.resume(thread)
        assert(ok, wait)
        longest = math.max(longest, calls - before)
        local d = math.max(16, wait or 0)
        clock = clock + d
        me.z = me.z + (speed or 0) * d / 1000
    end
end
local function number(f) local n = 0; for _, l in pairs(lights) do if not f or f(l) then n = n + 1 end end; return n end
run(6000); check(number() == 0, 'nothing before the server spoke')
net['d8-christmas:streets']('off', false, 100, 90, true); run(4000)
local there = number()
check(there > 0 and number(function(l) return l.on end) == 0, 'by day they hang there, without light')
calls = 0; run(60000); check(calls == 0, 'standing still: nothing is done')
net['d8-christmas:streets']('on', false, 100, 90, true); run(600)
local first = number(function(l) return l.on end)
run(12000)
check(first < there and number(function(l) return l.on and l.b == 1 end) == there, 'they go on one after the other, and then all burn')
local times, kinds = {}, 0
for _, l in pairs(lights) do if not times[l.at] then times[l.at] = true; kinds = kinds + 1 end end
check(kinds >= 3, 'in a wave along the street')
longest = 0; run(40000, 22.2)
check(me.z > 800 and number() > 0 and number() <= there * 2 + 4, 'at 80 km/h the street ahead is there and the one behind is gone')
check(longest <= 4, 'never more than a few at a time')
net['d8-christmas:streets']('off', false, 100, 90, true); run(12000); check(number(function(l) return l.on end) == 0, 'at dawn off again')
net['d8-christmas:streets']('gone', false, 100, 90, true); run(3000); check(number() == 0, 'gone: all taken down')

io.write(('streets_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
