-- d8-doors: auto-close and lockpicking on the server, with Day8Core's natives as they answer (stub natives).
-- Run from the repository root: luajit tests/d8-doors_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-doors/'
print = function() end

-- ---- the world ----
local handlers, toClient, notes, setOpenCalls, threads, now = {}, {}, {}, {}, {}, 0
local blocks = {}                        -- 'x:y:z' -> { name, open, locked, owner = { steamId, isLandClaim, isDoorLock } }
local function b(x, y, z) return blocks[x .. ':' .. y .. ':' .. z] end
local players = {
    [1] = { source = 1, entityId = 101, name = 'Ann', position = { x = 10.5, y = 40, z = 10.5 } },
    [2] = { source = 2, entityId = 102, name = 'Bo', position = { x = 10.5, y = 40, z = 11.5 } },
}
function RegisterNetEvent(name, opts, fn) handlers[name] = fn or opts end
function AddEventHandler(name, fn) handlers[name] = fn end
function RegisterCommand() end
function TriggerClientEvent(name, target, data) toClient[#toClient + 1] = { name = name, target = target, data = data } end
function TriggerEvent() end
function GetCurrentResourceName() return 'd8-doors' end
function exports() end
function SendChatMessage() end
function Notify(src, text) notes[#notes + 1] = { src = src, text = text } end
function CreateThread(fn) threads[#threads + 1] = coroutine.create(fn) end
function Wait(ms) coroutine.yield() end
function GetGameTimer() return now end
function GetPlayer(src) return players[src] end
function GetPlayerName(src) return players[src] and players[src].name end
function GetPlayerSteamId(src) return src == 1 and 'Steam_1' or 'Steam_2' end
function GetPlayerData() return nil end
function SetPlayerData() end
function TakeItem(src, item, n, cb) cb(true) end
-- the door natives
function IsDoorBlock(x, y, z) return b(x, y, z) ~= nil end
function IsDoorOpen(x, y, z) local d = b(x, y, z) return d and d.open end
function IsDoorLocked(x, y, z) local d = b(x, y, z) return d and d.locked end
function SetDoorOpen(x, y, z, open) setOpenCalls[#setOpenCalls + 1] = { x = x, z = z, open = open }; b(x, y, z).open = open; return true end
function SetDoorLocked(x, y, z, locked) b(x, y, z).locked = locked; return true end
function GetBlock(x, y, z) local d = b(x, y, z) return d and { x = x, y = y, z = z, name = d.name } or nil end
-- { steamId, isLandClaim, isDoorLock } or nil
function GetBlockOwner(x, y, z) local d = b(x, y, z) return d and d.owner end
GetEntityCoords = nil                    -- servers have no GetEntityCoords

for _, f in ipairs({ 'config.default.lua', 'server/main.lua' }) do assert(loadfile(R .. f))() end
local loop = threads[1]
assert(coroutine.resume(loop))           -- the auto-close loop waits

-- ==== auto-close: Day8Core's doorToggled(source, x, y, z, open) has no block name ====
blocks['10:40:12'] = { name = 'doorWoodPlainBlue', open = true }
blocks['14:40:12'] = { name = 'garageDoorMetal_v1', open = true }
handlers['doorToggled'](1, 10, 40, 12, true)
handlers['doorToggled'](1, 14, 40, 12, true)
now = now + 6000                         -- past AutoCloseSeconds
assert(coroutine.resume(loop))
local closed = {}
for _, c in ipairs(setOpenCalls) do if c.open == false then closed[c.x] = true end end
check(closed[10], 'an ordinary door closes by itself')
check(not closed[14], 'a garage door stays open: its name is read with GetBlock (the event has none)')

-- ==== lockpicking: GetBlockOwner answers a table ====
blocks['10:40:11'] = { name = 'doorWoodPlainBlue', open = false, locked = true, owner = { steamId = 'Steam_1', isLandClaim = false, isDoorLock = true } }
source = 1
handlers['d8-doors:startLockpick'](10, 40, 11)
check(notes[#notes] and notes[#notes].text == 'You own this door.', 'the owner trying to pick her own lock is told it is hers')
local opened = false
for _, m in ipairs(toClient) do if m.name == 'd8-doors:openLockpick' then opened = true end end
check(not opened, 'and no lockpick game opens for her')
source = 2
handlers['d8-doors:startLockpick'](10, 40, 11)
local game
for _, m in ipairs(toClient) do if m.name == 'd8-doors:openLockpick' and m.target == 2 then game = m.data end end
check(game and game.owned == true, 'someone else gets the lockpick game, on a door that is owned')

-- a player without a position: no GetEntityCoords to ask, no error
players[3] = { source = 3, entityId = 103, name = 'Cy' }
source = 3
local ok, err = pcall(handlers['d8-doors:startLockpick'], 10, 40, 11)
check(ok, 'no position: no error (' .. tostring(err) .. ')')

io.write(('d8-doors_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
