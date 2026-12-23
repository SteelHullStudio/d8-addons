-- Runs d8-showcase's client and server scripts against stub natives with a simulated clock.
-- usage: luajit tests/stub_run.lua <path to resources/d8-showcase>   (LuaJIT or Lua 5.1: uses setfenv)
local dir = arg[1]
local failures, passes = 0, 0
local function check(ok, what)
    if ok then passes = passes + 1; print('PASS ' .. what) else failures = failures + 1; print('FAIL ' .. what) end
end

local function deepcopy(v) if type(v) ~= 'table' then return v end local o = {} for k, x in pairs(v) do o[deepcopy(k)] = deepcopy(x) end return o end

local function newWorld(opts)
    opts = opts or {}
    local W = { now = 0, threads = {}, log = {}, clientLog = {}, serverLog = {}, events = {}, shots = {}, camera = nil, cameraCalls = 0, clears = 0,
        time = { day = 5, hour = 9, minute = 15 }, weatherSet = 0, weatherCleared = 0, blocks = {}, vehicles = {}, nextVeh = 100,
        safe = nil, pos = { x = 10, y = 61, z = 20 }, teleports = {}, given = {}, taken = {}, commands = {}, exportsCalled = {},
        nuiFocused = false, dropOps = opts.dropOps or {}, failShots = opts.failShots or {}, present = opts.present, allowed = opts.allowed ~= false,
        manifest = nil, clientHandlers = {}, serverHandlers = {}, serverCommands = {}, clientCommands = {}, triggered = {} }

    local function spawn(fn, delay, ...)
        local args = { ... }
        local co = coroutine.create(function() fn(unpack(args)) end)
        W.threads[#W.threads + 1] = { co = co, wake = W.now + (delay or 0) }
    end
    W.spawn = spawn
    local function later(ms, fn) spawn(fn, ms) end

    -- ---------------- client env ----------------
    local C = setmetatable({}, { __index = _G })
    C.Config = deepcopy(opts.config)
    C.json = { encode = function(t) return '{json}' end }
    C.GetCurrentResourceName = function() return 'd8-showcase' end
    C.GetGameTimer = function() return W.now end
    C.Wait = function(ms) coroutine.yield(ms or 0) end
    C.CreateThread = function(fn) spawn(fn, 0) end
    C.print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end W.clientLog[#W.clientLog + 1] = table.concat(t, ' ') end
    C.RegisterNetEvent = function(name, fn) W.clientHandlers[name] = W.clientHandlers[name] or {}; table.insert(W.clientHandlers[name], fn) end
    C.AddEventHandler = C.RegisterNetEvent
    C.TriggerEvent = function(name, ...) W.triggered[#W.triggered + 1] = { name = name, args = { ... } } end
    C.TriggerServerEvent = function(name, ...)
        local n, args = select('#', ...), { ... }
        if name == 'd8-showcase:op' and W.dropOps[args[2]] then return end
        later(30, function()
            for _, fn in ipairs(W.serverHandlers[name] or {}) do W.S.source = 1; fn(unpack(args, 1, n)) end
        end)
    end
    C.RegisterCommand = function(name, fn) W.clientCommands[name] = fn end
    C.RegisterKeyMapping = function() end
    C.ExecuteCommand = function(c) W.commands[#W.commands + 1] = c end
    C.exports = setmetatable({}, { __index = function(_, res)
        local proxy = {}
        return setmetatable(proxy, { __index = function(_, fn) return function(self, ...) W.exportsCalled[#W.exportsCalled + 1] = res .. ':' .. fn end end })
    end, __call = function(_, name, fn) W.clientExports = W.clientExports or {}; W.clientExports[name] = fn end })
    C.SetCinematicCamera = function(o) W.camera = o; W.cameraCalls = W.cameraCalls + 1; return true end
    C.ClearCinematicCamera = function() if W.camera then W.camera = nil; W.clears = W.clears + 1; return true end return false end
    local pendingShot = nil
    C.TakeScreenshot = function(name, o)
        if pendingShot then return nil, 'busy' end
        local path = '/shots/d8-showcase/' .. name .. '.png'
        W.shots[#W.shots + 1] = { name = name, opts = o, at = W.now, camera = W.camera }
        pendingShot = path
        W.status = W.status or {}
        W.status[path] = 'pending'
        later(120, function() W.status[path] = W.failShots[name] and 'failed' or 'saved'; pendingShot = nil end)
        return path
    end
    C.GetScreenshotStatus = function(p) local s = W.status and W.status[p] if s == 'failed' then return s, 'disk full' end return s end
    C.IsScreenshotPending = function() return pendingShot ~= nil end
    C.SaveScreenshotManifest = function(t) W.manifest = t; return '/shots/d8-showcase/manifest.json' end
    C.AddLocalItem = function(i, n) W.given[#W.given + 1] = i; return true end
    C.TakeLocalItem = function(i, n) W.taken[#W.taken + 1] = i; return true end
    C.IsNuiFocused = function() return W.nuiFocused end
    C.SetNuiFocus = function(f) W.nuiFocused = f end
    W.notes, W.points, W.markers = {}, {}, {}
    C.Notify = function(text, o) W.notes[#W.notes + 1] = { text = text, at = W.now, seconds = o and o.seconds } end
    C.AddInteraction = function(id, o) W.points[id] = o; return true end
    C.RemoveInteraction = function(id) local had = W.points[id] ~= nil; W.points[id] = nil; return had end
    C.AddMarker = function(id, o) W.markers[id] = o; return true end
    C.RemoveMarker = function(id) local had = W.markers[id] ~= nil; W.markers[id] = nil; return had end
    C.PlayerPedId = function() return 1 end
    C.GetEntityCoords = function() return { x = W.pos.x, y = W.pos.y, z = W.pos.z } end
    C.GetEntityHeading = function() return 90 end
    C._G = C
    W.C = C

    -- ---------------- server env ----------------
    local S = setmetatable({}, { __index = _G })
    S.Config = deepcopy(opts.config)
    S.GetCurrentResourceName = C.GetCurrentResourceName
    S.GetGameTimer = C.GetGameTimer
    S.print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end W.serverLog[#W.serverLog + 1] = table.concat(t, ' ') end
    S.RegisterNetEvent = function(name, fn) W.serverHandlers[name] = W.serverHandlers[name] or {}; table.insert(W.serverHandlers[name], fn) end
    S.AddEventHandler = S.RegisterNetEvent
    S.TriggerClientEvent = function(name, src, ...)
        local n, args = select('#', ...), { ... }   -- keep the count: a nil in the middle must not cut the rest off
        later(30, function() for _, fn in ipairs(W.clientHandlers[name] or {}) do fn(unpack(args, 1, n)) end end)
    end
    S.RegisterCommand = function(name, fn) W.serverCommands[name] = fn end
    S.GetPlayer = function(src) if src == 1 then return { source = 1, name = 'Admin', isAdmin = false, position = { x = W.pos.x, y = W.pos.y, z = W.pos.z }, entityId = 171 } end end
    S.GetPlayers = function() return { 1 } end
    S.GetPlayerName = function(src) return src == 1 and 'Admin' or nil end
    S.IsPlayerAceAllowed = function(src, ace) return W.allowed and ace == 'd8showcase.run' end
    S.SendChatMessage = function(src, m) W.serverLog[#W.serverLog + 1] = 'chat: ' .. m end
    S.LoadResourceFile = function(res, path) if W.present == nil or W.present[res] then return 'name' end return nil end
    S.SetPlayerPosition = function(src, p, h) W.teleports[#W.teleports + 1] = p; W.pos = { x = p.x, y = p.y, z = p.z }; return true end
    S.GetWorldTime = function() return W.time.day, W.time.hour, W.time.minute end
    W.timeSets = 0
    S.SetWorldTimeOfDay = function(h, m, d) W.timeSets = W.timeSets + 1; W.time = { day = d or W.time.day, hour = h, minute = m or 0 }; return true end
    S.SetBiomeWeather = function() W.weatherSet = W.weatherSet + 1; return true end
    S.ClearBiomeWeather = function() W.weatherCleared = W.weatherCleared + 1; return true end
    S.GetTerrainHeight = function() return 60.2 end
    S.GetBlock = function(x, y, z) local k = x .. ',' .. y .. ',' .. z if W.blocks[k] then return { name = W.blocks[k] } end return { name = y < 61 and 'terrGrass' or 'air' } end
    -- the world's own block at a spot (ground below 61) is no leftover: putting it back clears the entry
    W.placed = {}   -- every block set that is not air: { name, x, y, z }
    S.SetBlock = function(x, y, z, name)
        local k = x .. ',' .. y .. ',' .. z
        if name ~= 'air' then W.placed[#W.placed + 1] = { name = name, x = x, y = y, z = z } end
        if name == (y < 61 and 'terrGrass' or 'air') then W.blocks[k] = nil else W.blocks[k] = name end
        return true
    end
    W.zones = {}
    S.SetBlockGravityZone = function(id, box) W.zones[#W.zones + 1] = { id = id, box = box } return true end
    S.ClearBlockGravityZone = function(id) return true end
    S.SpawnVehicle = function(item) W.nextVeh = W.nextVeh + 1; W.vehicles[W.nextVeh] = item; return W.nextVeh end
    S.DeleteVehicle = function(id) W.vehicles[id] = nil; return true end
    S.SetPlayerSafe = function(src, on) W.safe = on; return true end
    W.ents = { { id = 50, kind = 'zombie' }, { id = 51, kind = 'backpack' }, { id = 52, kind = 'player' } }
    S.GetEntitiesInArea = function(pos, r, kinds)
        local want = {}
        for _, k in ipairs(kinds or {}) do want[k] = true end
        local out = {}
        for _, e in ipairs(W.ents) do if not kinds or want[e.kind] then out[#out + 1] = e end end
        return out
    end
    S.RemoveEntity = function(id)
        for i, e in ipairs(W.ents) do if e.id == id then
            if e.kind == 'player' then return false, 'players cannot be removed' end
            table.remove(W.ents, i) return true end end
        return false, 'no entity'
    end
    -- a fake d8-rails for the railway op: pieces, a train and a wreck, all taken up again
    -- (W.rail is replaced to restart it: its ids begin at 1 again, as after 'ensure d8-rails'; W.railCalls keeps every
    -- call with its options, to see what would go into its save)
    W.rail = { pieces = {}, trains = {}, wrecks = {}, nextId = 0, nextTrain = 0 }
    W.railCalls = {}
    S.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
    S.GetTrackPiece = function(id) local p = W.rail.pieces[id] if not p then return nil end return { connectors = { {}, { position = { x = p.x + 2, y = p.y, z = p.z } } } } end
    S.FindTrack = function(pos) return { pieceId = 1, pos = pos } end
    S.exports = setmetatable({}, { __index = function(_, res)
        if res ~= 'd8-rails' then return setmetatable({}, { __index = function() return function() end end }) end
        local R = W.rail
        return {
            PlaceManagedTrack = function(_, prefab, pos, yaw, opts)
                W.railCalls[#W.railCalls + 1] = { fn = 'PlaceManagedTrack', opts = opts }
                R.nextId = R.nextId + 1; R.pieces[R.nextId] = pos; return R.nextId
            end,
            RemoveManagedTrack = function(_, id) W.railCalls[#W.railCalls + 1] = { fn = 'RemoveManagedTrack', id = id }; R.pieces[id] = nil; return true end,
            SpawnManagedTrain = function(_, consist, tp, opts)
                W.railCalls[#W.railCalls + 1] = { fn = 'SpawnManagedTrain', opts = opts }
                R.nextTrain = R.nextTrain + 1; R.trains[R.nextTrain] = consist; return R.nextTrain
            end,
            DeleteManagedTrain = function(_, id) W.railCalls[#W.railCalls + 1] = { fn = 'DeleteManagedTrain', id = id }; R.trains[id] = nil; return true end,
            SpawnWreck = function(_, def) R.wrecks[def.id] = def; return def.id end,
            RemoveWreck = function(_, id) R.wrecks[id] = nil; return true end,
        }
    end, __call = function(_, name, fn) W.serverExports = W.serverExports or {}; W.serverExports[name] = fn end })
    S._G = S
    W.S = S

    local function load(path, env)
        local f = assert(loadfile(path))
        setfenv(f, env)
        f()
    end
    load(dir .. '/client/main.lua', C)
    load(dir .. '/server/main.lua', S)

    function W.step(untilMs)
        while true do
            local best, bi = nil, nil
            for i, t in ipairs(W.threads) do if not best or t.wake < best.wake then best, bi = t, i end end
            if not best or best.wake > untilMs then W.now = untilMs return end
            table.remove(W.threads, bi)
            if best.wake > W.now then W.now = best.wake end
            local ok, ms = coroutine.resume(best.co)
            if not ok then error('thread failed: ' .. tostring(ms)) end
            if coroutine.status(best.co) ~= 'dead' then W.threads[#W.threads + 1] = { co = best.co, wake = W.now + math.max(1, ms or 0) } end
        end
    end
    function W.chat(cmd, ...) W.clientCommands[cmd](0, { ... }) end
    function W.has(list, pat) for _, l in ipairs(list) do if l:find(pat, 1, true) then return true end end return false end
    return W
end

-- config with the shipped defaults
local env = { pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring, tonumber = tonumber, math = math, string = string, table = table, os = os, unpack = unpack, select = select }
local cf = assert(loadfile(dir .. '/config.default.lua'))
setfenv(cf, env); cf()
local config = env.Config


-- expectations from the shipped scenes (they change with the config)
local function nShots(id) return #(config.Scenes[id].shots or {}) end
local function nUi(id) local n = 0 for _, sh in ipairs(config.Scenes[id].shots or {}) do if sh.mode == 'ui' then n = n + 1 end end return n end
local totalShots, totalScenes, uiShots = 0, 0, 0
for _, id in ipairs(config.Order) do
    totalScenes = totalScenes + 1; totalShots = totalShots + #(config.Scenes[id].shots or {})
    for _, sh in ipairs(config.Scenes[id].shots or {}) do if sh.mode == 'ui' then uiShots = uiShots + 1 end end
end
check(totalScenes == #config.Order, 'every scene in Order exists')
for id, sc in pairs(config.Scenes) do
    local inOrder = false
    for _, o in ipairs(config.Order) do if o == id then inOrder = true end end
    if sc.manual then inOrder = true end   -- run by hand only (/showcase <id>), not part of a full run
    check(inOrder and sc.family and sc.title and sc.caption and #(sc.shots or {}) > 0, 'scene ' .. id .. ' is in Order and has family, title, caption and shots')
end

-- 1. a full run: order, shots, manifest, everything put back
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'all')
    W.step(3600 * 1000)
    local order, names = {}, {}
    for _, l in ipairs(W.clientLog) do local id = l:match('^%[d8%-showcase%] scene ([%w%-_]+):') if id then order[#order + 1] = id end end
    check(table.concat(order, ',') == table.concat(config.Order, ','), 'full run: scenes run in Order (' .. #order .. ' of ' .. #config.Order .. ')')
    -- every 'ui' shot also takes its background (the same view without pages) for the card maker
    check(#W.shots == totalShots + uiShots, ('full run: every shot taken, ui shots with their background (%d of %d)'):format(#W.shots, totalShots + uiShots))
    local bgOk = true
    for _, e in ipairs(W.manifest.shots) do if e.mode == 'ui' and e.bg ~= e.file:gsub('%.png$', '-bg.png') then bgOk = false end end
    check(bgOk, 'full run: ui entries name their background picture')
    check(W.manifest and #W.manifest.shots == totalShots, 'full run: the manifest lists every shot')
    local left = 0
    for _ in pairs(W.rail.pieces) do left = left + 1 end
    check(W.rail.nextId >= 6 and left == 0 and #W.rail.trains == 0 and next(W.rail.wrecks) == nil,
        'full run: the railway was laid (' .. W.rail.nextId .. ' pieces), and track, train and wreck were taken up at the end')
    local okNames = true
    for _, s in ipairs(W.shots) do
        if not (s.name:match('^d8%-') or s.name:match('^orp%-') or s.name:match('^feel%-') or s.name:match('^here%-'))
            or s.name:match('^orp%-orp') or s.name:match('^feel%-feel') or s.name:match('^here%-here') then okNames = false print('  bad name ' .. s.name) end
        if s.opts.aspect ~= '16:9' or s.opts.superSize ~= 'auto' or not s.opts.hidePlayerHands then okNames = false end
    end
    check(okNames, 'full run: files are <family>-<resource>-<shot>, 16:9, superSize auto, no hands')
    local m
    for _, e in ipairs(W.manifest.shots) do if e.file == 'd8-world-golden.png' then m = e end end
    m = m or {}
    check(m.family == 'd8' and m.resource == 'world' and m.file == 'd8-world-golden.png' and m.caption ~= '' and m.title ~= '', 'full run: manifest entries carry family, resource, title, caption and file')
    local first = W.shots[1]
    check(first.opts.hideHud == true and W.shots[2].opts.hideCrosshair == true and not W.shots[2].opts.hideHud, 'full run: clean shots hide the HUD, full shots keep it')
    local casino
    for _, s in ipairs(W.shots) do if s.name == 'orp-casino-lobby' then casino = s end end
    check(casino and casino.opts.keepPage == 'orp-casino', 'full run: ui shots keep the scene resource page')
    local blocksLeft = 0
    for _ in pairs(W.blocks) do blocksLeft = blocksLeft + 1 end
    local vehLeft = 0
    for _ in pairs(W.vehicles) do vehLeft = vehLeft + 1 end
    check(blocksLeft == 0 and vehLeft == 0, 'full run: placed blocks and vehicles are gone again (' .. blocksLeft .. ' blocks, ' .. vehLeft .. ' vehicles)')
    check(W.time.hour == 9 and W.time.minute == 15 and W.time.day == 5, 'full run: the clock is back')
    check(W.weatherSet > 0 and W.weatherCleared >= 1, 'full run: the weather was set and cleared')
    check(W.safe == false and W.pos.x == 10 and W.pos.z == 20, 'full run: the player is safe no more and back where they started')
    check(W.camera == nil and W.clears >= 1, 'full run: the camera is back on the player')
    check(#W.given > 0 and #W.taken == #W.given, 'full run: given demo items are taken back')
    local opened = false
    for _, t in ipairs(W.triggered) do if t.name == 'orp-casino:open' and t.args[1].tab == 'lobby' and t.args[1].games.blackjack then opened = true end end
    check(opened, 'full run: the casino opens with demo data')
    local tv
    for _, t in ipairs(W.triggered) do if t.name == 'd8-tv:state' and t.args[2] then tv = t.args[2] end end
    check(tv and type(tv.block.x) == 'number' and tv.block.x == math.floor(config.Places.stage.x), 'full run: the TV screen gets the world position of the placed TV block')
    local ident
    for _, t in ipairs(W.triggered) do if t.name == 'orp-identity:open' then ident = t.args[1] end end
    check(ident and type(ident.slots[1].lastPlayed) == 'number' and ident.slots[1].lastPlayedAgo == nil, 'full run: xAgo demo fields become times')
end

-- 2. a server step that never answers: the scene is skipped after the step timeout, the run goes on
do
    local cfg2 = deepcopy(config)
    -- the next scene places nothing (placing is what fails here)
    local nextId
    for _, id in ipairs(config.Order) do
        local sc = config.Scenes[id]
        if id:match('^d8%-') and not sc.blocks and not sc.vehicles and sc.place ~= 'studio' and sc.cleanup then nextId = id break end
    end
    cfg2.Order = { 'feel-generators', nextId }
    local W = newWorld({ config = cfg2, dropOps = { place = true } })
    W.chat('showcase', 'all')
    W.step(600 * 1000)
    check(W.has(W.clientLog, 'scene feel-generators skipped: place: no answer from the server in time'), 'timeout: a step without an answer skips the scene')
    check(W.has(W.clientLog, ('scene %s done (%d shot(s))'):format(nextId, nShots(nextId))), 'timeout: the next scene still runs (' .. tostring(nextId) .. ')')
    check(W.manifest and #W.manifest.shots == nShots(nextId), 'timeout: cleanup runs and the manifest has the shots that worked')
end

-- 3. a scene that runs past its time is cut off
do
    local cfg3 = deepcopy(config)
    cfg3.Order = { 'd8-radio', 'd8-doors' }
    cfg3.SceneTimeout = 10
    cfg3.Scenes['d8-radio'].setup[#cfg3.Scenes['d8-radio'].setup + 1] = { wait = 60 }
    local W = newWorld({ config = cfg3 })
    W.chat('showcase', 'all')
    W.step(600 * 1000)
    check(W.has(W.clientLog, 'scene d8-radio skipped: the scene took longer than 10 s'), 'scene timeout: a scene that hangs is skipped')
    check(W.has(W.clientLog, 'scene d8-doors:'), 'scene timeout: the run goes on (the next scene starts)')
end

-- 4. /showcase stop in the middle: camera, world and time back at once, no more shots
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'all')
    W.step(12 * 1000)
    local shotsBefore = #W.shots
    check(W.camera ~= nil, 'stop: a camera is on in the first scene')
    W.chat('showcase', 'stop')
    check(W.camera == nil, 'stop: the camera goes back at once')
    W.step(600 * 1000)
    check(#W.shots == shotsBefore, 'stop: no shot after the stop')
    check(W.time.hour == 9 and W.time.minute == 15 and W.safe == false and W.weatherCleared >= 1 and W.pos.x == 10, 'stop: time, weather, safety and position back')
    local vehLeft = 0
    for _ in pairs(W.vehicles) do vehLeft = vehLeft + 1 end
    check(vehLeft == 0, 'stop: the parked vehicle is gone')
    check(W.has(W.clientLog, 'run ended (stopped)'), 'stop: the run says it was stopped')
end

-- 5. the server resource stops during a run: the world is put back
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'all')
    W.step(40 * 1000)
    for _, fn in ipairs(W.serverHandlers['onResourceStop'] or {}) do fn('d8-showcase') end
    check(W.time.hour == 9 and W.safe == false and W.pos.x == 10, 'resource stop: time, safety and position back')
    local vehLeft = 0
    for _ in pairs(W.vehicles) do vehLeft = vehLeft + 1 end
    check(vehLeft == 0, 'resource stop: placed things are removed')
end

-- 5a. several scenes in one command run in the run order; an unknown word refuses the whole run
do
    local cfgM = deepcopy(config)
    cfgM.Order = { 'feel-batterybanks', 'feel-beds', 'feel-chimneys' }
    local W = newWorld({ config = cfgM })
    W.chat('showcase', 'feel-chimneys', 'feel-batterybanks')
    W.step(1000)
    local started = nil
    for _, l in ipairs(W.serverLog) do local n = l:match('starts a run of (%d+) scene') if n then started = tonumber(n) end end
    check(started == 2, 'several scenes: one run with both (' .. tostring(started) .. ') ' .. table.concat(W.clientLog, ' / '):sub(1, 300))
    local W2 = newWorld({ config = deepcopy(cfgM) })
    W2.chat('showcase', 'feel-beds', 'nope-scene')
    W2.step(1000)
    local refused = false
    for _, l in ipairs(W2.clientLog) do if l:find('nope%-scene') then refused = true end end
    for _, l in ipairs(W2.serverLog) do if l:find('nope%-scene') then refused = true end end
    check(refused, 'several scenes: an unknown word is named and nothing runs')
end

-- 5b. the studio: built for a studio scene, taken down at the end; zombies and loose bags go, players stay
do
    local cfgS = deepcopy(config)
    cfgS.Order = { 'feel-batterybanks' }
    cfgS.Studio.style = 'box'
    local W = newWorld({ config = cfgS })
    local before = 0
    for _ in pairs(W.blocks) do before = before + 1 end
    W.chat('showcase', 'feel-batterybanks')
    W.step(20 * 1000)
    local st = cfgS.Studio
    local expect = st.width * st.depth + st.width * st.height + 2 * (st.depth - 1) * st.height
    local built = 0
    for _, l in ipairs(W.serverLog) do local n = l:match('studio built at .-%((%d+) of %d+ blocks%)') if n then built = tonumber(n) end end
    check(built == expect, 'studio: floor and three walls are built (' .. built .. ' of ' .. expect .. ' blocks)')
    local kinds = {}
    for _, e in ipairs(W.ents) do kinds[#kinds + 1] = e.kind end
    check(#W.ents == 2 and W.ents[1].kind == 'backpack' and W.ents[2].kind == 'player',
        'studio: zombies around the scene are removed; backpacks and players stay by default (' .. table.concat(kinds, ',') .. ')')
    W.step(600 * 1000)
    local after = 0
    for _ in pairs(W.blocks) do after = after + 1 end
    check(after == before, 'studio: every studio block is gone after the run (' .. after .. ' left, ' .. before .. ' before)')
end

-- 5c. the chunks under the studio are not there: the scene stops with the reason and nothing stays behind
do
    local cfgS = deepcopy(config)
    cfgS.Order = { 'feel-batterybanks' }
    cfgS.Studio.style = 'box'
    local W = newWorld({ config = cfgS })
    local real = W.S.SetBlock
    W.S.SetBlock = function(x, y, z, name, o) if y >= 100 and name ~= 'air' then return false, 'the chunk is not loaded' end return real(x, y, z, name, o) end
    W.chat('showcase', 'feel-batterybanks')
    W.step(600 * 1000)
    local left = 0
    for k, v in pairs(W.blocks) do local y = tonumber(k:match(',(%-?%d+),')) if y and y >= 100 then left = left + 1 end end
    check(W.has(W.clientLog, 'only 0 of 1503 studio blocks could be placed') and left == 0, 'studio: refused blocks stop the scene with the reason, nothing is left')
end

-- 5d. leftovers in the studio's air (a run cut short by a crash) are removed when the studio is built; terrain stays
do
    local cfgS = deepcopy(config)
    cfgS.Order = { 'feel-batterybanks' }
    local W = newWorld({ config = cfgS })
    -- the studio stands at the stage, lift metres above its ground (the stub's ground is at y 61)
    local st, stage = cfgS.Studio, cfgS.Places[cfgS.Studio.place or 'stage']
    local sx, sz = math.floor(stage.x), math.floor(stage.z)
    local high = 61 + st.lift + 2
    local old40 = 61 + 40 + 2
    W.blocks[(sx + 3) .. ',' .. high .. ',' .. (sz + 2)] = 'feelVehicle_semi_a'
    W.blocks[(sx - 4) .. ',' .. old40 .. ',' .. sz] = 'FeelBatteryBank01'
    W.blocks[(sx + 1) .. ',' .. (high + 1) .. ',' .. sz] = 'terrStone'
    W.chat('showcase', 'feel-batterybanks')
    W.step(600 * 1000)
    check(W.blocks[(sx + 3) .. ',' .. high .. ',' .. (sz + 2)] == nil and W.blocks[(sx - 4) .. ',' .. old40 .. ',' .. sz] == nil
        and W.blocks[(sx + 1) .. ',' .. (high + 1) .. ',' .. sz] == 'terrStone',
        'studio: leftovers at the current and the old height are removed, terrain stays')
end

-- 5e. the sky studio: one block to stand on, the products float in a zone without gravity, all gone afterwards
do
    local cfgS = deepcopy(config)
    cfgS.Order = { 'feel-batterybanks' }
    local W = newWorld({ config = cfgS })
    local zones, cleared = {}, {}
    W.S.SetBlockGravityZone = function(id, z) zones[#zones + 1] = id return true end
    W.S.ClearBlockGravityZone = function(id) cleared[#cleared + 1] = id return true end
    local before = 0
    for _ in pairs(W.blocks) do before = before + 1 end
    W.chat('showcase', 'feel-batterybanks')
    W.step(600 * 1000)
    local built = -1
    for _, l in ipairs(W.serverLog) do local n = l:match('studio built at .-%((%d+) of %d+ blocks%)') if n then built = tonumber(n) end end
    local after = 0
    for _ in pairs(W.blocks) do after = after + 1 end
    check(built == 1 and zones[1] == 'studio' and cleared[1] == 'studio' and after == before and #W.shots >= 1,
        'sky studio: one block to stand on, a gravity zone set and cleared, nothing left (' .. built .. ' blocks, ' .. after .. '/' .. before .. ')')
end

-- 5d. a family runs all its scenes, in order
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'feel')
    W.step(20000 * 1000)
    local n, want = 0, 0
    for _, id in ipairs(config.Order) do if config.Scenes[id].family == 'feel' then want = want + 1 end end
    for _, l in ipairs(W.clientLog) do if l:match('%[d8%-showcase%] scene feel%-[%w_%-]+: ') then n = n + 1 end end
    check(n == want and want > 0, 'family: /showcase feel runs the ' .. want .. ' feel scenes (' .. n .. ')')
end

-- 5f. a second /showcase while a run goes adds its scenes; the first run's finish never ends the second
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'feel-batterybanks')
    W.step(3 * 1000)
    W.chat('showcase', 'feel-beds')
    W.step(900 * 1000)
    local ranA, ranB, ends = false, false, 0
    for _, l in ipairs(W.clientLog) do
        if l:find('scene feel-batterybanks done', 1, true) then ranA = true end
        if l:find('scene feel-beds done', 1, true) then ranB = true end
        if l:find('run ended', 1, true) then ends = ends + 1 end
    end
    check(ranA and ranB and ends == 1 and W.has(W.clientLog, '1 scene(s) added: feel-beds'),
        'queue: /showcase during a run adds its scenes to the same run (' .. tostring(ranA) .. ',' .. tostring(ranB) .. ',' .. ends .. ')')
end

-- 6. a failed screenshot is logged and the scene goes on
do
    local cfg6 = deepcopy(config)
    cfg6.Order = { 'd8-radio' }
    local first = 'd8-radio-' .. config.Scenes['d8-radio'].shots[1].name
    local W = newWorld({ config = cfg6, failShots = { [first] = true } })
    W.chat('showcase', 'all')
    W.step(300 * 1000)
    check(W.has(W.clientLog, 'screenshot ' .. first .. ': disk full') and W.has(W.clientLog, ('scene d8-radio done (%d shot(s))'):format(nShots('d8-radio') - 1)), 'failed shot: logged, the next shot of the scene is taken')
end

-- 7. missing resources are skipped; players without the ace are refused
do
    local W = newWorld({ config = config, present = { ['orp-hud'] = true } })
    W.chat('showcase', 'all')
    W.step(1800 * 1000)
    local scenes = 0
    for _, l in ipairs(W.clientLog) do if l:match('^%[d8%-showcase%] scene [%w%-_]+:') then scenes = scenes + 1 end end
    local want = 0
    for _, id in ipairs(config.Order) do
        local ok = true
        for _, r in ipairs(config.Scenes[id].requires or {}) do if r ~= 'orp-hud' then ok = false end end
        if ok then want = want + 1 end
    end
    check(W.has(W.clientLog, 'skipped (resource not on this server)') and scenes == want, 'missing resources: only scenes whose resources are here run (' .. scenes .. ' of ' .. want .. ')')
    local W2 = newWorld({ config = config, allowed = false })
    W2.chat('showcase', 'all')
    W2.step(60 * 1000)
    check(#W2.shots == 0 and W2.has(W2.serverLog, 'you may not run the showcase'), 'no ace: the run is refused')
    local W3 = newWorld({ config = config })
    W3.chat('showcase', 'nope')
    W3.step(10 * 1000)
    check(W3.has(W3.clientLog, 'no scene or family "nope"'), 'unknown scene: refused with a reason')
end

-- 8. the server console starts a run for a player
do
    local cfg8 = deepcopy(config)
    local W = newWorld({ config = cfg8 })
    W.serverCommands['showcase'](0, { 'Admin', 'd8-doors' })
    W.step(300 * 1000)
    check(W.has(W.clientLog, ('scene d8-doors done (%d shot(s))'):format(nShots('d8-doors'))) and #W.shots == nShots('d8-doors') + nUi('d8-doors'), 'console: showcase <player> <scene> runs one scene (its shots + the background of every ui one)')
end

-- 9. the TV fit scene (by hand only): every shot with its own camera, never more than 4 d8-tv screens on at once
do
    local id = 'd8-tv-fit'
    local W = newWorld({ config = deepcopy(config) })
    W.chat('showcase', id)
    W.step(600 * 1000)
    check(W.has(W.clientLog, ('scene %s done (%d shot(s))'):format(id, nShots(id))), id .. ': every shot taken (' .. nShots(id) .. ')')
    local on, most, placed = {}, 0, true
    for _, t in ipairs(W.triggered) do
        if t.name == 'd8-tv:state' then
            local key, st = t.args[1], t.args[2]
            if st then
                on[key] = true
                if type(st.block) ~= 'table' or type(st.block.x) ~= 'number' or type(st.blockName) ~= 'string' then placed = false end
            else
                on[key] = nil
            end
            local n = 0
            for _ in pairs(on) do n = n + 1 end
            if n > most then most = n end
        end
    end
    check(most > 0 and most <= 4, id .. ': at most 4 TV screens on at once (' .. most .. ')')
    check(placed, id .. ': every TV state has its block\'s world position and name')
    check(next(on) == nil, id .. ': every screen is off again after the scene')
    check(W.cameraCalls >= nShots(id), id .. ': the shots set their own cameras (' .. W.cameraCalls .. ' camera moves)')
end

-- 9. manual scenes can be listed alongside Order scenes ('/showcase d8-tv d8-tv-fit')
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'd8-tv d8-tv-fit')
    W.step(900 * 1000)
    check(W.has(W.clientLog, 'scene d8-tv done') and W.has(W.clientLog, 'scene d8-tv-fit done'),
        'several scenes: manual scene runs alongside an Order scene (/showcase d8-tv d8-tv-fit)')
end

-- 10. the keyed building blocks d8-tour uses: a studio per key beside the usual one, props under a key, nothing left
do
    local W = newWorld({ config = config })
    local X = W.serverExports or {}
    check(type(X.BuildStudio) == 'function' and type(X.PlaceProps) == 'function' and type(X.EndKey) == 'function'
        and type(X.GetScene) == 'function' and type(X.LayRailway) == 'function', 'tour: the keyed exports are registered')
    local a = X.BuildStudio('tour-studio-0', 0, 0)
    local b = X.BuildStudio('tour-studio-1', 80, 0)
    check(a and b and b.x == a.x + 80 and b.z == a.z and b.y == a.y, 'tour: a second studio floats 80 blocks beside the first')
    check((X.BuildStudio('tour-studio-0', 0, 0) or {}).x == a.x, 'tour: building a key twice gives the same studio')
    local before = 0 for _ in pairs(W.blocks) do before = before + 1 end
    local res = X.PlaceProps('tour-studio-1', { { name = 'cntWoodWritableCrate', x = b.x, y = b.y, z = b.z + 3 } },
        { { item = 'vehicleTruck4x4Placeable', x = b.x, y = b.y, z = b.z } })
    check(res and res.placed == 2, 'tour: a block and a vehicle are placed under a key')
    X.ClearProps('tour-studio-1')
    local after = 0 for _ in pairs(W.blocks) do after = after + 1 end
    check(after == before and next(W.vehicles) == nil, 'tour: ClearProps puts the world back and keeps the studio')
    X.EndKey('tour-studio-0'); X.EndKey('tour-studio-1')
    check(next(W.blocks) == nil, 'tour: EndKey takes both studios down, nothing is left in the world')
    check(X.EndKey('tour-studio-0') == false, 'tour: ending a key twice does nothing')
    local rw = X.LayRailway('tour-scene-d8-rails', { x = 100, z = 100, heading = 90, pieces = 8, consist = { 'shunter' } })
    check(rw and (rw.pieces or 0) >= 1 and #W.rail.trains == 1, 'tour: a railway with a train under a key')
    X.EndKey('tour-scene-d8-rails')
    check(next(W.rail.pieces) == nil and #W.rail.trains == 0 and next(W.blocks) == nil, 'tour: EndKey takes the railway and its bed up again')
    check(type(X.GetScene('d8-tv')) == 'table' and X.GetScene('nope') == nil, 'tour: GetScene gives the definition or nil')
end

-- 11. d8-tour reads a scene in its own client as JSON text (a scene is nested deeper than plain export data)
do
    local W = newWorld({ config = config })
    local X = W.clientExports or {}
    W.C.json = { encode = function(t) return type(t) == 'table' and ('{"title":"' .. tostring(t.title) .. '"}') or 'null' end }
    check(type(X.GetSceneJson) == 'function', 'tour: the client export GetSceneJson is registered')
    check(type(X.GetSceneJson('d8-tv')) == 'string' and X.GetSceneJson('nope') == nil,
        'tour: GetSceneJson gives a scene as text, nil for an unknown one')
end

-- 12. /showcase here: the 'here' family where the admin stands (10, 61, 20) and looks (heading 90, east)
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'here')
    W.step(3600 * 1000)
    local ids, want, shots = {}, {}, 0
    for _, id in ipairs(config.Order) do
        if config.Scenes[id].family == 'here' then want[#want + 1] = id; shots = shots + #config.Scenes[id].shots end
    end
    for _, l in ipairs(W.clientLog) do local id = l:match('^%[d8%-showcase%] scene ([%w%-_]+):') if id then ids[#ids + 1] = id end end
    check(#want >= 8 and table.concat(ids, ',') == table.concat(want, ','), 'here: /showcase here runs the here scenes (' .. #ids .. ' of ' .. #want .. ')')
    check(#W.shots == shots and W.manifest and #W.manifest.shots == shots, 'here: every shot taken (' .. #W.shots .. ' of ' .. shots .. ')')
    local golden
    for _, sh in ipairs(W.shots) do if sh.name == 'here-world-golden' then golden = sh end end
    local cam = golden and golden.camera
    -- facing east: the camera 1.5 m behind the spot (west of it), looking 40 m ahead (east)
    check(cam and math.abs(cam.pos.x - 8.5) < 1e-6 and math.abs(cam.pos.z - 20) < 1e-6 and math.abs(cam.pos.y - 62.8) < 1e-6
        and math.abs(cam.lookAt.x - 50) < 1e-6 and math.abs(cam.lookAt.z - 20) < 1e-6,
        'here: the scene faces the way the admin looked (camera ' .. (cam and (cam.pos.x .. ' ' .. cam.pos.z .. ' -> ' .. cam.lookAt.x .. ' ' .. cam.lookAt.z) or 'none') .. ')')
    check(W.has(W.serverLog, 'studio built at 10 131 20'), 'here: the sky studio floats above the admin (not above the stage)')
    local onGround = 0
    for _, b in ipairs(W.placed) do if b.y < 120 then onGround = onGround + 1 end end
    check(onGround == 0, 'here: nothing is placed on the ground (' .. onGround .. ' blocks)')
    local left = 0
    for _ in pairs(W.blocks) do left = left + 1 end
    check(left == 0 and W.time.hour == 9 and W.time.minute == 15 and W.pos.x == 10 and W.pos.z == 20 and W.camera == nil,
        'here: blocks, clock, position and camera are back after the run (' .. left .. ' blocks left)')
    local m
    for _, e in ipairs(W.manifest.shots) do if e.file == 'here-studio-workshop.png' then m = e end end
    check(m and m.here == true and m.family == 'here', 'here: the manifest marks the pictures taken where the admin stands')
end

-- 13. /showcase here <scene>: a scene of a pack where the admin stands; its props only go into air
do
    local W = newWorld({ config = config })
    -- a block of the world where d8-doors puts its left wall (place 10, 61, 20 + { -1, 0, 2 })
    W.blocks['9,61,22'] = 'cobblestoneShapes:cube'
    W.chat('showcase', 'here', 'd8-doors')
    W.step(600 * 1000)
    check(W.has(W.clientLog, 'scene d8-doors done'), 'here <scene>: d8-doors runs where the admin stands')
    local door
    for _, b in ipairs(W.placed) do if b.name == 'exteriorHouseDoorBrown' then door = b end end
    check(door and door.x == 10 and door.z == 22 and door.y == 61, 'here <scene>: the door stands at the admin\'s spot, not at the stage')
    local replaced = false
    for _, b in ipairs(W.placed) do if b.x == 9 and b.y == 61 and b.z == 22 and b.name ~= 'cobblestoneShapes:cube' then replaced = true end end
    check(not replaced and W.blocks['9,61,22'] == 'cobblestoneShapes:cube' and W.has(W.serverLog, 'stands there (kept)'),
        'here <scene>: a block of the world is never replaced, and it is still there after the run')
    local others = 0
    for k in pairs(W.blocks) do if k ~= '9,61,22' then others = others + 1 end end
    check(others == 0, 'here <scene>: the props are gone again (' .. others .. ' left)')
end

-- 14. what never runs where an admin stands, and scenes made for another world
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'here', 'd8-rails')
    W.step(10 * 1000)
    check(W.has(W.clientLog, 'lay a railway') and #W.shots == 0, 'here: a railway scene is refused where the admin stands')
    local W2 = newWorld({ config = config })
    W2.S.GetMapInfo = function() return { world = 'Pregen06K' } end
    W2.chat('showcase', 'd8-doors')
    W2.step(10 * 1000)
    check(W2.has(W2.clientLog, 'made for the world Navezgane') and #W2.shots == 0, 'world: a scene at a Navezgane place does not run on another world')
    local W3 = newWorld({ config = config })
    W3.S.GetMapInfo = function() return { world = 'Pregen06K' } end
    W3.chat('showcase', 'd8-tv')
    W3.step(600 * 1000)
    check(W3.has(W3.clientLog, 'scene d8-tv done') and W3.has(W3.serverLog, 'studio built at 10 131 20'),
        'world: a studio scene runs, its studio above where the run started (the stage is in Navezgane)')
    local W4 = newWorld({ config = config })
    W4.S.GetMapInfo = function() return { world = 'navezgane' } end
    W4.chat('showcase', 'd8-doors')
    W4.step(600 * 1000)
    check(W4.has(W4.clientLog, 'scene d8-doors done'), 'world: in Navezgane its scenes run at their places')
end

-- 15. the studio above an admin's spot sweeps nothing away; the clock and the weather can stay as they are
do
    local cfgT = deepcopy(config)
    cfgT.SetTime, cfgT.SetWeather = false, false
    local W = newWorld({ config = cfgT })
    W.blocks['12,133,22'] = 'steelShapes:cube'   -- a tall building reaching into the studio's box
    W.chat('showcase', 'here', 'here-studio', 'here-golden')
    W.step(900 * 1000)
    check(W.has(W.clientLog, 'scene here-studio done') and W.blocks['12,133,22'] == 'steelShapes:cube',
        'here: the studio above the admin leaves the world\'s blocks in its box alone')
    check(W.timeSets == 0 and W.weatherSet == 0, 'SetTime / SetWeather false: the run keeps the clock and the weather')
end

-- 16. a rotation run gives long models room: copies a gap apart, the zone without gravity wide enough
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'rotations', 'feel-vehicles-trailers-1')
    W.step(900 * 1000)
    local xs = {}
    for _, b in ipairs(W.placed) do if b.name == 'RoadWreckTrailer_1' then xs[#xs + 1] = b.x end end
    local gap = config.BlockSizes.RoadWreckTrailer_1.l + config.RotationAir
    check(gap == 15 and #xs == 4 and xs[2] - xs[1] == gap and xs[3] - xs[2] == gap and xs[4] - xs[3] == gap,
        'rotations: a 12-block trailer gets copies ' .. tostring(gap) .. ' m apart (' .. table.concat(xs, ' ') .. ')')
    local widest = 0
    for _, z in ipairs(W.zones) do if z.id == 'studio' then widest = math.max(widest, z.box.max.x - z.box.min.x) end end
    check(widest >= 6 * gap, 'rotations: the zone without gravity covers the whole row (' .. widest .. ' wide)')
    local W2 = newWorld({ config = config })
    W2.chat('showcase', 'rotations', 'here-studio')
    W2.step(900 * 1000)
    local fx = {}
    for _, b in ipairs(W2.placed) do if b.name == 'forge' then fx[#fx + 1] = b.x end end
    check(#fx == 4 and fx[2] - fx[1] == 3, 'rotations: a small block keeps the usual gap of 3 (' .. table.concat(fx, ' ') .. ')')
end

-- 16b. no two exhibits overlap: in every scene and in the rotation run of every block with a size. A block is a box
-- about centred on its cell, w across and l along at rotation 0 (BlockSizes; 1 x 1 x 1 for every other block), turned
-- with its rotation; two boxes that share more than a face overlap.
do
    local function box(name, x, y, z, rotation)
        local s = config.BlockSizes[name] or {}
        local w, l, h = tonumber(s.w) or 1, tonumber(s.l) or 1, tonumber(s.h) or 1
        if (tonumber(rotation) or 0) % 2 == 1 then w, l = l, w end
        return { name = name, x0 = x + 0.5 - w / 2, x1 = x + 0.5 + w / 2, y0 = y, y1 = y + h, z0 = z + 0.5 - l / 2, z1 = z + 0.5 + l / 2 }
    end
    local function overlaps(a, b)
        local e = 1e-6
        return a.x0 < b.x1 - e and b.x0 < a.x1 - e and a.y0 < b.y1 - e and b.y0 < a.y1 - e and a.z0 < b.z1 - e and b.z0 < a.z1 - e
    end
    local function firstOverlap(blocks)
        local boxes = {}
        for _, b in ipairs(blocks) do
            local at = b.at or {}
            boxes[#boxes + 1] = box(b.name, tonumber(at[1]) or 0, tonumber(at[2]) or 0, tonumber(at[3]) or 0, b.rotation)
        end
        for i = 1, #boxes do for j = i + 1, #boxes do
            if overlaps(boxes[i], boxes[j]) then
                local a, c = boxes[i], boxes[j]
                return ('%s at x %.1f..%.1f z %.1f..%.1f and %s at x %.1f..%.1f z %.1f..%.1f'):format(
                    a.name, a.x0, a.x1, a.z0, a.z1, c.name, c.x0, c.x1, c.z0, c.z1)
            end
        end end
    end
    local ids = {}
    for id in pairs(config.Scenes) do ids[#ids + 1] = id end
    table.sort(ids)
    local bad, scenes = {}, 0
    for _, id in ipairs(ids) do
        local sc = config.Scenes[id]
        if type(sc.blocks) == 'table' and #sc.blocks > 1 then
            scenes = scenes + 1
            local o = firstOverlap(sc.blocks)
            if o then bad[#bad + 1] = id .. ': ' .. o end
        end
    end
    check(scenes > 50 and #bad == 0, ('exhibits: no two blocks overlap in the %d scenes with more than one block%s'):format(
        scenes, #bad > 0 and (' (' .. table.concat(bad, '; ') .. ')') or ''))
    local W = newWorld({ config = config })
    local rotationScene = W.C.D8Showcase.rotationScene
    local names, badRot = {}, {}
    for name in pairs(config.BlockSizes) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local o = firstOverlap(rotationScene('rot:' .. name).blocks)
        if o then badRot[#badRot + 1] = o end
    end
    check(#names >= 70 and #badRot == 0, ('exhibits: the rotation runs of all %d blocks with a size keep their copies apart%s'):format(
        #names, #badRot > 0 and (' (' .. table.concat(badRot, '; ') .. ')') or ''))
    -- the check sees an overlap: a trailer at the plain gap of 3 m reaches into its neighbour
    local plain = {}
    for rot = 0, 3 do plain[#plain + 1] = { name = 'RoadWreckTrailer_1', at = { (rot - 2) * 3, 0, 3 }, rotation = rot } end
    check(firstOverlap(plain) ~= nil, 'exhibits: four trailers 3 m apart are caught as overlapping')
    -- short blocks stay where they are; long ones get their own length plus RotationAir
    local function gapOf(name) local b = rotationScene('rot:' .. name).blocks return b[2].at[1] - b[1].at[1] end
    check(gapOf('forge') == 3 and gapOf('CarWreck1Prefab') == 6 + config.RotationAir and gapOf('RoadWreckTruck_1') == 8 + config.RotationAir,
        ('exhibits: a forge keeps 3 m, a classic car gets %s, a semi truck %s'):format(gapOf('CarWreck1Prefab'), gapOf('RoadWreckTruck_1')))
    config.BlockSizes.testTwoLong = { w = 1, l = 2 }
    check(gapOf('testTwoLong') == 3, 'exhibits: a model 2 blocks long fits in the usual gap and keeps it')
    config.BlockSizes.testTwoLong = nil
end

-- 17. /showcase alone shows the help; list names the families; the console takes several words
do
    local W = newWorld({ config = config })
    W.chat('showcase')
    W.chat('showcase', 'list')
    W.step(5 * 1000)
    check(W.has(W.clientLog, '/showcase here') and #W.shots == 0 and not W.has(W.serverLog, 'starts a run'), 'help: /showcase alone shows how to use it')
    check(W.has(W.clientLog, 'here (') and W.has(W.clientLog, 'feel ('), 'list: the families with their scenes')
    W.serverCommands['showcase'](0, { 'Admin', 'here', 'here-day' })
    W.step(300 * 1000)
    check(W.has(W.clientLog, 'scene here-day done'), 'console: showcase <player> here <scene>')
end

-- 18. the README's examples work: its config.lua lines, and its scene for a resource of your own
do
    local fh = io.open(dir .. '/README.md', 'r')
    local text = fh and fh:read('*a') or ''
    if fh then fh:close() end
    local function block(after)
        local at = text:find(after, 1, true)
        if not at then return nil end
        local s0, s1 = text:find('```lua\n', at, true)
        local e0 = s1 and text:find('\n```', s1, true)
        return e0 and text:sub(s1 + 1, e0) or nil
    end
    local function apply(code, cfgX)
        local f = code and loadstring(code)
        if not f then return false end
        setfenv(f, { Config = cfgX, table = table })
        return pcall(f)
    end
    local settings, scene = block('## Settings'), block('## Writing a scene')
    local cfgR = deepcopy(config)
    check(settings and apply(settings, cfgR) and cfgR.SetTime == false and cfgR.Places.market and cfgR.Scenes['here-golden'].time[1] == 17,
        'README: the config.lua example of the settings runs')
    local cfgE = deepcopy(config)
    check(scene and apply(scene, cfgE) and cfgE.Scenes['my-shop'] and cfgE.Order[#cfgE.Order] == 'my-shop', 'README: the example scene loads')
    local W = newWorld({ config = cfgE })
    W.chat('showcase', 'my-shop')
    W.step(300 * 1000)
    local names = {}
    for _, sh in ipairs(W.shots) do names[#names + 1] = sh.name end
    local opened = false
    for _, t in ipairs(W.triggered) do if t.name == 'my-shop:open' and t.args[1].cash == 340 then opened = true end end
    check(table.concat(names, ',') == 'my-shop-counter,my-shop-menu,my-shop-menu-bg,my-shop-menu-hud' and opened,
        'README: the example scene opens its page and saves the pictures it promises (' .. table.concat(names, ',') .. ')')
end

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-- Every PlaceManagedTrack and SpawnManagedTrain call in calls[from..] asked d8-rails to keep it out of its save.
local function allTransient(calls, from)
    local n, saved = 0, 0
    for i = from or 1, #calls do
        local c = calls[i]
        if c.fn == 'PlaceManagedTrack' or c.fn == 'SpawnManagedTrain' then
            n = n + 1
            if not (type(c.opts) == 'table' and c.opts.persist == false) then saved = saved + 1 end
        end
    end
    return n > 0 and saved == 0, n, saved
end

-- 19. the showcase railway stays out of d8-rails' save: track and train with persist = false, for a run and for a key
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'd8-rails')
    W.step(600 * 1000)
    local ok, n, saved = allTransient(W.railCalls)
    check(ok and W.rail.nextId >= 6, ('rails: a run lays its track and train with persist = false (%d calls, %d without)'):format(n, saved))
    local W2 = newWorld({ config = config })
    local X = W2.serverExports
    X.LayRailway('tour-scene-d8-rails', { x = 100, z = 100, heading = 90, pieces = 8, consist = { 'shunter' }, wreck = { fwd = 0, right = -12 } })
    local ok2, n2, saved2 = allTransient(W2.railCalls)
    check(ok2 and count(W2.rail.trains) == 1, ('rails: LayRailway (d8-tour) lays them with persist = false too (%d calls, %d without)'):format(n2, saved2))
    check(W2.rail.wrecks['showcase-wreck-tour-scene-d8-rails'] ~= nil, 'rails: a key has a wreck of its own (no run or other key takes it away)')
    X.EndKey('tour-scene-d8-rails')
end

-- 20. d8-rails restarts during a run: the old ids are forgotten (they begin at 1 again: a player's track could have
-- them now), the bed still goes back, and the next rail scene lays the track again on it
do
    local W = newWorld({ config = config })
    W.chat('showcase', 'd8-rails', 'd8-rails-driver')
    local t = 0
    repeat t = t + 1000; W.step(t) until W.rail.nextId >= 6 or t > 300 * 1000
    local laid = W.rail.nextId
    for _, fn in ipairs(W.serverHandlers['onResourceStop'] or {}) do fn('d8-rails') end
    -- the new d8-rails: a player lays two pieces and a train at once, with the ids the showcase had before
    W.rail = { pieces = { [1] = { x = 500, y = 60, z = 500 }, [2] = { x = 502, y = 60, z = 500 } }, trains = { [1] = { 'shunter' } },
        wrecks = {}, nextId = 2, nextTrain = 1 }
    local from = #W.railCalls + 1
    W.step(1800 * 1000)
    local touched = false
    for i = from, #W.railCalls do
        local c = W.railCalls[i]
        if (c.fn == 'RemoveManagedTrack' and (c.id == 1 or c.id == 2)) or (c.fn == 'DeleteManagedTrain' and c.id == 1) then touched = true end
    end
    check(laid >= 6 and not touched and W.rail.pieces[1] and W.rail.pieces[2] and W.rail.trains[1],
        'rails restart: the player\'s track and train with the showcase\'s old ids stay')
    local relaid = 0
    for i = from, #W.railCalls do if W.railCalls[i].fn == 'PlaceManagedTrack' then relaid = relaid + 1 end end
    check(relaid >= 6 and count(W.rail.pieces) == 2 and count(W.rail.trains) == 1 and next(W.rail.wrecks) == nil and allTransient(W.railCalls, from),
        'rails restart: the next rail scene lays the track again (' .. relaid .. ' pieces), and the run takes up only that')
    check(next(W.blocks) == nil and W.has(W.serverLog, 'ids of 1 showcase railway(s) are forgotten'),
        'rails restart: the bed still goes back (' .. count(W.blocks) .. ' blocks left)')
    check(W.has(W.clientLog, 'scene d8-rails-driver done'), 'rails restart: the run goes on')
end

-- 21. d8-rails restarts while d8-tour keeps a railway under a key: EndKey takes up nothing of the new d8-rails
do
    local W = newWorld({ config = config })
    local X = W.serverExports
    X.LayRailway('tour-scene-d8-rails', { x = 100, z = 100, heading = 90, pieces = 8, consist = { 'shunter' }, wreck = { fwd = 0, right = -12 } })
    for _, fn in ipairs(W.serverHandlers['onResourceStop'] or {}) do fn('d8-rails') end
    W.rail = { pieces = { [1] = { x = 500, y = 60, z = 500 } }, trains = { [1] = { 'shunter' } }, wrecks = {}, nextId = 1, nextTrain = 1 }
    X.EndKey('tour-scene-d8-rails')
    check(W.rail.pieces[1] and W.rail.trains[1] and next(W.blocks) == nil,
        'rails restart: EndKey leaves the new d8-rails alone and still puts the bed back')
end

-- 12. the open loop of d8-rails-close (d8-rails 0.1.15): laid piece by piece on the real connectors, it comes back 8 m
-- short of its start and 1 m beside its line, the player gets a spot outside it facing the open end, and it goes again
do
    local W = newWorld({ config = config })
    local X = W.serverExports or {}
    -- a d8-rails that attaches by the pieces' own connectors (data/pieces.json)
    local CONN = {
        Track_Straight_2m = { { 'Conn_A', 0, 0, -180 }, { 'Conn_B', 0, 2, 0 } },
        Track_Straight_1m = { { 'Conn_A', 0, 0, -180 }, { 'Conn_B', 0, 1, 0 } },
        Track_Curve90_R6 = { { 'Conn_A', 0, 0, -180 }, { 'Conn_B', 6, 6, 90 } },
    }
    local P, nextId, calls = {}, 0, {}
    local function world(pc, c)
        local t = math.rad(pc.yaw)
        return { x = pc.x + c[2] * math.cos(t) + c[3] * math.sin(t), y = pc.y + 0.2, z = pc.z - c[2] * math.sin(t) + c[3] * math.cos(t) },
            (pc.yaw + c[4]) % 360
    end
    local function piece(id)
        local pc = P[id]
        if not pc then return nil end
        local out = {}
        for i, c in ipairs(CONN[pc.prefab]) do
            local pos, yaw = world(pc, c)
            out[i] = { name = c[1], position = pos, yaw = yaw, free = not pc.joined[c[1]] }
        end
        return { position = { x = pc.x, y = pc.y, z = pc.z }, yaw = pc.yaw, connectors = out }
    end
    W.S.GetTrackPiece = piece
    local rails = {
        PlaceManagedTrack = function(_, prefab, pos, yaw, o)
            calls[#calls + 1] = { prefab = prefab, persist = o and o.persist }
            nextId = nextId + 1
            local pc = { prefab = prefab, x = pos.x, y = pos.y, z = pos.z, yaw = yaw or 0, joined = {} }
            if o and o.attach then
                -- the free end nearest pos takes the new piece's connector (default Conn_A), facing it
                local best, bestD, bestOwner = nil, 2.5, nil
                for id2, other in pairs(P) do
                    for _, c in ipairs(piece(id2).connectors) do
                        if c.free then
                            local d = math.sqrt((c.position.x - pos.x) ^ 2 + (c.position.z - pos.z) ^ 2)
                            if d < bestD then best, bestD, bestOwner = c, d, other end
                        end
                    end
                end
                if not best then return nil, 'no free end there' end
                local want = o.connector or 'Conn_A'
                local cc
                for _, c in ipairs(CONN[prefab]) do if c[1] == want then cc = c end end
                local t = (best.yaw + 180 - cc[4]) % 360
                pc.yaw = t
                local tr = math.rad(t)
                pc.x = best.position.x - (cc[2] * math.cos(tr) + cc[3] * math.sin(tr))
                pc.z = best.position.z - (-cc[2] * math.sin(tr) + cc[3] * math.cos(tr))
                pc.y = best.position.y - 0.2
                pc.joined[want] = true
                bestOwner.joined[best.name] = true
            end
            P[nextId] = pc
            return nextId
        end,
        RemoveManagedTrack = function(_, id) P[id] = nil return true end,
        DeleteManagedTrain = function() return true end,
        RemoveWreck = function() return true end,
        SpawnManagedTrain = function() return nil, 'no train in this test' end,
    }
    W.S.exports = setmetatable({}, { __index = function(_, res) if res == 'd8-rails' then return rails end end,
        __call = function(_, name, fn) W.serverExports[name] = fn end })
    local res = X.LayRailway('tour-studio-0', { shape = 'loop', x = 1073.5, y = 130, z = 343.5, heading = 90, long = 2, short = 1 })
    local g = res and res.geo
    check(res and res.pieces == 16, 'loop: 16 pieces (' .. tostring(res and res.pieces) .. ')')
    local allOut = #calls > 0
    for _, c in ipairs(calls) do if c.persist ~= false then allOut = false end end
    check(allOut, 'loop: every piece is laid with persist = false')
    check(g and math.abs(g.along - 8) < 1e-6 and math.abs(math.abs(g.side) - 1) < 1e-6,
        ('loop: the gap is 8 m long and 1 m to the side (%.3f, %.3f)'):format(g and g.along or -1, g and g.side or -1))
    local radius = g and (g.along ^ 2 + g.side ^ 2) / (4 * math.abs(g.side))
    check(radius and radius >= 10, 'loop: an S-bend across the gap stays above d8-rails\' 10 m radius (' .. tostring(radius) .. ')')
    local sp = g and g.spot
    local dEnd = sp and math.sqrt((sp.x - g.b.x) ^ 2 + (sp.z - g.b.z) ^ 2)
    local dMid = sp and math.sqrt((sp.x - g.middle.x) ^ 2 + (sp.z - g.middle.z) ^ 2)
    local dEndMid = g and math.sqrt((g.b.x - g.middle.x) ^ 2 + (g.b.z - g.middle.z) ^ 2)
    check(sp and math.abs(dEnd - 4.5) < 1e-6 and dMid > dEndMid, 'loop: the player\'s spot is 4.5 m beside the open end, outside the loop')
    if sp then
        local fx, fz = math.sin(math.rad(sp.heading)), math.cos(math.rad(sp.heading))
        local tx, tz = (g.b.x - sp.x) / dEnd, (g.b.z - sp.z) / dEnd
        check(fx * tx + fz * tz > 0.999, 'loop: the player faces the open end')
        -- the other end lies outside d8-rails' 20 degree cone, so auto-complete starts from the end the player faces
        local ox, oz = g.a.x - sp.x, g.a.z - sp.z
        local cos = (ox * fx + oz * fz) / math.sqrt(ox * ox + oz * oz)
        check(math.deg(math.acos(cos)) > 20, 'loop: the start end is out of the snapping cone')
    end
    X.TakeUpRailway('tour-studio-0')
    check(next(P) == nil, 'loop: TakeUpRailway takes every piece up again')
    local again = X.LayRailway('tour-studio-0', { shape = 'loop', x = 1073.5, y = 130, z = 343.5, heading = 90, long = 2, short = 1 })
    check(again and again.pieces == 16 and again.geo and math.abs(again.geo.along - 8) < 1e-6, 'loop: laid again, it is the same loop')
    -- a key with the line and then the loop: the line is taken up first
    X.LayRailway('tour-scene-x', { x = 100, z = 100, heading = 90, pieces = 6 })
    local loop2 = X.LayRailway('tour-scene-x', { shape = 'loop', x = 100, y = 70, z = 100, heading = 90 })
    check(loop2 and loop2.geo ~= nil, 'loop: a key with a line gets the loop instead')
    X.EndKey('tour-studio-0'); X.EndKey('tour-scene-x')
    check(next(P) == nil, 'loop: EndKey leaves no track')
    -- the camera by the gap and by the loop
    local cam = W.C.D8Showcase.cameraOpts({ rail = g }, { gap = { out = 9, along = -1, up = 5 }, from = { loop = { out = 22, up = 18 } }, fov = 50, duration = 5 })
    check(cam and cam.lookAt and math.abs(cam.lookAt.x - g.gap.x) < 1e-6 and cam.pos.y == g.gap.y + 5 and cam.from and cam.from.lookAt.x == g.middle.x,
        'loop: a camera by the gap, flying in from above the loop')
    check(W.C.D8Showcase.cameraOpts({}, { gap = { out = 9 } }) == nil, 'loop: without a laid loop there is no rail camera')
end


-- 20. The photo round (/showcase photos): every photo is built, waits for the next key, and is saved under its own
-- file name; skip leaves one out; a manual one is the admin's own; the end lists which picture is which file.
local function photoIndex(file) for i, ph in ipairs(config.Photos) do if ph.file == file then return i end end end
-- runs a photo round; answer(n, W) says what to press at the n-th photo that waits ('next', 'skip' or nil: nothing)
local function photoRound(word, answer, opts)
    local W = newWorld({ config = (opts and opts.config) or config })
    W.waits = {}
    if word then W.chat('showcase', 'photos', word) else W.chat('showcase', 'photos') end
    local n, t = 0, 0
    while t < 3000 * 1000 do
        t = t + 250
        W.step(t)
        if W.C.D8Showcase.photoWaiting() then
            n = n + 1
            W.waits[n] = { at = W.now, camera = W.camera, points = deepcopy(W.points), markers = deepcopy(W.markers), shots = #W.shots }
            local a = answer and answer(n, W)
            if a then W.chat('showcase', a) else break end
        elseif n > 0 and not W.C.D8Showcase.isRunning() then break end
    end
    W.step(t + 30 * 1000)
    W.waitCount = n
    return W
end
do
    -- the list itself: every photo has a file and a page, its scene and shot exist, file names are unique
    local okList, seen, bad = true, {}, {}
    for i, ph in ipairs(config.Photos or {}) do
        local sc = ph.scene and config.Scenes[ph.scene]
        local shotOk = not ph.shot or (sc and (function() for _, sh in ipairs(sc.shots or {}) do if sh.name == ph.shot then return true end end end)())
        if type(ph.file) ~= 'string' or ph.file:find('[^%w%-_]') or type(ph.page) ~= 'string' or seen[ph.file]
            or (ph.scene and not sc) or not shotOk or not (ph.scene or ph.def) then
            okList = false; bad[#bad + 1] = tostring(ph.file)
        end
        seen[ph.file or i] = true
    end
    check(okList and #(config.Photos or {}) >= 9, 'photos: every photo has a file name, a page and an existing scene and shot (' .. table.concat(bad, ', ') .. ')')
    for _, f in ipairs({ 'd8-rails-piece-in-hand', 'd8-rails-autocomplete', 'd8-rails-cab-first', 'd8-rails-long-train', 'd8-rails-barrier',
        'd8-rails-storage', 'docs-lua-water-tap', 'docs-lua-hello', 'docs-lua-console' }) do
        check(photoIndex(f) ~= nil, 'photos: the list has ' .. f)
    end
end
do
    -- the six d8-rails pictures, the next key every time
    local W = photoRound('d8-rails', function() return 'next' end)
    local want = {}
    for _, ph in ipairs(config.Photos) do if ph.file:find('d8-rails', 1, true) then want[#want + 1] = ph end end
    check(W.waitCount == #want and #want == 6, ('photos d8-rails: the round waits at each of the six (%d)'):format(W.waitCount))
    local names = {}
    for _, sh in ipairs(W.shots) do names[#names + 1] = sh.name end
    local expect = {}
    for _, ph in ipairs(want) do expect[#expect + 1] = ph.file end
    check(table.concat(names, ',') == table.concat(expect, ','), 'photos d8-rails: one picture each, under its own file name (' .. table.concat(names, ',') .. ')')
    local noAuto = true
    for i = 1, #want do if W.waits[i].shots ~= i - 1 then noAuto = false end end
    check(noAuto, 'photos d8-rails: nothing is taken before the next key')
    local byName = {}
    for _, sh in ipairs(W.shots) do byName[sh.name] = sh end
    local hand = byName['d8-rails-piece-in-hand']
    check(hand and hand.opts.hideCrosshair and not hand.opts.hideHud and hand.opts.hidePlayerHands == false and hand.camera == nil,
        'photos d8-rails: the piece in the hand keeps the HUD and the hand, in the player\'s own view')
    local cab = byName['d8-rails-cab-first']
    check(cab and W.has(W.commands, 'd8rail_camera') and cab.opts.hideCrosshair, 'photos d8-rails: first person in the cab (its camera switch, the HUD kept)')
    check(byName['d8-rails-autocomplete'] and byName['d8-rails-autocomplete'].opts.keepPage == 'd8-rails' and W.has(W.commands, 'railcomplete'),
        'photos d8-rails: auto-complete started, the build bar kept')
    check(W.has(W.clientLog, 'run ended (done): 6 picture(s)'), 'photos d8-rails: the end counts the photos')
    local st = byName['d8-rails-storage']
    check(st and st.opts.keepPage == 'd8-rails', 'photos d8-rails: the cart storage with its page')
    local storageData
    for _, t in ipairs(W.triggered) do if t.name == 'd8-rails:cartStorageData' then storageData = t.args[1] end end
    check(storageData and storageData.cartItems[1].quality == 3 and storageData.cartItems[1].durability == 0.41, 'photos d8-rails: the cart shows quality 3 and 41% wear')
    -- the long train: a line with six carts after the cab's three; both trains are gone at the end
    local consists = {}
    for _, c in ipairs(W.railCalls) do if c.fn == 'SpawnManagedTrain' then consists[#consists + 1] = c end end
    check(#consists >= 2 and #W.rail.trains == 0 and next(W.rail.pieces) == nil, ('photos d8-rails: a longer train is laid anew, all track and trains gone after (%d trains)'):format(#consists))
    check(W.has(W.clientLog, 'photo round: which picture is which file') and W.has(W.clientLog, 'd8-rails-long-train.png'), 'photos d8-rails: the end lists the pictures by file')
    check(W.manifest and W.manifest.photos and #W.manifest.photos == 6 and W.manifest.photos[1].file == 'd8-rails-piece-in-hand.png', 'photos d8-rails: the manifest has the list of photos')
    check(W.camera == nil and W.time.hour == 9 and W.safe == false and W.pos.x == 10, 'photos d8-rails: camera, time, safety and position back afterwards')
    -- the old way of a scene: d8rail_build is not toggled for the piece in the hand (the scene's cleanup is replaced)
    local builds = 0
    for _, c in ipairs(W.commands) do if c == 'd8rail_build' then builds = builds + 1 end end
    check(builds % 2 == 0, 'photos d8-rails: build mode is off again at the end (' .. builds .. ' toggles)')
end
do
    -- skip and manual: the Lua guide's three
    local W = photoRound('docs/lua', function(n) return n == 2 and 'skip' or 'next' end)
    check(W.waitCount == 3, 'photos lua: three photos wait (' .. W.waitCount .. ')')
    local names = {}
    for _, sh in ipairs(W.shots) do names[#names + 1] = sh.name end
    check(table.concat(names, ',') == 'docs-lua-water-tap', 'photos lua: skip leaves the hello picture out, the console one is the admin\'s own (' .. table.concat(names, ',') .. ')')
    check(W.has(W.clientLog, 'photo docs-lua-hello.png skipped') and W.has(W.clientLog, 'your own screenshot, to be saved as docs-lua-console.png'),
        'photos lua: the log says which was skipped and which file the own screenshot is for')
    local tap = W.waits[1]
    local p, m = tap.points['photo-tap'], tap.markers['photo-tap']
    check(p and m and p.text == 'Press {key} for a drink' and m.color.b == 255 and m.type == 'cylinder', 'photos lua: the tap\'s prompt and blue marker stand there while it waits')
    check(p and math.abs(p.pos.x - 13) < 0.01 and math.abs(p.pos.z - 20) < 0.01, 'photos lua: 3 m ahead of where the admin stood (they looked east)')
    check(next(W.points) == nil and next(W.markers) == nil, 'photos lua: prompt and marker are gone after the photo')
    check(W.shots[1].opts.hideCrosshair and not W.shots[1].opts.hideHud, 'photos lua: the tap picture keeps the HUD (the prompt is in it)')
    check(W.has(W.clientLog, 'docs-lua-console.png') and W.has(W.clientLog, 'yours'), 'photos lua: the end lists the console picture as the admin\'s own')
end
do
    -- the hello notification is shown just before the picture, after the round's own message is gone
    local W = photoRound('docs-lua-hello', function() return 'next' end)
    local hello, hint
    for _, n in ipairs(W.notes) do
        if n.text == 'Mia waves at you.' then hello = n end
        if n.text:find('docs-lua-hello.png', 1, true) and n.text:find('photo 1/1', 1, true) then hint = n end
    end
    local shot = W.shots[1]
    check(shot and shot.name == 'docs-lua-hello' and hello and hint and hello.at < shot.at and hello.at >= hint.at + config.PhotoHintSeconds * 1000,
        'photos hello: its notification shows after the round\'s message has gone, then the picture')
end
do
    -- unknown word, no answer, a photo whose resource is missing
    local W = newWorld({ config = config })
    W.chat('showcase', 'photos', 'nothing-like-this')
    W.step(5000)
    check(W.has(W.clientLog, 'no photo with "nothing-like-this"'), 'photos: an unknown word is refused with a reason')
    local W2 = photoRound('d8-pausemenu', function() return 'next' end, { config = config })
    check(W2.waitCount == 1, 'photos: the pause menu waits when d8-pausemenu is here')
    local W3 = newWorld({ config = config, present = { ['d8-rails'] = true } })
    W3.chat('showcase', 'photos', 'd8-pausemenu')
    W3.step(5000)
    check(W3.has(W3.clientLog, 'none of these scenes has its resource on this server'), 'photos: one whose resource is not here does not run')
    local cfg4 = deepcopy(config)
    cfg4.PhotoWait = 30
    local W4 = photoRound('docs-lua-console', function() return nil end, { config = cfg4 })
    W4.step(W4.now + 60 * 1000)
    check(not W4.W and W4.has(W4.clientLog, 'not taken: no answer within 30 s') and not W4.C.D8Showcase.isRunning(), 'photos: without an answer the round gives up after PhotoWait')
    -- next with nothing waiting
    local W5 = newWorld({ config = config })
    W5.chat('showcase', 'next')
    check(W5.has(W5.clientLog, 'no photo is waiting'), 'photos: next without a photo says so')
end

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
