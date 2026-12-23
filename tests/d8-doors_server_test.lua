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
local picks = { [1] = 0, [2] = 3, [3] = 3, [4] = 0 }   -- lockpicks each player carries
local taken = 0
function GetItemCount(src, item, cb) cb(item == 'resourceLockPick' and (picks[src] or 0) or 0) end
function TakeItem(src, item, n, cb)
    if item == 'resourceLockPick' and (picks[src] or 0) >= n then picks[src] = picks[src] - n; taken = taken + n; cb(true) else cb(false) end
end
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

-- a player without a position: no GetEntityCoords to ask, no error, and no game
players[3] = { source = 3, entityId = 103, name = 'Cy' }
source = 3
local before = #toClient
local ok, err = pcall(handlers['d8-doors:startLockpick'], 10, 40, 11)
check(ok, 'no position: no error (' .. tostring(err) .. ')')
check(#toClient == before, 'no position: no lockpick game either')

-- ==== only with a lockpick on you, and the server judges every strike ====
local function lastTo(src, name)
    for k = #toClient, 1, -1 do local m = toClient[k] if m.target == src and m.name == name then return m.data end end
end
blocks['20:40:11'] = { name = 'doorWoodPlainBlue', open = false, locked = true }
players[4] = { source = 4, entityId = 104, name = 'Di', position = { x = 20.5, y = 40, z = 12.5 } }
source = 4
before = #toClient
handlers['d8-doors:startLockpick'](20, 40, 11)
check(lastTo(4, 'd8-doors:openLockpick') == nil, 'without a lockpick the game does not open')
check(notes[#notes] and notes[#notes].text == 'You need a lockpick.', 'and the player is told why')

-- a game that just says "unlocked" (or "a pin broke") without playing gets nothing
picks[4] = 2
handlers['d8-doors:startLockpick'](20, 40, 11)
game = lastTo(4, 'd8-doors:openLockpick')
check(game ~= nil and type(game.sweetStart) == 'number', 'with a lockpick the game opens, the sweet spot chosen by the server')
for _, ev in ipairs({ 'd8-doors:pickComplete', 'd8-doors:pickBreak' }) do
    if handlers[ev] then pcall(handlers[ev], game.token) end
end
check(blocks['20:40:11'].locked == true, '"unlocked" sent without playing leaves the door locked')

-- the needle as the server works it out; find a moment inside and one outside the sweet spot
local needle = rawget(_G, 'D8DoorsNeedleAt')
check(type(needle) == 'function', 'the server knows where the needle is')
needle = needle or function() return -1 end
local width, speed = Config.Lockpick.SweetSpotWidth, Config.Lockpick.NeedleSpeed
-- a moment of the last second before upTo (the server takes strikes up to 1.5 s back)
local function find(sweet, pin, inside, upTo)
    for t = math.max(0, upTo - 1000), upTo, 5 do
        local p = needle(t, speed, pin)
        local isIn = p >= sweet and p <= sweet + width
        if isIn == inside then return t end
    end
end

-- a strike outside the sweet spot is a miss: one lockpick breaks, the door stays locked
now = now + 2000
local tMiss = find(game.sweetStart, 1, false, 2000)
handlers['d8-doors:strike'](game.token, tMiss)
local res = lastTo(4, 'd8-doors:pickResult')
check(res and res.hit == false and picks[4] == 1, 'a strike outside the sweet spot is a miss and costs a lockpick')
check(blocks['20:40:11'].locked == true, 'the door stays locked after a miss')

-- a strike "in the future" (later than the server's own clock allows) does not count
local sweet = res and res.sweetStart or game.sweetStart
now = now + 200                           -- only 200 ms of this pin have passed on the server
local tLate
for t = 400, 5000, 5 do local p = needle(t, speed, 1) if p >= sweet and p <= sweet + width then tLate = t break end end
handlers['d8-doors:strike'](game.token, tLate)
res = lastTo(4, 'd8-doors:pickResult')
check(res and res.hit == false, 'a strike stamped later than the server clock is not a hit')
check(lastTo(4, 'd8-doors:closeLockpick') ~= nil and picks[4] == 0, 'two misses: the attempt ends (MaxBreaks)')

-- a whole game played right: every pin set at a moment the needle was in the spot
picks[4] = 1
now = now + 13000                         -- past the cooldown
handlers['d8-doors:startLockpick'](20, 40, 11)
game = lastTo(4, 'd8-doors:openLockpick')
sweet = game.sweetStart
for pin = 1, Config.Lockpick.Pins do
    now = now + 3000
    local t = find(sweet, pin, true, 3000)
    handlers['d8-doors:strike'](game.token, t)
    res = lastTo(4, 'd8-doors:pickResult')
    if res and res.sweetStart then sweet = res.sweetStart end
end
check(res and res.done == true, 'all pins set: the server says the lock is open')
check(blocks['20:40:11'].locked == false and blocks['20:40:11'].open == true, 'and the door unlocks and opens')
check(picks[4] == 1, 'a clean pick costs no lockpick (ConsumeOnSuccess off)')

-- walking away in the middle of a game ends it
blocks['20:40:11'].locked, blocks['20:40:11'].open = true, false
now = now + 13000
handlers['d8-doors:startLockpick'](20, 40, 11)
game = lastTo(4, 'd8-doors:openLockpick')
players[4].position = { x = 40, y = 40, z = 40 }
now = now + 1000
handlers['d8-doors:strike'](game.token, find(game.sweetStart, 1, true, 1000) or 0)
check(blocks['20:40:11'].locked == true, 'a strike from far away does not open the door')

io.write(('d8-doors_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
