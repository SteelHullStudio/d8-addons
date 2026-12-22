-- d8-radio remembers the player's walkman (Day8Core client storage), and works as before without it.
-- Run from the repository root: luajit tests/d8-radio_memory_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-radio/'

local function start(store, opts)
    opts = opts or {}
    local E = { nui = {}, cbs = {}, cmds = {}, threads = {}, writes = 0, streams = {}, server = {}, net = {} }
    local env = setmetatable({}, { __index = _G })
    env.print = function() end
    env.AddEventHandler = function() end
    env.RegisterNetEvent = function(n, fn) E.net[n] = fn end
    env.RegisterNUICallback = function(n, fn) E.cbs[n] = fn end
    env.RegisterCommand = function(n, fn) E.cmds[n] = fn end
    env.RegisterKeyMapping = function() end
    env.exports = function() end
    env.GetCurrentResourceName = function() return 'd8-radio' end
    env.SetNuiFocus = function() end
    env.SendNUIMessage = function(m) E.nui[#E.nui + 1] = m end
    env.TriggerServerEvent = function(n) E.server[#E.server + 1] = n end
    env.CreateThread = function(fn) E.threads[#E.threads + 1] = coroutine.create(fn) end
    env.Wait = function() coroutine.yield() end
    env.GetGameTimer = function() return 0 end
    env.PlayerPedId = function() return 7 end
    env.Notify = function() end
    if opts.audio ~= false then
        env.CreateAudioStream = function(id, o) E.streams[id] = o; return true end
        env.DestroyAudioStream = function(id) E.streams[id] = nil end
        env.SetAudioStreamVolume = function(id, v) if E.streams[id] then E.streams[id].volume = v end end
    end
    env.SetResourceKvp, env.GetResourceKvp = nil, nil
    if store then
        env.SetResourceKvp = function(k, v, place) E.writes = E.writes + 1; store[(place or 'global') .. '|' .. k] = v end
        env.GetResourceKvp = function(k, place) return store[(place or 'global') .. '|' .. k] end
    end
    env._G = env
    for _, f in ipairs({ 'config.default.lua', 'shared/util.lua', 'client/main.lua' }) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
    end
    E.stations = env.D8Radio.GetStations()
    E.control = function(data) E.cbs['control'](data, function() end) end
    E.walkmanState = function() for i = #E.nui, 1, -1 do if E.nui[i].state and E.nui[i].key == 'walkman' then return E.nui[i].state end end end
    -- The start thread is the last one created; run it to its end.
    E.boot = function() local t = E.threads[#E.threads]; while coroutine.status(t) ~= 'dead' do assert(coroutine.resume(t)) end end
    return E
end

local store = {}
local a = start(store)
a.boot()
check(a.writes == 0 and a.streams.d8radio_walkman == nil, 'the first time: nothing kept, nothing playing')
check(#a.stations >= 2, 'the default config has at least two stations')
local second = a.stations[2].id
a.cmds.walkman()
a.control({ station = second })
a.control({ volume = 0.35 })
local kept = store['global|walkman']
check(kept and kept.station == second and kept.volume == 0.35 and kept.on == true, 'last station, volume and on are kept')
local w = a.writes
a.control({ volume = 0.35 })
check(a.writes == w, 'the same volume again writes nothing')

local b = start(store)
check(b.streams.d8radio_walkman == nil, 'nothing plays before the start wait')
b.boot()
local s = b.streams.d8radio_walkman
check(s and s.url == b.stations[2].url and s.volume == 0.35, 'after a restart the walkman plays the last station at the kept volume')
check(b.writes == 0, 'loading writes nothing')
b.cmds.walkman()
local st = b.walkmanState()
check(st and st.on == true and st.station == second and st.volume == 0.35, 'the tuner shows the kept walkman')
b.control({ power = false })
check(store['global|walkman'].on == false and b.streams.d8radio_walkman == nil, 'switching it off is kept')
local c = start(store)
c.boot()
check(c.streams.d8radio_walkman == nil, 'a walkman switched off stays off after a restart')

local d = start({ ['global|walkman'] = { on = true, station = 'gone-station', volume = 7 } })
d.boot()
local ds = d.streams.d8radio_walkman
check(ds and ds.url == d.stations[1].url and ds.volume == 1, 'an unknown station plays the first one, a volume out of range is clamped')
local e = start({ ['global|walkman'] = 'broken' })
e.boot()
e.cmds.walkman()
check(e.streams.d8radio_walkman == nil and e.walkmanState().volume == 0.6, 'a kept value of the wrong kind gives the defaults')
local f = start({ ['global|walkman'] = { on = true, volume = 0 / 0 } }, { audio = false })
f.boot()
check(next(f.streams) == nil, 'without audio support nothing is started')

-- Only the player changes the walkman (d8-radio has no export for it): the server closing the tuner or sending
-- radio states for blocks and cars never changes what is kept.
local h = {}
local x = start(h)
x.boot()
x.cmds.walkman()
x.control({ power = true, volume = 0.4 })
local wx = x.writes
x.net['d8-radio:closePanel']()
x.net['d8-radio:state']('block_1_2_3', { station = x.stations[1].id, volume = 1, kind = 'block', pos = { x = 1, y = 2, z = 3 } })
x.net['d8-radio:state']('block_1_2_3', nil)
x.net['d8-radio:openPanel']({ key = 'block_1_2_3', mode = 'block', state = { on = false }, stations = {} })
x.control({ power = false, volume = 0.1 })
check(x.writes == wx and h['global|walkman'].on == true and h['global|walkman'].volume == 0.4, 'server events and the block radio tuner never change the kept walkman')

local g = start(nil)
g.boot()
g.cmds.walkman()
g.control({ power = true })
check(g.streams.d8radio_walkman ~= nil, 'without client storage the walkman works as before')

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
