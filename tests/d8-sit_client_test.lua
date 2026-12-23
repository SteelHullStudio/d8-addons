-- d8-sit: the client script on stub natives (G and /sit, and Sit, Lie down and Stand up in orp-target's menu).
-- Run from the repository root: luajit tests/d8-sit_client_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

-- ---- stub natives ----
local handlers, netHandlers, commands, toServer, printed = {}, {}, {}, {}, {}
local aim = nil
function RegisterNetEvent(name, fn) netHandlers[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end
function RegisterCommand(name, fn) commands[name] = fn end
function RegisterKeyMapping() end
local threads, now, mods, controls = {}, 0, {}, {}
local stats = { health = 60, maxHealth = 100, food = 80, water = 80 }
function CreateThread(fn) threads[#threads + 1] = coroutine.create(fn) end
function Wait(ms) coroutine.yield(ms) end
function GetGameTimer() return now end
function GetPlayerStats() return stats end
function SetStatModifier(id, stat, mult, seconds, add) mods[id] = add; return true end
function ClearStatModifier(id) mods[id] = nil; return true end
function RemoveStatModifier(id) mods[id] = nil; return true end
function IsControlPressed(_, c) return controls[c] == true end
function IsDisabledControlPressed(_, c) return controls[c] == true end
function GetLocalPlayerCVar(n) return n == '.legHurtDurationDisplay' and 300 or 0 end
-- one frame every 50 ms of the game's clock
local function run(ms) for _ = 1, ms / 50 do now = now + 50; for _, t in ipairs(threads) do if coroutine.status(t) ~= 'dead' then assert(coroutine.resume(t)) end end end end
function TriggerServerEvent(name, ...) toServer[#toServer + 1] = { name = name, args = { ... } } end
function GetCurrentResourceName() return 'd8-sit' end
function PlayerPedId() return 1 end
function GetEntityHeading() return 90 end
function GetEntityCoords() return { x = 0, y = 0, z = 0 } end
function GetAimTarget() return aim end
print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, ' ') end

-- exports as Day8 has them: exports('Name', fn) offers one, exports['res']:Name(...) calls one in a running resource
local own, running = {}, {}
exports = setmetatable({}, {
    __call = function(_, name, fn) own[name] = fn end,
    __index = function(_, res)
        return setmetatable({}, { __index = function(_, fnName)
            return function(_, ...)
                local r = running[res]
                if not r then error("no running client resource '" .. res .. "' (for export " .. fnName .. ")") end
                if not r[fnName] then error("client resource '" .. res .. "' has no export '" .. fnName .. "'") end
                return r[fnName](...)
            end
        end })
    end,
})

-- orp-target as 0.3.3 offers it: options by id (the same id again replaces one)
local options, added = {}, 0
local orpTarget = { AddGlobalBlockOption = function(opt) added = added + 1; options[opt.id] = opt; return true end }

for _, f in ipairs({ 'resources/d8-sit/config.default.lua', 'resources/d8-sit/shared/matcher.lua', 'resources/d8-sit/shared/furniture.lua',
                     'resources/d8-sit/client/main.lua' }) do
    assert(loadfile(f))()
end
check(own.SitAt and own.TrySit and own.StandUp and own.IsSitting, 'the client exports are still there')

local function hit(block, x, y, z) return { kind = 'block', block = block, name = block, distance = 2, pos = { x = x + 0.4, y = y + 0.6, z = z + 0.5 }, blockPos = { x = x, y = y, z = z } } end
local chair, bunk, couch, wall = hit('officeChair01Black', 10, 41, 20), hit('bunkBedMade', 12, 41, 20), hit('couchUglyLargeBrown', 14, 41, 20), hit('concreteBlock', 16, 41, 20)
local zombie = { kind = 'entity', entityType = 'zombie', entityId = 7, distance = 2 }
local function shows(id, h) return options[id].canInteract(h) == true end
local function last() return toServer[#toServer] end

-- ---- orp-target not running yet: nothing happens, nothing breaks ----
handlers.onClientResourceStart('d8-sit', false)
check(added == 0 and #printed == 0, 'd8-sit starts before orp-target: no options yet, no error')

-- ---- orp-target starts: Sit, Lie down, Stand up ----
running['orp-target'] = orpTarget
handlers.onClientResourceStart('orp-target', false)
check(added == 3 and options['d8-sit:sit'] and options['d8-sit:lie'] and options['d8-sit:stand'], 'orp-target starts: three options, ids start with d8-sit:')
check(options['d8-sit:sit'].label == 'Sit' and options['d8-sit:lie'].label == 'Lie down' and options['d8-sit:stand'].label == 'Stand up', 'labels Sit, Lie down, Stand up')
check(options['d8-sit:sit'].distance == Config.MaxDistance, 'Sit and Lie down reach as far as G (Config.MaxDistance)')
check(type(options['d8-sit:sit'].action) == 'function' and type(options['d8-sit:sit'].canInteract) == 'function', 'each has canInteract and action')

check(shows('d8-sit:sit', chair) and not shows('d8-sit:lie', chair) and not shows('d8-sit:stand', chair), 'a chair: Sit, not Lie down')
check(shows('d8-sit:sit', bunk) and shows('d8-sit:lie', bunk), 'a bunk bed: Sit (on the edge) and Lie down')
check(shows('d8-sit:sit', couch) and shows('d8-sit:lie', couch), 'the long sofa: Sit and Lie down')
check(not shows('d8-sit:sit', wall) and not shows('d8-sit:lie', wall) and not shows('d8-sit:stand', wall), 'a concrete block: nothing')
check(not shows('d8-sit:sit', zombie) and not shows('d8-sit:lie', zombie), 'not a block: nothing')
check(not shows('d8-sit:sit', hit('chairFoldingMetalFoldedFallenArmy', 1, 1, 1)), 'a folded chair is no seat in the menu either')

-- ---- picking one asks the server for that block, as G does ----
local n = #toServer
options['d8-sit:sit'].action(chair)
check(#toServer == n + 1 and last().name == 'd8-sit:requestPose', 'Sit asks the server')
local a = last().args
check(a[1] == 'officeChair01Black' and a[2] == 10 and a[3] == 41 and a[4] == 20 and a[6] == 'sit', 'for the chair looked at, to sit')
options['d8-sit:lie'].action(bunk)
a = last().args
check(a[1] == 'bunkBedMade' and a[2] == 12 and a[6] == 'lie', 'Lie down asks to lie on the bed looked at')

-- ---- seated: only Stand up ----
netHandlers['d8-sit:poseState']({ active = true, pose = 'sit', pos = { x = 10.5, y = 41.45, z = 20.5 }, yaw = 180, blockName = 'officeChair01Black' })
check(not shows('d8-sit:sit', chair) and not shows('d8-sit:lie', bunk) and shows('d8-sit:stand', wall), 'seated: Sit and Lie down are gone, Stand up shows')
n = #toServer
options['d8-sit:sit'].action(chair)
check(#toServer == n, 'seated: a Sit picked from a menu opened before does nothing')
options['d8-sit:stand'].action(wall)
check(last().name == 'd8-sit:requestStand', 'Stand up asks the server to stand')
check(shows('d8-sit:sit', chair) and not shows('d8-sit:stand', chair), 'standing again: Sit back, Stand up gone')

-- ---- orp-target ensured: added again (same ids, so no doubles there) ----
handlers.onClientResourceStart('orp-target', true)
local ids = 0
for _ in pairs(options) do ids = ids + 1 end
check(added == 6 and ids == 3, 'orp-target ensured: the three options are added again under the same ids')

-- ---- G and /sit still go their own way ----
aim = couch
commands['+d8_sit']()
a = last().args
check(last().name == 'd8-sit:requestPose' and a[1] == 'couchUglyLargeBrown' and a[6] == nil, 'G on the sofa: asks the server, the server picks sit or lie')
aim = wall
n = #toServer
commands['sit']()
check(#toServer == n, '/sit at a concrete block: nothing asked')

-- ---- an orp-target without AddGlobalBlockOption (older than 0.3.3) ----
running['orp-target'] = { OpenMenu = function() end }
handlers.onClientResourceStart('orp-target', true)
handlers.onClientResourceStart('orp-target', true)
local said = 0
for _, line in ipairs(printed) do if line:find('older than 0.3.3', 1, true) then said = said + 1 end end
check(said == 1, 'an older orp-target: said once in the log, no error')

-- ---- EnableOrpTarget = false ----
running['orp-target'] = orpTarget
Config.EnableOrpTarget = false
local before = added
handlers.onClientResourceStart('orp-target', true)
check(added == before, 'EnableOrpTarget = false: nothing added to orp-target')

-- ---- resting, walking off and dying on a seat ----
local function sent(name) for i = #toServer, 1, -1 do if toServer[i].name == name then return toServer[i] end end end
function GetEntityCoords() return { x = 10.5, y = 41.45, z = 20.5 } end
local seatState = { active = true, pose = 'sit', pos = { x = 10.5, y = 41.45, z = 20.5 }, yaw = 180, blockName = 'officeChair01Black' }
toServer = {}
netHandlers['d8-sit:poseState'](seatState)
run(5000)
check(next(mods) == nil, 'no healing in the first seconds of a rest')
check(sent('d8-sit:injuries') and sent('d8-sit:injuries').args[1] == 300 and sent('d8-sit:injuries').args[2] == 0, 'the seconds left of a hurt leg go to the server')
run(7000)
check(mods['d8-sit:health'] == Config.Rest.HealthSit, 'after Rest.Delay: healing at the sitting rate')
stats.food = 5
run(500)
check(next(mods) == nil and sent('d8-sit:resting').args[1] == false, 'too hungry: the healing stops and the server hears it')
stats.food = 80
run(500)
check(mods['d8-sit:health'] ~= nil, 'fed again: it goes on')
stats.health = 100
run(500)
check(next(mods) == nil, 'in full health nothing is changed')
stats.health = 60
run(500)
toServer = {}
controls[32] = true
run(200)
check(sent('d8-sit:requestStand') and next(mods) == nil, 'W stands up and ends the healing')
netHandlers['d8-sit:poseState'](seatState)
toServer = {}
run(500)
check(not sent('d8-sit:requestStand'), 'a W still held while sitting down does not count')
controls[32] = nil
run(200)
controls[32] = true
run(200)
check(sent('d8-sit:requestStand'), 'let go and pressed again it does')
controls[32] = nil
netHandlers['d8-sit:poseState'](seatState)
run(500)
toServer = {}
stats.health = 0
run(500)
check(sent('d8-sit:died'), 'dying on a seat is reported')

io.write(('d8-sit_client_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
