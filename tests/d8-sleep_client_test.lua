-- d8-sleep client with stand-in natives: nothing runs by day; at night a key of its own and a hint on the bed you look at.
-- Run from the repository root: luajit tests/d8-sleep_client_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local R = 'resources/d8-sleep/'
local env = setmetatable({}, { __index = _G })
local aims, points, nui, toServer, net, handlers, threads, cmds, keys, notes = 0, {}, {}, {}, {}, {}, {}, {}, {}, {}
local aim = nil
env.GetAimTarget = function() aims = aims + 1; return aim end
env.AddInteraction = function(id, o) points[id] = o end
env.RemoveInteraction = function(id) points[id] = nil end
env.SendNUIMessage = function(m) nui[#nui + 1] = m end
env.TriggerServerEvent = function(name, ...) toServer[#toServer + 1] = { name, ... } end
env.RegisterNetEvent = function(name, fn) net[name] = fn end
env.AddEventHandler = function(name, fn) handlers[name] = fn end
env.RegisterCommand = function(name, fn) cmds[name] = fn end
env.RegisterKeyMapping = function(cmd, label, kind, key) keys[cmd] = key end
env.Notify = function(t) notes[#notes + 1] = t end
env.CreateThread = function(fn) threads[#threads + 1] = coroutine.create(fn) end
env.Wait = function() coroutine.yield() end
for _, f in ipairs({ 'config.default.lua', 'shared/sleep.lua', 'client/main.lua' }) do
    local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
end
local function step(n)
    for _ = 1, n do
        for i = #threads, 1, -1 do
            if coroutine.status(threads[i]) == 'dead' then table.remove(threads, i) else assert(coroutine.resume(threads[i])) end
        end
    end
end

check(toServer[1] and toServer[1][1] == 'd8-sleep:hello', 'asks the server for the state at start')
net['d8-sleep:night'](false)
step(50)
check(aims == 0 and #threads == 0, 'by day: no look, no loop')

check(keys['+d8_sleep'] == 'Z' and cmds.sleep ~= nil, 'a key of its own (Z, not the use key) and /sleep')
cmds['+d8_sleep']()
check(notes[#notes] == 'You can only sleep at night.' and toServer[#toServer][1] == 'd8-sleep:hello', 'by day the key only says so')

net['d8-sleep:night'](true)
aim = { kind = 'block', block = 'bed02Blue', blockPos = { x = 4, y = 61, z = -7 } }
step(3)
local function lastNui(t) for i = #nui, 1, -1 do if nui[i].type == t then return nui[i] end end end
check(next(points) == nil, 'no prompt on the use key: that one belongs to the game\'s own bed prompt')
check(lastNui('hint').show and lastNui('hint').text == 'Z: sleep', 'at night the page shows Z: sleep on the bed you look at')
local hints = #nui
step(5)
check(#nui == hints, 'the page is not told again while nothing changes')
cmds['+d8_sleep']()
check(toServer[#toServer][1] == 'd8-sleep:lie' and toServer[#toServer][2] == 4 and toServer[#toServer][4] == -7, 'the key asks the server to sleep on the bed\'s base cell')
aim = nil
step(1)
check(lastNui('hint').show == false, 'looking away: the hint goes')
cmds.sleep()
check(notes[#notes] == 'Look at a bed or bedroll.' and toServer[#toServer][1] == 'd8-sleep:lie', '/sleep without a bed in view: told to look at one')
net['d8-sleep:sleeping'](true)
local n = aims
step(10)
check(aims == n and lastNui('hint').text == 'Z: get up', 'asleep: no look, the hint says how to get up')
cmds['+d8_sleep']()
check(toServer[#toServer][1] == 'd8-sleep:getUp', 'the same key gets you up')
net['d8-sleep:counter'](1, 2, 3)
check(nui[#nui].type == 'counter' and nui[#nui].show and nui[#nui].text == '1 of 2 asleep', 'the page shows 1 of 2 asleep')
net['d8-sleep:night'](false)
step(5)
net['d8-sleep:sleeping'](false)
step(2)
check(#threads == 0 and lastNui('hint').show == false, 'morning: the hint goes, the loop ends')

io.write(string.format('d8-sleep client: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
