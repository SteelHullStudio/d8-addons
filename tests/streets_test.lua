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
local function plan(posts, more) return X.StreetPlan(posts, more) end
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
for _, t in ipairs(classic) do if t.string then check(t.string.from.y - t.string.sag > 60 + 3.3, 'a string between classic posts stays above heads and roofs of cars') end end
local broken = {}
for i = 0, 7 do broken[#broken + 1] = post(i % 2 == 0 and 'streetLightBroken' or 'streetLight01', 68, 9 + i * 25, 2); broken[#broken + 1] = post('streetLight01', 81, 9 + i * 25, 0) end
local flick = 0
for _, t in ipairs(plan(broken)) do if t.string and t.string.pattern == 'broken' then flick = flick + 1 end end
check(flick > 0, 'a broken lamp post has a broken garland')
-- posts that come in one by one, as while driving, give the same streets as all at once
local function ids(list) local t = {} for _, e in ipairs(list) do t[#t + 1] = e.id end table.sort(t) return table.concat(t, ' ') end
local town, seed = {}, 7
local function dice(n) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % n end
for i = 1, 220 do
    local p = post(({ 'streetLight01', 'streetLight01', 'streetLight02', 'streetLightClassic', 'streetLight04' })[dice(5) + 1], dice(40) * 6, dice(40) * 6, dice(4) + (dice(4) == 0 and 24 or 0), 69 + dice(2))
    town[#town + 1] = p
end
local seen, once = {}, {}
for _, p in ipairs(town) do if not seen[p.key] then seen[p.key] = true; once[#once + 1] = p end end
for _, plenty in ipairs({ false, true }) do
    local whole = ids(plan(once, plenty))
    for round = 1, 6 do
        for i = #once, 2, -1 do local j = dice(i) + 1; once[i], once[j] = once[j], once[i] end
        local grown, got = X.NewStreets(), {}
        for i = 1, #once, 9 do
            local some = {}
            for j = i, math.min(#once, i + 8) do some[#some + 1] = once[j] end
            X.StreetAdd(grown, some)
            if round % 2 == 0 then for _, p in pairs(grown.posts) do X.StreetThings(p, plenty) end end    -- also when it was asked in between
        end
        for _, p in pairs(grown.posts) do for _, t in ipairs(X.StreetThings(p, plenty)) do got[#got + 1] = t end end
        check(ids(got) == whole, 'posts coming in bit by bit: the same streets, round ' .. round)
    end
end
check(X.StreetNight(22, 20, 6) and X.StreetNight(3, 20, 6) and not X.StreetNight(12, 20, 6) and not X.StreetNight(6, 20, 6), 'from dusk to dawn')

-- ---- every figure hangs on its post --------------------------------------------------------------------------------
-- how the figures of Day8 are turned: x to the right for who looks at the front, heading 0 looks north
local function world_(o, x, y)
    local a, k = math.rad(o.heading), o.scale or 1
    return o.pos.x - x * k * math.cos(a), o.pos.y + y * k, o.pos.z + x * k * math.sin(a)
end
local WIDE = { star = { -0.76, 0.76, -0.65, 0.8 }, snowflake = { -0.88, 0.88, -1.02, 1.02 }, bell = { -0.62, 0.62, -0.8, 0.84 }, comet = { -1.76, 1.95, -0.65, 0.91 }, candycane = { -0.96, 0.12, 0, 2.26 } }
local TIES = { star = { { 0, 0.8 } }, snowflake = { { 0, 1.02 } }, bell = { { 0, 0.62 } }, comet = { { -1.236, 0.714 }, { 0.8, 0.47 } }, candycane = { { -0.42, 2.26 } } }
local met, kindsMet = {}, 0
for name, post_ in pairs(X.StreetPosts) do
    for _, turn in ipairs({ 0, 1, 2, 3, 24, 25, 26, 27 }) do
        for n = 0, 59 do
            local x, z = (n % 10) * 77 - 300, math.floor(n / 10) * 101 - 200
            -- alone, and with a post across
            for _, pair in ipairs({ false, true }) do
                local posts = { post(name, x, z, turn, 69) }
                if pair and turn < 4 then
                    local a = math.rad(turn * 90)
                    posts[2] = post(name, x - math.floor(13 * math.cos(a) + 0.5), z + math.floor(13 * math.sin(a) + 0.5), (turn + 2) % 4, 69)
                end
                for _, t in ipairs(plan(posts, true)) do
                    if t.id:sub(1, 1) == 'p' then
                        local f, w, at = t.figure, WIDE[t.figure.figure], nil
                        for _, p in ipairs(posts) do if t.id == 'p' .. p.key then at = p end end
                        local cx, cy, cz = at.x + 0.5, at.y + 0.5, at.z + 0.5
                        local thick = name == 'streetLightClassic' and 0.07 or 0.25
                        local near, far = math.huge, 0
                        for _, ex in ipairs({ w[1], w[2] }) do
                            local px, _, pz = world_(f, ex, 0)
                            local d = math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2)
                            near, far = math.min(near, d), math.max(far, d)
                        end
                        local what = name .. ' ' .. f.figure .. ' turn ' .. turn .. ': '
                        check(near - thick >= 0.05 and near - thick <= 0.25, what .. 'close beside the pole, not in it and not loose')
                        check(far < 3, what .. 'not far over the road')
                        local top, low = f.pos.y + w[4] * f.scale, f.pos.y + w[3] * f.scale
                        if name == 'streetLightClassic' then
                            check(top < cy + 3.5 and low > at.y + 2.1 and far <= 1.3, what .. 'under the lantern, above heads, small enough')
                        else check(top < cy - 1.67 and low > cy - 5, what .. 'under the lamp and its arm, on the pole') end
                        -- each hook ends where the figure is, and starts on the arm
                        local strokes = t.iron.figure.strokes
                        for i, tie in ipairs(TIES[f.figure]) do
                            local tx, ty, tz = world_(f, tie[1], tie[2])
                            local hook = strokes[3 + i].points
                            local hx, hy, hz = world_(t.iron, hook[2][1], hook[2][2])
                            check(math.abs(tx - hx) + math.abs(ty - hy) + math.abs(tz - hz) < 0.01, what .. 'the hook holds the figure')
                            check(math.abs(hook[1][1]) <= math.abs(strokes[1].points[2][1]) and hook[1][1] * strokes[1].points[2][1] >= 0, what .. 'the hook is on the arm')
                        end
                        check(t.iron.pos.x == cx and t.iron.pos.z == cz, what .. 'the arm is on the pole')
                        if not met[name .. f.figure] then met[name .. f.figure] = true; kindsMet = kindsMet + 1 end
                    end
                end
            end
        end
    end
end
check(kindsMet >= 30, 'nearly every figure was seen on every kind of post: ' .. kindsMet .. ' of 35')
check(#plan({ post('streetLight01', 10, 10, 12), post('streetLightClassic', 40, 10, 16) }, true) == 0, 'a lamp that lies on a wall is no post')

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
local rebuilt = {}          -- square and moment: how often a square is drawn anew
SetLights = function(id, o)
    assert(lights[id]).on = o.on; lights[id].at = clock; calls = calls + 1
    local x, z = id:match('^street:.(%-?%d+),%d+,(%-?%d+)')
    rebuilt[math.floor(z / 128) .. '@' .. clock] = true
end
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
local function number(f) local n = 0; for id, l in pairs(lights) do if id:sub(1, 7) == 'street:' and (not f or f(l)) then n = n + 1 end end; return n end
run(6000); check(number() == 0, 'nothing before the server spoke')
net['d8-christmas:streets']('off', false, 100, 90, true); run(4000)
local there = number()
check(there > 0 and number(function(l) return l.on end) == 0, 'by day they hang there, without light')
calls = 0; run(60000); check(calls == 0, 'standing still: nothing is done')
net['d8-christmas:streets']('on', false, 100, 90, true); run(600)
local first = number(function(l) return l.on end)
run(12000)
check(first < there and number(function(l) return l.on end) == there, 'they go on one after the other, and then all burn')
local times, kinds = {}, 0
for id, l in pairs(lights) do if id:sub(1, 5) ~= 'iron:' and not times[l.at] then times[l.at] = true; kinds = kinds + 1 end end
check(kinds >= 3, 'in a wave along the street')
local moments, squares = 0, {}
for k in pairs(rebuilt) do moments = moments + 1; squares[k:match('^[^@]+')] = (squares[k:match('^[^@]+')] or 0) + 1 end
for _, n in pairs(squares) do check(n <= 2, 'the lights of a square change in at most two goes, not one by one') end
longest = 0; run(40000, 22.2)
check(me.z > 800 and number() > 0 and number() <= there * 2 + 4, 'at 80 km/h the street ahead is there and the one behind is gone')
check(longest <= 4, 'never more than a few at a time')
net['d8-christmas:streets']('off', false, 100, 90, true); run(12000); check(number(function(l) return l.on end) == 0, 'at dawn off again')
world = street(60); table.remove(world, math.floor((me.z - 9) / 25) * 2 + 1); run(8000)
local loose = 0
for id in pairs(lights) do for key in id:gmatch('%-?%d+,%d+,%-?%d+') do local ok = false; for _, p in ipairs(world) do ok = ok or p.key == key end; if not ok then loose = loose + 1 end end end
check(loose == 0 and number() > 0, 'a lamp post that is broken: nothing keeps hanging on it')
net['d8-christmas:streets']('off', true, 100, 12, true); run(8000); check(number() <= 12 and number() > 0, 'never more than the config says')
net['d8-christmas:streets']('gone', false, 100, 90, true); run(3000); check(number() == 0, 'gone: all taken down')

io.write(('streets_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
