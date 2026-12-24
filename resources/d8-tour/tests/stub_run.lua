-- Runs d8-tour's server (the director) against stub natives with a simulated clock, and a fake d8-showcase that serves
-- d8-showcase's real scene definitions (so every configured stop is checked against the real scenes too).
-- usage: luajit tests/stub_run.lua <path to resources/d8-tour>   (LuaJIT or Lua 5.1: uses setfenv)
local dir = arg[1]
assert(dir, 'usage: luajit tests/stub_run.lua <path to resources/d8-tour>')
local failures, passes = 0, 0
local function check(ok, what)
    if ok then passes = passes + 1; print('PASS ' .. what) else failures = failures + 1; print('FAIL ' .. what) end
end

local function run(path, env)
    local f = assert(loadfile(path))
    setfenv(f, env)
    f()
end

-- d8-showcase's real scenes, places and studio
local showEnv = setmetatable({ Config = {}, vector3 = function(x, y, z) return { x = x, y = y, z = z } end }, { __index = _G })
run(dir .. '/../d8-showcase/config.default.lua', showEnv)
local SCENES, PLACES, STUDIO = showEnv.Config.Scenes, showEnv.Config.Places, showEnv.Config.Studio

local function newWorld(opts)
    opts = opts or {}
    local W = { now = 0, threads = {}, log = {}, toClient = {}, held = {}, pos = {}, calls = {}, chat = {},
        time = { day = 3, hour = 9, minute = 0 }, timeSet = 0, groundLoaded = opts.groundLoaded ~= false,
        players = opts.players or {}, admins = opts.admins or {}, keys = {}, net = {}, handlers = {}, commands = {},
        weatherEvents = { { id = 'storm-1' } }, weatherStopped = {}, preset = nil }
    -- every resource a stop needs runs, except the example resource (its stop is left out)
    W.started = { ['d8-showcase'] = true, ['d8-weather'] = true }
    for _, sc in pairs(SCENES) do for _, r in ipairs(sc.requires or {}) do W.started[r] = true end end
    W.started['example-client'] = nil
    for k, v in pairs(opts.started or {}) do W.started[k] = v or nil end

    local function count(prefix)
        local n = 0
        for _, c in ipairs(W.calls) do if c:sub(1, #prefix) == prefix then n = n + 1 end end
        return n
    end
    W.count = count

    local SHOW = {
        GetScene = function(_, id) return SCENES[id] end,
        GetPlaces = function() return PLACES end,
        GetStudio = function() return STUDIO end,
        GroundAt = function() if W.groundLoaded then return 60 end return nil end,
        BuildStudio = function(_, key, dx)
            W.calls[#W.calls + 1] = 'BuildStudio ' .. key .. ' ' .. tostring(dx)
            if not W.groundLoaded then return nil, 'the ground under the studio is not loaded yet' end
            W.keys[key] = true
            return { x = 1072 + dx, y = 130, z = 336, spot = { 0, 0, -18 } }
        end,
        PlaceProps = function(_, key, blocks, vehicles)
            W.calls[#W.calls + 1] = 'PlaceProps ' .. key
            W.keys[key] = true
            W.lastProps = { key = key, blocks = blocks, vehicles = vehicles }
            return { placed = #blocks + #vehicles, failed = {} }
        end,
        LayRailway = function(_, key, d)
            W.calls[#W.calls + 1] = 'LayRailway ' .. key .. (d and d.shape == 'loop' and ' loop' or '')
            W.keys[key] = true
            W.lastRail = d
            if d and d.shape == 'loop' then
                -- the loop's open end 8 m from its start; the spot 4.5 m beside it, outside, facing it
                local b = { x = d.x - 8, y = d.y + 0.2, z = d.z - 1 }
                return { y = d.y, pieces = 16, geo = { a = { x = d.x, y = d.y + 0.2, z = d.z }, b = b,
                    gap = { x = d.x - 4, y = d.y + 0.2, z = d.z - 0.5 }, middle = { x = d.x, y = d.y + 0.2, z = d.z - 7 },
                    u = { x = 1, z = 0 }, v = { x = 0, z = 1 }, along = 8, side = 1,
                    spot = { x = b.x, y = d.y, z = b.z + 4.5, heading = 180 } } }
            end
            return { y = 61, pieces = 24 }
        end,
        TakeUpRailway = function(_, key) W.calls[#W.calls + 1] = 'TakeUpRailway ' .. key; return true end,
        ClearProps = function(_, key) W.calls[#W.calls + 1] = 'ClearProps ' .. key; return true end,
        EndKey = function(_, key) W.calls[#W.calls + 1] = 'EndKey ' .. key; W.keys[key] = nil; return true end,
    }
    local WEATHER = {
        GetActiveEvents = function() return W.weatherEvents end,
        StopWeatherEvent = function(_, id) W.weatherStopped[#W.weatherStopped + 1] = id; W.weatherEvents = {} end,
        ApplyPreset = function(_, biome, name) W.preset = biome .. ':' .. name end,
    }

    local S = setmetatable({}, { __index = _G })
    S.Config = {}
    run(dir .. '/config.default.lua', S)
    -- the tests run a showroom: the tour is on (off by default, as a server's config.lua turns it on)
    S.Config.Enabled = true
    for k, v in pairs(opts.config or {}) do S.Config[k] = v end

    local function spawn(fn, delay)
        W.threads[#W.threads + 1] = { co = coroutine.create(fn), wake = W.now + (delay or 0) }
    end
    S.print = function(m) W.log[#W.log + 1] = tostring(m) end
    S.GetCurrentResourceName = function() return 'd8-tour' end
    S.GetResourceState = function(name) return W.started[name] and 'started' or 'stopped' end
    S.exports = setmetatable({}, { __index = function(_, res)
        if res == 'd8-showcase' then return SHOW end
        if res == 'd8-weather' then return WEATHER end
        return nil
    end })
    S.SetJoinHold = function(o) W.joinHold = o return true end
    S.SetPlayerHeld = function(src, on) W.held[src] = on return true end
    S.SetPlayerPosition = function(src, p) W.pos[src] = p return true end
    S.GetPlayers = function() return W.players end
    S.GetPlayer = function(src) return { source = src, isAdmin = W.admins[src] == true } end
    S.GetPlayerName = function(src) return 'P' .. tostring(src) end
    S.IsPlayerAceAllowed = function() return false end
    S.SendChatMessage = function(src, m) W.chat[#W.chat + 1] = tostring(src) .. ': ' .. m end
    S.TriggerClientEvent = function(name, src, ...) W.toClient[#W.toClient + 1] = { name = name, src = src, args = { ... } } end
    S.RegisterNetEvent = function(name, fn) W.net[name] = fn end
    S.AddEventHandler = function(name, fn) W.handlers[name] = W.handlers[name] or {}; table.insert(W.handlers[name], fn) end
    S.RegisterCommand = function(name, fn) W.commands[name] = fn end
    S.CreateThread = function(fn) spawn(fn, 0) end
    S.Wait = function(ms) coroutine.yield(ms or 0) end
    S.GetGameTimer = function() return W.now end
    S.GetWorldTime = function() return W.time.day, W.time.hour, W.time.minute end
    S.SetWorldTimeOfDay = function(h, m) W.time.hour, W.time.minute = h, m or 0; W.timeSet = W.timeSet + 1 return true end
    S._G = S
    W.S = S

    run(dir .. '/server/main.lua', S)

    function W.step(ms)
        local untilMs = W.now + (ms or 0)
        while true do
            local best, bi = nil, nil
            for i, t in ipairs(W.threads) do if not best or t.wake < best.wake then best, bi = t, i end end
            if not best or best.wake > untilMs then W.now = untilMs return end
            table.remove(W.threads, bi)
            if best.wake > W.now then W.now = best.wake end
            local ok, wait = coroutine.resume(best.co)
            if not ok then error('thread failed: ' .. tostring(wait)) end
            if coroutine.status(best.co) ~= 'dead' then W.threads[#W.threads + 1] = { co = best.co, wake = W.now + math.max(1, wait or 0) } end
        end
    end
    function W.fire(name, ...) for _, fn in ipairs(W.handlers[name] or {}) do fn(...) end end
    function W.netFrom(src, name, ...) S.source = src; W.net[name](...); S.source = nil end
    function W.join(src) W.fire('playerSpawned', { source = src }, 'JoinMultiplayer') end
    function W.events(name, src)
        local out = {}
        for _, e in ipairs(W.toClient) do if e.name == name and (src == nil or e.src == src) then out[#out + 1] = e end end
        return out
    end
    function W.last(name, src) local l = W.events(name, src) return l[#l] end
    -- the stop number of a scene in a visitor's welcome list
    function W.index(src, scene)
        local w = W.last('d8-tour:welcome', src)
        for i, s in ipairs(w and w.args[1].stops or {}) do if s.scene == scene then return i end end
        return nil
    end
    function W.play(src, scene) W.netFrom(src, 'd8-tour:play', W.index(src, scene)) W.step(2000) end
    W.step(1000)   -- the start thread
    return W
end

local config = {}

-- 1. every configured stop is a real d8-showcase scene; the start holds joins at the waiting spot
do
    local env = setmetatable({ Config = {} }, { __index = _G })
    run(dir .. '/config.default.lua', env)
    local missing = {}
    local scenes = 0
    for _, s in ipairs(env.Config.Stops) do
        if not s.styles then
            scenes = scenes + 1
            if not SCENES[s.scene] then missing[#missing + 1] = tostring(s.scene) end
        end
    end
    check(#missing == 0, 'every stop is a d8-showcase scene' .. (#missing > 0 and (' (missing: ' .. table.concat(missing, ', ') .. ')') or ''))
    local W = newWorld()
    check(W.joinHold and W.joinHold.position and W.joinHold.position.y == 240, 'start: joins are held at the waiting spot')
    local n = scenes - 1   -- the example resource does not run here; the style chapter is off
    local found = false
    for _, l in ipairs(W.log) do if l:find(n .. ' stops', 1, true) then found = true end end
    check(found, 'start: a stop whose resource is not here is left out (' .. n .. ' stops)')
    check(W.preset == 'all:clear' and W.weatherStopped[1] == 'storm-1', 'start: d8-weather\'s clear sky, its events stopped')
end

-- 2. a visitor joins: held, welcomed once (a teleport raises playerSpawned too)
do
    local W = newWorld()
    W.join(1)
    W.fire('playerSpawned', { source = 1 }, 'Teleport')
    check(W.held[1] == true, 'join: the visitor is held')
    check(#W.events('d8-tour:welcome', 1) == 1, 'join: one welcome, a teleport does not welcome again')
    local w = W.last('d8-tour:welcome', 1)
    check(w and #w.args[1].stops > 10 and w.args[1].options.shotSeconds == 3.5, 'join: the welcome has the stops and the options')
end

-- 3. a stop the visitor cannot have
do
    local W = newWorld()
    W.join(1)
    W.netFrom(1, 'd8-tour:play', 99)
    W.netFrom(1, 'd8-tour:play', 1.5)
    W.step(100)
    check(#W.events('d8-tour:failed', 1) == 2 and #W.events('d8-tour:ready', 1) == 0, 'play: an unknown or broken stop number is refused')
    W.netFrom(7, 'd8-tour:play', 1)
    W.step(100)
    check(#W.events('d8-tour:ready', 7) == 0 and #W.events('d8-tour:failed', 7) == 0, 'play: a player who is not on the tour gets nothing')
end

-- 4. studio stops: a studio per visitor, built once, props cleared between stops
do
    local W = newWorld()
    W.join(1); W.join(2)
    W.play(1, 'd8-tv')
    W.play(2, 'd8-tv')
    local r1, r2 = W.last('d8-tour:ready', 1), W.last('d8-tour:ready', 2)
    check(r1 and r1.args[2].ox == 1072.5 and r2 and r2.args[2].ox == 1152.5, 'studio: two visitors, two studios 80 blocks apart')
    check(W.count('PlaceProps tour-studio-0') == 1 and W.count('PlaceProps tour-studio-1') == 1, 'studio: each visitor gets the scene\'s props')
    local tvBlock = W.lastProps and W.lastProps.blocks[1]
    check(tvBlock and tvBlock.x and tvBlock.y and math.abs(tvBlock.x - 1152.5) < 40, 'studio: props are placed at world positions in the visitor\'s studio')
    W.play(1, 'd8-autosort')
    check(W.count('ClearProps tour-studio-0') == 1 and W.count('PlaceProps tour-studio-0') == 2, 'studio: the next stop clears the props first')
    check(W.count('BuildStudio tour-studio-0') == 1, 'studio: the studio is built once')
    local at = (SCENES['d8-autosort'].player or {}).at or { 0, 0, 0 }
    check(W.pos[1] and W.pos[1].x == 1072.5 + at[1] and math.abs(W.pos[1].y - (130 + at[2] + 0.05)) < 1e-6
        and W.pos[1].z == 336.5 + at[3], 'studio: a scene that keeps the visitor in the shot puts them on its own spot in their studio')
    W.play(1, 'd8-tv')
    local spot = { 0, 0, -18 }
    check(W.pos[1] and W.pos[1].x == 1072.5 + spot[1] and W.pos[1].z == 336.5 + spot[3],
        'studio: with a camera of its own the visitor stands on the studio\'s spot behind it')
end

-- 5. a shared scene on the ground: placed by the first, taken away after the last
do
    local W = newWorld()
    W.join(1); W.join(2)
    W.play(1, 'd8-world-town')
    W.play(2, 'd8-world-town')
    check(W.count('PlaceProps tour-scene-d8-world-town') == 1, 'shared: two visitors, the scene\'s props are placed once')
    local r = W.last('d8-tour:ready', 2)
    check(r and r.args[2].oy == 60, 'shared: the ground under the place is found')
    W.play(1, 'd8-minimap')
    check(W.count('EndKey tour-scene-d8-world-town') == 0, 'shared: the props stay while someone still watches')
    W.play(2, 'd8-minimap')
    check(W.count('EndKey tour-scene-d8-world-town') == 1, 'shared: the last visitor who leaves takes them away')
    W.play(1, 'd8-rails')
    W.play(2, 'd8-rails')
    check(W.count('LayRailway tour-scene-d8-rails') == 1, 'shared: one railway for everyone at the rails stop')
end

-- 6. a visitor leaves: their studio goes and the slot is free again
do
    local W = newWorld()
    W.join(1); W.join(2)
    W.play(1, 'd8-tv')
    W.play(2, 'd8-world-town')
    W.fire('playerDropped', { source = 1 }, 'disconnect')
    W.fire('playerDropped', { source = 2 }, 'disconnect')
    check(W.count('EndKey tour-studio-0') == 1 and W.count('EndKey tour-scene-d8-world-town') == 1, 'drop: the studio and the shared scene are taken away')
    W.join(3)
    W.play(3, 'd8-tv')
    local r = W.last('d8-tour:ready', 3)
    check(r and r.args[2].ox == 1072.5, 'drop: the next visitor gets the free studio slot')
end

-- 7. the clock is put back only when it is off by more than the slack
do
    local W = newWorld()
    W.join(1)
    local before = W.timeSet
    W.time.hour, W.time.minute = 17, 40
    W.play(1, 'd8-minimap')
    check(W.timeSet == before, 'clock: 10 minutes off is left alone')
    W.time.hour, W.time.minute = 18, 30
    W.play(1, 'd8-radar')
    check(W.timeSet == before + 1 and W.time.hour == 17 and W.time.minute == 30, 'clock: an hour off goes back to 17:30')
end

-- 8. all studios in use: the studio stop is skipped, ground stops still work
do
    local W = newWorld({ config = { Studios = 1 } })
    W.join(1); W.join(2)
    W.play(1, 'd8-tv')
    W.play(2, 'd8-tv')
    local f = W.last('d8-tour:failed', 2)
    check(f and tostring(f.args[2]):find('studios are in use', 1, true), 'studios full: the next visitor skips the studio stop')
    W.play(2, 'd8-minimap')
    check(W.last('d8-tour:ready', 2) ~= nil, 'studios full: a stop on the ground still works')
end

-- 9. admins step out and back in; others cannot
do
    local W = newWorld({ admins = { [5] = true } })
    W.join(5); W.join(6)
    W.play(5, 'd8-tv')
    W.commands.tour(6, { 'leave' })
    check(W.S.D8Tour.tours[6] ~= nil and #W.chat == 1, 'admin: a visitor cannot step out')
    W.commands.tour(5, { 'leave' })
    check(W.last('d8-tour:end', 5) ~= nil and W.S.D8Tour.tours[5] == nil and W.count('EndKey tour-studio-0') == 1, 'admin: /tour leave ends their tour and their studio')
    check(W.held[5] == true, 'admin: still held on the way down')
    W.step(5000)
    check(W.held[5] == false and W.pos[5] and W.pos[5].y == 60.5, 'admin: let go on the ground at the release spot')
    W.join(5)
    check(#W.events('d8-tour:welcome', 5) == 1, 'admin: rejoining the server does not pull an admin who stepped out back in')
    W.commands.tour(5, { 'join' })
    check(#W.events('d8-tour:welcome', 5) == 2 and W.held[5] == true, 'admin: /tour join takes them back in')
end

-- 10. a visitor who leaves while their stop is still being built leaves nothing behind
do
    local W = newWorld({ groundLoaded = false })
    W.join(1)
    W.netFrom(1, 'd8-tour:play', W.index(1, 'd8-world-town'))
    W.step(1200)
    W.fire('playerDropped', { source = 1 }, 'disconnect')
    W.groundLoaded = true
    W.step(30000)
    check(W.count('PlaceProps') == 0 and #W.events('d8-tour:ready', 1) == 0, 'left while loading: no props are placed for them')
    W.join(2)
    W.netFrom(2, 'd8-tour:play', W.index(2, 'd8-tv'))
    W.groundLoaded = false
    W.step(1200)
    W.fire('playerDropped', { source = 2 }, 'disconnect')
    W.groundLoaded = true
    W.step(30000)
    check(next(W.keys) == nil and W.S.D8Tour.slots[0] == nil, 'left while the studio loads: no studio and the slot is free')
end

-- 11. a second choice while a stop is still being built: the last one wins
do
    local W = newWorld()
    W.join(1)
    W.netFrom(1, 'd8-tour:play', W.index(1, 'd8-tv'))
    W.netFrom(1, 'd8-tour:play', W.index(1, 'd8-radar'))
    W.step(5000)
    local r = W.last('d8-tour:ready', 1)
    check(r and r.args[1] == W.index(1, 'd8-radar'), 'busy: the stop chosen last is the one that is ready last')
end

-- ---------------------------------------------------------------------------------------------------------------
-- The visitor's game
-- ---------------------------------------------------------------------------------------------------------------
local function newClient()
    local G = { now = 0, threads = {}, pages = {}, focus = {}, cams = {}, toServer = {}, events = {}, net = {}, nui = {},
        handlers = {}, given = {}, taken = {}, hud = nil, look = nil, cleared = 0,
        exportCalls = {} }
    local C = setmetatable({}, { __index = _G })
    local function spawn(fn) G.threads[#G.threads + 1] = { co = coroutine.create(fn), wake = G.now } end
    C.print = function() end
    C.GetCurrentResourceName = function() return 'd8-tour' end
    C.GetGameTimer = function() return G.now end
    C.Wait = function(ms) coroutine.yield(ms or 0) end
    C.CreateThread = spawn
    C.SendNUIMessage = function(d) G.pages[#G.pages + 1] = d end
    C.SetNuiFocus = function(a, b) G.focus[#G.focus + 1] = a and b end
    C.RegisterNetEvent = function(name, fn) G.net[name] = fn end
    C.RegisterNUICallback = function(name, fn) G.nui[name] = fn end
    C.AddEventHandler = function(name, fn) G.handlers[name] = fn end
    C.TriggerServerEvent = function(name, ...) G.toServer[#G.toServer + 1] = { name = name, args = { ... } } end
    C.TriggerEvent = function(name) G.events[#G.events + 1] = name end
    C.ExecuteCommand = function() end
    C.SetCinematicCamera = function(o) G.cams[#G.cams + 1] = o return true end
    C.ClearCinematicCamera = function() G.cleared = G.cleared + 1 return true end
    C.GetCinematicCameraState = function() return nil end
    C.SetHudHidden = function(on) G.hud = on end
    C.SetHudComponentVisible = function(name, on) if name == 'chat' then G.chat = on end end
    G.looks, G.lookClears, G.lights, G.lightsOff, G.resumes = {}, {}, {}, {}, 0
    C.SetPostProcess = function(o) G.looks[#G.looks + 1] = o if not (o and o.id) then G.look = o end return true end
    C.ClearPostProcess = function(id) G.lookClears[#G.lookClears + 1] = id or 'all' if id == nil then G.look = nil end return true end
    C.AddLightFigure = function(id, o) G.lights[#G.lights + 1] = { id = id, o = o } return true end
    C.RemoveLights = function(id) G.lightsOff[#G.lightsOff + 1] = id return true end
    C.AddLocalItem = function(item, n) G.given[#G.given + 1] = item return true end
    C.TakeLocalItem = function(item, n) G.taken[#G.taken + 1] = item return true end
    C.PlayerPedId = function() return 1 end
    C.GetEntityCoords = function() return { x = 1050, y = 240, z = 692 } end
    C.exports = setmetatable({}, { __index = function(_, res)
        if res == 'd8-showcase' then return { GetSceneJson = function(_, id) return SCENES[id] and ('scene:' .. id) or nil end } end
        return setmetatable({}, { __index = function(_, fn) return function(_, ...)
            G.exportCalls[#G.exportCalls + 1] = { res = res, fn = fn, args = { ... } }
            if fn == 'ShowcaseDemo' then return G.demoSteps end
        end end })
    end })
    C.json = { decode = function(text) return SCENES[text:sub(7)] end }
    C.unpack = unpack
    C._G = C
    run(dir .. '/client/main.lua', C)
    function G.step(ms)
        local untilMs = G.now + (ms or 0)
        while true do
            local best, bi = nil, nil
            for i, t in ipairs(G.threads) do if not best or t.wake < best.wake then best, bi = t, i end end
            if not best or best.wake > untilMs then G.now = untilMs return end
            table.remove(G.threads, bi)
            if best.wake > G.now then G.now = best.wake end
            G.resumes = G.resumes + 1
            local ok, wait = coroutine.resume(best.co)
            if not ok then error('client thread failed: ' .. tostring(wait)) end
            if coroutine.status(best.co) ~= 'dead' then G.threads[#G.threads + 1] = { co = best.co, wake = G.now + math.max(1, wait or 0) } end
        end
    end
    function G.page(action) local out = {} for _, p in ipairs(G.pages) do if p.action == action then out[#out + 1] = p end end return out end
    function G.click(name, data) G.nui[name](data or {}, function() end) end
    function G.plays() local out = {} for _, e in ipairs(G.toServer) do if e.name == 'd8-tour:play' then out[#out + 1] = e.args[1] end end return out end
    G.C = C
    return G
end

local function welcomeData(list)
    local stops = {}
    for _, id in ipairs(list) do stops[#stops + 1] = { scene = id, title = id, text = '', tag = id } end
    return { stops = stops, intro = {}, outro = {}, options = { shotSeconds = 6, flightSeconds = 4, eyeHeight = 1.62,
        autoAdvance = true, hideChat = true, look = { vignette = 0.3 } } }
end

-- 12. the welcome takes the screen: page, cursor, no HUD or chat, the look, a camera over the town
do
    local G = newClient()
    G.net['d8-tour:welcome'](welcomeData({ 'd8-world-town', 'd8-minimap' }))
    check(#G.page('welcome') == 1 and G.focus[#G.focus] == true, 'client: the welcome page has the cursor')
    check(G.hud == true and G.chat == false and G.look and G.look.vignette == 0.3, 'client: HUD and chat hidden, the tour\'s look on')
    check(#G.cams == 1 and G.cams[1].duration == 60, 'client: a slow camera over the town while the welcome is up')
end

-- 13. a stop: asked by number, its own camera, the HUD copies left out, then on to the next by itself
do
    local G = newClient()
    G.net['d8-tour:welcome'](welcomeData({ 'd8-world-town', 'd8-minimap', 'd8-tv' }))
    G.click('start')
    G.step(1000)
    check(G.plays()[1] == 1, 'client: start asks the server for stop 1 after the fade')
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(500)
    local cam = G.cams[#G.cams]
    local def = SCENES['d8-world-town']
    check(cam and def.camera and cam.pos and math.abs(cam.pos.x - (1050 + def.camera.pos[1])) < 1e-6, 'client: the scene\'s own camera, at its place')
    check(#G.page('stop') == 1 and #G.page('reveal') == 1, 'client: the story and the reveal of the stop')
    G.step(30000)
    local views = 0
    for _, shot in ipairs(def.shots) do if (shot.mode or 'clean') ~= 'full' then views = views + 1 end end
    check(#G.page('view') == views, 'client: one view per shot, the full-HUD copies left out (' .. views .. ')')
    check(G.plays()[2] == 2, 'client: on to stop 2 by itself')
    -- stop 2 has no camera of its own: the view of the visitor's eye
    G.net['d8-tour:ready'](2, { ox = 1050, oy = 60, oz = 692 })
    G.step(300)
    local eye = G.cams[#G.cams]
    local p = SCENES['d8-minimap'].player or {}
    check(eye and eye.pos and math.abs(eye.pos.y - (60 + ((p.at or {})[2] or 0) + 1.62)) < 1e-6 and eye.from, 'client: a stop without a camera gets a push-in at eye height')
end

-- 14. pause holds the stop; a skipped stop goes on to the next; the end gives everything back
do
    local G = newClient()
    G.net['d8-tour:welcome'](welcomeData({ 'd8-minimap', 'd8-radar', 'd8-map' }))
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(8000)
    G.click('pause', { on = true })
    G.step(120000)
    check(#G.plays() == 1, 'client: paused, the stop does not move on')
    G.click('pause', { on = false })
    G.step(60000)
    check(G.plays()[2] == 2, 'client: playing again, it goes on')
    G.net['d8-tour:failed'](2, 'the ground there did not load')
    G.step(1000)
    check(#G.page('skipped') == 1 and G.plays()[3] == 3, 'client: a stop the server could not build is skipped')
    G.net['d8-tour:end']()
    check(G.hud == false and G.chat == true and G.look == nil and G.cleared >= 1 and G.focus[#G.focus] == false and #G.page('end') == 1,
        'client: the end of the tour gives camera, HUD, chat, look and cursor back')
    G.net['d8-tour:ready'](3, { ox = 0, oy = 0, oz = 0 })
    G.step(10000)
    check(#G.page('stop') == 1, 'client: nothing runs after the end')
end

-- off by default: a server that loads every Day8 addon does not hold its players
do
    local env = setmetatable({ Config = {} }, { __index = _G })
    run(dir .. '/config.default.lua', env)
    check(env.Config.Enabled == false, 'default: the tour is off until a server turns it on')
    local W = newWorld({ config = { Enabled = false } })
    W.step(1000)
    W.join(9)
    check(W.joinHold == nil and W.held[9] == nil and #W.events('d8-tour:welcome', 9) == 0, 'off: nobody is held or welcomed')
end

-- 15. the loop stop (d8-rails 0.1.15): laid in the visitor's own studio, the visitor beside its open end, the loop's
-- geometry in the answer for the camera, and taken up again when the visitor moves on
do
    local W = newWorld()
    W.join(1)
    W.play(1, 'd8-rails-close')
    local r = W.last('d8-tour:ready', 1)
    check(W.count('LayRailway tour-studio-0 loop') == 1, 'loop stop: the loop is laid in the visitor\'s own studio')
    local d = W.lastRail or {}
    local at = SCENES['d8-rails-close'].railway.at
    check(d.x == 1072.5 + at[1] and d.z == 336.5 + at[3] and d.y == 130 + at[2], 'loop stop: from the scene\'s start piece in that studio')
    check(r and r.args[2].rail and r.args[2].rail.spot and r.args[2].rail.gap, 'loop stop: the answer carries the loop\'s gap and spot')
    local sp = r and r.args[2].rail.spot
    check(sp and W.pos[1] and math.abs(W.pos[1].x - sp.x) < 1e-6 and math.abs(W.pos[1].z - sp.z) < 1e-6, 'loop stop: the visitor stands on the spot by the open end')
    check(W.count('PlaceProps tour-studio-0') == 2, 'loop stop: the studio pad and a block under the spot')
    W.play(1, 'd8-tv')
    check(W.count('TakeUpRailway tour-studio-0') == 1 and W.count('ClearProps tour-studio-0') >= 1, 'loop stop: moving on takes the loop up')
    W.fire('playerDropped', { source = 1 }, 'disconnect')
    check(W.count('TakeUpRailway tour-studio-0') == 1 and W.count('EndKey tour-studio-0') == 1, 'loop stop: leaving ends the studio')
end

-- 16. a shared railway is laid again after d8-rails restarted, while visitors still stand at it
do
    local W = newWorld()
    W.join(1); W.join(2)
    W.play(1, 'd8-rails')
    W.fire('onResourceStart', 'd8-rails')
    W.play(2, 'd8-rails')
    check(W.count('LayRailway tour-scene-d8-rails') == 2, 'rails restart: the next visitor lays the shared railway again')
    W.play(1, 'd8-rails')
    check(W.count('LayRailway tour-scene-d8-rails') == 2, 'rails restart: once, not at every visit')
end

-- 17. the visitor's game flies the camera by the loop the server laid
do
    local G = newClient()
    local geo = { gap = { x = 0, y = 130, z = 0 }, middle = { x = 0, y = 130, z = -7 }, u = { x = 1, z = 0 }, v = { x = 0, z = 1 },
        spot = { x = -8, y = 130, z = 3.5, heading = 180 } }
    local cam = G.C.D8TourClient.cameraOpts({ rail = geo }, SCENES['d8-rails-close'].camera)
    check(cam and cam.lookAt and cam.lookAt.x == 0 and cam.lookAt.z == 0 and cam.from and cam.from.lookAt.z == -7, 'client: the loop stop\'s camera looks at the gap, flying in from above the loop')
    check(G.C.D8TourClient.cameraOpts({}, SCENES['d8-rails-close'].camera) == nil, 'client: no loop, no rail camera (the eye view instead)')
end

-- 20. the film: chapters, spotlights and bars travel with the stops; the pace and the safe frame with the options
do
    local W = newWorld()
    W.join(1)
    local w = W.last('d8-tour:welcome', 1).args[1]
    local byScene = {}
    for _, st in ipairs(w.stops) do byScene[st.scene] = st end
    check(byScene['d8-minimap'] and byScene['d8-minimap'].chapter == 'On your screen'
        and byScene['d8-minimap'].spotlight and byScene['d8-minimap'].spotlight.resource == 'd8-minimap',
        'film: a chapter and a spotlight on the minimap stop')
    check(byScene['d8-map'] and byScene['d8-map'].spotlight.place == 'frame', 'film: the map is framed, not scaled')
    check(byScene['d8-radar'] and byScene['d8-radar'].chapter == nil and byScene['d8-radar'].bars == true,
        'film: a stop inside a chapter has no card of its own and keeps the bars')
    check(byScene['d8-admin'] == nil or byScene['d8-admin'].bars == false, 'film: the admin menu without bars')
    local o = w.options
    check(o.fadeSeconds == 0.35 and o.chapterSeconds == 2 and o.safe and o.safe.top == 0.12 and o.spotlightScale == 2
        and o.dim == 0.55, 'film: the pace, the safe frame and the dim in the options')
    -- every stop's subject inside the safe frame: no spotlight lands on a resource without the export
    local ok = true
    for _, st in ipairs(w.stops) do
        if st.spotlight then
            local f = io.open(dir .. '/../' .. st.spotlight.resource .. '/client/main.lua')
            local text = f and f:read('*a') or ''
            if f then f:close() end
            if not text:find("exports('SetSpotlight'", 1, true) then ok = false print('  no SetSpotlight in ' .. st.spotlight.resource) end
        end
    end
    check(ok, 'film: every spotlight names a resource that has SetSpotlight')
end

local function filmWelcome(stops)
    local d = welcomeData({})
    d.stops = stops
    d.options.fadeSeconds, d.options.chapterSeconds = 0.35, 2
    d.options.safe = { top = 0.12, bottom = 0.12, side = 0.04 }
    return d
end

-- 21. the client: the subject's resource shows its screen in the spotlight after the setup, and takes it back
do
    local G = newClient()
    G.net['d8-tour:welcome'](filmWelcome({
        { scene = 'd8-minimap', title = 'A minimap', chapter = 'On your screen', chapterText = 'pages',
          spotlight = { resource = 'd8-minimap', scale = 2 } },
        { scene = 'd8-tv', title = 'TV' },
    }))
    G.click('start')
    local leave = G.page('leave')[1]
    check(leave and leave.chapter == 'On your screen' and leave.chapterText == 'pages' and leave.fade == 0.35,
        'film client: the first stop of a chapter shows the chapter card')
    G.step(1000)
    check(#G.plays() == 0, 'film client: a chapter card holds the black screen longer')
    G.step(1500)
    check(G.plays()[1] == 1, 'film client: then the stop is asked for')
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(8000)
    local on = nil
    for _, c in ipairs(G.exportCalls) do if c.res == 'd8-minimap' and c.fn == 'SetSpotlight' and type(c.args[1]) == 'table' then on = c.args[1] end end
    check(on and on.scale == 2 and on.by == 'd8-tour' and on.safe and on.safe.bottom == 0.12,
        'film client: SetSpotlight on the minimap, with the safe frame and the tour as its owner')
    local spot = G.page('spot')
    check(#spot >= 1 and spot[#spot].on == true and spot[#spot].place == 'center', 'film client: the page dims around the subject')
    G.step(60000)
    local off = false
    for _, c in ipairs(G.exportCalls) do if c.res == 'd8-minimap' and c.fn == 'SetSpotlight' and c.args[1] == nil then off = true end end
    check(off, 'film client: the next stop takes the spotlight back')
    local leave2 = G.page('leave')[2]
    check(leave2 and leave2.chapter == nil, 'film client: a stop inside a chapter has no chapter card')
end

-- 22. the end of the tour takes the spotlight back too
do
    local G = newClient()
    G.net['d8-tour:welcome'](filmWelcome({ { scene = 'd8-minimap', title = 'A minimap', spotlight = { resource = 'd8-minimap' } } }))
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    for _ = 1, 40 do if #G.page('spot') > 0 then break end G.step(500) end
    check(#G.page('spot') == 1, 'film client: the spotlight is on before the end')
    local n = #G.exportCalls
    G.net['d8-tour:end']()
    local off = false
    for i = n + 1, #G.exportCalls do local c = G.exportCalls[i] if c.fn == 'SetSpotlight' and c.args[1] == nil then off = true end end
    check(off, 'film client: the end of the tour takes the spotlight back')
end

-- 23. the screens the film shows: the same SetSpotlight export in Lua and the same handler in the page
do
    local ok = true
    for _, r in ipairs({ 'd8-minimap', 'd8-radar', 'd8-weight', 'd8-crops', 'd8-map', 'd8-buildassist', 'd8-autosort', 'd8-doors' }) do
        local function read(path) local f = io.open(path) if not f then return '' end local t = f:read('*a') f:close() return t end
        local lua, js = read(dir .. '/../' .. r .. '/client/main.lua'), read(dir .. '/../' .. r .. '/html/app.js')
        if not (lua:find("exports('SetSpotlight'", 1, true) and lua:find("name == spotlightBy", 1, true)
            and js:find("type === 'spotlight'", 1, true) and js:find('function spotlight(el, opts, place)', 1, true)) then
            ok = false
            print('  ' .. r .. ': SetSpotlight missing in Lua or in the page')
        end
    end
    check(ok, 'film: eight screens take SetSpotlight, and give it up when its owner stops')
end

-- 24. the opening: the first stop tells what Day8 does for a plain game and for a modded one, in beats
do
    local env = setmetatable({ Config = {} }, { __index = _G })
    run(dir .. '/config.default.lua', env)
    local first = env.Config.Stops[1]
    local kinds = {}
    for _, b in ipairs(first.beats or {}) do kinds[#kinds + 1] = b.kicker end
    check(kinds[1] == 'Plain game' and kinds[2] == 'Modded game', 'opening: plain game first, then modded, before any feature')
    local total = env.Config.ChapterSeconds + env.Config.FadeSeconds
    for _, b in ipairs(first.beats) do total = total + (b.seconds or env.Config.BeatSeconds) end
    local cam = SCENES[first.scene].camera
    total = total + (cam and cam.duration or 0)
    check(total >= 16 and total <= 24, ('opening: about 20 seconds (%.1f)'):format(total))
    check(env.Config.StyleChapter and env.Config.StyleChapter.Enabled == false, 'styles: the chapter is off by default')

    local G = newClient()
    local d = filmWelcome({ { scene = 'd8-world-town', title = 'A Day8 server', beats = {
        { kicker = 'Plain game', text = 'a', seconds = 4, camera = { pos = { 1, 2, 3 }, lookAt = { 0, 0, 0 } } },
        { kicker = 'Modded game', text = 'b', seconds = 4 } } } })
    G.net['d8-tour:welcome'](d)
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(30000)
    local beats = G.page('beat')
    check(#beats == 2 and beats[1].kicker == 'Plain game' and beats[2].kicker == 'Modded game', 'opening client: the beats in order')
    check(#G.page('view') == 0, 'opening client: the beats are the views (the scene\'s shots are not shown again)')
end

-- 25. the style chapter: on, it adds one stop per started style with a chapter card, the demo steps run and end
do
    local W = newWorld({ started = { ['d8-ui-test'] = true }, config = { StyleChapter = { Enabled = true, Scene = 'd8-world-town',
        Stops = { { resource = 'd8-ui-test', title = 'Test style' }, { resource = 'd8-ui-absent', title = 'Absent' } } } } })
    W.join(1)
    local list = W.last('d8-tour:welcome', 1).args[1].stops
    local found, absent = nil, false
    for _, st in ipairs(list) do
        if st.demo == 'd8-ui-test' then found = st end
        if st.demo == 'd8-ui-absent' then absent = true end
    end
    check(found and found.chapter == 'Menus in your style' and found.spotlight.resource == 'd8-ui-test' and not absent,
        'styles: a started style is a stop with the chapter card; one that is not started is left out')
    local W2 = newWorld()
    W2.join(1)
    local none = true
    for _, st in ipairs(W2.last('d8-tour:welcome', 1).args[1].stops) do if st.demo then none = false end end
    check(none, 'styles: off, no style stops')

    local G = newClient()
    G.demoSteps = 3
    G.net['d8-tour:welcome'](filmWelcome({ { scene = 'd8-world-town', title = 'Test style', demo = 'd8-ui-test', noShots = true,
        spotlight = { resource = 'd8-ui-test' } }, { scene = 'd8-tv', title = 'TV' } }))
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(40000)
    local steps, ended = {}, false
    for _, c in ipairs(G.exportCalls) do
        if c.res == 'd8-ui-test' and c.fn == 'ShowcaseDemo' then
            if c.args[1] == nil then ended = true else steps[#steps + 1] = c.args[1] end
        end
    end
    check(#steps == 3 and steps[3] == 3, 'styles client: every demo step of the style (' .. #steps .. ')')
    check(ended, 'styles client: the demo ends when the stop does')
end

-- 26. SetSpotlight in the eight screens: it moves the page, and gives it back by itself when its owner stops
--     (a tour that stops or restarts), not when another resource stops
do
    local ok = true
    for _, r in ipairs({ 'd8-minimap', 'd8-radar', 'd8-weight', 'd8-crops', 'd8-map', 'd8-buildassist', 'd8-autosort', 'd8-doors' }) do
        local f = io.open(dir .. '/../' .. r .. '/client/main.lua')
        local text = f:read('*a')
        f:close()
        local block = text:sub((text:find('-- For films and showcases', 1, true)) or #text + 1)
        local sent, ex, stopH = {}, {}, nil
        local env = setmetatable({
            SendNUIMessage = function(m) sent[#sent + 1] = m end,
            exports = function(name, fn) ex[name] = fn end,
            AddEventHandler = function(name, fn) if name == 'onClientResourceStop' then stopH = fn end end,
        }, { __index = _G })
        local chunk = loadstring(block)
        if not chunk or not ex then ok = false else
            setfenv(chunk, env)
            chunk()
            ex.SetSpotlight({ place = 'center', scale = 2, by = 'd8-tour' })
            local on = sent[#sent]
            stopH('d8-weather')
            local still = #sent == 1
            stopH('d8-tour')
            local off = sent[#sent]
            if not (on and on.type == 'spotlight' and on.opts.scale == 2 and still and off.opts == false) then
                ok = false
                print('  ' .. r .. ': SetSpotlight does not undo itself when its owner stops')
            end
        end
    end
    check(ok, 'film: every screen gives the spotlight back by itself when the tour stops or restarts')
end

-- 27. the cold open: before stop 1 a crane over the waiting spot with the title; the stop comes after it
do
    local G = newClient()
    local d = filmWelcome({ { scene = 'd8-world-town', title = 'A Day8 server' } })
    d.options.coldOpen = { enabled = true, seconds = 6, title = 'DAY8', camera = { from = { pos = { 0, 12, 0 } }, pos = { -22, -70, -28 } } }
    G.net['d8-tour:welcome'](d)
    local cams = #G.cams
    G.click('start')
    local co = G.page('coldOpen')[1]
    check(co and co.title == 'DAY8' and co.seconds == 6, 'cold open: the title card')
    local cam = G.cams[#G.cams]
    check(#G.cams == cams + 1 and cam.from and cam.from.pos.y == 252 and cam.pos.y == 170, 'cold open: a crane down from above the waiting spot')
    G.step(5000)
    check(#G.plays() == 0, 'cold open: the first stop waits for it')
    G.step(2000)
    check(G.plays()[1] == 1, 'cold open: then stop 1')
    local G2 = newClient()
    G2.net['d8-tour:welcome'](d)
    G2.click('start')
    G2.click('pick', { i = 1 })
    G2.step(8000)
    check(#G2.plays() == 1, 'cold open: a pick cuts it short, stop 1 is asked once')
end

-- 28. light per shot: the vignette look and the key lamp above the camera, both gone when the stop ends; none on a full page
do
    local G = newClient()
    local d = filmWelcome({ { scene = 'd8-world-town', title = 'A Day8 server' },
        { scene = 'd8-map', title = 'Map', spotlight = { resource = 'd8-map', place = 'frame' } } })
    d.options.shotLook = { vignette = { intensity = 0.42 } }
    d.options.keyLight = { enabled = true, color = '#ffd7a8', brightness = 1.6, above = 1.2 }
    G.net['d8-tour:welcome'](d)
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(500)
    local look = G.looks[#G.looks]
    check(look and look.id == 'd8-tour-shot' and look.vignette.intensity == 0.42 and look.priority == 10, 'light: the shot look over the tour look')
    local key = G.lights[#G.lights]
    local cam = G.cams[#G.cams]
    check(key and key.id == 'd8-tour-key' and math.abs(key.o.pos.y - (cam.pos.y + 1.2)) < 1e-6 and key.o.brightness == 1.6,
        'light: a warm key lamp just above the camera')
    G.step(20000)   -- on to the map
    local cleared = false
    for _, id in ipairs(G.lookClears) do if id == 'd8-tour-shot' then cleared = true end end
    local off = false
    for _, id in ipairs(G.lightsOff) do if id == 'd8-tour-key' then off = true end end
    check(cleared and off, 'light: both go when the stop ends')
    G.net['d8-tour:ready'](2, { ox = 1050, oy = 60, oz = 692 })
    local n = #G.lights
    G.step(3000)
    check(#G.lights == n, 'light: no key lamp on a full-screen page')
end

-- 29. the outro: a crane up and back over the last stop with a warmer look
do
    local G = newClient()
    local d = filmWelcome({ { scene = 'd8-world-town', title = 'A Day8 server' } })
    d.options.outroCrane = { rise = 34, back = 26, yaw = 225, seconds = 12 }
    d.options.outroLook = { colorGrading = { temperature = 14 } }
    G.net['d8-tour:welcome'](d)
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    G.step(60000)
    local cam = G.cams[#G.cams]
    check(#G.page('outro') == 1 and cam.pos.y == 94 and cam.duration == 12 and cam.lookAt.y == 62, 'outro: the crane rises over the last stop')
    local look = G.looks[#G.looks]
    check(look and look.colorGrading and look.colorGrading.temperature == 14, 'outro: the warmer look')
end

-- 30. a camera move costs no frames: while the camera flies and a view rests, the tour wakes at most 10 times a second
do
    local G = newClient()
    G.net['d8-tour:welcome'](filmWelcome({ { scene = 'd8-world-town', title = 'A Day8 server' } }))
    G.click('start')
    G.step(1000)
    G.net['d8-tour:ready'](1, { ox = 1050, oy = 60, oz = 692 })
    local before, t0 = G.resumes, G.now
    G.step(8000)   -- the scene's 5 s camera move and the first view
    local perSecond = (G.resumes - before) / ((G.now - t0) / 1000)
    check(perSecond <= 10.5, ('frames: %.1f wakes a second during a camera move (no per-frame Lua)'):format(perSecond))
end

-- 31. the style chapter skips itself while no style resource runs, even when it is on
do
    local W = newWorld({ config = { StyleChapter = { Enabled = true, Stops = { { resource = 'd8-ui-absent', title = 'Absent' } } } } })
    W.join(1)
    local chapters, demos = 0, 0
    for _, st in ipairs(W.last('d8-tour:welcome', 1).args[1].stops) do
        if st.chapter == 'Menus in your style' then chapters = chapters + 1 end
        if st.demo then demos = demos + 1 end
    end
    check(chapters == 0 and demos == 0, 'styles: on, but no style resource runs: no card and no stop')
    local env = setmetatable({ Config = {} }, { __index = _G })
    run(dir .. '/config.default.lua', env)
    check(env.Config.Sound and env.Config.Sound.enabled == false, 'sound: off by default')
end

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
