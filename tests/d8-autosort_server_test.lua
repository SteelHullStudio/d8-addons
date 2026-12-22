-- d8-autosort: the server sort on stub natives (what fits in a full box, the boxes it may use, Day8Core's arguments).
-- Run from the repository root: luajit tests/d8-autosort_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-autosort/'
print = function() end

-- ---- the world ----
local handlers, toClient, taken, refunds, lootAsked = {}, {}, {}, {}, {}
local players = { [1] = { source = 1, entityId = 101, name = 'Ann', position = { x = 10, y = 40, z = 10 } } }
local boxes = {}          -- 'x:y:z' -> { room = n, added = { [name] = n } }
local listed = {}         -- what GetNearbyContainers lists
function RegisterNetEvent(name, opts, fn) handlers[name] = fn or opts end
function AddEventHandler(name, fn) handlers[name] = fn end
function TriggerClientEvent(name, target, data) toClient[#toClient + 1] = { name = name, target = target, data = data } end
function GetCurrentResourceName() return 'd8-autosort' end
function exports() end
function SendChatMessage() end
function Notify() end
local now = 0
function GetGameTimer() return now end
function GetPlayer(src) return players[src] end
function GetPlayerSteamId(src) return src == 1 and 'Steam_76561190000000001' or nil end
function GetNearbyContainers() return listed end
-- one argument: { x, y, z } or an entity id
function GetLootContainerItems(target, extra)
    lootAsked[#lootAsked + 1] = { target = target, extra = extra }
    if type(target) ~= 'table' then return nil end
    if target.x == 12 and target.y == 40 and target.z == 10 then return { { slot = 0, name = 'resourceForgedIron', count = 3 } } end
    return nil
end
-- { steamId, isLandClaim, isDoorLock } or nil
function GetBlockOwner(x, y, z)
    if x == 12 then return { steamId = 'Steam_76561190000000001', isLandClaim = false, isDoorLock = true } end
    if x == 13 then return { steamId = 'Steam_76561190000000001', isLandClaim = true, isDoorLock = false } end
    return nil
end
-- how many went in: 0 when the box is full
function AddContainerItem(x, y, z, name, count, quality)
    local b = boxes[x .. ':' .. y .. ':' .. z]
    if not b then return 0 end
    local n = math.min(count, b.room)
    b.room = b.room - n
    b.added[name] = (b.added[name] or 0) + n
    return n
end
function TakeItem(src, name, count, cb) taken[#taken + 1] = { name = name, count = count }; cb(true) end
function GiveItem(src, name, count, quality) refunds[#refunds + 1] = { name = name, count = count, quality = quality } end
GetEntityCoords = nil    -- servers have no GetEntityCoords

for _, f in ipairs({ 'config.default.lua', 'shared/rules.lua', 'server/main.lua' }) do assert(loadfile(R .. f))() end
local sort = handlers['d8-autosort:executeSort']
check(type(sort) == 'function', 'the sort request is registered')

-- the player's own wood box: room for 3 more; a locked iron box of hers (its lock says so, the list has no owner);
-- a locked box of someone else in her land claim
listed = {
    { x = 11, y = 40, z = 10, name = 'cntStorageChest', label = 'Wood', locked = false, owner = 'Steam_76561190000000001',
      items = { { name = 'resourceWood', count = 50, quality = 1, slot = 0 } } },
    { x = 12, y = 40, z = 10, name = 'cntStorageChest', label = 'Storage', locked = true },
    { x = 13, y = 40, z = 10, name = 'cntStorageChest', label = 'Iron', locked = true, items = {} },
}
boxes['11:40:10'] = { room = 3, added = {} }
boxes['12:40:10'] = { room = 100, added = {} }
boxes['13:40:10'] = { room = 100, added = {} }

source = 1
sort({ { name = 'resourceWood', count = 10, quality = 1 }, { name = 'resourceForgedIron', count = 4, quality = 1 } }, { mode = 'existing' })

check(lootAsked[1] and type(lootAsked[1].target) == 'table' and lootAsked[1].target.x == 12 and lootAsked[1].extra == nil,
    'GetLootContainerItems gets the box position as one table')
check(boxes['12:40:10'].added.resourceForgedIron == 4, 'the iron goes into her locked box: its items and its lock owner were read right')
check((boxes['13:40:10'].added.resourceForgedIron or 0) == 0, 'not into a locked box that only stands in her land claim')
check(boxes['11:40:10'].added.resourceWood == 3, 'three wood fit in the nearly full box')
local woodBack = 0
for _, r in ipairs(refunds) do if r.name == 'resourceWood' then woodBack = woodBack + r.count end end
check(woodBack == 7, 'the seven that did not fit come back to her (got ' .. woodBack .. ')')
local summary = toClient[#toClient]
check(summary and summary.name == 'd8-autosort:sortSummary' and summary.data.totalItems == 7 and summary.data.containerCount == 2,
    'the summary counts what was really moved: 7 items into 2 boxes')

-- a full box: nothing in, everything back
now = now + 5000                 -- past the sort cooldown
boxes['11:40:10'].room = 0
refunds, toClient = {}, {}
listed = { listed[1] }
sort({ { name = 'resourceWood', count = 5, quality = 1 } }, { mode = 'existing' })
check(#refunds == 1 and refunds[1].count == 5, 'a full box: all five come back')
check(toClient[#toClient].data.totalItems == 0, 'and the summary says nothing moved')

-- a player who has not spawned yet: no position, no boxes, no error
now = now + 5000
players[2] = { source = 2, entityId = -1, name = 'Bo', position = { x = 0, y = 0, z = 0 } }
source = 2
toClient = {}
local ok, err = pcall(sort, { { name = 'resourceWood', count = 5 } }, {})
check(ok, 'a player still loading in: no error (' .. tostring(err) .. ')')
check(toClient[1] and toClient[1].data.containerCount == 0, 'and no boxes')

io.write(('d8-autosort_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
