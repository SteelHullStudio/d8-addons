-- d8-minimap: blips from GetMapBlips, and the nearby-player list of the server (stub natives).
-- Run from the repository root: luajit tests/d8-minimap_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-minimap/'
print = function() end

-- ==== client: the HUD loop ====
local nui, toServer, threads, now = {}, {}, {}, 0
local blipReads = 0
function RegisterNetEvent() end
function AddEventHandler() end
function RegisterNUICallback() end
function RegisterCommand() end
function RegisterKeyMapping() end
function exports() end
function GetCurrentResourceName() return 'd8-minimap' end
function SetNuiFocus() end
function IsNuiFocused() return false end
function SendNUIMessage(m) nui[#nui + 1] = m end
function TriggerServerEvent(name) toServer[#toServer + 1] = name end
function CreateThread(fn) threads[#threads + 1] = coroutine.create(fn) end
function Wait(ms) now = now + ms; coroutine.yield() end
function GetGameTimer() return now end
function PlayerPedId() return 7 end
function GetEntityCoords() return { x = 100, y = 40, z = 200 } end
function GetEntityHeading() return 90 end
function GetRadarVoxels() return { cx = 100, cy = 40, cz = 200, radius = 2, size = 5, levels = { {} } } end
-- Day8Core has GetMapBlips; there is no GetBlips
function GetMapBlips()
    blipReads = blipReads + 1
    return { { id = 'trader', label = 'Trader Rekt', icon = 'ui_game_symbol_map_trader', x = 120, y = 41, z = 230, color = { 0.2, 0.5, 1 } } }
end
assert(loadfile(R .. 'config.default.lua'))()
assert(loadfile(R .. 'client/main.lua'))()
local hud = threads[1]
local function tick() assert(coroutine.resume(hud)) end
tick()           -- waits 800 ms
tick()           -- settings pushed, then the first refresh wait
tick()           -- first frame
local frame
for i = #nui, 1, -1 do if nui[i].type == 'minimapTick' then frame = nui[i] break end end
check(frame ~= nil, 'the HUD sends a frame')
check(frame and #frame.blips == 1 and frame.blips[1].id == 'trader' and frame.blips[1].x == 120, 'the frame carries the blips from GetMapBlips')
check(frame and frame.blips[1].color[3] == 1, 'with their colour as Day8Core gives it ({ r, g, b })')
for _ = 1, 4 do tick() end   -- four more frames within a second
check(blipReads == 1, 'GetMapBlips is read once a second, not every frame (read ' .. blipReads .. ' times)')
for _ = 1, 4 do tick() end
check(blipReads == 2, 'and again after a second')

-- ==== server: who is near whom ====
local players = {}
local sent, srvThreads = {}, {}
function GetPlayers() local t = {} for src in pairs(players) do t[#t + 1] = src end table.sort(t) return t end
function GetPlayer(src) return players[src] end
function GetPlayerName(src) return players[src] and players[src].name end
function TriggerClientEvent(name, target, list) sent[#sent + 1] = { name = name, target = target, list = list } end
function CreateThread(fn) srvThreads[#srvThreads + 1] = coroutine.create(fn) end
GetEntityCoords = nil      -- servers have no GetEntityCoords
local handlers = {}
function RegisterNetEvent(name, opts, fn) handlers[name] = fn or opts end
assert(loadfile(R .. 'config.default.lua'))()
assert(loadfile(R .. 'server/main.lua'))()
players[1] = { source = 1, entityId = 101, name = 'Ann', position = { x = 40, y = 40, z = 30 } }
players[2] = { source = 2, entityId = 102, name = 'Bo', position = { x = 90, y = 40, z = 60 } }
players[3] = { source = 3, entityId = -1, name = 'Cy (loading)', position = { x = 0, y = 0, z = 0 } }   -- not spawned yet
players[4] = { source = 4, entityId = 104, name = 'Di' }                                              -- no position at all
local ok, err = coroutine.resume(srvThreads[1])          -- waits
ok, err = coroutine.resume(srvThreads[1])                -- one broadcast
check(ok, 'the broadcast runs without GetEntityCoords (' .. tostring(err) .. ')')
check(coroutine.status(srvThreads[1]) == 'suspended', 'and the broadcast thread stays alive')
local forAnn
for _, s in ipairs(sent) do if s.target == 1 then forAnn = s.list end end
local names = {}
for _, p in ipairs(forAnn or {}) do names[#names + 1] = p.name end
check(forAnn and #forAnn == 1 and forAnn[1].name == 'Bo', 'Ann sees Bo, not the player still loading at the middle of the map (' .. table.concat(names, ', ') .. ')')
local toLoading = false
for _, s in ipairs(sent) do if s.target == 3 or s.target == 4 then toLoading = true end end
check(not toLoading, 'players without a position get no list')
source = 1
sent = {}
handlers['d8-minimap:requestPlayers']()
check(#sent == 1 and sent[1].target == 1 and #sent[1].list == 1, 'asking for the list right away gives the same answer')

io.write(('d8-minimap_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
