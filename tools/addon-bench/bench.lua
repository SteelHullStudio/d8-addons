-- What an add-on costs a server and each player's game: one resource runs its real shared, server and client scripts
-- in sandboxes (one server, one client per player) on a simulated clock, with players walking about. Counted per
-- second of game time: Lua time and garbage made inside the resource's own code, events between server and players
-- (count and bytes as JSON, "to all" counted once per player), page messages (and how many repeat the previous one
-- of the same type unchanged), storage writes, exports called and natives called.
--
-- What Day8 does here (as of Day8Core 0.7.214):
-- - Threads (CreateThread, SetTimeout) wake when their Wait is over; the client runs 60 frames a second, the server
--   20 ticks a second. Wait(0) is the next frame or tick.
-- - TriggerClientEvent(name, -1, ...) reaches every player; TriggerServerEvent reaches the server with `source` set.
--   Both arrive the next frame or tick. Tables are copied.
-- - Events that the game raises on its own: onResourceStart and playerSpawned at the start, playerLocationChanged
--   every 5 s and inventoryChanged every 20 s for each player. Nobody opens a menu unless a scenario does.
-- - Natives that are not modelled answer nil; they are listed under "missing", so a missing one is seen.
-- - Lua time is this machine's luajit; Day8 runs MoonSharp, several times slower. Compare add-ons with each other.
--
-- usage: luajit tools/addon-bench/bench.lua <resources folder> <resource> [players=1] [seconds=60] [spread|crowd]
--        [scenario file]   -> prints one line of JSON
-- spread: players 0.7 to 3 km apart, each walking a circle; crowd: all 20 within 30 m, walking; still: spread, standing.
-- A scenario file is Lua returning function(B) ... end, run at the start: B.at(ms, fn), B.client(i), B.server,
-- B.press(i, command), B.nuiCallback(i, name, data), B.clientEvent(i, name, ...), B.serverEvent(i, name, ...).

local unpack = unpack or table.unpack
local ROOT, RES = arg[1], arg[2]
local PLAYERS = tonumber(arg[3]) or 1
local SECONDS = tonumber(arg[4]) or 60
local LAYOUT = arg[5] or 'spread'
local SCENARIO = arg[6]
assert(ROOT and RES, 'usage: bench.lua <resources folder> <resource> [players] [seconds] [spread|crowd] [scenario]')
local DIR = ROOT .. '/' .. RES .. '/'

-- ---------------------------------------------------------------------------------------------------------------
-- JSON (Day8's json.encode / json.decode; the sizes of what is sent)
-- ---------------------------------------------------------------------------------------------------------------
local json = {}
do
    local function isArray(t)
        local n = 0
        for k in pairs(t) do
            if type(k) ~= 'number' or k < 1 or k ~= math.floor(k) then return false end
            n = n + 1
        end
        return n > 0 and n == #t
    end
    local esc = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
    local function enc(v, out, depth)
        local t = type(v)
        if depth > 64 then out[#out + 1] = 'null'; return end
        if t == 'nil' then out[#out + 1] = 'null'
        elseif t == 'boolean' then out[#out + 1] = tostring(v)
        elseif t == 'number' then
            if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = 'null'
            elseif v == math.floor(v) and math.abs(v) < 2 ^ 53 then out[#out + 1] = ('%d'):format(v)
            else out[#out + 1] = ('%.14g'):format(v) end
        elseif t == 'string' then out[#out + 1] = '"' .. v:gsub('[%c"\\]', function(c) return esc[c] or ('\\u%04x'):format(c:byte()) end) .. '"'
        elseif t == 'table' then
            if isArray(v) then
                out[#out + 1] = '['
                for i = 1, #v do if i > 1 then out[#out + 1] = ',' end; enc(v[i], out, depth + 1) end
                out[#out + 1] = ']'
            else
                out[#out + 1] = '{'
                local first = true
                for k, x in pairs(v) do
                    local tx = type(x)
                    if tx ~= 'function' and tx ~= 'userdata' and tx ~= 'thread' then
                        if not first then out[#out + 1] = ',' end
                        first = false
                        enc(tostring(k), out, depth + 1); out[#out + 1] = ':'; enc(x, out, depth + 1)
                    end
                end
                out[#out + 1] = '}'
            end
        else out[#out + 1] = 'null' end
    end
    function json.encode(v) local out = {}; enc(v, out, 0); return table.concat(out) end

    local function decode(s)
        local pos = 1
        local function ws() pos = s:find('[^ \t\r\n]', pos) or #s + 1 end
        local val
        local function str()
            local out, i = {}, pos + 1
            while true do
                local c = s:sub(i, i)
                if c == '"' then pos = i + 1; return table.concat(out) end
                if c == '' then error('json: open string') end
                if c == '\\' then
                    local n = s:sub(i + 1, i + 1)
                    local map = { n = '\n', r = '\r', t = '\t', b = '\b', f = '\f', ['/'] = '/', ['\\'] = '\\', ['"'] = '"' }
                    if n == 'u' then
                        local code = tonumber(s:sub(i + 2, i + 5), 16) or 63
                        out[#out + 1] = code < 128 and string.char(code) or '?'
                        i = i + 6
                    else out[#out + 1] = map[n] or n; i = i + 2 end
                else out[#out + 1] = c; i = i + 1 end
            end
        end
        function val()
            ws()
            local c = s:sub(pos, pos)
            if c == '{' then
                local t = {}; pos = pos + 1; ws()
                if s:sub(pos, pos) == '}' then pos = pos + 1; return t end
                while true do
                    ws(); local k = str(); ws(); pos = pos + 1
                    t[k] = val(); ws()
                    local d = s:sub(pos, pos); pos = pos + 1
                    if d == '}' then return t end
                end
            elseif c == '[' then
                local t = {}; pos = pos + 1; ws()
                if s:sub(pos, pos) == ']' then pos = pos + 1; return t end
                while true do
                    t[#t + 1] = val(); ws()
                    local d = s:sub(pos, pos); pos = pos + 1
                    if d == ']' then return t end
                end
            elseif c == '"' then return str()
            elseif s:sub(pos, pos + 3) == 'true' then pos = pos + 4; return true
            elseif s:sub(pos, pos + 4) == 'false' then pos = pos + 5; return false
            elseif s:sub(pos, pos + 3) == 'null' then pos = pos + 4; return nil
            else
                local num = s:match('^-?%d+%.?%d*[eE]?[-+]?%d*', pos)
                if not num or num == '' then error('json: unexpected ' .. c .. ' at ' .. pos) end
                pos = pos + #num; return tonumber(num)
            end
        end
        return val()
    end
    function json.decode(s) if type(s) ~= 'string' then return nil end; local ok, v = pcall(decode, s); if ok then return v end end
end

local function copy(v, seen)
    if type(v) ~= 'table' then
        if type(v) == 'function' then return nil end
        return v
    end
    seen = seen or {}
    if seen[v] then return nil end
    seen[v] = true
    local t = {}
    for k, x in pairs(v) do t[copy(k, seen)] = copy(x, seen) end
    seen[v] = nil
    return t
end

-- ---------------------------------------------------------------------------------------------------------------
-- The clock, the counters and running resource code
-- ---------------------------------------------------------------------------------------------------------------
local now = 0                         -- ms of game time
local overheadKB, overheadS = 0, 0    -- what the bench itself spends while resource code runs (sizes, copies)
local function count() return collectgarbage('count') end

local function newSide(name)
    return {
        name = name, ms = 0, kb = 0, errors = {}, errorList = {}, errorCount = 0, natives = {}, missing = {},
        sent = 0, sentBytes = 0, sentByName = {}, nui = 0, nuiBytes = 0, nuiSame = 0, nuiByType = {}, exportsCalled = 0,
        threads = {}, lastNui = {}, kvpWrites = 0,
    }
end
local serverSide = newSide('server')
local clientSides = {}

local depth = 0
local function enter(side, fn, ...)
    -- Time and garbage of the resource's own code; a nested call (an event raised inside a handler) counts once.
    if depth > 0 then return pcall(fn, ...) end
    depth = depth + 1
    local oKB, oS = overheadKB, overheadS
    local g0, t0 = count(), os.clock()
    local ok, r1, r2, r3 = pcall(fn, ...)   -- no table here: the bench must not add garbage of its own
    local t1, g1 = os.clock(), count()
    depth = depth - 1
    side.ms = side.ms + ((t1 - t0) - (overheadS - oS)) * 1000
    side.kb = side.kb + (g1 - g0) - (overheadKB - oKB)
    if not ok then
        side.errorCount = side.errorCount + 1
        local e = tostring(r1)
        if not side.errors[e] and #side.errorList < 8 then side.errors[e] = true; side.errorList[#side.errorList + 1] = e end
    end
    return ok, r1, r2, r3
end

local function resumeThread(co)
    local ok, err = coroutine.resume(co)
    if not ok then error(err, 0) end
end

local function overhead(fn, ...)
    local g0, t0 = count(), os.clock()
    local r = { fn(...) }
    overheadS = overheadS + (os.clock() - t0)
    overheadKB = overheadKB + (count() - g0)
    return unpack(r)
end

local function sizeOf(...)
    local n = select('#', ...)
    local args = {}
    for i = 1, n do args[i] = select(i, ...) end
    return #json.encode(args)
end

local function addThread(side, fn, delay)
    side.threads[#side.threads + 1] = { co = coroutine.create(fn), wake = now + (delay or 0) }
end

local function runThreads(side)
    local list = side.threads
    local i = 1
    while i <= #list do
        local th = list[i]
        if th.wake <= now then
            th.nextWait = 0
            enter(side, resumeThread, th.co)
            if coroutine.status(th.co) == 'dead' then
                table.remove(list, i)
                i = i - 1
            else
                th.wake = now + math.max(1, tonumber(th.nextWait) or 0)
            end
        end
        i = i + 1
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- The world: players, positions, storage
-- ---------------------------------------------------------------------------------------------------------------
local players = {}
local function playerAt(i)
    -- spread: each player walks around a spot of their own, 0.7 to 3 km apart; crowd: all within 30 m of one square
    local p = players[i]
    local t = now / 1000
    if LAYOUT == 'still' then return p.homeX, 60, p.homeZ end
    local r = LAYOUT == 'crowd' and 12 or 40
    return p.homeX + math.cos(t * 0.05 + i) * r, 60 + math.sin(t * 0.1 + i) * 0.5, p.homeZ + math.sin(t * 0.05 + i) * r
end
for i = 1, PLAYERS do
    local hx, hz
    if LAYOUT == 'crowd' then hx, hz = 500 + (i % 5) * 4, 500 + math.floor(i / 5) * 4
    else hx, hz = 500 + ((i - 1) % 5) * 700, 500 + math.floor((i - 1) / 5) * 900 end
    players[i] = { source = i, steamId = ('765611980000000%02d'):format(i), name = 'Player ' .. i, homeX = hx, homeZ = hz, entity = 1000 + i }
end

local vmeta
local function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, vmeta) end
vmeta = {
    __add = function(a, b) return vector3(a.x + b.x, a.y + b.y, a.z + b.z) end,
    __sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end,
    __len = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end,
    __index = function(t, k) if k == 1 then return rawget(t, 'x') elseif k == 2 then return rawget(t, 'y') elseif k == 3 then return rawget(t, 'z') end end,
}
local function pos(i) local x, y, z = playerAt(i); return vector3(x, y, z) end

local kvp = { server = {}, client = {} }
for i = 1, PLAYERS do kvp.client[i] = {} end

-- ---------------------------------------------------------------------------------------------------------------
-- Sandboxes
-- ---------------------------------------------------------------------------------------------------------------
local pendingServer, pendingClient = {}, {}
local handlers, nuiCallbacks, commands, exportsOf = {}, {}, {}, {}

local function readFile(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local s = f:read('*a'); f:close(); return s
end

-- Globals the resource sets itself (Config, D8Weight = D8Weight or {}, function D8Sit.x): never answered as natives.
OWN_GLOBALS = {}
local function scanOwn(src)
    for line in src:gmatch('[^\n]+') do
        local n = line:match('^%s*([%a_][%w_]*)%s*=[^=]') or line:match('^%s*function%s+([%a_][%w_]*)')
        if n then OWN_GLOBALS[n] = true end
    end
end

local function manifest()
    local m = { shared = {}, server = {}, client = {} }
    local src = assert(readFile(DIR .. 'resource.lua'), 'no resource.lua in ' .. DIR)
    local function add(list, v) for _, f in ipairs(type(v) == 'table' and v or { v }) do list[#list + 1] = f end end
    local env = setmetatable({}, { __index = function(_, k)
        return function(v)
            if k == 'shared_scripts' or k == 'shared_script' then add(m.shared, v)
            elseif k == 'server_scripts' or k == 'server_script' then add(m.server, v)
            elseif k == 'client_scripts' or k == 'client_script' then add(m.client, v)
            elseif k == 'config' then m.config = v end
        end
    end })
    local chunk = assert(loadstring(src, 'resource.lua'))
    setfenv(chunk, env); chunk()
    return m
end

local function newEnv(side, isServer, index)
    local env = {}
    local key = isServer and 'server' or ('client' .. index)
    handlers[key], nuiCallbacks[key], commands[key] = {}, {}, {}
    local store = isServer and kvp.server or kvp.client[index]
    local function native(name, fn)
        env[name] = function(...)
            side.natives[name] = (side.natives[name] or 0) + 1
            return fn(...)
        end
    end
    for _, k in ipairs({ 'type', 'tonumber', 'tostring', 'pairs', 'ipairs', 'next', 'select', 'pcall', 'xpcall', 'error',
        'assert', 'rawget', 'rawset', 'rawequal', 'rawlen', 'setmetatable', 'getmetatable', 'unpack', 'math', 'string',
        'table', 'coroutine', 'loadstring', 'load', 'collectgarbage' }) do env[k] = _G[k] end
    env.print = function() end
    env.os = { time = function() return 1766500000 + math.floor(now / 1000) end, clock = function() return now / 1000 end,
        date = os.date, difftime = os.difftime }
    env.json = json
    env.vector3 = vector3
    env._G = env
    env.Wait = function(ms)
        local co = coroutine.running()
        for _, t in ipairs(side.threads) do if t.co == co then t.nextWait = tonumber(ms) or 0 end end
        coroutine.yield()
    end
    env.CreateThread = function(fn) addThread(side, fn, 0) end
    env.SetTimeout = function(ms, fn) addThread(side, fn, tonumber(ms) or 0) end
    env.Citizen = { CreateThread = env.CreateThread, Wait = env.Wait, SetTimeout = env.SetTimeout }
    env.GetGameTimer = function() return math.floor(now) end
    env.GetCurrentResourceName = function() return RES end
    env.GetResourceState = function(r) return r == RES and 'started' or 'missing' end
    env.GetResourceMetadata = function() return nil end
    env.LoadResourceFile = function(res, path) if res ~= RES then return nil end; return readFile(DIR .. path) end
    env.GetConvar = function(_, def) return def end
    env.GetConvarInt = function(_, def) return def end
    local function on(name, fn) local h = handlers[key]; h[name] = h[name] or {}; table.insert(h[name], fn) end
    env.RegisterNetEvent = function(name, a, b)   -- (name), (name, fn) or (name, { rate, burst, maxBytes, args }, fn)
        local fn = type(a) == 'function' and a or b
        if type(fn) == 'function' then on(name, fn) end
    end
    env.AddEventHandler = on
    env.RegisterCommand = function(name, fn) commands[key][name] = fn end
    env.RegisterKeyMapping = function() end
    env.ExecuteCommand = function(cmd) local f = commands[key][cmd]; if f then f(0, {}, cmd) end end
    env.TriggerEvent = function(name, ...)
        local h = handlers[key][name]
        if h then local args = overhead(copy, { ... }); for _, fn in ipairs(h) do fn(unpack(args)) end end
    end
    env.exports = setmetatable({}, {
        __call = function(_, name, fn) exportsOf[key .. ':' .. name] = fn end,
        __index = function(_, res)
            return setmetatable({}, { __index = function(_, fnName)
                return function(...)
                    side.exportsCalled = side.exportsCalled + 1
                    if res == RES then
                        local f = exportsOf[key .. ':' .. fnName]
                        local args = { ... }
                        if type(args[1]) == 'table' and getmetatable(args[1]) ~= nil then table.remove(args, 1) end
                        if f then return f(unpack(args)) end
                    end
                    return nil
                end
            end })
        end,
    })
    env.SetResourceKvp = function(k, v) side.kvpWrites = side.kvpWrites + 1; store[k] = v end
    env.SetResourceKvpInt, env.SetResourceKvpFloat = env.SetResourceKvp, env.SetResourceKvp
    env.GetResourceKvp = function(k) return store[k] end
    env.GetResourceKvpString, env.GetResourceKvpInt, env.GetResourceKvpFloat = env.GetResourceKvp, env.GetResourceKvp, env.GetResourceKvp
    env.DeleteResourceKvp = function(k) side.kvpWrites = side.kvpWrites + 1; store[k] = nil end
    env.GetResourceKvpKeys = function() local t = {}; for k in pairs(store) do t[#t + 1] = k end; return t end

    local function sendCount(name, n, deliveries)
        side.sent = side.sent + deliveries
        side.sentBytes = side.sentBytes + (n + #name) * deliveries
        side.sentByName[name] = (side.sentByName[name] or 0) + deliveries
    end
    if isServer then
        native('GetPlayers', function() local t = {}; for i = 1, PLAYERS do t[i] = i end; return t end)
        native('GetPlayer', function(src)
            local i = tonumber(src); local p = players[i]
            if not p then return nil end
            local x, y, z = playerAt(i)
            return { source = i, id = i, name = p.name, steamId = p.steamId, entityId = p.entity, position = { x = x, y = y, z = z }, health = 100 }
        end)
        native('GetPlayerName', function(src) local p = players[tonumber(src)]; return p and p.name end)
        native('GetPlayerSteamId', function(src) local p = players[tonumber(src)]; return p and p.steamId end)
        native('IsPlayerAceAllowed', function() return false end)
        native('TriggerClientEvent', function(name, target, ...)
            local t = tonumber(target)
            local n = overhead(sizeOf, ...)
            local args = overhead(copy, { ... })
            local targets = {}
            if t == -1 then for i = 1, PLAYERS do targets[#targets + 1] = i end elseif players[t] then targets[1] = t end
            sendCount(name, n, #targets)
            for _, i in ipairs(targets) do pendingClient[#pendingClient + 1] = { i = i, name = name, args = args } end
        end)
        local function toPlayers(what) return function(target, msg) local t = tonumber(target); sendCount(what, #tostring(msg), t == -1 and PLAYERS or 1) end end
        native('SendChatMessage', toPlayers('chat'))
        native('Notify', toPlayers('notify'))
        native('GetWorldTime', function() local m = 3 * 1440 + 720 + now / 60000; return { day = 3, hour = math.floor(m / 60) % 24, minute = math.floor(m) % 60, totalMinutes = m } end)
        native('GetInventory', function() return nil end)
    else
        local me = players[index]
        native('PlayerPedId', function() return me.entity end)
        native('PlayerId', function() return index end)
        native('GetPlayerServerId', function() return index end)
        native('GetEntityCoords', function(ent)
            for i = 1, PLAYERS do if players[i].entity == ent then return pos(i) end end
            return pos(index)
        end)
        native('GetEntityHeading', function() if LAYOUT == 'still' then return 90 end; return (now / 100) % 360 end)
        native('GetActivePlayers', function() local t = {}; for i = 1, PLAYERS do t[i] = i end; return t end)
        native('GetPlayerPed', function(i) local p = players[tonumber(i) or index]; return p and p.entity or me.entity end)
        native('GetPlayerName', function(i) local p = players[tonumber(i) or index]; return p and p.name end)
        native('IsNuiFocused', function() return false end)
        native('SetNuiFocus', function() end)
        native('SendNUIMessage', function(msg)
            local s = overhead(json.encode, msg)
            side.nui = side.nui + 1; side.nuiBytes = side.nuiBytes + #s
            local t = type(msg) == 'table' and tostring(msg.type or msg.action or '?') or '?'
            side.nuiByType[t] = (side.nuiByType[t] or 0) + 1
            if side.lastNui[t] == s then side.nuiSame = side.nuiSame + 1 end
            side.lastNui[t] = s
        end)
        native('RegisterNUICallback', function(name, fn) nuiCallbacks[key][name] = fn end)
        native('TriggerServerEvent', function(name, ...)
            local n = overhead(sizeOf, ...)
            sendCount(name, n, 1)
            pendingServer[#pendingServer + 1] = { i = index, name = name, args = overhead(copy, { ... }) }
        end)
        native('GetWorldTime', function() return { day = 3, hour = 12, minute = 0 } end)
        native('GetLocalInventory', function() return nil end)
        native('GetTerrainHeight', function() return 60 end)
        native('GetRadarVoxels', function(radius, levels)
            -- As Day8Core: { cx, cy, cz, radius, size, levels = { size*size codes per level }, entities }. The codes
            -- depend on the blocks around the player only, so standing still gives the same grid.
            radius = math.max(4, math.min(32, math.floor(tonumber(radius) or 16)))
            levels = math.max(1, math.min(5, math.floor(tonumber(levels) or 3)))
            local x, y, z = playerAt(index)
            local cx, cz = math.floor(x), math.floor(z)
            local size = radius * 2 + 1
            local out = { cx = cx, cy = math.floor(y), cz = cz, radius = radius, size = size, levels = {}, entities = {} }
            for l = 1, levels do
                local grid = {}
                for gz = 0, size - 1 do
                    for gx = 0, size - 1 do
                        local wx, wz = cx - radius + gx, cz - radius + gz
                        grid[gz * size + gx + 1] = ((wx * 7 + wz * 13) % 23 == 0) and 1 or (((wx + wz) % 41 == 0) and 3 or 0)
                    end
                end
                out.levels[l] = grid
            end
            for i = 1, PLAYERS do
                if i ~= index then
                    local px, py, pz = playerAt(i)
                    if math.abs(px - x) <= radius and math.abs(pz - z) <= radius then
                        out.entities[#out.entities + 1] = { id = players[i].entity, type = 'player', name = players[i].name, x = px, y = py, z = pz, yaw = 0, hostile = false, isPlayer = true }
                    end
                end
            end
            return out
        end)
    end

    setmetatable(env, { __index = function(t, k)
        if type(k) == 'string' and k:match('^[A-Z]') and not OWN_GLOBALS[k] then
            local fn = function() side.natives[k] = (side.natives[k] or 0) + 1; side.missing[k] = true; return nil end
            rawset(t, k, fn)
            return fn
        end
        return nil
    end })
    return env, key
end

local function loadFiles(env, files)
    for _, f in ipairs(files) do
        local src = readFile(DIR .. f)
        if src then
            scanOwn(src)
            local chunk, err = loadstring(src, '@' .. RES .. '/' .. f)
            if not chunk then error(err) end
            setfenv(chunk, env)
            chunk()
        end
    end
end

local function fire(side, key, env, name, src, ...)
    local h = handlers[key][name]
    if not h then return end
    local args = { ... }
    for _, fn in ipairs(h) do
        enter(side, function() rawset(env, 'source', src); fn(unpack(args)); rawset(env, 'source', nil) end)
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Start
-- ---------------------------------------------------------------------------------------------------------------
collectgarbage('collect')
collectgarbage('stop')

local m = manifest()
local cfgFiles = { 'config.default.lua' }
if m.config then cfgFiles[#cfgFiles + 1] = m.config end
local function list(...) local t = {}; for _, l in ipairs({ ... }) do for _, f in ipairs(l) do t[#t + 1] = f end end; return t end

for _, f in ipairs(list(cfgFiles, m.shared, m.server, m.client)) do local src = readFile(DIR .. f); if src then scanOwn(src) end end
local serverEnv, sKey = newEnv(serverSide, true)
enter(serverSide, loadFiles, serverEnv, list(cfgFiles, m.shared, m.server))
local clientEnvs = {}
for i = 1, PLAYERS do
    local side = newSide('client' .. i)
    clientSides[i] = side
    local env, key = newEnv(side, false, i)
    clientEnvs[i] = { env = env, key = key, side = side }
    enter(side, loadFiles, env, list(cfgFiles, m.shared, m.client))
end
fire(serverSide, sKey, serverEnv, 'onResourceStart', nil, RES)
for i = 1, PLAYERS do
    local c = clientEnvs[i]
    fire(c.side, c.key, c.env, 'onClientResourceStart', nil, RES)
    fire(c.side, c.key, c.env, 'playerSpawned', nil, {})
end

local timed = {}
local B = {
    at = function(ms, fn) timed[#timed + 1] = { t = ms, fn = fn } end,
    server = serverEnv,
    client = function(i) return clientEnvs[i].env end,
    press = function(i, cmd) local c = clientEnvs[i]; local f = commands[c.key][cmd]; if f then enter(c.side, f, 0, {}, cmd) end end,
    nuiCallback = function(i, name, data)
        local c = clientEnvs[i]; local f = nuiCallbacks[c.key][name]
        if f then enter(c.side, f, data or {}, function() end) end
    end,
    clientEvent = function(i, name, ...) local c = clientEnvs[i]; fire(c.side, c.key, c.env, name, nil, ...) end,
    serverEvent = function(i, name, ...) fire(serverSide, sKey, serverEnv, name, i, ...) end,
    players = PLAYERS,
}
if SCENARIO then local sc = assert(loadfile(SCENARIO)); sc()(B) end
table.sort(timed, function(a, b) return a.t < b.t end)

-- ---------------------------------------------------------------------------------------------------------------
-- Run
-- ---------------------------------------------------------------------------------------------------------------
local CLIENT_FRAME, SERVER_TICK = 1000 / 60, 50
local nextServer, nextLoc, nextInv = 0, 5000, 20000
local endT = (SECONDS + 2) * 1000
local warm = 2000   -- the first two seconds (start-up) are not counted
local ti = 1
local base
local function snap(s) return { ms = s.ms, kb = s.kb, sent = s.sent, bytes = s.sentBytes, nui = s.nui, nuiBytes = s.nuiBytes, nuiSame = s.nuiSame, kvp = s.kvpWrites, ex = s.exportsCalled } end
local function snapshot()
    local s = { server = snap(serverSide), clients = {} }
    for i = 1, PLAYERS do s.clients[i] = snap(clientSides[i]) end
    return s
end

while now < endT do
    if not base and now >= warm then base = snapshot() end
    while timed[ti] and timed[ti].t + warm <= now do timed[ti].fn(B); ti = ti + 1 end
    for i = 1, PLAYERS do runThreads(clientEnvs[i].side) end
    if now >= nextLoc then
        nextLoc = nextLoc + 5000
        for i = 1, PLAYERS do local c = clientEnvs[i]; fire(c.side, c.key, c.env, 'playerLocationChanged', nil, { name = 'Wilderness' }) end
    end
    if now >= nextInv then
        nextInv = nextInv + 20000
        for i = 1, PLAYERS do local c = clientEnvs[i]; fire(c.side, c.key, c.env, 'inventoryChanged', nil, {}) end
    end
    local pc = pendingClient; pendingClient = {}
    for _, e in ipairs(pc) do local c = clientEnvs[e.i]; fire(c.side, c.key, c.env, e.name, nil, unpack(e.args)) end
    if now >= nextServer then
        nextServer = nextServer + SERVER_TICK
        local ps = pendingServer; pendingServer = {}
        for _, e in ipairs(ps) do fire(serverSide, sKey, serverEnv, e.name, e.i, unpack(e.args)) end
        runThreads(serverSide)
    end
    now = now + CLIENT_FRAME
    if collectgarbage('count') > 400000 then collectgarbage('collect'); collectgarbage('stop') end
end

local fin = snapshot()
local secs = (now - warm) / 1000
local function per(a, b) return (a - b) / secs end
local function top(t, n)
    local l = {}
    for k, v in pairs(t) do l[#l + 1] = { k, v } end
    table.sort(l, function(a, b) return a[2] > b[2] end)
    local out = {}
    for i = 1, math.min(n, #l) do out[i] = ('%s %.2f/s'):format(l[i][1], l[i][2] / secs) end
    return out
end
local out = { resource = RES, players = PLAYERS, layout = LAYOUT, seconds = math.floor(secs + 0.5), scenario = SCENARIO and SCENARIO:match('[^/]+$') or 'idle' }
local f, b = fin.server, base.server
out.server = { ms = per(f.ms, b.ms), kb = per(f.kb, b.kb), events = per(f.sent, b.sent), bytes = per(f.bytes, b.bytes),
    kvp = per(f.kvp, b.kvp), exports = per(f.ex, b.ex), threads = #serverSide.threads, errors = serverSide.errorCount,
    errorList = serverSide.errorList, sentTop = top(serverSide.sentByName, 4) }
local c = { ms = 0, kb = 0, events = 0, bytes = 0, nui = 0, nuiBytes = 0, nuiSame = 0, kvp = 0, exports = 0, errors = 0, threads = 0 }
local byType, byName = {}, {}
for i = 1, PLAYERS do
    local fc, bc = fin.clients[i], base.clients[i]
    for k, v in pairs({ ms = per(fc.ms, bc.ms), kb = per(fc.kb, bc.kb), events = per(fc.sent, bc.sent), bytes = per(fc.bytes, bc.bytes),
        nui = per(fc.nui, bc.nui), nuiBytes = per(fc.nuiBytes, bc.nuiBytes), nuiSame = per(fc.nuiSame, bc.nuiSame),
        kvp = per(fc.kvp, bc.kvp), exports = per(fc.ex, bc.ex) }) do c[k] = c[k] + v / PLAYERS end
    c.errors = c.errors + clientSides[i].errorCount
    c.threads = c.threads + #clientSides[i].threads / PLAYERS
    for k, v in pairs(clientSides[i].nuiByType) do byType[k] = (byType[k] or 0) + v / PLAYERS end
    for k, v in pairs(clientSides[i].sentByName) do byName[k] = (byName[k] or 0) + v / PLAYERS end
end
c.errorList = clientSides[1] and clientSides[1].errorList
c.nuiTop, c.sentTop = top(byType, 4), top(byName, 4)
out.client = c
local nat, miss = {}, {}
local function addNat(side, w) for k, v in pairs(side.natives) do nat[k] = (nat[k] or 0) + v * w end; for k in pairs(side.missing) do miss[k] = true end end
addNat(serverSide, 1); for i = 1, PLAYERS do addNat(clientSides[i], 1 / PLAYERS) end
out.natives = top(nat, 6)
out.missing = {}
for k in pairs(miss) do out.missing[#out.missing + 1] = k end
table.sort(out.missing)
if os.getenv('BENCH_FLAT') then
    -- key=value lines for tests: server.ms=..., client.nui=...
    for _, side in ipairs({ 'server', 'client' }) do
        for k, v in pairs(out[side]) do if type(v) == 'number' then io.write(side, '.', k, '=', ('%.6f'):format(v), '\n') end end
    end
else
    io.write(json.encode(out), '\n')
end
