-- d8-concrete: the server's answers about curing concrete (stub natives).
-- Run from the repository root: luajit tests/d8-concrete_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-concrete/'
print = function() end

-- ---- the world ----
local handlers, toClient, threads, ms = {}, {}, {}, 0
local world = {}          -- 'x:y:z' -> block state
local players = { [1] = { source = 1, name = 'Ann', position = { x = 10.5, y = 40, z = 12.5 } } }
function RegisterNetEvent(name, opts, fn) handlers[name] = fn or opts end
function AddEventHandler(name, fn) handlers[name] = fn end
function RegisterCommand() end
function TriggerClientEvent(name, target, data) toClient[#toClient + 1] = { name = name, target = target, data = data } end
function GetCurrentResourceName() return 'd8-concrete' end
function exports() end
function SendChatMessage() end
function Notify() end
function CreateThread(fn) threads[#threads + 1] = coroutine.create(fn) end
function Wait() coroutine.yield() end
function GetGameTimer() return ms end
function GetWorldTime() return 1, 8, 0 end
function GetPlayer(src) return players[src] end
function GetPlayerSteamId(src) return 'Steam_' .. src end
function IsPlayerAceAllowed() return false end
function GetBlockState(x, y, z) return world[x .. ':' .. y .. ':' .. z] or { isAir = true } end
function GetBlockTypeInfo(name) return { name = name, maxDamage = 1500 } end
function SetBlock() return true end
function SetBlockDamage() return true end
function GetResourceKvp() return nil end
function SetResourceKvp() return true end
function DeleteResourceKvp() return true end
function GetResourceKvpKeys() return {} end

for _, f in ipairs({ 'config.default.lua', 'shared/rules.lua', 'server/queue.lua', 'server/cure.lua', 'server/main.lua' }) do
    assert(loadfile(R .. f))()
end
for _, th in ipairs(threads) do assert(coroutine.resume(th)) end   -- each waits
assert(coroutine.resume(threads[1]))                               -- natives found, the cure loop runs

-- a player pours concrete next to her and another far away
world['10:40:11'] = { name = 'concreteShapes:cube', isAir = false, damage = 0, maxDamage = 1500, rotation = 0 }
world['600:40:600'] = { name = 'concreteShapes:cube', isAir = false, damage = 0, maxDamage = 1500, rotation = 0 }
handlers['blockPlaced'](1, { x = 10, y = 40, z = 11, name = 'concreteShapes:cube', rotation = 0 })
handlers['blockPlaced'](1, { x = 600, y = 40, z = 600, name = 'concreteShapes:cube', rotation = 0 })

local function ask(src, x, y, z)
    source = src
    handlers['d8-concrete:query'](x, y, z)
    return toClient[#toClient] and toClient[#toClient].data
end

local a = ask(1, 10, 40, 11)
check(a and a.curing == true and a.stage == 'Wet', 'the concrete she looks at: wet and curing')
a = ask(1, 600, 40, 600)
check(a and a.curing == false, 'concrete 800 m away is not told about (no map of where people build)')
players[2] = { source = 2, name = 'Bo' }
a = ask(2, 10, 40, 11)
check(a and a.curing == false, 'a player without a known position is not told either')

io.write(('d8-concrete_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
