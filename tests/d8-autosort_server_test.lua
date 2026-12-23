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
-- what the bag holds, as Day8Core's GetInventory answers (checked against the server's own copy)
local bag = { { name = 'resourceWood', count = 6050, quality = 0, where = 'bag' }, { name = 'resourceForgedIron', count = 4, quality = 0, where = 'bag' },
    { name = 'gunHandgunT1Pistol', count = 3, quality = 5, where = 'bag' }, { name = 'gunHandgunT1Pistol', count = 1, quality = 6, where = 'belt' } }
function GetInventory(src, cb) cb(bag, 'game') end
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

-- a Day8Core that tells what it took: every item keeps its own quality and wear, in the box and on the way back
do
    local add, take, give = AddContainerItem, TakeItem, GiveItem
    local put, back, room = {}, {}, 2
    local function line(n, q, o) return ('%d Q%s %s %s'):format(n, tostring(q), tostring(o and o.durability), tostring(o and o.maxDurability)) end
    function AddContainerItem(_, _, _, _, n, q, o) if room <= 0 then return 0 end room = room - 1 put[#put + 1] = line(n, q, o) return n end
    function GiveItem(_, _, n, q, o) back[#back + 1] = line(n, q, o) return true end
    local answer
    function TakeItem(_, _, n, cb) cb(true, n, answer) end
    listed = { { x = 11, y = 40, z = 10, name = 'cntStorageChest', label = 'Guns', locked = false, owner = 'Steam_76561190000000001',
        items = { { name = 'gunHandgunT1Pistol', count = 1, quality = 1, slot = 0 }, { name = 'resourceWood', count = 1, quality = 0, slot = 1 } } } }
    source = 1
    now = now + 5000
    answer = { { name = 'gunHandgunT1Pistol', count = 1, quality = 2, durability = 0.4 }, { name = 'gunHandgunT1Pistol', count = 1, quality = 5, durability = 1, maxDurability = 0.8 },
        { name = 'gunHandgunT1Pistol', count = 1, quality = 3, durability = 0.1 } }
    sort({ { name = 'gunHandgunT1Pistol', count = 3, quality = 6 } }, { mode = 'existing' })
    check(table.concat(put, '; ') == '1 Q2 0.4 nil; 1 Q5 1 0.8', 'into the box with their own quality and wear, not with what the bag list said: ' .. table.concat(put, '; '))
    check(table.concat(back, '; ') == '1 Q3 0.1 nil', 'what did not fit comes back as worn as it was: ' .. table.concat(back, '; '))
    check(toClient[#toClient].data.totalItems == 2, 'the summary counts the two')
    now = now + 5000
    put, back, room = {}, {}, 5
    answer = { { name = 'resourceWood', count = 6000, quality = 0 }, { name = 'resourceWood', count = 50, quality = 0 } }
    sort({ { name = 'resourceWood', count = 6050, quality = 1 } }, { mode = 'existing' })
    check(table.concat(put, '; ') == '6050 Q1 nil nil', 'plain stacks in one go: ' .. table.concat(put, '; '))
    AddContainerItem, TakeItem, GiveItem = add, take, give
end

-- ==== the bag list from the player's game says what to sort, never more or better than the bag holds ====
do
    local add = AddContainerItem
    local put = {}
    function AddContainerItem(_, _, _, name, n, q) put[#put + 1] = ('%s %d Q%d'):format(name, n, q) return n end
    listed = { { x = 11, y = 40, z = 10, name = 'cntStorageChest', label = 'Mixed', locked = false, owner = 'Steam_76561190000000001',
        items = { { name = 'gunHandgunT1Pistol', count = 1, quality = 1, slot = 0 }, { name = 'resourceForgedIron', count = 1, quality = 0, slot = 1 },
                  { name = 'ammo9mmBulletBall', count = 1, quality = 0, slot = 2 } } } }
    source = 1
    now = now + 5000
    taken = {}
    bag = { { name = 'gunHandgunT1Pistol', count = 1, quality = 2, where = 'bag' }, { name = 'gunHandgunT1Pistol', count = 1, quality = 6, where = 'belt' },
            { name = 'resourceForgedIron', count = 4, quality = 0, where = 'bag' } }
    sort({ { name = 'gunHandgunT1Pistol', count = 1, quality = 6 }, { name = 'resourceForgedIron', count = 50, quality = 1 },
           { name = 'ammo9mmBulletBall', count = 500, quality = 1 } }, { mode = 'existing' })
    local got = table.concat(put, '; ')
    check(got:find('gunHandgunT1Pistol 1 Q2', 1, true) ~= nil, 'a pistol claimed as quality 6 goes in with the quality 2 it has in the bag: ' .. got)
    local asked = {}
    for _, t in ipairs(taken) do asked[t.name] = (asked[t.name] or 0) + t.count end
    check(asked.resourceForgedIron == 4, '50 iron claimed, 4 in the bag: only 4 are asked for (' .. tostring(asked.resourceForgedIron) .. ')')
    check(asked.ammo9mmBulletBall == nil, 'ammo the bag does not hold is not asked for at all')
    AddContainerItem = add
end

io.write(('d8-autosort_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
