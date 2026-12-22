-- d8-radar remembers the player's choices (Day8Core client storage), and works as before without it.
-- Run from the repository root: luajit tests/d8-radar_memory_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-radar/'

local function start(store)
    local E = { nui = {}, cbs = {}, cmds = {}, threads = {}, writes = 0 }
    local env = setmetatable({}, { __index = _G })
    env.print = function() end
    env.AddEventHandler = function() end
    env.exports = function(n, fn) E.cmds['export:' .. n] = fn end
    env.RegisterNUICallback = function(n, fn) E.cbs[n] = fn end
    env.RegisterCommand = function(n, fn) E.cmds[n] = fn end
    env.RegisterKeyMapping = function() end
    env.GetCurrentResourceName = function() return 'd8-radar' end
    env.SetNuiFocus = function() end
    env.IsNuiFocused = function() return false end
    env.SendNUIMessage = function(m) E.nui[#E.nui + 1] = m end
    env.CreateThread = function(fn) E.threads[#E.threads + 1] = coroutine.create(fn) end
    env.Wait = function() coroutine.yield() end
    env.PlayerPedId = function() return 7 end
    env.GetEntityCoords = function() return { x = 1, y = 2, z = 3 } end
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
    E.cb = function(n, data) E.cbs[n](data, function() end) end
    E.prefs = function() for i = #E.nui, 1, -1 do if E.nui[i].type == 'radarPrefs' then return E.nui[i].prefs end end end
    E.boot = function() coroutine.resume(E.threads[1]); coroutine.resume(E.threads[1]) end
    return E
end

local store = {}
local a = start(store)
a.boot()
check(a.writes == 0, 'nothing is written at the start when nothing changed')
a.cb('updatePrefs', { theme = 'emerald', size = 300, position = 'top-right', showZombies = false })
a.cmds['+d8_radar_toggle']()
local kept = store['global|prefs']
check(kept and kept.theme == 'emerald' and kept.size == 300 and kept.position == 'top-right' and kept.showZombies == false, 'theme, size, place and what is shown are kept')
local visibleNow = a.prefs().visible
check(kept and kept.visible == visibleNow, 'on or off is kept')
local w = a.writes
a.cb('updatePrefs', { theme = 'emerald' })
check(a.writes == w, 'the same value again writes nothing')

local b = start(store)
b.boot()
local p = b.prefs()
check(p and p.theme == 'emerald' and p.size == 300 and p.position == 'top-right' and p.showZombies == false and p.visible == visibleNow, 'after a restart the radar is as the player left it')
check(b.writes == 0, 'loading writes nothing')

local c = start({ ['global|prefs'] = { theme = 'pink', size = 'huge', position = 'middle', sweep = false } })
c.boot()
local cp = c.prefs()
check(cp and cp.theme == 'dark' and cp.size == 236 and cp.position == 'top-left' and cp.sweep == false, 'unknown theme, place and a broken size give the defaults, the rest is kept')
local c2 = start({ ['global|prefs'] = { size = 9999 } })
c2.boot()
check(c2.prefs().size == 320, 'a size out of range is clamped')
local d = start({ ['global|prefs'] = 42 })
d.boot()
check(d.prefs() and d.prefs().theme == 'dark', 'a kept value of the wrong kind gives the defaults')

-- Another resource hides the radar or changes its theme: shown now, never kept.
local h = {}
local x = start(h)
x.boot()
x.cmds['+d8_radar_toggle']()
check(h['global|prefs'].visible == true, 'the player switched the radar on')
local wx = x.writes
x.cmds['export:SetRadarVisible'](false)
x.cmds['export:SetRadarTheme']('amber')
check(x.prefs().visible == false and x.prefs().theme == 'amber', 'an export changes the radar now')
check(x.writes == wx and h['global|prefs'].visible == true and h['global|prefs'].theme == 'dark', 'an export is not kept')
x.cb('updatePrefs', { visible = false, theme = 'amber', size = 260 })
check(h['global|prefs'].size == 260 and h['global|prefs'].visible == true and h['global|prefs'].theme == 'dark', 'a player change while a script hides the radar keeps their own on and theme')
local y = start(h)
y.boot()
check(y.prefs().visible == true and y.prefs().size == 260 and y.prefs().theme == 'dark', 'after a restart the radar is the player\'s, not the script\'s')
y.cmds['export:SetRadarVisible'](false)
y.cmds['+d8_radar_toggle']()
check(h['global|prefs'].visible == true and y.prefs().visible == true, 'the player\'s own key after a script hid it is kept')

local e = start(nil)
e.boot()
e.cb('updatePrefs', { theme = 'ice' })
check(e.prefs() and e.prefs().theme == 'ice', 'without client storage the radar works as before')

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
