-- d8-map remembers the player's map choices and their waypoint (Day8Core client storage), and works as before without it.
-- Run from the repository root: luajit tests/d8-map_memory_test.lua  (the page side: node tests/d8-map_memory_test.js)
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-map/'

local function start(store, day8)   -- day8: one with SetNuiLocation
    local E = { threads = {}, me = { x = 1, y = 2, z = 3 }, now = 0, nui = {}, cbs = {}, writes = 0, on = {}, sent = {} }
    local env = setmetatable({}, { __index = _G })
    env.print = function() end
    env.AddEventHandler = function(n, fn) E.on[n] = fn end
    env.RegisterNetEvent = function(n, fn) E.on[n] = fn end
    env.RegisterCommand = function() end
    env.RegisterKeyMapping = function() end
    env.RegisterNUICallback = function(n, fn) E.cbs[n] = fn end
    env.exports = function(n, fn) E.cbs['export:' .. n] = fn end
    env.GetCurrentResourceName = function() return 'd8-map' end
    env.SetNuiFocus = function() end
    env.SendNUIMessage = function(m) E.nui[#E.nui + 1] = m end
    env.TriggerServerEvent = function(...) E.sent[#E.sent + 1] = { ... } end
    env.Notify = function() end
    env.PlayerPedId = function() return 7 end
    env.GetEntityCoords = function() E.looks = (E.looks or 0) + 1 return E.me end
    env.CreateThread = function(fn) E.threads[#E.threads + 1] = { co = coroutine.create(fn), at = E.now } end
    env.Wait = function(ms) coroutine.yield(ms) end
    if day8 then env.SetNuiLocation = function(on) E.location = on end end
    env.GetEntityHeading = function() return 0 end
    env.SetResourceKvp, env.GetResourceKvp = nil, nil
    if store then
        env.SetResourceKvp = function(k, v, place) E.writes = E.writes + 1; store[(place or 'global') .. '|' .. k] = v end
        env.GetResourceKvp = function(k, place) return store[(place or 'global') .. '|' .. k] end
    end
    env._G = env
    for _, f in ipairs({ 'config.default.lua', 'client/main.lua' }) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
    end
    E.cb = function(n, data) local out; E.cbs[n](data, function(r) out = r end); return out end
    E.open = function() E.cbs['export:OpenMap']() for i = #E.nui, 1, -1 do if E.nui[i].action == 'open' then return E.nui[i] end end end
    return E
end

local store = {}
local a = start(store)
check(a.open().prefs == false, 'the first time there is nothing kept: the page uses its defaults')
check(a.writes == 0, 'nothing is written at the start')
a.cb('prefs', { zoom = 4.5, showPois = false, showBlips = true, showNames = false, hd = true, tiers = '345' })
local kept = store['global|prefs']
check(kept and kept.zoom == 4.5 and kept.showPois == false and kept.showNames == false and kept.hd == true and kept.tiers == '345', 'zoom, layers, HD and tiers are kept')
local w = a.writes
a.cb('prefs', { zoom = 4.5, showPois = false, showBlips = true, showNames = false, hd = true, tiers = '345' })
check(a.writes == w, 'the same choices again write nothing')
a.cb('prefs', { zoom = 6, showPois = false, showBlips = true, showNames = false, hd = true, tiers = '' })
check(store['global|prefs'].tiers == '' and store['global|prefs'].zoom == 6, 'no tiers at all is a choice that is kept too')

local b = start(store)
local p = b.open().prefs
check(p and p.zoom == 6 and p.hd == true and p.showPois == false and p.tiers == '', 'after a restart the map opens as the player left it')
check(b.writes == 0, 'loading writes nothing')

local c = start({ ['global|prefs'] = { zoom = 1e9, showPois = 'yes', hd = false, tiers = '5x93155', extra = 'drop' } })
local cp = c.open().prefs
check(cp and cp.zoom == 32 and cp.showPois == nil and cp.hd == false and cp.tiers == '135' and cp.extra == nil, 'odd kept values are cleaned: zoom clamped, wrong kinds and unknown fields dropped')
local d = start({ ['global|prefs'] = 'broken' })
check(d.open().prefs == false, 'a kept value of the wrong kind gives the defaults')
local d2 = start({ ['global|prefs'] = { zoom = 0 / 0 } })
check(d2.open().prefs == false, 'a kept zoom that is not a number gives the defaults')

-- Another resource opens the map on a spot at its own zoom (the tour, a phone app): never kept.
local h = { ['global|prefs'] = { zoom = 2, hd = false } }
local x = start(h)
x.cbs['export:OpenMap']({ center = { x = 5, z = 5 }, zoom = 9 })
check(x.writes == 0, 'opening the map through the export writes nothing')
x.cb('prefs', { showNames = false, hd = false, showPois = true, showBlips = true, tiers = '012345' })
check(h['global|prefs'].zoom == 2 and h['global|prefs'].showNames == false, 'choices sent without a zoom keep the player\'s kept zoom')
x.cb('prefs', { zoom = 3.5, showNames = false, hd = false, showPois = true, showBlips = true, tiers = '012345' })
check(h['global|prefs'].zoom == 3.5, 'the player\'s own zoom is kept')

local e = start(nil)
check(e.open().prefs == false, 'without client storage the map opens as before')
check(e.cb('prefs', { zoom = 3 }).ok == true, 'without client storage the page can still send its choices')

-- ==== the waypoint is there again when the player comes back ====
-- start() is one time playing on this server (or in this world of one's own); join() is what the game does then.
local function join(st) local s = start(st) s.on.onClientResourceStart('d8-map', false) return s end
local function gives(s) -- what the script gives the server when it starts, as text
    for _, e in ipairs(s.sent) do if e[1] == 'd8-map:resync' then return ('%s %s %s'):format(tostring(e[2]), tostring(e[3]), tostring(e[4])) end end
    return 'nothing'
end
local function at(s, x, z) s.on.playerLocationChanged({ pos = { x = x, y = 40, z = z }, heading = 0 }) end
local st = {}
local g = join(st)
check(gives(g) == 'nothing' and g.writes == 0, 'the first time there is no waypoint to give, and nothing is written')
g.cb('setWaypoint', { x = 100.5, z = -250, label = 'Camp' })
check(gives(join(st)) == '100.5 -250 Camp', 'set, and gone from the game: given to the server at the next start (' .. gives(join(st)) .. ')')
check(st['global|waypoint'] == nil and st['server|waypoint'] ~= nil, 'kept for this server only, not for others')
local w1 = join(st).writes
check(w1 == 0, 'coming back writes nothing')
local again = start(st) again.on.onClientResourceStart('d8-map', true)
check(gives(again) == 'nil nil nil', 'after an ensure the server still knows it: only asked for')
local other = start(st) other.on.onClientResourceStart('d8-radar', false)
check(#other.sent == 0, 'another resource that starts changes nothing')

g = join(st) g.cb('setWaypoint', { x = 7, z = 8 })
check(gives(join(st)) == '7 8 Waypoint', 'a new one takes the place of the old one')
g = join(st) g.cb('clearWaypoint')
check(gives(join(st)) == 'nothing', 'cleared by the player: it stays away')
local wr = g.writes g.cb('clearWaypoint')
check(g.writes == wr, 'clearing again writes nothing')

g = join(st) g.cb('setWaypoint', { x = 500, z = 500, label = 'Trader' }) g.on['d8-map:waypoint']({ x = 500, y = 40, z = 500, label = 'Trader' })
at(g, 400, 500) check(gives(join(st)) == '500 500 Trader', 'on the way there it is still kept')
at(g, 495, 500) check(gives(join(st)) == 'nothing', 'reached: it does not come back')

g = join(st) g.cb('setWaypoint', { x = 500, z = 500, label = 'Trader' })
g.on['d8-map:waypoint']({ x = -300, y = 40, z = 20, label = 'Meeting point' })
check(gives(join(st)) == '500 500 Trader', 'a waypoint another resource sets does not take the place of the player\'s own')
at(g, -300, 20) check(gives(join(st)) == '500 500 Trader', 'nor does reaching that one')
g.on['d8-map:waypoint'](false) check(gives(join(st)) == '500 500 Trader', 'nor another resource that clears it')

for _, odd in ipairs({ 'broken', 5, {}, { x = 'a', z = 3 }, { x = 0 / 0, z = 3 }, { x = 4 } }) do
    check(gives(join({ ['server|waypoint'] = odd })) == 'nothing', 'a kept waypoint that makes no sense is left out')
end
local plain = join(nil) plain.cb('setWaypoint', { x = 1, z = 2, label = 'A' })
check(plain.sent[1][1] == 'd8-map:setWaypoint' and plain.sent[1][2] == 1 and #plain.sent == 1, 'without client storage a waypoint works as before')

-- ==== a Day8 that gives the page the place itself ====
local function run(s, ms, move)   -- time goes on, in steps of 50 ms
    for _ = 50, ms, 50 do
        s.now = s.now + 50
        if move then s.me = { x = s.me.x + move * 0.05, y = 2, z = s.me.z } end
        for i = #s.threads, 1, -1 do
            local t = s.threads[i]
            if t.at <= s.now then
                local ok, wait = coroutine.resume(t.co)
                assert(ok, wait)
                if coroutine.status(t.co) == 'dead' then table.remove(s.threads, i) else t.at = s.now + wait end
            end
        end
    end
end
local st2 = {}
local n = start(st2, true)
check(n.on.playerLocationChanged == nil and start({}).on.playerLocationChanged ~= nil, 'it does not listen to the place, with an older Day8 it does')
check(n.location == nil and #n.threads == 0, 'with the map closed nothing runs')
n.open() check(n.location == true, 'the page gets the place while the map is open')
n.cbs['export:CloseMap']() check(n.location == false, 'and no longer when it is closed')
n.on['d8-map:waypoint'](false) check(#n.threads == 0, 'no waypoint: nothing to watch')
n.cb('setWaypoint', { x = 2001, z = 21, label = 'Trader' })
n.on['d8-map:waypoint']({ x = 2001, y = 40, z = 21, label = 'Trader' }) n.on['d8-map:waypoint']({ x = 2001, y = 40, z = 21, label = 'Trader' })
check(#n.threads == 1, 'a waypoint is watched once')
run(n, 10000) check(n.looks < 15, 'far away it looks about once a second (' .. n.looks .. ' in 10 s)')
run(n, 50000, 55.6)   -- past it at 200 km/h, 18 m beside the road: 17 m of road, a third of a second
check(gives(start(st2)) == 'nothing' and st2['server|waypoint'].x == nil and #n.threads == 0, 'driving past it at 200 km/h reaches it, and the watching stops')
local cleared = 0 for _, m in ipairs(n.nui) do if m.action == 'waypoint' and m.waypoint == false then cleared = cleared + 1 end end
check(cleared == 2, 'the page is told')

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
