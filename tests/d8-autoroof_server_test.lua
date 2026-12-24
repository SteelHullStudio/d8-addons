-- d8-autoroof server with the real d8-buildassist server in one stand-in world: preview, cost, build a few per
-- tick, claims, nothing overwritten, stability, undo with the material back.
-- Run from the repository root: luajit tests/d8-autoroof_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local function world(o)
    o = o or {}
    local W = { blocks = {}, bag = { ['woodshapes:varianthelper'] = o.wood or 500 }, sent = {}, notes = {}, timers = {},
        now = 100000, res = {}, claims = o.claims or {}, aces = {}, fired = {}, natives = 0 }
    -- an 8x8 house of wall rings 3 high, ground at y 0
    for x = 0, 7 do for z = 0, 7 do
        if x == 0 or x == 7 or z == 0 or z == 7 then for y = 1, 3 do W.blocks[x .. ',' .. y .. ',' .. z] = 'woodShapes:cube' end end
    end end
    local function state(x, y, z)
        W.natives = W.natives + 1
        if y <= 0 then return { name = 'terrDirt', terrain = true } end
        local n = W.blocks[x .. ',' .. y .. ',' .. z]
        if not n then return { isAir = true, name = 'air' } end
        return { name = n, item = 'woodShapes:VariantHelper' }
    end
    local handlers = {}
    local function env(name)
        local e = setmetatable({}, { __index = _G })
        local R = { name = name, exports = {}, net = {}, env = e }
        W.res[name] = R
        e._G = e
        e.GetBlockState = state
        e.GetBlockTypeInfo = function(n) if n:find('^woodShapes:') then return { name = n, item = 'woodShapes:VariantHelper' } end end
        e.SetBlock = function(x, y, z, n) W.blocks[x .. ',' .. y .. ',' .. z] = n ~= 'air' and n or nil; return true end
        e.CanPlayerBuildAt = function(_, x, y, z) if W.claims[x .. ',' .. z] then return false, 'land claim of another player' end return true end
        e.RotateBlock = function() return true end
        e.GetPlayer = function(s) return { source = s, position = { x = 3.5, y = 1, z = -2 } } end
        e.GetInventory = function(_, cb) local l = {} for n, c in pairs(W.bag) do l[#l + 1] = { name = n, count = c } end cb(l) end
        e.TakeItem = function(_, item, count, cb) local k = item:lower(); if (W.bag[k] or 0) < count then return cb(false, 'missing') end W.bag[k] = W.bag[k] - count; cb(true) end
        e.GiveItem = function(_, item, count) W.bag[item:lower()] = (W.bag[item:lower()] or 0) + count end
        e.Notify = function(_, t) W.notes[#W.notes + 1] = t end
        e.IsPlayerAceAllowed = function(s, a) return W.aces[s] == a end
        e.GetConvar = function(_, d) return d end
        e.GetGameTimer = function() return W.now end
        e.SetTimeout = function(_, fn) W.timers[#W.timers + 1] = fn end
        e.CreateThread = function(fn) fn() end
        e.Wait = function() end
        e.print = function(...) if os.getenv("DBG") then print(...) end end
        e.GetCurrentResourceName = function() return name end
        e.GetResourceState = function(n) return W.res[n] and 'started' or 'missing' end
        e.TriggerClientEvent = function(n, s, data) W.sent[#W.sent + 1] = { n, s, data } end
        e.TriggerEvent = function(n, ...) W.fired[#W.fired + 1] = { n, ... }; for _, h in ipairs(handlers[n] or {}) do h(...) end end
        e.AddEventHandler = function(n, fn) handlers[n] = handlers[n] or {}; table.insert(handlers[n], fn) end
        e.RegisterNetEvent = function(n, a, b) R.net[n] = b or a end
        e.exports = setmetatable({}, {
            __call = function(_, n, fn) R.exports[n] = fn end,
            __index = function(_, other)
                local O = W.res[other]
                if not O then return nil end
                return setmetatable({}, { __index = function(_, fn) return function(_, ...) return O.exports[fn](...) end end })
            end,
        })
        return e, R
    end
    local function load(name, files, cfg)
        local e = env(name)
        for i, f in ipairs(files) do
            local chunk = assert(loadfile('resources/' .. name .. '/' .. f)); setfenv(chunk, e); chunk()
            if i == 1 and cfg then cfg(e.Config) end
        end
    end
    load('d8-buildassist', { 'config.default.lua', 'shared/geometry.lua', 'server/plan.lua', 'server/main.lua' })
    load('d8-autoroof', { 'config.default.lua', 'shared/roof.lua', 'server/main.lua' }, o.config)
    function W.post(name, ...) local R = W.res['d8-autoroof']; R.env.source = 1; R.net['d8-autoroof:' .. name](...) end
    -- send and let the server work until it answers (previews and builds are spread over ticks)
    function W.send(name, ...)
        local n = #W.sent
        W.post(name, ...)
        if name == 'build' then W.until_(function() return #W.sent > n end) else W.runTimers() end
    end
    function W.last(n) for i = #W.sent, 1, -1 do if W.sent[i][1] == n then return W.sent[i][3] end end end
    -- one round of the timers that are due now (one server tick)
    function W.tick() local t = W.timers; W.timers = {}; for _, fn in ipairs(t) do fn() end return #t end
    function W.until_(cond) for i = 1, 500 do if cond() then return i end if W.tick() == 0 then return nil end end end
    function W.runTimers() local n = 0 while #W.timers > 0 do local t = W.timers; W.timers = {}; for _, fn in ipairs(t) do fn() end n = n + 1 end return n end
    function W.count(prefix) local n = 0 for k, v in pairs(W.blocks) do if v:find(prefix, 1, true) and tonumber(k:match(',(%-?%d+),')) > 3 then n = n + 1 end end return n end
    W.res['d8-autoroof'].exports.hello = nil
    return W
end

local AIM = { x = 3, y = 2, z = 0 }
local function req(t) local r = { x = AIM.x, y = AIM.y, z = AIM.z } for k, v in pairs(t or {}) do r[k] = v end return r end

-- the menu
local w = world()
w.send('hello')
local m = w.last('d8-autoroof:menu')
check(m and m.available and #m.kinds == 5 and m.kinds[3].id == 'gable' and #m.materials >= 5, 'the menu offers five kinds and the materials')

-- preview: a gable roof with an overhang of 1 over the 8x8 house
w.now = w.now + 1000
w.send('preview', req({ kind = 'gable', overhang = 1 }))
local p = w.last('d8-autoroof:preview')
if not p.ok then print("REASON", p.reason) end
check(p and p.ok and p.count > 50 and p.count == p.total, 'preview: every block can be placed (' .. tostring(p and p.count) .. ')')
check(p.costs[1].item == 'woodShapes:VariantHelper' and p.costs[1].count == p.count and p.costs[1].have == 500 and p.costs[1].lack == 0, 'preview: the cost, what the player has and lacks')
check(#p.boxes.build > 0 and #p.boxes.build + #p.boxes.blocked + #p.boxes.falls <= 120 and p.falls == 0, 'preview: boxes to draw, nothing would fall')
check(w.count('woodShapes') == 0, 'preview: nothing built')
local natives = w.natives
w.send('preview', req({ kind = 'hip' }))
check(w.last('d8-autoroof:preview').kind == 'hip' and w.natives - natives <= w.last('d8-autoroof:preview').total, ('the same wall: the walls found are used again (%d block reads, %d the first time)'):format(w.natives - natives, natives))
local before = #w.sent
w.post('preview', req({ kind = 'pyramid' }))
w.post('preview', req({ kind = 'shed' }))
w.runTimers()
check(#w.sent == before + 1 and w.last('d8-autoroof:preview').kind == 'shed', 'two quick requests: only the newer one is answered')

-- the roof is built a few blocks per tick and paid at once
w.now = w.now + 1000
w.send('build', req({ kind = 'gable', overhang = 1 }))
local waited = w.until_(function() return w.count('woodShapes') > 0 end)
local first = w.count('woodShapes')
check(first == 8 and w.bag['woodshapes:varianthelper'] == 500 - p.count, 'build: paid at once, 8 blocks in the first step')
local steps = w.runTimers()
check(w.count('woodShapes') == p.count and steps == math.ceil(p.count / 8) - 1, ('build: the rest in %d steps'):format(steps))
check(w.blocks['3,4,0'] and w.blocks['3,4,0'] ~= nil, 'the roof rests on the wall tops')
local built = nil
for _, f in ipairs(w.fired) do if f[1] == 'd8-autoroof:built' then built = f end end
check(built and built[3].count == p.count, 'event d8-autoroof:built')


-- undo: the roof goes, the material comes back
w.send('undo')
check(w.count('woodShapes') == 0 and w.bag['woodshapes:varianthelper'] == 500, 'undo: the roof is gone, the material back')

w = world()
w.blocks['3,5,0'] = 'cobblestoneShapes:cube'
w.now = w.now + 1000
w.send('preview', req({ kind = 'gable', overhang = 1 }))
local q = w.last('d8-autoroof:preview')
local occ = 0
for _, s in ipairs(q.skipped) do if s.reason == 'occupied' then occ = s.count end end
w.send('build', req({ kind = 'gable', overhang = 1 })); w.runTimers()
check(occ == 1 and q.count == q.total - 1 and w.blocks['3,5,0'] == 'cobblestoneShapes:cube', 'a block in the way stays, its cell is left out')

-- a land claim over half of it: those cells are left out
local claims = {}
for x = 4, 9 do for z = -2, 9 do claims[x .. ',' .. z] = true end end
w = world({ claims = claims })
w.now = w.now + 1000
w.send('preview', req({ kind = 'hip', overhang = 1 }))
p = w.last('d8-autoroof:preview')
local why = {}
for _, s in ipairs(p.skipped) do why[s.reason] = s.count end
check(p.count < p.total and (why['land claim'] or 0) > 0 and #p.boxes.blocked > 0, 'a land claim: its cells are left out and shown red')

-- not enough material: the menu says so, building does nothing
w = world({ wood = 10 })
w.now = w.now + 1000
w.send('preview', req({ kind = 'flat' }))
p = w.last('d8-autoroof:preview')
check(p.costs[1].lack == p.count - 10, 'too little wood: the lack is shown')
w.send('build', req({ kind = 'flat' }))
check(w.count('woodShapes') == 0 and w.bag['woodshapes:varianthelper'] == 10, 'and nothing is built or taken')

-- stability: a roof without supports under the slopes would partly fall; Refuse stops it
w = world({ config = function(c) c.Stability.Refuse = true end })
w.now = w.now + 1000
w.send('preview', req({ kind = 'hip', underlay = false }))
p = w.last('d8-autoroof:preview')
check(p.falls > 0 and p.warning and #p.boxes.falls > 0, 'without supports: the preview warns and shows orange (' .. p.falls .. ')')
w.send('build', req({ kind = 'hip', underlay = false }))
check(w.count('woodShapes') == 0 and w.notes[#w.notes] == 'Not built: part of it would fall.', 'Refuse: not built')

-- errors
w = world()
w.now = w.now + 1000
w.send('preview', { x = 3, y = 2, z = 3 })
check(w.last('d8-autoroof:preview').reason == 'There is no wall there.', 'pointing at air inside')
w.now = w.now + 1000
w.send('preview', { x = 40, y = 2, z = 40 })
check(w.last('d8-autoroof:preview').reason == 'Get closer to the wall.', 'too far away')
w = world({ config = function(c) c.Ace = 'd8autoroof.use' end })
w.send('preview', req())
check(w.notes[#w.notes] == 'You may not build roofs.', 'Ace set: only with the permission')

-- a kind of one's own from another script
w = world()
local ex = w.res['d8-autoroof'].exports
check(ex.AddKind({ id = 'mansard', label = 'Mansard', distance = 'edge' }) == true and #ex.GetKinds() == 6, 'AddKind: a sixth kind')
check(ex.AddKind({ id = 'hip', distance = 'edge' }) == false and ex.AddKind({ id = 'x', distance = 'nope' }) == false, 'AddKind refuses a taken id or an unknown distance')

io.write(('d8-autoroof server: %d passed, %d failed\n'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
