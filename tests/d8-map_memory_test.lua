-- d8-map remembers the player's map choices (Day8Core client storage), and works as before without it.
-- Run from the repository root: luajit tests/d8-map_memory_test.lua  (the page side: node tests/d8-map_memory_test.js)
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-map/'

local function start(store)
    local E = { nui = {}, cbs = {}, writes = 0 }
    local env = setmetatable({}, { __index = _G })
    env.print = function() end
    env.AddEventHandler = function() end
    env.RegisterNetEvent = function() end
    env.RegisterCommand = function() end
    env.RegisterKeyMapping = function() end
    env.RegisterNUICallback = function(n, fn) E.cbs[n] = fn end
    env.exports = function(n, fn) E.cbs['export:' .. n] = fn end
    env.GetCurrentResourceName = function() return 'd8-map' end
    env.SetNuiFocus = function() end
    env.SendNUIMessage = function(m) E.nui[#E.nui + 1] = m end
    env.TriggerServerEvent = function() end
    env.Notify = function() end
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

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
