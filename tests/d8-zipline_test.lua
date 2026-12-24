-- d8-zipline: the shape of the cable, the ride, what the server accepts, and two games on one server with a line in between.
-- Run from the repository root: luajit tests/d8-zipline_test.lua
local failed, passed = 0, 0
local function check(ok, what) if ok then passed = passed + 1 else failed = failed + 1 print('FAIL ' .. what) end end
local R = 'resources/d8-zipline/'
local function load(env, files)
    env._G = env
    for _, f in ipairs(files) do local chunk = assert(loadfile(R .. f)) setfenv(chunk, env) chunk() end
    return env
end
local V = {} V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
local function vec(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
local S = load(setmetatable({}, { __index = _G }), { 'config.default.lua', 'shared/cable.lua', 'shared/ride.lua' })
local Cable, Ride, C = S.Cable, S.Ride, S.Config

-- ---- the shape ------------------------------------------------------------------------------------------------------------
do
    local worstLen, worstAt, worstNear, seam = 0, 0, 0, 0
    math.randomseed(4)
    for _ = 1, 60 do
        local a = { x = math.random(-50, 50), y = math.random(20, 60), z = math.random(-50, 50) }
        local b = { x = a.x + math.random(5, 60), y = a.y + math.random(-20, 20), z = a.z + math.random(-60, 60) }
        local c = Cable.New(a, b, math.random() < 0.2 and 0 or math.random() * 3)
        local n, sum, px, py, pz = 4000, 0, a.x, a.y, a.z
        for i = 1, n do
            local t = i / n
            local x, y, z = a.x + c.dx * t, a.y + c.dy * t - 4 * c.sag * t * (1 - t), a.z + c.dz * t
            sum = sum + math.sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2) px, py, pz = x, y, z
        end
        worstLen = math.max(worstLen, math.abs(sum - c.len))
        local x0, y0, z0 = Cable.At(c, 0) local x1, y1, z1 = Cable.At(c, c.len)
        worstAt = math.max(worstAt, math.abs(x0 - a.x) + math.abs(y0 - a.y) + math.abs(z0 - a.z), math.abs(x1 - b.x) + math.abs(y1 - b.y) + math.abs(z1 - b.z))
        -- a step of 5 cm along the cable is 5 cm in the world, everywhere
        local lx, ly, lz = Cable.At(c, 0)
        for s = 0.05, c.len, 0.05 do
            local x, y, z = Cable.At(c, s)
            seam = math.max(seam, math.abs(math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2 + (z - lz) ^ 2) - 0.05)) lx, ly, lz = x, y, z
        end
        local s = math.random() * c.len local x, y, z = Cable.At(c, s)
        local q, d = Cable.Nearest(c, x, y, z) worstNear = math.max(worstNear, math.abs(q - s), d)
    end
    check(worstLen < 1e-3, 'the length is the length (' .. worstLen .. ')') check(worstAt < 1e-6, 'it begins and ends at the anchors')
    check(seam < 1e-5, 'no seams along the cable (' .. seam .. ')') check(worstNear < 1e-3, 'the nearest place is found (' .. worstNear .. ')')
    check(Cable.New({ x = 0, y = 0, z = 0 }, { x = 0.1, y = 9, z = 0 }, 1) == nil, 'straight up is no cable')
end

-- ---- the ride ---------------------------------------------------------------------------------------------------------------
local function slope(drop, len, sag) return Cable.New({ x = 0, y = 50, z = 0 }, { x = 0, y = 50 - drop, z = len }, sag or 1) end
do
    -- the same ride at every frame rate
    local c, at = slope(12, 70), {}
    for i, fps in ipairs({ 24, 30, 60, 144, 240, 'mixed' }) do
        local r, t, k = { s = 1, v = 0, mode = 0, mass = 90 }, 0, 0
        local lo, hi = Ride.Limits(c, 1, C)
        while t < 5 - 1e-9 do
            k = k + 1
            local dt = fps == 'mixed' and ({ 0.004, 0.03, 0.011, 0.1, 0.007 })[k % 5 + 1] or 1 / fps
            dt = math.min(dt, 5 - t) t = t + dt
            at[i] = Ride.Go(c, r, dt, C, lo, hi)
        end
    end
    local spread = math.max(unpack(at)) - math.min(unpack(at))
    check(spread < 0.02 and at[1] > 20, ('24 to 240 frames a second: the same place after 5 s (%.4f m apart, at %.1f m)'):format(spread, at[1]))

    -- every way of riding: no step, no overspeed, and a soft end
    local function trip(c, r, sec, mode, fps)
        local lo, hi = Ride.Limits(c, r.s, C) local jerk, top, last = 0, 0, nil
        local was = r.s
        for i = 1, sec * fps do
            r.mode = type(mode) == 'function' and mode(i / fps) or mode or 0
            local s, v = Ride.Go(c, r, 1 / fps, C, lo, hi)
            local shown = (s - was) * fps was = s
            if last then jerk = math.max(jerk, math.abs(shown - last)) end last = shown top = math.max(top, math.abs(shown))
        end
        return jerk, top
    end
    local r = { s = 1, v = 0, mode = 0, mass = 90 }
    local jerk, top = trip(c, r, 20, 0, 100)
    check(jerk < 0.15 and top > 8 and top <= C.Ride.MaxSpeed, ('gravity alone: at most %.3f m/s between two frames, top %.1f m/s'):format(jerk, top))
    check(r.v == 0 and math.abs(r.s - (c.len - C.Ride.EndGap)) < 0.05, 'and it ends before the anchor, standing still')
    local steep, light, heavy = slope(50, 60, 1.5), { s = 1, v = 0, mass = 80 }, { s = 1, v = 0, mass = 130 }
    local j2, t2 = trip(steep, light, 3, 0, 60)
    check(t2 <= C.Ride.MaxSpeed + 0.1 and j2 < 0.3, 'very steep: the trolley holds back at the top speed (' .. t2 .. ')')
    light, heavy = { s = 1, v = 0, mass = 80 }, { s = 1, v = 0, mass = 160 } trip(c, light, 4, 0, 60) trip(c, heavy, 4, 0, 60)
    check(heavy.s > light.s + 0.2, 'a full backpack goes faster')
    local flat = { s = 20, v = 0, mass = 90 } trip(slope(0.3, 70, 0), flat, 5, 0, 60) check(flat.s == 20, 'nearly flat: nobody starts to slide')
    local b = { s = 1, v = 0, mass = 90 } trip(c, b, 5, 0, 60) local v = b.v trip(c, b, 3, Ride.BRAKE, 60) check(v > 5 and b.v == 0, 'the brake stops') local s = b.s trip(c, b, 3, Ride.BRAKE, 60) check(b.s == s, 'and holds')
    trip(slope(50, 60), { s = 30, v = 0, mass = 90 }, 1, Ride.BRAKE, 60)
    local h = { s = 30, v = 0, mass = 90 } trip(slope(48, 60), h, 3, Ride.BRAKE, 60) check(math.abs(h.s - 30) < 0.01, 'also on the steepest cable')
    local u = { s = 40, v = 0, mass = 90 } trip(c, u, 4, Ride.PULL_A, 60) check(math.abs(u.v + C.Hand.Speed) < 0.01 and u.s < 37.5, 'uphill by hand, slowly')
    local w = { s = 60, v = 0, mass = 90 } trip(c, w, 30, Ride.WINCH_A, 60) check(w.v == 0 and w.s < 1.05, 'the winch draws up to the top')
    -- a wall and another rider
    c.stops = { 30 } local lo, hi = Ride.Limits(c, 5, C, { 20, 2 }) check(hi == 20 - C.Ride.RiderGap and lo == 2 + C.Ride.RiderGap, 'riders keep their distance')
    lo, hi = Ride.Limits(c, 5, C) check(hi == 30 - C.Ride.StopGap, 'something built in the way stops the ride before it') c.stops = nil
end

-- ---- what the server accepts ---------------------------------------------------------------------------------------------------
do
    local c = slope(15, 80)
    local function try(s, v, mode, dt, winch, from) local was = from or { s = 10, v = 5, room = 0 } return Ride.Accept(c, was, s, v, mode or 0, dt or 0.25, C, winch) end
    check(try(11.3, 5.4), 'a normal step') check(not try(40, 5), 'thirty metres in a quarter of a second') check(not try(11, 19), 'a speed that gravity does not give')
    for _, bad in ipairs({ 0 / 0, 1 / 0, -1 / 0, 'x', {}, true }) do
        check(not try(bad, 1) and not try(11, bad) and not try(11, 1, bad), 'nonsense: ' .. tostring(bad))
    end
    check(not try(nil, nil) and not try(-1, 0) and not try(c.len + 1, 0) and not try(11, 1, 7) and not try(11, 1, 1.5), 'off the cable, no such mode')
    check(not try(9.5, -4, Ride.WINCH_A) and try(9.5, -2, Ride.WINCH_A, 0.25, -1), 'a winch only where there is one') check(not try(9, -4.4, Ride.PULL_A, 0.25, nil, { s = 10, v = 0, room = 0 }), 'by hand nobody goes as fast as a winch')
    -- uphill for free, a little each time
    local was, climbed = { s = 60, v = 0, room = 0 }, 0
    for _ = 1, 100 do if Ride.Accept(c, was, was.s - 1.2, -4, 0, 0.25, C) then climbed = climbed + 1 end end
    check(climbed < 6, 'gliding uphill is refused (' .. climbed .. ')')
    -- honest rides over bad lines are never refused
    local refused = 0
    for seed = 1, 300 do
        math.randomseed(seed)
        local r, was = { s = 1 + math.random() * 50, v = 0, mode = 0, mass = 80 + math.random(0, 40) }, nil
        was = { s = r.s, v = 0, room = 0 }
        local lo, hi = Ride.Limits(c, r.s, C) local ping, arrive, lastArrive, t = math.random(5, 150) / 1000, {}, 0, 0
        for i = 1, 20 * 60 do
            t = i / 60
            if i % 60 == 0 then r.mode = ({ 0, 0, 0, 1, 2, 3, 4 })[math.random(7)] end
            Ride.Go(c, r, 1 / 60, C, lo, hi)
            if i % 15 == 0 then
                -- what is lost comes later, and holds up what comes after it
                local at = math.max(lastArrive, t + ping + math.random() * 0.05 + (math.random() < 0.1 and 2 * ping + 0.2 or 0)) lastArrive = at
                arrive[#arrive + 1] = { at, r.s, r.v, r.mode }
            end
        end
        local last = 0
        for _, m in ipairs(arrive) do if not Ride.Accept(c, was, m[2], m[3], m[4], m[1] - last, C, -1) then refused = refused + 1 break end last = m[1] end
    end
    check(refused == 0, 'honest rides on 10 to 300 ms with a tenth lost: ' .. refused .. ' of 300 refused')
end

-- ---- a server and two games -----------------------------------------------------------------------------------------------------
local function world(opt)
    opt = opt or {}
    local now, line, blocks, kvp, players = 0, {}, opt.blocks or {}, opt.kvp or {}, {}
    local w = { notes = {}, events = {}, items = {}, games = {}, blocks = blocks, kvp = kvp, players = players, given = {} }
    local function key(x, y, z) return x .. ',' .. y .. ',' .. z end
    local function copy(v) if type(v) ~= 'table' then return v end local t = {} for k, x in pairs(v) do t[k] = copy(x) end return t end
    local function pack(...) return { n = select('#', ...), ... } end
    local lastAt = {}
    local function send(to, fn)
        local way = opt.way or 0
        local at = math.max(lastAt[to] or 0, now + way + (way > 0 and math.random() * 40 or 0) + (opt.lost and math.random() < opt.lost and 2 * way + 200 or 0))
        lastAt[to] = at line[#line + 1] = { at = at, n = #line, fn = fn }
    end
    local function runtime()
        local e = setmetatable({ Config = nil }, { __index = _G })
        local g = { env = e, net = {}, handlers = {}, threads = {}, commands = {}, exports = {} }
        e.vector3 = vec e.GetGameTimer = function() return math.floor(now) end
        e.CreateThread = function(f) g.threads[#g.threads + 1] = { co = coroutine.create(f), at = 0 } end
        e.Wait = function(ms) coroutine.yield(ms or 0) end
        e.RegisterNetEvent = function(n, f) if f then g.net[n] = f end end
        e.AddEventHandler = function(n, f) g.handlers[n] = g.handlers[n] or {} table.insert(g.handlers[n], f) end
        e.TriggerEvent = function(n, ...) w.events[#w.events + 1] = { n, ... } for _, f in ipairs(g.handlers[n] or {}) do f(...) end end
        e.RegisterCommand = function(n, f) g.commands[n] = f end
        e.exports = function(n, f) g.exports[n] = f end
        e.GetCurrentResourceName = function() return 'd8-zipline' end
        e.print = function() end
        function g.step()
            for i = #g.threads, 1, -1 do
                local t = g.threads[i]
                if now >= t.at then
                    local ok, ms = coroutine.resume(t.co) if not ok then error(debug.traceback(t.co, ms), 0) end
                    if coroutine.status(t.co) == 'dead' then table.remove(g.threads, i) else t.at = now + ms end
                end
            end
        end
        return g
    end
    -- the server
    local s = runtime() local e = s.env w.server = s
    e.GetBlock = function(x, y, z) if opt.unloaded and opt.unloaded(x, y, z) then return nil end local b = blocks[key(x, y, z)] return { name = type(b) == 'table' and b.name or b or 'air', powered = type(b) == 'table' and b.powered } end
    e.GetBlockTypeInfo = function(n) return opt.old and { name = n } or { name = n, stopsPlayers = n ~= 'tallGrass' } end
    e.CanPlayerBuildAt = function(src, x, y, z) return not (opt.claim and opt.claim(src, x, y, z)) end
    e.GetPlayers = function() local l = {} for src in pairs(players) do l[#l + 1] = src end return l end
    e.GetPlayer = function(src) local p = players[src] return p and { source = src, entityId = 170 + src, name = 'p' .. src, steamId = 'Steam_' .. src, position = { x = p.x, y = p.y, z = p.z } } end
    e.IsPlayerAdmin = function(src) return opt.admin == src end e.IsPlayerAceAllowed = function() return false end e.IsPlayerDowned = function() return false end e.GetPlayerVehicle = function() return nil end
    e.Notify = function(src, text, o) w.notes[#w.notes + 1] = text end
    e.TakeItem = function(src, n, c, cb) if (w.items[n] or 0) >= c then w.items[n] = w.items[n] - c cb(true, c) else cb(false, 'not enough') end end
    e.GiveItem = function(src, n, c) w.given[n] = (w.given[n] or 0) + c return true end
    e.SetResourceKvp = function(k, v) kvp[k] = copy(v) end e.GetResourceKvp = function(k) return copy(kvp[k]) end e.DeleteResourceKvp = function(k) kvp[k] = nil end
    e.GetResourceKvpKeys = function(p) local l = {} for k in pairs(kvp) do if k:sub(1, #p) == p then l[#l + 1] = k end end return l end
    e.TriggerClientEvent = function(n, to, ...)
        local a = copy(pack(...))
        for src, g in pairs(w.games) do if to == -1 or to == src then send('c' .. src, function() if g.net[n] then g.net[n](unpack(a, 1, a.n)) end end) end end
    end
    load(e, { 'config.default.lua', 'shared/cable.lua', 'shared/ride.lua' }) if opt.config then opt.config(e.Config) end load(e, { 'server/main.lua', 'server/rides.lua' })
    function w.fire(n, ...) for _, f in ipairs(s.handlers[n] or {}) do f(...) end end
    function w.say(src, n, ...) e.source = src s.net[n](...) end
    function w.block(x, y, z, name) blocks[key(x, y, z)] = name w.fire(name and 'blockPlaced' or 'blockDestroyed', 1, { x = x, y = y, z = z, name = name or 'x' }) end
    -- a game
    function w.join(src, x, y, z)
        players[src] = { x = x, y = y, z = z }
        local g = runtime() local c = g.env w.games[src] = g
        g.objects, g.seat, g.seated, g.sounds, g.did, g.prompt, g.notes = {}, nil, {}, {}, {}, nil, {} local n = 0
        local me = players[src]
        c.PlayerPedId = function() return 170 + src end c.GetEntityCoords = function() return vec(me.x, me.y, me.z) end c.GetPlayerVehicle = function() return nil end
        c.GetPlayerStats = function() return { stamina = g.stamina or 100, bagUsedSlots = 10 } end c.GetCameraView = function() return 'first' end
        c.CreateObject = function(m, p) n = n - 1 g.objects[n] = vec(p.x, p.y, p.z) return n end c.DeleteObject = function(h) g.objects[h] = nil end
        c.SetObjectPosition = function(h, p) local o = assert(g.objects[h]) assert(p.x == p.x and p.y == p.y and p.z == p.z) o.x, o.y, o.z = p.x, p.y, p.z return true end
        c.AttachPlayerToObject = function(h, child, o) g.seat = assert(g.objects[h]) and h return true end
        c.DetachPlayer = function(o) g.seat = nil g.out = o or {} end
        if not opt.old then
            c.SeatPlayerOnObject = function(ent, h) g.seated[ent] = h return true end c.GetFrameTime = function() return g.dt end
            c.AddLightFigure = function(id, o) g.did[id] = o end c.RemoveLights = function(id) g.did[id] = nil end
        end
        c.PlayAnimation = function(_, a) g.anim = a end c.StopAnimation = function() g.anim = nil end
        c.SetStatModifier = function(_, st, m, sec, add) g.cost = add end c.ClearStatModifier = function() g.cost = nil end
        c.CreateAudioStream = function(id, o) assert(io.open(R .. o.url)):close() g.sounds[id] = o.volume return true end c.SetAudioStreamVolume = function(id, v) assert(g.sounds[id]) g.sounds[id] = v end c.DestroyAudioStream = function(id) g.sounds[id] = nil end
        c.AddInteraction = function(id, o) g.prompt = o.text end c.RemoveInteraction = function() g.prompt = nil end
        c.Notify = function(t) g.notes[#g.notes + 1] = t end c.RegisterKeyMapping = function() return true end
        c.TriggerServerEvent = function(name, ...) local a = copy(pack(...)) send('s' .. src, function() if players[src] then e.source = src s.net[name](unpack(a, 1, a.n)) end end) end
        load(c, { 'config.default.lua', 'shared/cable.lua', 'shared/ride.lua' }) if opt.config then opt.config(c.Config) end load(c, { 'client/look.lua', 'client/others.lua', 'client/main.lua' })
        function g.use() for _, f in ipairs(g.handlers.interactionPressed) do f('zipline') end end
        function g.key(k) g.commands[k]() end
        return g
    end
    function w.run(ms, each)
        local stop = now + ms
        while now < stop - 1e-6 do
            local dt = opt.frame and opt.frame() or 1000 / 60 now = now + dt
            table.sort(line, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
            local due, rest = {}, {} for _, m in ipairs(line) do if m.at <= now then due[#due + 1] = m else rest[#rest + 1] = m end end
            for i, m in ipairs(rest) do m.n = i end line = rest
            for _, m in ipairs(due) do m.fn() end
            s.step()
            for src, g in pairs(w.games) do g.dt = dt / 1000 g.step() if g.seat then local o, p = g.objects[g.seat], players[src] p.x, p.y, p.z = o.x, o.y, o.z end end
            if each then each(dt / 1000) end
        end
    end
    return w
end

-- two towers of a floor, the anchors on a post above them; b is lower
local function towers(drop, len, extra)
    local b = {}
    for x = -1, 1 do for z = -3, 3 do b[x .. ',59,' .. z] = 'wood' b[x .. ',' .. (59 - drop) .. ',' .. (len + z)] = 'wood' end end
    b['0,62,-1'] = 'd8ziplineAnchor' b['0,' .. (62 - drop) .. ',' .. (len + 1)] = 'd8ziplineAnchor'
    for k, v in pairs(extra or {}) do b[k] = v end
    return b, { 0, 62, -1 }, { 0, 62 - drop, len + 1 }
end
local function built(opt, drop, len, extra)
    local a, b opt = opt or {} opt.blocks, a, b = towers(drop or 10, len or 50, extra)
    local w = world(opt) w.items.resourceForgedIron = 100
    local g = w.join(1, 0.5, 60, 0.5) w.run(300)
    w.say(1, 'd8-zipline:use', unpack(a)) w.run(500 + (opt.way or 0) * 4) w.players[1].z, w.players[1].y = (len or 50) - 0.5, 60 - (drop or 10) w.say(1, 'd8-zipline:use', unpack(b))
    w.players[1].z, w.players[1].y = 0.5, 60 w.run(1500 + (opt.way or 0) * 4)
    return w, g, w.server.env.Zip.cables[1]
end

do -- building
    local w, g, c = built()
    check(c ~= nil, 'two anchors, a cable: ' .. tostring(w.notes[#w.notes])) check(w.items.resourceForgedIron == 100 - math.ceil(c.len * 0.2 - 1e-6), 'and it cost iron by the metre')
    check(g.did.cable1 ~= nil and g.prompt == C.Text.PromptRide, 'the game shows the cable and the prompt') check(c.floorA == 60 and c.floorB == 50, 'the floors at both ends are known')
    local again = world({ blocks = w.blocks, kvp = w.kvp }) check(again.server.env.Zip.cables[1] and math.abs(again.server.env.Zip.cables[1].len - c.len) < 1e-9, 'it is there again after a restart')
    local function no(what, opt, drop, len, extra) local w, _, c = built(opt, drop, len, extra) check(c == nil, what .. ': ' .. tostring(w.notes[#w.notes])) return w end
    no('a wall in the way', nil, 10, 50, { ['0,54,25'] = 'concrete' }) no('too long', nil, 10, 130) no('too steep', nil, 48, 40)
    no('somebody else\'s land', { claim = function(_, _, _, z) return z > 30 end }) no('not loaded', { unloaded = function(_, _, z) return z > 20 and z < 30 end })
    no('an anchor on the floor', nil, 10, 50, { ['0,61,0'] = 'wood', ['0,61,1'] = 'wood' })
    local _, _, c2 = built(nil, 10, 50, { ['0,54,25'] = 'tallGrass' }) check(c2 ~= nil, 'grass is no wall') local _, _, c3 = built({ old = true }, 10, 50, { ['0,54,25'] = 'tallGrass' }) check(c3 ~= nil, 'also on an older Day8Core')
    local poor = world({ blocks = (towers(10, 50)) }) poor.join(1, 0.5, 60, 0.5) poor.say(1, 'd8-zipline:use', 0, 62, -1) poor.players[1].z, poor.players[1].y = 49.5, 50 poor.say(1, 'd8-zipline:use', 0, 52, 51)
    check(next(poor.server.env.Zip.cables) == nil, 'without the iron: nothing') poor.say(1, 'd8-zipline:use', 0 / 0, 'x', {}) poor.say(1, 'd8-zipline:use', 5, 5, 5) check(next(poor.server.env.Zip.cables) == nil, 'nonsense from a game: nothing')
    poor.players[1].z = -40 local n = #poor.notes poor.say(1, 'd8-zipline:use', 0, 62, -1) check(poor.notes[n + 1] == C.Text.TooFar, 'from far away: nothing')
    -- in the way later, and gone again
    w.block(0, 54, 25, 'concrete') w.run(200) check(next(c.stops) ~= nil and g.env.Zip.cables[1].stops[1] ~= nil, 'a wall built in the way is known in the game') w.block(5, 54, 25, 'concrete') w.block(0, 54, 25, nil) w.run(200) check(next(c.stops) == nil, 'and forgotten when it goes')
    w.server.commands.zipline(1, { 'remove' }) w.run(200) check(next(w.server.env.Zip.cables) == nil and w.given.resourceForgedIron == 5 and g.did.cable1 == nil, 'taking it down gives half back')
end

-- one ride: how smooth it is for the rider and for who watches
local function ride(opt, drop, len)
    math.randomseed(7)
    local w, a = built(opt, drop, len)
    local b = w.join(2, 3, 60, 0.5) w.run(1000 + (opt and opt.way or 0) * 4)
    a.use() local first = a.seat ~= nil
    local m = { own = 0, other = 0, back = 0, w = w, a = a, b = b, first = first, start = 0 }
    local last, lastV, oLast, oV, joined, t = nil, nil, nil, nil, 0, 0
    local o = a.objects[a.seat] m.start = math.abs(o.x - 0.5) + math.abs(o.y - 60) + math.abs(o.z - 0.5)
    w.run(20000, function(dt)
        t = t + dt
        -- the brake now and then: that is what a watcher cannot foresee
        local brake = (t > 3 and t < 3.6) or (t > 5 and t < 5.4)
        if a.seat and brake ~= m.brake then m.brake = brake a.key(brake and '+d8zip_brake' or '-d8zip_brake') end
        if a.seat then
            local p = a.objects[a.seat]
            if last and t > 0.35 then local v = (p.z - last) / dt if lastV then m.own = math.max(m.own, math.abs(v - lastV) - 10 * dt) end lastV = v end last = p.z
        end
        local h = b.seated[171]
        if h and b.objects[h] then
            local p = b.objects[h]
            if oLast then local v = (p.z - oLast) / dt if oV then m.other = math.max(m.other, math.abs(v - oV) - 10 * dt) m.back = math.min(m.back, v) end oV = v end oLast = p.z m.seen = true
        end
    end)
    return m
end
for _, line in ipairs({ { 0 }, { 75 }, { 150, 0.1 } }) do
    local m = ride({ way = line[1], lost = line[2] })
    local name = ('%d ms%s'):format(line[1] * 2, line[2] and ', a tenth lost' or '')
    check(m.first and m.start < 0.01, name .. ': hangs in the same frame, from where they stood')
    check(m.own < 0.02, ('%s: no tremble for the rider (%.3f m/s)'):format(name, m.own))
    check(m.seen and m.other < 0.35 and m.back > -0.05, ('%s: smooth for who watches (%.3f m/s, back %.2f)'):format(name, m.other, m.back))
    local p = m.w.players[1] check(m.a.seat == nil and p.y >= 50 and p.y < 50.5 and p.z > 48.5, name .. ': off by itself on the floor at the end') check(m.a.anim == nil and next(m.b.env.Others.list) == nil and next(m.w.server.env.Zip.rides) == nil, name .. ': and over for everybody')
    print(('%-22s steps in the speed from one frame to the next, above 10 m/s2: rider %.3f m/s, who watches %.3f m/s'):format(name, m.own, m.other))
end
do -- a restless frame rate, and an older Day8Core with whole milliseconds
    local k = 0
    local m = ride({ way = 40, frame = function() k = k + 1 return ({ 6.94, 6.9, 7.1, 25, 6.94, 12 })[k % 6 + 1] end }) check(m.own < 0.05, 'a restless frame rate (' .. m.own .. ')')
    local old = ride({ old = true, frame = function() return 1000 / 144 end }) check(old.first and old.own < 0.5, 'older Day8Core at 144 frames: whole milliseconds are evened out (' .. old.own .. ')')
end

-- ---- how a ride ends, and packets nobody's game sends ------------------------------------------------------------------------------
local function riding(opt) local w, a = built(opt) local b = w.join(2, 3, 60, 0.5) w.run(1500) a.use() w.run(2500) assert(a.seat and w.server.env.Zip.rides[1], 'rides') return w, a, b end
do
    local w, a, b = riding() a.key('d8zip_letgo') w.run(100)
    check(a.seat == nil and a.out.velocity and a.out.velocity.z > 3 and w.server.env.Zip.rides[1] == nil and next(b.env.Others.list) == nil, 'let go: off, with the speed, for everybody')
    w, a = riding() w.fire('playerDamaged', { source = 1 }, { amount = 20, type = 'cold' }) w.run(100) check(a.seat ~= nil, 'cold does not open a hand') w.fire('playerDamaged', { source = 1 }, { amount = 20, attacker = 5 }) w.run(100) check(a.seat == nil and a.notes[#a.notes] == C.Text.Hit, 'a hit does')
    w, a = riding() w.fire('playerDied', { source = 1 }) w.run(100) check(a.seat == nil and next(w.server.env.Zip.rides) == nil, 'dead: over')
    w, a, b = riding() w.games[1], w.players[1] = nil, nil w.fire('playerDropped', { source = 1 }) w.run(100) check(next(b.env.Others.list) == nil and next(w.server.env.Zip.rides) == nil, 'left the game: over')
    w, a, b = riding() w.block(0, 52, 51, nil) w.run(200) check(a.seat == nil and next(b.env.Others.list) == nil and next(w.server.env.Zip.cables) == nil and w.kvp['c:1'] == nil, 'a broken anchor: the cable and the ride are gone') check(next(b.seated) == nil and b.did.cable1 == nil, 'and nothing is left in the picture')
    w, a = riding() w.games[1].threads = {} w.run(6000) check(next(w.server.env.Zip.rides) == nil, 'a game that says nothing any more: over')
    local function forged(what, ...) local w, a = riding() w.say(1, 'd8-zipline:move', ...) check(w.server.env.Zip.rides[1] == nil, 'forged: ' .. what) end
    forged('to the end at once', 49, 5, 0, 1) forged('far too fast', 12, 60, 0, 1) forged('no number', 0 / 0, 1, 0, 1) forged('a table', {}, 1, 0, 1) forged('a winch that is not there', 9, 0, 4, 1) forged('no time', 12, 3, 0, {})
    w = built() w.join(2, 40, 60, 30) w.say(2, 'd8-zipline:grab', 1, 25, 0, 0) check(next(w.server.env.Zip.rides) == nil, 'forged: hanging on from far away') w.run(400) w.say(2, 'd8-zipline:grab', {}, 'x', nil, nil) w.say(2, 'd8-zipline:move', 1, 1, 1, 1) w.say(2, 'd8-zipline:let') check(next(w.server.env.Zip.rides) == nil, 'forged: nonsense')
    w, a = riding() w.players[1].x = 60 a.seat = nil w.run(3000) check(w.server.env.Zip.rides[1] == nil, 'somebody whose body is elsewhere does not ride')
    w = riding() w.join(3, 0.5, 60, 0.5) w.server.env.Zip.rides[1].s = 2 w.say(3, 'd8-zipline:grab', 1, 2.2, 0, 0) check(w.server.env.Zip.rides[3] == nil, 'no two riders in one place')
    w, a = built({ claim = nil, config = function(c) c.Ride.BuilderOnly = true end }) b = w.join(2, 0.5, 60, 0.5) w.run(1500) b.use() w.run(300) check(b.seat == nil and b.out.back and b.notes[#b.notes] == C.Text.NotYours, 'refused: back where they stood')
end
do -- up again: by hand and with the winch
    local w, a = built() w.players[1].z, w.players[1].y = 49.5, 50 w.run(500) a.use() w.run(300) a.key('+d8zip_pull') w.run(4000)
    local r = w.server.env.Zip.rides[1] check(a.seat and r and r.s < 48 and r.s > 44 and a.cost == -C.Hand.Stamina, 'by hand uphill, and it costs stamina') a.stamina = 1 w.run(1000) check(a.cost == nil, 'tired: the arms stop') a.key('-d8zip_pull') w.run(100)
    w, a = built(nil, 10, 50, { ['0,62,-1'] = { name = 'd8ziplineWinch', powered = true } }) w.run(2500) w.players[1].z, w.players[1].y = 49.5, 50 w.run(500) a.use() w.run(300) a.key('+d8zip_pull') w.run(16000)
    check(a.seat == nil and w.players[1].y > 59.9 and w.players[1].y < 60.1 and w.players[1].z < 2 and a.cost == nil, 'the winch draws up to the top, without stamina')
    w.blocks['0,62,-1'].powered = false w.run(2500) check(w.server.env.Zip.cables[1].power == nil and a.env.Zip.cables[1].power == nil, 'without power it does nothing')
end
do -- two riders behind each other, and what a frame costs
    local w, a, b = riding() w.players[2].x, w.players[2].y, w.players[2].z = 0.5, 60, 0.5 a.key('+d8zip_brake') w.run(1500) b.use() local near = 1e9
    w.run(9000, function() local x, y = w.server.env.Zip.rides[1], w.server.env.Zip.rides[2] if x and y then near = math.min(near, math.abs(x.s - y.s)) end end)
    check(near > C.Ride.RiderGap - 0.6 and near < 4, 'the second waits behind the first (' .. near .. ' m)') check(b.seat ~= nil, 'and hangs there')
    collectgarbage() collectgarbage('stop') local env, before = a.env, collectgarbage('count')
    for _ = 1, 1000 do env.Others.Frame(0.016, 1) end
    local kb = collectgarbage('count') - before local t = os.clock() for _ = 1, 20000 do env.Others.Frame(0.016, 1) end t = os.clock() - t collectgarbage('restart')
    print(('one rider more in the picture: %.0f bytes and %.1f microseconds a frame'):format(kb * 1024 / 1000, t / 20000 * 1e6)) check(kb * 1024 / 1000 < 200, 'hardly any garbage a frame')
end

do -- the blocks and what they cost, and without a winch
    local function content(change)
        local e, blocks, recipes = setmetatable({}, { __index = _G }), {}, {}
        e.Block = function(n, d) blocks[n] = d end e.Recipe = function(n, d) recipes[n] = d end
        load(e, { 'config.default.lua' }) if change then change(e.Config) end load(e, { 'content/anchors.lua' })
        return blocks, recipes
    end
    local b, r = content()
    check(b.d8ziplineAnchor and b.d8ziplineWinch.properties.Class == 'Powered' and not b.d8ziplineAnchor.properties.Class, 'two blocks, the winch on electricity')
    check(r.d8ziplineAnchor.ingredients[1][1] == 'resourceForgedIron' and r.d8ziplineWinch.count == 1, 'and their recipes')
    for _, n in ipairs({ 'd8ziplineAnchor', 'd8ziplineWinch' }) do local f = io.open(R .. b[n].icon, 'rb') check(f and b[n].name ~= '' and b[n].description ~= '', n .. ': an icon, a name and a text') if f then f:close() end end
    b, r = content(function(c) c.Winch.Enabled = false c.Anchor.Craft = false end)
    check(b.d8ziplineAnchor and not b.d8ziplineWinch and next(r) == nil, 'without a winch and without recipes')
end

print(('d8-zipline_test: %d passed, %d failed'):format(passed, failed))
if failed > 0 then os.exit(1) end
