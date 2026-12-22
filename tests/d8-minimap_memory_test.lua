-- d8-minimap remembers the player's choices (Day8Core client storage), and works as before without it.
-- Run from the repository root: luajit tests/d8-minimap_memory_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-minimap/'

-- one game start: the client script in an environment of its own; store = { [place|key] = value } or nil (old core)
local function start(store)
    local E = { nui = {}, cbs = {}, cmds = {}, threads = {}, writes = 0 }
    local env = setmetatable({}, { __index = _G })
    env.print = function() end
    env.Config = {}
    env.RegisterNetEvent = function() end
    env.AddEventHandler = function() end
    env.RegisterNUICallback = function(n, fn) E.cbs[n] = fn end
    env.RegisterCommand = function(n, fn) E.cmds[n] = fn end
    env.RegisterKeyMapping = function() end
    env.exports = function(n, fn) E.cmds['export:' .. n] = fn end
    env.GetCurrentResourceName = function() return 'd8-minimap' end
    env.SetNuiFocus = function() end
    env.IsNuiFocused = function() return false end
    env.SendNUIMessage = function(m) E.nui[#E.nui + 1] = m end
    env.TriggerServerEvent = function() end
    env.CreateThread = function(fn) E.threads[#E.threads + 1] = coroutine.create(fn) end
    env.Wait = function() coroutine.yield() end
    env.GetGameTimer = function() return 0 end
    env.PlayerPedId = function() return 7 end
    env.GetEntityCoords = function() return { x = 100, y = 40, z = 200 } end
    env.GetEntityHeading = function() return 0 end
    if store then
        env.SetResourceKvp = function(k, v, place) E.writes = E.writes + 1; store[(place or 'global') .. '|' .. k] = v end
        env.GetResourceKvp = function(k, place) return store[(place or 'global') .. '|' .. k] end
    end
    env._G = env
    for _, f in ipairs({ 'config.default.lua', 'client/main.lua' }) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
    end
    E.cb = function(n, data) E.cbs[n](data, function() end) end
    E.settings = function() for i = #E.nui, 1, -1 do if E.nui[i].type == 'minimapSettings' then return E.nui[i] end end end
    E.boot = function() coroutine.resume(E.threads[1]); coroutine.resume(E.threads[1]) end   -- the first settings push
    return E
end

local store = {}
local a = start(store)
a.boot()
check(a.writes == 0, 'nothing is written at the start when nothing changed (' .. a.writes .. ')')
a.cb('updatePrefs', { shape = 'round', position = 'bottom-right', size = 240, showCoords = false, visible = false })
a.cmds['+d8_minimap_zoomin']()
a.cmds['waypoint'](0, { '120', '-40', 'Camp' })
check(store['global|prefs'] and store['global|prefs'].shape == 'round' and store['global|prefs'].size == 240 and store['global|prefs'].visible == false,
    'the look and visibility are kept for every server')
check(store['global|zoom'] == 3 and store['server|waypoints'] and store['server|waypoints'][1].label == 'Camp', 'zoom for every server, waypoints for this server')
local before = a.writes
a.cb('updatePrefs', { shape = 'round' })   -- the same as it is
check(a.writes == before, 'a change to the same value writes nothing')

-- the next game start: everything is back, and nothing is written for it
local b = start(store)
b.boot()
local s = b.settings()
check(s and s.prefs.shape == 'round' and s.prefs.position == 'bottom-right' and s.prefs.size == 240 and s.prefs.showCoords == false and s.prefs.visible == false,
    'after a restart the minimap looks as the player left it')
check(s and math.abs(s.zoom - 1.35) < 1e-9 and #s.waypoints == 1 and s.waypoints[1].x == 120, 'and the zoom and waypoints are back')
check(b.writes == 0, 'loading writes nothing')

-- broken or old values: the defaults
local c = start({ ['global|prefs'] = 'garbage', ['global|zoom'] = 99, ['server|waypoints'] = { { x = 'a' }, 'x', { x = 5, z = 6, label = 7 } } })
c.boot()
local cs = c.settings()
check(cs and cs.prefs.shape == 'square' and cs.prefs.size == 196 and math.abs(cs.zoom - 1.0) < 1e-9, 'broken values give the defaults')
check(cs and #cs.waypoints == 1 and cs.waypoints[1].x == 5 and type(cs.waypoints[1].label) == 'string', 'only the usable waypoints come back')
local d = start({ ['global|prefs'] = { shape = 'triangle', size = 'big', showBlips = false, unknown = 1 } })
d.boot()
local ds = d.settings()
check(ds and ds.prefs.shape == 'square' and ds.prefs.size == 196 and ds.prefs.showBlips == false and ds.prefs.unknown == nil,
    'from an older or edited value only the known, sensible fields are taken')

-- Day8Core 0.7.214: no client storage, the minimap works as before
-- Another resource hides the minimap or adds/clears waypoints (a cutscene, a tour stop): shown now, never kept.
local h = {}
local x = start(h)
x.boot()
x.cmds['waypoint'](0, { '10', '20', 'Home' })
x.cmds['minimap'](0, { 'toggle' })
local mine = h['global|prefs'].visible
local wx = x.writes
x.cmds['export:SetMinimapVisible'](not mine)
x.cmds['export:AddWaypoint'](500, 600, 'Tour stop')
check(x.settings().prefs.visible == not mine and #x.settings().waypoints == 2, 'exports change the minimap now')
check(x.writes == wx and h['global|prefs'].visible == mine and #h['server|waypoints'] == 1, 'exports are not kept')
x.cmds['export:ClearWaypoints']()
check(#x.settings().waypoints == 0 and #h['server|waypoints'] == 1 and h['server|waypoints'][1].label == 'Home', 'a script clearing the waypoints does not clear the kept ones')
x.cb('updatePrefs', { visible = not mine, shape = 'round' })
check(h['global|prefs'].shape == 'round' and h['global|prefs'].visible == mine, 'a player change while a script hides the minimap keeps their own visible')
x.cmds['waypoint'](0, { '30', '40', 'Mine' })
check(#h['server|waypoints'] == 2 and h['server|waypoints'][2].label == 'Mine', 'a waypoint the player adds afterwards joins their kept ones')
local y = start(h)
y.boot()
local ys = y.settings()
check(ys.prefs.visible == mine and ys.prefs.shape == 'round' and #ys.waypoints == 2 and ys.waypoints[1].label == 'Home', 'after a restart the minimap is the player\'s, not the script\'s')
y.cmds['export:AddWaypoint'](1, 2, 'Tour')
y.cb('removeWaypoint', { id = ys.waypoints[1].id })
check(#h['server|waypoints'] == 1 and h['server|waypoints'][1].label == 'Mine', 'the player removing a waypoint removes it from the kept ones')
y.cmds['waypoint'](0, { 'clear' })
check(#h['server|waypoints'] == 0 and #y.settings().waypoints == 0, 'the player clearing waypoints clears the kept ones')

local e = start(nil)
e.boot()
e.cb('updatePrefs', { shape = 'round' })
local es = e.settings()
check(es and es.prefs.shape == 'round', 'without client storage the minimap works as before')

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
