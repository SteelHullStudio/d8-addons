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
    local E = { events = {}, sent = {}, told = {}, blocks = { ['0,1,0'] = 'frameShapes:cube' }, bag = { frameshapes = 10 }, now = 100000 }
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.print = function() end
    env.AddEventHandler = function(n, fn) E.events[n] = fn end
    env.RegisterNetEvent = function(n, o, fn) E.events[n] = fn or o end
    env.TriggerClientEvent = function(n, _, data) E.sent[n] = data end
    env.exports = function() end
    env.CreateThread = function(fn) fn() end
    env.Wait = function() end
    env.GetGameTimer = function() return E.now end
    env.GetCurrentResourceName = function() return 'd8-buildassist' end
    env.Notify = function(_, text) E.told[#E.told + 1] = text end
    env.IsPlayerAceAllowed = function() return opts.admin == true end
    env.GetConvar = function(key, fallback) return key == 'day8_singleplayer' and opts.convar or fallback end
    if opts.noConvar then env.GetConvar = nil end
    env.GetPlayer = function() return { position = { x = 0.5, y = 1, z = 3 } } end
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

print(('d8-buildassist_server_test: %d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
