-- d8-tv: runs the client and server scripts against stub natives (a made-up world with TV blocks and a clock).
-- usage: luajit tests/stub_test.lua <path to resources/d8-tv>   (LuaJIT or Lua 5.1: uses setfenv)
local dir = arg[1] or '.'
local failures, passes = 0, 0
local function check(ok, what)
    if ok then passes = passes + 1 else failures = failures + 1; print('FAIL ' .. what) end
end
local function near(a, b, eps) return math.abs((a or 1e9) - (b or -1e9)) < (eps or 1e-6) end

-- =====================================================================================================================
-- A tiny runtime: threads that wait on a clock, events, and a world
-- =====================================================================================================================
local function newEnv(world)
    local W = { now = 0, threads = {}, screens = {}, created = {}, moves = {}, destroyed = 0, handlers = {}, sent = {},
        nui = {}, toServer = {}, toClient = {}, printed = {} }
    local E = setmetatable({}, { __index = _G })
    E._G = E
    E.print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end W.printed[#W.printed + 1] = table.concat(t, ' ') end
    E.rawget = function(t, k) if t == E then return rawget(E, k) end return rawget(t, k) end
    local function spawn(fn, delay)
        W.threads[#W.threads + 1] = { co = coroutine.create(fn), wake = W.now + (delay or 0) }
    end
    E.CreateThread = function(fn) spawn(fn, 0) end
    E.SetTimeout = function(ms, fn) spawn(fn, ms) end
    E.Wait = function(ms) coroutine.yield(ms or 0) end
    E.GetGameTimer = function() return W.now end
    E.RegisterNetEvent = function(name, a, b) local fn = type(a) == 'function' and a or b; W.handlers[name] = fn end
    E.AddEventHandler = function(name, fn) W.handlers[name] = fn end
    E.RegisterNUICallback = function() end
    E.RegisterCommand = function(name, fn) W.handlers['cmd:' .. name] = fn end
    E.RegisterKeyMapping = function() end
    E.SendNUIMessage = function(m) W.nui[#W.nui + 1] = m end
    E.SetNuiFocus = function() end
    E.TriggerServerEvent = function(name, ...) W.toServer[#W.toServer + 1] = { name = name, args = { ... } } end
    E.GetCurrentResourceName = function() return 'd8-tv' end
    -- world screens
    E.CreateWorldScreen = function(id, opts)
        W.created[#W.created + 1] = { id = id, opts = opts }
        W.screens[id] = { opts = opts }
        return true
    end
    E.DestroyWorldScreen = function(id) W.screens[id] = nil; W.destroyed = W.destroyed + 1; return true end
    E.SetWorldScreenTransform = function(id, pos, rot)
        if not W.screens[id] then return false, 'no screen' end
        W.moves[#W.moves + 1] = { id = id, pos = pos, rot = rot }
        W.screens[id].pos, W.screens[id].rot = pos, rot
        return true
    end
    E.SetWorldScreenVisible = function() return true end
    E.SendWorldScreenMessage = function(id, msg) W.sent[#W.sent + 1] = { id = id, msg = msg } return true end
    E.GetWorldScreens = function() local t = {} for id in pairs(W.screens) do t[#t + 1] = id end return t end
    E.CreateAudioStream = function() return true end
    E.DestroyAudioStream = function() return true end
    E.SetAudioStreamVolume = function() return true end
    E.SetAudioStreamPaused = function() return true end
    -- the world: blocks by "x y z" = { name, parent = {x,y,z}, rotation }, models by parent key = shift in y or false
    E.GetBlockBounds = function(x, y, z)
        local b = world.blocks[x .. ' ' .. y .. ' ' .. z]
        if not b then return nil end
        return { name = b.name, parent = { x = b.parent[1], y = b.parent[2], z = b.parent[3] }, rotation = b.rotation }
    end
    E.GetBlockModelBounds = function(x, y, z, top)
        local b = world.blocks[x .. ' ' .. y .. ' ' .. z]
        if not b then return nil end
        local key = table.concat(b.parent, ' ')
        local shift = world.models[key]
        if shift == nil or shift == false then return nil end
        if type(shift) == 'table' then return shift end
        local box = D8Tv.ModelBox(b.name, { x = b.parent[1], y = b.parent[2], z = b.parent[3] }, b.rotation)
        return { min = { x = box.min.x, y = box.min.y + shift, z = box.min.z }, max = { x = box.max.x, y = box.max.y + shift, z = box.max.z },
            center = { x = (box.min.x + box.max.x) / 2, y = (box.min.y + box.max.y) / 2 + shift, z = (box.min.z + box.max.z) / 2 },
            size = { x = box.max.x - box.min.x, y = box.max.y - box.min.y, z = box.max.z - box.min.z } }
    end
    function W.run(seconds)
        local untilT = W.now + seconds * 1000
        while true do
            local best
            for _, t in ipairs(W.threads) do
                if coroutine.status(t.co) ~= 'dead' and (not best or t.wake < best.wake) then best = t end
            end
            if not best or best.wake > untilT then break end
            W.now = math.max(W.now, best.wake)
            local ok, ms = coroutine.resume(best.co)
            if not ok then W.printed[#W.printed + 1] = 'THREAD ERROR ' .. tostring(ms); error(ms) end
            best.wake = W.now + (tonumber(ms) or 0)
        end
        W.now = untilT
    end
    return E, W
end

local function load(E, file)
    local chunk = assert(loadfile(dir .. '/' .. file))
    setfenv(chunk, E)
    chunk()
end

local function shared(E)
    load(E, 'config.default.lua')
    load(E, 'shared/models.lua')
    load(E, 'shared/fit.lua')
    load(E, 'shared/util.lua')
end

-- =====================================================================================================================
-- Client
-- =====================================================================================================================
local function placeMulti(world, name, px, py, pz, rotation, dims)
    -- the parent and its children (enough of them for the test: the parent and one more block)
    world.blocks[px .. ' ' .. py .. ' ' .. pz] = { name = name, parent = { px, py, pz }, rotation = rotation }
    for _, d in ipairs(dims or {}) do
        world.blocks[(px + d[1]) .. ' ' .. (py + d[2]) .. ' ' .. (pz + d[3])] = { name = name, parent = { px, py, pz }, rotation = rotation }
    end
end

do
    local world = { blocks = {}, models = {} }
    local E, W = newEnv(world)
    shared(E)
    load(E, 'client/main.lua')
    D8Tv = E.D8Tv   -- for the stub natives above
    W.run(2)
    check(W.toServer[1] and W.toServer[1].name == 'd8-tv:hello', 'client: says hello to the server')

    -- 1) a known TV whose block and model are there: the screen is made right on the glass
    placeMulti(world, 'tvLargeStand2x2', 100, 50, 200, 2, { { 1, 0, 0 }, { 0, 1, 0 }, { 1, 1, 0 } })
    world.models['100 50 200'] = 0
    local state = { key = 'tv:100:50:200', block = { x = 100, y = 50, z = 200 }, blockName = 'tvLargeStand2x2', face = 'north',
        channel = 'info', elapsed = 3, slideOffset = 0, volume = 0.5, width = 2.4397, height = 1.2702 }
    W.handlers['d8-tv:state']('tv:100:50:200', state)
    W.run(1)
    local c = W.created[#W.created]
    local fit = E.D8Tv.FitGlass('tvLargeStand2x2', { x = 100, y = 50, z = 200 }, 2, E.Config.Screen.Offset)
    check(c and c.opts.pos and near(c.opts.pos.x, fit.pos.x) and near(c.opts.pos.y, fit.pos.y) and near(c.opts.pos.z, fit.pos.z),
        'known TV: made on the glass')
    check(c and c.opts.block == nil and near(c.opts.width, 2.4397) and near(c.opts.height, 1.2702), 'known TV: the glass size, no block mount')
    check(c and c.opts.resolution.h == 720 and c.opts.resolution.w == math.floor(720 * 2.4397 / 1.2702 + 0.5), 'known TV: the page has the glass aspect')
    check(c and near(math.abs(c.opts.rot.y), 180) and near(c.opts.rot.x, 0) and near(c.opts.rot.z, 0), 'known TV: faces south like the TV')
    local made = #W.created
    local mv = W.moves[#W.moves]
    check(mv and near(mv.pos.y, fit.pos.y), 'known TV: checked against the model (no ground offset)')

    -- 2) the same TV on soil: the model sits 0.21 m lower, the screen follows; a new state does not remake the screen
    world.models['100 50 200'] = -0.21
    local st2 = {}
    for k, v in pairs(state) do st2[k] = v end
    st2.channel = 'info'
    st2.face = 'east'   -- a face change means nothing on a measured TV
    W.handlers['d8-tv:state']('tv:100:50:200', st2)
    W.run(1)
    check(#W.created == made, 'known TV: a new state with the same page keeps the screen (no page reload)')
    mv = W.moves[#W.moves]
    check(mv and near(mv.pos.y, fit.pos.y - 0.21), 'known TV on soil: the screen moves down with the model')

    -- 3) a child block of the TV in the state (an older save): the parent's glass is used
    local stc = {}
    for k, v in pairs(state) do stc[k] = v end
    stc.block = { x = 101, y = 51, z = 200 }
    W.handlers['d8-tv:state']('tv:101:51:200', stc)
    W.run(1)
    c = W.created[#W.created]
    check(c and c.opts.pos and near(c.opts.pos.x, fit.pos.x) and near(c.opts.pos.z, fit.pos.z), 'child block: the screen is on the same glass')
    W.handlers['d8-tv:state']('tv:101:51:200', nil)

    -- 4) the showcase sends no block name and the block arrives later: a plain screen first, then the glass
    local before = #W.created
    local st4 = { key = 'showcase-tv', block = { x = 10, y = 60, z = 30 }, face = 'south', channel = 'news', width = 2.2, height = 1.25, elapsed = 4 }
    W.handlers['d8-tv:state']('showcase-tv', st4)
    W.run(0.2)
    c = W.created[#W.created]
    check(#W.created == before + 1 and c.opts.block and near(c.opts.width, 2.2), 'unknown yet: a plain block screen at the sent size')
    placeMulti(world, 'tvCRT', 10, 60, 30, 1)
    world.models['10 60 30'] = 0
    W.run(2)
    c = W.created[#W.created]
    local fitc = E.D8Tv.FitGlass('tvCRT', { x = 10, y = 60, z = 30 }, 1, E.Config.Screen.Offset)
    check(#W.created == before + 2 and c.opts.pos and near(c.opts.width, 0.6598) and near(c.opts.pos.x, fitc.pos.x) and near(c.opts.rot.y, 90),
        'the block arrived: made again on the CRT, filling the opening around its curved glass, facing east')
    check(c.opts.resolution.w == math.floor(720 * 0.6598 / 0.5065 + 0.5), 'CRT: a page with the aspect of the opening')
    local msgs = 0
    for _, s in ipairs(W.sent) do if s.id == c.id and s.msg.type == 'd8tv:state' then msgs = msgs + 1 end end
    check(msgs > 0, 'the remade screen gets the channel state again')

    -- 5) a modded TV the table does not know: the guess from its model, on the chosen face
    local st5 = { key = 'tv:5:60:5', block = { x = 5, y = 60, z = 5 }, blockName = 'decoRetroTV', face = 'west', channel = 'info', width = 1.4, height = 0.8 }
    world.blocks['5 60 5'] = { name = 'decoRetroTV', parent = { 5, 60, 5 }, rotation = 0 }
    world.models['5 60 5'] = { min = { x = 5.1, y = 60.2, z = 4.8 }, max = { x = 5.3, y = 61.0, z = 6.2 }, center = { x = 5.2, y = 60.6, z = 5.5 }, size = { x = 0.2, y = 0.8, z = 1.4 } }
    before = #W.created
    W.handlers['d8-tv:state']('tv:5:60:5', st5)
    W.run(2)
    c = W.created[#W.created]
    check(#W.created == before + 2 and near(c.opts.width, 1.4 * 0.955) and c.opts.block, 'modded TV: made again at the guessed glass size')
    mv = W.moves[#W.moves]
    check(mv and mv.id == c.id and near(mv.rot.y, 270) and near(mv.pos.x, 5.2 - (0.1 + 0.003)), 'modded TV: on the west face of its model')
    before = #W.created
    W.handlers['d8-tv:state']('tv:5:60:5', st5)
    W.run(2)
    check(#W.created == before, 'modded TV: the same state again keeps the guessed screen (no reload loop)')

    -- 6) switched off
    W.handlers['d8-tv:state']('tv:100:50:200', nil)
    W.run(0.5)
    check(W.screens['d8tv_tv_100_50_200'] == nil, 'switched off: the screen is gone')

    -- 7) /tvblock on a measured TV prints where its glass is
    E.GetAimTarget = function() return { kind = 'block', name = 'tvCRT', blockPos = { x = 10, y = 60, z = 30 } } end
    E.Notify = function() end
    W.handlers['cmd:tvblock']()
    local found = false
    for _, line in ipairs(W.printed) do if line:find('rotation 1: glass 0.660 x 0.506 m', 1, true) then found = true end end
    check(found, '/tvblock prints the glass of the aimed TV')

    -- 8) the remote page hears that the screen sits on the glass (it hides TURN SCREEN then)
    local function lastOpen() local m for _, x in ipairs(W.nui) do if x.type == 'open' then m = x end end return m end
    W.handlers['d8-tv:openRemote']({ key = 'tv:100:50:200', title = 'tvLargeStand2x2', fitted = true, state = { on = true }, channels = {} })
    check(lastOpen() and lastOpen().fitted == true, 'remote: a measured TV opens the remote with fitted (no TURN SCREEN)')
    W.handlers['d8-tv:openRemote']({ key = 'tv:5:60:5', title = 'decoRetroTV', state = { on = true }, channels = {} })
    check(lastOpen() and lastOpen().fitted == false, 'remote: another TV keeps TURN SCREEN')

    for _, line in ipairs(W.printed) do check(not line:find('THREAD ERROR', 1, true) and not line:find('Could not', 1, true), 'client log: ' .. line) end
end

-- =====================================================================================================================
-- Server
-- =====================================================================================================================
do
    local world = { blocks = {}, models = {} }
    local E, W = newEnv(world)
    shared(E)
    local players = { [1] = { source = 1, position = { x = 100.5, y = 51, z = 197 }, entityId = 7, isAdmin = true } }
    E.GetPlayer = function(src) return players[src] end
    E.GetPlayers = function() return { 1 } end
    E.GetEntityCoords = nil      -- servers have no GetEntityCoords
    E.IsPlayerAceAllowed = function() return true end
    E.GetPlayerSteamId = function() return 'steam:1' end
    E.GetPlayerName = function() return 'Tester' end
    E.SendChatMessage = function() end
    E.Notify = function() end
    E.GetConvar = function(_, d) return d end
    E.SetResourceKvp = function() end
    E.GetResourceKvp = function() return nil end
    E.exports = function() end
    E.TriggerClientEvent = function(name, src, ...) W.toClient[#W.toClient + 1] = { name = name, src = src, args = { ... } } end
    E.GetBlock = function(x, y, z)
        local b = world.blocks[x .. ' ' .. y .. ' ' .. z]
        return b and { x = x, y = y, z = z, name = b.name } or { x = x, y = y, z = z, name = 'air' }
    end
    E.GetBlockState = function(x, y, z)
        local b = world.blocks[x .. ' ' .. y .. ' ' .. z]
        if not b then return nil end
        local st = { x = x, y = y, z = z, name = b.name, rotation = b.rotation }
        if b.parent[1] ~= x or b.parent[2] ~= y or b.parent[3] ~= z then
            st.isChild = true
            st.parent = { x = b.parent[1], y = b.parent[2], z = b.parent[3] }
        end
        return st
    end
    load(E, 'server/main.lua')
    placeMulti(world, 'tvLargeStand2x2', 100, 50, 200, 2, { { 1, 0, 0 }, { 0, 1, 0 }, { 1, 1, 0 } })
    world.blocks['20 50 20'] = { name = 'cntVendingMachine2', parent = { 20, 50, 20 }, rotation = 0 }

    -- the player uses the upper right part of the 2x2 TV
    E.source = 1
    W.handlers['d8-tv:requestOpen'](101, 51, 200)
    local open
    for _, t in ipairs(W.toClient) do if t.name == 'd8-tv:openRemote' then open = t.args[1] end end
    check(open and open.key == 'tv:100:50:200', 'server: a part of a 2x2 TV opens the remote of the whole TV (its parent block)')
    check(open and open.fitted == true, 'server: the remote knows the screen sits on the glass')
    E.source = 1
    W.handlers['d8-tv:control']('tv:100:50:200', { power = true, channel = 'info' })
    local st
    for _, t in ipairs(W.toClient) do if t.name == 'd8-tv:state' then st = t.args[2] end end
    check(st and st.blockName == 'tvLargeStand2x2' and st.block.x == 100 and st.block.y == 50, 'server: the state names the block')
    check(st and near(st.width, 2.4397) and near(st.height, 1.2702), 'server: the state has the glass size')
    local face = st and st.face
    E.source = 1
    W.handlers['d8-tv:control']('tv:100:50:200', { rotate = true })
    local after
    for _, t in ipairs(W.toClient) do if t.name == 'd8-tv:state' then after = t.args[2] end end
    check(after and after.face == face, 'server: turning a measured TV\'s screen does nothing')

    -- using a vending machine is the vending machine's business
    local handled = W.handlers['blockActivated']({ source = 1 }, { x = 20, y = 50, z = 20, name = 'cntVendingMachine2' })
    check(handled == nil, 'server: a vending machine is not taken over by the remote')
    handled = W.handlers['blockActivated']({ source = 1 }, { x = 100, y = 51, z = 200, name = 'tvLargeStand2x2' })
    check(handled == true, 'server: a TV block opens the remote')

    -- a player whose game has not placed them yet (position all zero) is told to come closer, without an error
    players[2] = { source = 2, position = { x = 0, y = 0, z = 0 }, entityId = 9, isAdmin = false }
    E.source = 2
    local okOpen, errOpen = pcall(W.handlers['d8-tv:requestOpen'], 101, 51, 200)
    check(okOpen, 'server: no position yet: no error (' .. tostring(errOpen) .. ')')
end

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
