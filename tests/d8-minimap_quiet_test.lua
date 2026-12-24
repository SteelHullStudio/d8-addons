-- d8-minimap: a look at a player who stands still ends early, and the page still gets everything it needs: a made-up walk
-- with stops, blips, players, waypoints and settings that change, and after every look the page's picture is the real one.
-- Run from the repository root, also with PLACE=1 and PLACE=feed: luajit tests/d8-minimap_quiet_test.lua [another client/main.lua, to compare]
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-minimap/'
local out = print
print = function() end
math.randomseed(11)

local now, threads, callbacks, net, commands, exported, page = 0, {}, {}, {}, {}, {}, {}
local me, blips, shift, reads, floors = { x = 100, y = 40, z = 200, h = 90 }, {}, false, 0, 0
local cell, blocks, lookedAt = nil, 0, nil
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler() end
function RegisterNUICallback(name, fn) callbacks[name] = fn end
function RegisterCommand(name, fn) commands[name] = fn end
function RegisterKeyMapping() end
function exports(name, fn) exported[name] = fn end
function GetCurrentResourceName() return 'd8-minimap' end
function SetNuiFocus() end
function IsNuiFocused() return false end
function TriggerServerEvent() end
function CreateThread(fn) threads[#threads + 1] = coroutine.create(fn) end
function Wait(ms) now = now + ms; coroutine.yield() end
function GetGameTimer() return now end
function PlayerPedId() return 7 end
function GetEntityCoords() reads = reads + 1; return { x = me.x, y = me.y, z = me.z } end
function GetEntityHeading() return me.h end
function GetMapBlips() local t = {} for i, b in ipairs(blips) do t[i] = { id = b.id, label = b.label, x = b.x, z = b.z } end return t end
local fed = nil
if os.getenv('PLACE') == 'feed' then   -- a Day8 with SetNuiPlace as well: the page has the place from Day8
    function SetNuiPlace(on, every) fed = on and every or nil end
end
if os.getenv('PLACE') then   -- a Day8 with GetPlayerPlace
    local told
    function GetPlayerPlace(moved, turned, again)
        local d = told and { me.x - told.x, me.y - told.y, me.z - told.z }
        if d and not again and d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2 <= moved * moved and math.abs(((me.h - told.h + 540) % 360) - 180) <= turned then return false end
        told = { x = me.x, y = me.y, z = me.z, h = me.h }
        return me.x, me.y, me.z, me.h
    end
end
local function here() return math.floor(me.x) .. ',' .. math.floor(me.y) .. ',' .. math.floor(me.z) end
-- as Day8Core: whole when asked, else what changed since the last look (another block, or something built)
function GetRadarChanges(_, _, whole)
    local d = { cx = math.floor(me.x), cy = math.floor(me.y), cz = math.floor(me.z), built = blocks, full = whole or nil }
    if not whole and lookedAt ~= blocks then d.changes = {} end
    lookedAt = blocks
    return d
end
local function copy(list) local t = {} for i, e in ipairs(list) do t[i] = tostring(e.id) .. '@' .. tostring(e.x) .. ',' .. tostring(e.z) end return table.concat(t, ' ') end
function SendNUIMessage(m)
    if m.type == 'minimapSettings' then page.zoom, page.ways = m.zoom, copy(m.waypoints) return end
    if m.type ~= 'minimapTick' then return end
    page.zoom = m.zoom
    if m.x then page.x, page.y, page.z, page.h = m.x, m.y, m.z, m.heading else page.without = true end
    if m.blocks then page.cell, page.built = m.blocks.cx .. ',' .. m.blocks.cy .. ',' .. m.blocks.cz, m.blocks.built end
    if m.blips then page.blips, page.blipAt = copy(m.blips), now end
    if m.players then page.players = copy(m.players) end
    if m.waypoints then page.ways = copy(m.waypoints) end
end
assert(loadfile(R .. 'config.default.lua'))()
assert(loadfile(arg[1] or (R .. 'client/main.lua')))()
local hud = threads[1]
local function tick() assert(coroutine.resume(hud)) end

-- less than 5 cm over the edge of a block is not a step yet
local function edge() for _, v in ipairs({ me.x, me.z }) do local f = v % 1 if f < 0.051 or f > 0.949 then return true end end return false end
local players, ways, wrong, first = {}, {}, 0, nil
local blipsSince, cellSince, builtSince = 0, 0, 0
local function near(a, b, d) return a and math.abs(a - b) < d end
local function is(ok, what) if not ok then wrong = wrong + 1; first = first or (what .. ' at ' .. now) end end
tick() tick()
for step = 1, 20000 do
    local moving = math.floor(step / 60) % 2 == 0
    local before = here()
    if moving then me.x = me.x + math.random() * 0.8 - 0.3; me.z = me.z + math.random() * 0.4 me.h = (me.h + math.random(0, 9)) % 360
    elseif math.random(40) == 1 then me.x = me.x + 0.03 end
    if here() ~= before then cellSince = now end
    if math.random(90) == 1 then blips[math.random(3)] = { id = 'b' .. step, x = step, z = 5 }; if not blips[1] then blips = {} end blipsSince = now end
    if math.random(90) == 1 then players = { { id = step, x = step, z = 1 } }; net['d8-minimap:players'](players) end
    if math.random(120) == 1 then commands.waypoint(nil, { tostring(step), '7', 'w' }) ways[#ways + 1] = step end
    if #ways > 4 then commands.waypoint(nil, { 'clear' }) ways = {} end
    if math.random(200) == 1 then exported.AddWaypoint(step, 3, 'x') ways[#ways + 1] = step end
    if math.random(120) == 1 then commands[math.random(2) == 1 and '+d8_minimap_zoomin' or '+d8_minimap_zoomout']() end
    if math.random(150) == 1 then blocks = blocks + 1; builtSince = now end
    if math.random(700) == 1 then callbacks.ready(nil, function() end) end
    if math.random(700) == 1 then callbacks.blocks(nil, function() end) end
    tick()
    if fed then page.x, page.z, page.h = me.x, me.z, me.h end
    is(near(page.x, me.x, 0.051) and near(page.z, me.z, 0.051) and near(page.h, me.h, 0.51), 'where the player is')
    is(now - blipsSince <= 1400 or page.blips == copy(blips), 'the blips')
    is(page.players == copy(players), 'the players')
    local n = 0 for _ in (page.ways or ''):gmatch('@') do n = n + 1 end
    is(n == #ways, 'the waypoints')
    is(now - cellSince <= 800 or page.cell == here() or edge(), 'the block the terrain is of')
    is(now - builtSince <= 2600 or page.built == blocks, 'what was built')
end
check(wrong == 0, ('20000 looks: the page shows what there is (%d wrong, first: %s)'):format(wrong, tostring(first)))

if os.getenv('PLACE') == 'feed' then
    check(page.without and fed == 200, 'the page has the place from Day8 itself, at the pace of the config')
    callbacks.updatePrefs({ visible = false }, function() end) tick() tick()
    check(fed == nil, 'hidden: Day8 sends nothing either')
    callbacks.updatePrefs({ visible = true }, function() end) tick()
    check(fed == 200, 'shown again: it does')
end

-- standing still: how many lines of the script a look runs
local lines = 0
if rawget(_G, 'jit') then jit.off() jit.flush() end   -- compiled code does not count its lines
callbacks.ready(nil, function() end)
for _ = 1, 20 do tick() end
debug.sethook(hud, function() lines = lines + 1 end, 'l')
for _ = 1, 50 do tick() end
debug.sethook(hud)
check(lines / 50 < 60,   -- on average, with the full looks for blips and terrain in it; it was 103
     ('standing still a look is short (%.0f lines)'):format(lines / 50))

out(('d8-minimap_quiet_test: %d passed, %d failed (%.0f lines a look, standing)'):format(passed, failed, lines / 50))
os.exit(failed == 0 and 0 or 1)
