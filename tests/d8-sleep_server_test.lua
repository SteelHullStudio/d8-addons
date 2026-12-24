-- d8-sleep: the server with stand-in natives: who may sleep, when the night passes, and what other scripts see.
-- Run from the repository root: luajit tests/d8-sleep_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local R = 'resources/d8-sleep/'

-- A fresh server: players = { [src] = { x, y, z } }, the clock, the world.
local function server(opts)
    opts = opts or {}
    local env = setmetatable({}, { __index = _G })
    local w = { day = opts.day or 3, hour = opts.hour or 23, minute = 0, blood = false, bloodDay = opts.bloodDay or 7,
        players = {}, blocks = {}, enemies = {}, kvp = {}, aces = {}, handlers = {}, net = {}, exports = {}, cmds = {},
        toClient = {}, notes = {}, poses = {}, timers = {}, events = {}, setTime = nil, clock = 100000 }
    env.GetWorldTime = function() return w.day, w.hour, w.minute end
    env.SetWorldTimeOfDay = function(h, m, d) w.setTime = { h, m, d }; w.day, w.hour, w.minute = d or w.day, h, m or 0; return true end
    env.IsBloodMoon = function() return w.blood end
    env.GetBloodMoonDay = function() return w.bloodDay end
    env.GetPlayers = function() local l = {} for s in pairs(w.players) do l[#l + 1] = s end table.sort(l) return l end
    env.GetPlayer = function(s) local p = w.players[s]; if not p then return nil end
        return { source = s, entityId = 100 + s, name = 'P' .. s, steamId = 'Steam_' .. s, position = { x = p[1], y = p[2], z = p[3] } } end
    -- w.children[cell] = base cell of a large bed: the game gives the bed's name in every cell, GetBlockState the parent
    w.children = {}
    local function cellName(x, y, z)
        local k = x .. ',' .. y .. ',' .. z
        local b = w.children[k]
        return w.blocks[k] or (b and w.blocks[b[1] .. ',' .. b[2] .. ',' .. b[3]])
    end
    env.GetBlock = function(x, y, z) local n = cellName(x, y, z); return n and { x = x, y = y, z = z, name = n } or { name = 'air' } end
    env.GetBlockState = function(x, y, z)
        local n = cellName(x, y, z)
        if not n then return { name = 'air', isAir = true, x = x, y = y, z = z } end
        local b = w.children[x .. ',' .. y .. ',' .. z]
        local st = { name = n, x = x, y = y, z = z }
        if b then st.isChild = true; st.parent = { x = b[1], y = b[2], z = b[3] } end
        return st
    end
    env.GetEntitiesInArea = function(pos, r, kinds)
        local l = {}
        for _, e in ipairs(w.enemies) do
            local dx, dz = e[1] - pos[1], e[3] - pos[3]
            if dx * dx + dz * dz <= r * r then l[#l + 1] = { id = 1, kind = 'zombie' } end
        end
        return l
    end
    env.GetResourceKvp = function(k) return w.kvp[k] end
    env.SetResourceKvp = function(k, v) w.kvp[k] = v end
    env.DeleteResourceKvp = function(k) w.kvp[k] = nil end
    env.IsPlayerAceAllowed = function(s, a) return w.aces[s] == a end
    env.Notify = function(s, t) w.notes[#w.notes + 1] = { s, t } end
    env.SetPlayerPose = function(s, pose, pos) w.poses[s] = pos end
    env.ClearPlayerPose = function(s) w.poses[s] = nil end
    env.GetGameTimer = function() return w.clock end
    env.SetTimeout = function(ms, fn) w.timers[#w.timers + 1] = fn end
    env.TriggerClientEvent = function(name, s, ...) w.toClient[#w.toClient + 1] = { name, s, ... } end
    env.TriggerEvent = function(name, ...) w.events[#w.events + 1] = { name, ... } end
    env.RegisterNetEvent = function(name, a, b) w.net[name] = b or a end
    env.AddEventHandler = function(name, fn) w.handlers[name] = fn end
    env.RegisterCommand = function(name, fn) w.cmds[name] = fn end
    env.exports = function(name, fn) w.exports[name] = fn end
    env.GetCurrentResourceName = function() return 'd8-sleep' end
    env.print = function() end
    local thread
    env.CreateThread = function(fn) thread = coroutine.create(fn) end
    env.Wait = function() coroutine.yield() end
    for _, f in ipairs({ 'config.default.lua', 'shared/sleep.lua', 'server/main.lua' }) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
    end
    for k, v in pairs(opts.config or {}) do env.Config[k] = v end
    function w.tick() assert(coroutine.resume(thread)) end
    function w.runTimers() local t = w.timers; w.timers = {}; for _, fn in ipairs(t) do fn() end end
    function w.send(src, name, ...) env.source = src; w.net[name](...) end
    function w.join(src, x, y, z) w.players[src] = { x or 10.5, y or 60, z or 10.5 }; w.handlers.playerJoined({ source = src }) end
    function w.last(name) for i = #w.toClient, 1, -1 do if w.toClient[i][1] == name then return w.toClient[i] end end end
    function w.lastNote(src) for i = #w.notes, 1, -1 do if w.notes[i][1] == src then return w.notes[i][2] end end end
    function w.fired(name) for _, e in ipairs(w.events) do if e[1] == name then return e end end end
    w.clock = w.clock + 60000
    return w, env
end

local BED = { 10, 60, 10 }

-- Alone: the night passes at once, to 06:00 of the next day, with the fade first.
local w = server()
w.blocks['10,60,10'] = 'bed02Blue'
w.join(1); w.clock = w.clock + 60000
w.tick()
check(w.last('d8-sleep:night') and w.last('d8-sleep:night')[3] == true, 'the players are told that it is night')
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.last('d8-sleep:fade') ~= nil and w.setTime == nil, 'alone: the fade starts, the clock waits for it')
check(w.poses[1] and math.abs(w.poses[1].y - 60.65) < 0.01, 'the player lies on the mattress')
w.runTimers()
check(w.setTime and w.setTime[1] == 6 and w.setTime[3] == 4, 'alone: morning 06:00 of the next day (' .. tostring(w.setTime and w.setTime[3]) .. ')')
local e = w.fired('d8-sleep:nightSkipped')
check(e and e[2].fromHour == 23 and e[2].toDay == 4 and e[2].reason == 'slept', 'd8-sleep:nightSkipped tells other scripts from and to')
check(w.poses[1] == nil, 'everyone gets up in the morning')

-- After midnight the morning is the same day.
w = server({ hour = 2, day = 5 })
w.blocks['10,60,10'] = 'bedroll'
w.join(1); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10); w.runTimers()
check(w.setTime and w.setTime[1] == 6 and w.setTime[3] == 5, 'at 02:00 the morning is 06:00 of the same day')

-- Three players and half must sleep: two.
w = server()
w.blocks['10,60,10'] = 'bed02'; w.blocks['20,60,20'] = 'bunkBedMade'
w.join(1); w.join(2, 20.5, 60, 20.5); w.join(3, 50, 60, 50); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
local c = w.last('d8-sleep:counter')
check(c and c[3] == 1 and c[4] == 2 and c[5] == 3 and w.last('d8-sleep:fade') == nil, 'three players: 1 of 2 asleep, everyone sees it, no skip yet')
w.send(2, 'd8-sleep:lie', 20, 60, 20)
check(w.last('d8-sleep:fade') ~= nil, 'the second sleeper: the night passes')

-- A player who joined a moment ago is not counted.
w = server()
w.blocks['10,60,10'] = 'bed02'
w.join(1); w.clock = w.clock + 60000; w.join(2, 50, 60, 50); w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.last('d8-sleep:fade') ~= nil, 'a player still loading in does not keep the others awake')

-- By day, on a blood moon night, with enemies near, not a bed, too far: no sleep.
w = server({ hour = 14 })
w.blocks['10,60,10'] = 'bed02'
w.join(1); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.lastNote(1) == 'You can only sleep at night.' and w.poses[1] == nil, 'by day: only at night')
w = server({ hour = 22, day = 7, bloodDay = 7 })
w.blocks['10,60,10'] = 'bed02'
w.join(1); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.lastNote(1):find('blood moon', 1, true) and w.last('d8-sleep:fade') == nil, 'the evening of a blood moon day: no sleep')
w = server({ hour = 22, day = 7, bloodDay = 7, config = { BlockOnBloodMoon = false } })
w.blocks['10,60,10'] = 'bed02'
w.join(1); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.last('d8-sleep:fade') ~= nil, 'BlockOnBloodMoon = false: sleep through it')
w = server()
w.blocks['10,60,10'] = 'bed02'; w.enemies = { { 15, 60, 10 } }
w.join(1); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.lastNote(1) == 'You cannot sleep with enemies nearby.', 'a zombie 5 m away: no sleep')
w = server()
w.blocks['10,60,10'] = 'cntWoodenChest'
w.join(1); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.poses[1] == nil and w.last('d8-sleep:fade') == nil, 'a chest is no bed')
w = server()
w.blocks['10,60,10'] = 'bed02'
w.join(1, 30, 60, 30); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.lastNote(1) == 'Get closer to the bed.', 'a bed 28 m away is too far')

-- Woken: a zombie comes, or the player walks off.
w = server()
w.blocks['10,60,10'] = 'bed02'; w.blocks['20,60,20'] = 'bed02'
w.join(1); w.join(2, 50, 60, 50); w.join(3, 60, 60, 60); w.clock = w.clock + 60000; w.tick()
w.send(1, 'd8-sleep:lie', 10, 60, 10)
w.enemies = { { 12, 60, 12 } }; w.tick()
check(w.poses[1] == nil and w.lastNote(1) == 'You were woken up.' and w.fired('d8-sleep:stopped'), 'a zombie comes: woken, d8-sleep:stopped')
w.enemies = {}
w.send(1, 'd8-sleep:lie', 10, 60, 10); w.players[1] = { 20, 60, 20 }; w.tick()
check(w.poses[1] == nil, 'walked off the bed: awake')

-- Own beds.
w = server()
w.join(1); w.join(2, 10.5, 60, 11); w.join(3, 60, 60, 60); w.clock = w.clock + 60000; w.tick()
w.blocks['10,60,10'] = 'bedrollBlue'; w.handlers.blockPlaced(1, { x = 10, y = 60, z = 10, name = 'bedrollBlue' })
w.send(2, 'd8-sleep:lie', 10, 60, 10)
check(w.lastNote(2) == 'This is not your bed.', 'somebody else\'s bedroll: not yours')
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.poses[1] ~= nil, 'your own bedroll: you sleep')
w.handlers.blockDestroyed(1, { x = 10, y = 60, z = 10, name = 'bedrollBlue' })
check(next(w.kvp) == nil, 'a broken bed is nobody\'s any more')

-- A large bed fills two cells: the owner is kept under the base cell, whichever cell is aimed at.
w = server()
w.join(1); w.join(2, 11.5, 60, 10.5); w.join(3, 60, 60, 60); w.clock = w.clock + 60000; w.tick()
w.blocks['10,60,10'] = 'bed02Blue'; w.children['11,60,10'] = { 10, 60, 10 }
w.handlers.blockPlaced(1, { x = 10, y = 60, z = 10, name = 'bed02Blue' })
w.send(2, 'd8-sleep:lie', 11, 60, 10)
check(w.poses[2] == nil and w.lastNote(2) == 'This is not your bed.', 'the other cell of somebody else\'s large bed: still not yours')
w.send(1, 'd8-sleep:lie', 11, 60, 10)
check(w.poses[1] and math.abs(w.poses[1].x - 10.5) < 0.01 and w.fired('d8-sleep:started')[3].x == 10, 'its owner lies on the base cell of it')
w.handlers.blockDestroyed(1, { x = 11, y = 60, z = 10, name = 'bed02Blue' })
check(next(w.kvp) == nil, 'broken through its other cell: nobody\'s any more')

-- A sleeper who dies is awake at once and no longer counted.
w = server()
w.join(1); w.join(2, 10.5, 60, 11); w.join(3, 60, 60, 60); w.clock = w.clock + 60000; w.tick()
w.blocks['10,60,10'] = 'bedrollBlue'
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.last('d8-sleep:counter')[3] == 1, 'one of three asleep')
w.handlers.playerDied({ source = 1 }, { kind = 'zombie' })
check(w.poses[1] == nil and w.last('d8-sleep:counter')[3] == 0 and w.last('d8-sleep:sleeping')[3] == false, 'killed in bed: awake, the count is 0 at once')
check(w.events[#w.events][1] == 'd8-sleep:stopped' and w.events[#w.events][3] == 'died', 'd8-sleep:stopped with died')

-- /skipnight: admins and the permission only.
w = server()
w.join(1); w.join(2, 50, 60, 50); w.clock = w.clock + 60000; w.tick()
w.cmds.skipnight(2, {})
check(w.last('d8-sleep:fade') == nil, '/skipnight without the permission does nothing')
w.aces[1] = 'd8sleep.skipnight'
w.cmds.skipnight(1, {}); w.runTimers()
check(w.setTime and w.setTime[1] == 6 and w.fired('d8-sleep:nightSkipped')[2].by == 'P1', '/skipnight with the permission: morning, by P1')

-- Another resource blocks skipping (d8-alwaysnight).
w = server()
w.blocks['10,60,10'] = 'bed02'
w.join(1); w.clock = w.clock + 60000; w.tick()
w.exports.BlockSkip('d8-alwaysnight', 'there is no night to skip')
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.lastNote(1) == 'You cannot sleep now: there is no night to skip' and w.poses[1] == nil, 'BlockSkip: refused with its reason')
local ok, why = w.exports.CanSleep()
check(ok == false and why:find('no night', 1, true), 'CanSleep says why')
w.handlers.onResourceStop('d8-alwaysnight')
w.send(1, 'd8-sleep:lie', 10, 60, 10)
check(w.last('d8-sleep:fade') ~= nil, 'the blocking resource stops: sleep again')

-- Nothing is sent while nothing changes.
w = server({ hour = 14 })
w.join(1); w.clock = w.clock + 60000; w.tick()
local before = #w.toClient
for _ = 1, 30 do w.tick() end
check(#w.toClient == before, 'a minute of day: nothing sent to the players (' .. (#w.toClient - before) .. ')')

io.write(string.format('d8-sleep server: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
