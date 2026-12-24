-- d8-buildassist: who builds for free, and that everybody else pays (stub natives).
-- Run from the repository root: luajit tests/d8-buildassist_server_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-buildassist/'

-- A server with one player (1) who carries 10 wood frames and looks at one that stands at 0, 1, 0.
-- opts: admin (has every ace), convar (day8_singleplayer in day8.cfg), config (changes to Config)
local function start(opts)
    local E = { events = {}, sent = {}, told = {}, blocks = { ['0,1,0'] = 'frameShapes:cube' }, bag = { frameshapes = 10 }, now = 100000, exports = {}, timers = {}, fired = {}, kvp = {} }
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.print = function() end
    env.AddEventHandler = function(n, fn) E.events[n] = fn end
    env.RegisterNetEvent = function(n, o, fn) E.events[n] = fn or o end
    env.TriggerClientEvent = function(n, _, data) E.sent[n] = data end
    env.exports = function(n, fn) E.exports[n] = fn end
    env.SetTimeout = function(_, fn) E.timers[#E.timers + 1] = fn end
    env.TriggerEvent = function(n, ...) E.fired[#E.fired + 1] = { n, ... } end
    env.GetBlockTypeInfo = function(n)
        if n:find('^woodShapes:') then return { name = n, item = 'woodShapes:VariantHelper' } end
        if n == 'cntChest' then return { name = n, tileEntity = true } end
        return nil
    end
    function E.runOnce() local t = E.timers; E.timers = {}; for _, fn in ipairs(t) do fn() end end
    env.SetResourceKvp = function(k, v) E.kvp[k] = v end
    env.GetResourceKvp = function(k) return E.kvp[k] end
    env.DeleteResourceKvp = function(k) E.kvp[k] = nil end
    if opts.clock then env.os = { clock = opts.clock } end
    function E.runTimers() local n = 0 while #E.timers > 0 do local t = E.timers; E.timers = {}; for _, fn in ipairs(t) do fn() end; n = n + 1 end return n end
    env.CreateThread = function(fn) fn() end
    env.Wait = function() end
    env.GetGameTimer = function() return E.now end
    env.GetCurrentResourceName = function() return 'd8-buildassist' end
    env.Notify = function(_, text) E.told[#E.told + 1] = text end
    env.IsPlayerAceAllowed = function() return opts.admin == true end
    env.GetConvar = function(key, fallback) return key == 'day8_singleplayer' and opts.convar or fallback end
    if opts.noConvar then env.GetConvar = nil end
    env.GetPlayer = function(s) if E.gone then return nil end return { source = s, steamId = 'Steam_1', position = { x = 0.5, y = 1, z = 3 } } end
    env.CanPlayerBuildAt = function() return true end
    env.RotateBlock = function() return true end
    env.GetBlockState = function(x, y, z)
        local name = E.blocks[x .. ',' .. y .. ',' .. z]
        return name and { name = name, item = 'frameShapes', rotation = 0 } or { isAir = true, name = 'air' }
    end
    env.SetBlock = function(x, y, z, name) E.blocks[x .. ',' .. y .. ',' .. z] = name ~= 'air' and name or nil return true end
    env.GetInventory = function(_, cb) local l = {} for n, c in pairs(E.bag) do l[#l + 1] = { name = n, count = c } end cb(l) end
    env.TakeItem = function(_, item, count, cb)
        local k = item:lower()
        if (E.bag[k] or 0) < count then cb(false, 'missing') return end
        E.bag[k] = E.bag[k] - count cb(true)
    end
    env.GiveItem = function(_, item, count) E.bag[item:lower()] = (E.bag[item:lower()] or 0) + count end
    for _, f in ipairs({ 'config.default.lua', 'shared/geometry.lua', 'server/plan.lua', 'server/main.lua' }) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
        if f == 'config.default.lua' and opts.config then opts.config(env.Config) end
    end
    function E.call(name, data)
        E.now = E.now + 5000
        env.source = 1
        E.events['d8-buildassist:' .. name](data)
        return E.sent['d8-buildassist:' .. name]
    end
    local row = { mode = 'line', origin = { x = 0, y = 1, z = 0 }, dir = 'up', length = 3 }
    E.hello = function() return E.call('hello') end
    E.preview = function() return E.call('preview', row) end
    E.build = function() E.call('apply', row) return E.sent['d8-buildassist:result'] end
    return E
end

-- ==== a player on a server pays, an admin does not ====
local p = start({})
check(p.hello().creative == false, 'a player on a server: no creative badge')
local v = p.preview()
check(v.ok and v.count == 3 and not v.creative and v.costs[1].item == 'frameShapes' and v.costs[1].count == 3 and v.costs[1].have == 10, 'the preview says what three blocks cost and what the player has')
check(p.build().count == 3 and p.bag.frameshapes == 7, 'three blocks cost three')
local a = start({ admin = true })
check(a.hello().creative == true and a.preview().creative == true, 'an admin on a server: creative')
check(a.build().count == 3 and a.bag.frameshapes == 10, 'and builds for free')

-- ==== a world of one's own: always admin, and building costs materials all the same ====
for _, yes in ipairs({ 'true', '1', 'On', ' yes ' }) do
    local s = start({ admin = true, convar = yes })
    check(s.hello().creative == false, ('day8_singleplayer %q: no creative badge'):format(yes))
    local sv = s.preview()
    check(not sv.creative and sv.costs[1] and sv.costs[1].count == 3, ('day8_singleplayer %q: the preview shows the costs'):format(yes))
    check(s.build().count == 3 and s.bag.frameshapes == 7, ('day8_singleplayer %q: and they are paid (%d left of 10)'):format(yes, s.bag.frameshapes))
end
local poor = start({ admin = true, convar = 'true' })
poor.bag.frameshapes = 2
poor.build()
check(poor.blocks['0,2,0'] == nil and poor.bag.frameshapes == 2 and tostring(poor.told[#poor.told]):find('Not enough materials', 1, true), 'without enough of them nothing is built')
poor.bag.frameshapes = 3
poor.build() poor.call('undo')
check(poor.blocks['0,2,0'] == nil and poor.bag.frameshapes == 3, 'and undo gives them back')

local free = start({ admin = true, convar = 'true', config = function(c) c.CreativeInSingleplayer = true end })
check(free.hello().creative == true and free.build().count == 3 and free.bag.frameshapes == 10, 'CreativeInSingleplayer = true: free there too')
local older = start({ admin = true, convar = 'true', config = function(c) c.CreativeInSingleplayer = nil end })
check(older.hello().creative == false, 'a config.lua from before this setting: building costs materials')

-- ==== nothing changes on a server ====
for _, no in ipairs({ 'false', '0', '' }) do check(start({ admin = true, convar = no }).hello().creative == true, ('day8_singleplayer %q: a server, the admin stays creative'):format(no)) end
check(start({ admin = true, noConvar = true }).hello().creative == true, 'a Day8Core without GetConvar: as before')
check(start({ admin = true, config = function(c) c.CreativeAce = '' end }).hello().creative == false, 'CreativeAce = \'\': nobody builds for free, as before')

-- ==== cell lists of other resources: PlanCells, BuildCells, Undo ====
local c = start({})
c.bag['woodshapes:variantHelper'] = nil
c.bag['woodshapes:varianthelper'] = 20
local cells = {}
for i = 1, 20 do cells[#cells + 1] = { x = i, y = 5, z = 0, name = 'woodShapes:ramp', rotation = 1 } end
cells[#cells + 1] = { x = 0, y = 1, z = 0, name = 'woodShapes:cube' }     -- occupied by the frame
cells[#cells + 1] = { x = 1, y = 5, z = 0, name = 'woodShapes:cube' }     -- the same cell twice
cells[#cells + 1] = { x = 2, y = 6, z = 0, name = 'nosuchShapes:cube' }
cells[#cells + 1] = { x = 3, y = 6, z = 0, name = 'cntChest' }
local plan = c.exports.PlanCells(1, cells, { reach = false })
local why = {}
for _, s in ipairs(plan.skipped) do why[s.reason] = s.count end
check(plan.ok and plan.count == 20 and #plan.placeable == 20 and plan.placeable[1] == 1, 'PlanCells: 20 of 24 would be placed')
check(why.occupied == 1 and why.twice == 1 and why['unknown block'] == 1 and why['not supported'] == 1, 'PlanCells: nothing standing is overwritten, unknown and storage blocks refused')
check(plan.costs[1].item == 'woodShapes:VariantHelper' and plan.costs[1].count == 20 and next(c.blocks, nil) and c.blocks['1,5,0'] == nil, 'PlanCells: the cost, and nothing changed')
local high = { { x = 1, y = 60, z = 0, name = 'woodShapes:cube' } }
check(c.exports.PlanCells(1, high, {}).count == 0 and c.exports.PlanCells(1, high, { reach = false }).count == 1, 'PlanCells: out of reach unless reach = false')
check(c.exports.BuildCells(1, cells, { reach = false, perTick = 8, tag = 'roof:1', verb = 'Roofed', undoSeconds = 600 }) == true, 'BuildCells starts')
check(c.blocks['1,5,0'] == nil, 'nothing in the tick of the call: planning starts in the next one')
c.runOnce()
check(c.bag['woodshapes:varianthelper'] == 0 and c.blocks['1,5,0'] == 'woodShapes:ramp' and c.blocks['9,5,0'] == nil, 'planned, paid at once, the first 8 blocks')
check(c.exports.BuildCells(1, cells, { reach = false }) == nil, 'one build at a time')
local steps = c.runTimers()
check(steps == 2 and c.blocks['20,5,0'] == 'woodShapes:ramp', 'the rest in two more steps')
local f = c.fired[#c.fired]
check(f and f[1] == 'd8-buildassist:cellsBuilt' and f[3] == 'roof:1' and f[4].count == 20, 'event cellsBuilt with the tag')
check(c.exports.GetUndo(1).tag == 'roof:1' and c.exports.GetUndo(1).seconds == 600, 'the undo knows the tag and its own time')
c.now = c.now + 300000
check(c.exports.Undo(1) == 20 and c.blocks['1,5,0'] == nil and c.bag['woodshapes:varianthelper'] == 20, 'Undo after 5 minutes (600 s allowed): blocks gone, material back')
check(c.fired[#c.fired][1] == 'd8-buildassist:cellsUndone', 'event cellsUndone')
c.bag['woodshapes:varianthelper'] = 5
check(c.exports.BuildCells(1, cells, { reach = false, tag = 'roof:2' }) == true, 'BuildCells starts')
c.runTimers()
check(c.blocks['1,5,0'] == nil and tostring(c.told[#c.told]):find('Not enough', 1, true) and c.fired[#c.fired][1] == 'd8-buildassist:cellsFailed', 'not enough material: nothing built, cellsFailed')

-- a player who leaves halfway: the building goes on to the end; what could not be built is kept for the next join
local g = start({})
g.bag['woodshapes:varianthelper'] = 20
g.exports.BuildCells(1, cells, { reach = false, perTick = 8 })
g.runOnce()
g.gone = true
g.blocks['15,5,0'] = 'cobblestoneShapes:cube'   -- somebody built there meanwhile
g.runTimers()
check(g.blocks['20,5,0'] == 'woodShapes:ramp' and g.blocks['15,5,0'] == 'cobblestoneShapes:cube', 'left halfway: the rest is built all the same, nothing overwritten')
check(g.bag['woodshapes:varianthelper'] == 0 and tostring(g.kvp['owed:Steam_1']):find('woodShapes:VariantHelper\t1', 1, true), 'the one block not built is kept for them')
g.gone = false
g.events.playerJoined({ source = 1 })
check(g.bag['woodshapes:varianthelper'] == 1 and g.kvp['owed:Steam_1'] == nil and tostring(g.told[#g.told]):find('back', 1, true), 'at the next join it is given back')

-- PlanCells answers at once only for short lists; PlanCellsAsync for long ones, spread over ticks
local many = {}
for i = 1, 300 do many[i] = { x = i, y = 40, z = 1, name = 'woodShapes:cube' } end
local sync = c.exports.PlanCells(1, many, { reach = false })
check(sync.ok == false and tostring(sync.reason):find('PlanCellsAsync', 1, true), 'PlanCells: 300 cells are refused, use the async one')
local fake = 0
local slow = start({ clock = function() fake = fake + 0.0005; return fake end })   -- every look at the clock: 0.5 ms
slow.exports.PlanCellsAsync(1, many, { reach = false, tag = 't' }, 'req7')
local ticks = slow.runTimers()
local planned = slow.fired[#slow.fired]
check(planned and planned[1] == 'd8-buildassist:cellsPlanned' and planned[3] == 'req7' and planned[4].count == 300, 'PlanCellsAsync: the summary comes as an event with the id')
local st = slow.exports.GetJobStats()
check(ticks > 10 and st.maxMs <= 3.5, ('spread over %d ticks, at most %.1f ms in one (budget 2)'):format(ticks, st.maxMs))
slow.exports.PlanCellsAsync(1, many, { reach = false, tag = 't' }, 'old')
slow.exports.PlanCellsAsync(1, many, { reach = false, tag = 't' }, 'new')
slow.fired = {}
slow.runTimers()
check(#slow.fired == 1 and slow.fired[1][3] == 'new', 'a newer request of the same player replaces the one running')

print(('d8-buildassist_server_test: %d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
