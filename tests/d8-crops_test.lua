-- d8-crops: growth to harvest, the server's answer, and the client on a dedicated server (stub natives).
-- Run from the repository root: luajit tests/d8-crops_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local R = 'resources/d8-crops/'
local printed = {}
print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, ' ') end

-- A crop as GetCropGrowthInfo reports it. The game's corn: plantedCorn1 -> plantedCorn2 -> plantedCorn3HarvestPlayer,
-- 63 minutes a stage (cropsGrowingMaster).
local STAGE = 63 * 60
local function corn(stage, remaining)
    local next = stage == 1 and 'plantedCorn2' or (stage == 2 and 'plantedCorn3HarvestPlayer' or nil)
    return { isCrop = true, blockName = stage == 3 and 'plantedCorn3HarvestPlayer' or ('plantedCorn' .. stage), label = 'Corn (Growing)',
             stage = stage, nextBlock = next, remainingSeconds = next and remaining or 0, totalSeconds = next and STAGE or 0,
             percent = next and math.floor((1 - remaining / STAGE) * 1000 + 0.5) / 10 or 100 }
end

-- ==== growth to harvest (shared/format.lua) ====
assert(loadfile(R .. 'shared/format.lua'))()
local pct, secs = D8Crops.Progress(corn(1, STAGE / 2))
check(pct == 25 and secs == STAGE / 2 + STAGE, 'seedling halfway: 25 % of the whole crop, its half stage and one more stage to harvest (' .. pct .. ', ' .. secs .. ')')
pct, secs = D8Crops.Progress(corn(2, STAGE / 2))
check(pct == 75 and secs == STAGE / 2, 'second stage halfway: 75 %, half a stage to harvest')
pct, secs = D8Crops.Progress(corn(1, STAGE))
check(pct == 0 and secs == 2 * STAGE, 'just planted: 0 %, two stages to harvest')
pct, secs = D8Crops.Progress(corn(2, 0))
check(pct == 99 and secs == 0, 'the last tick is due: 99 % (100 only when ripe), no time left')
pct, secs = D8Crops.Progress(corn(3, 0))
check(pct == 100 and secs == 0, 'ripe: 100 %')
pct, secs = D8Crops.Progress({ isCrop = true, stage = 1, nextBlock = 'myModCrop2', remainingSeconds = 30, totalSeconds = 0, percent = 40 })
check(pct == 40 and secs == 30, 'no stage length known: the game\'s own percent and time')
check(D8Crops.HarvestLabel(STAGE / 2 + STAGE) == 'Ready in 1h 34m' and D8Crops.HarvestLabel(0) == 'Any moment now', 'the time line counts to harvest')

-- ==== the server ====
local handlers, toClient, setInfo = {}, {}, 0
local serverCrops = {}
function RegisterNetEvent(name, opts, fn) handlers[name] = fn or opts end
function AddEventHandler(name, fn) handlers[name] = fn end
function TriggerClientEvent(name, target, data) toClient[#toClient + 1] = { name = name, target = target, data = data } end
function GetCurrentResourceName() return 'd8-crops' end
function exports() end
function GetCropGrowthInfo(x, y, z) return serverCrops[x .. ':' .. y .. ':' .. z] end
local positions = { [4] = { x = 11, y = 40, z = 21 } }
function GetPlayer(src) return positions[src] and { source = src, position = positions[src] } or nil end
function SetBlockInfo() setInfo = setInfo + 1 end        -- planned in Day8Core: d8-crops no longer calls it
function ClearBlockInfo() setInfo = setInfo + 1 end
assert(loadfile(R .. 'config.default.lua'))()
Config.EnableWorldBlockInfo = true                         -- an old config.lua that still has the option
assert(loadfile(R .. 'server/main.lua'))()
check(handlers['d8-crops:clearLabel'] == nil, 'the label clean-up event is gone with the label option')

serverCrops['10:40:20'] = corn(1, STAGE / 2)
source = 4
handlers['d8-crops:queryCrop'](10.4, 40.2, 20.9)
local a = toClient[#toClient]
check(a and a.target == 4 and a.data.isCrop and a.data.percent == 25 and a.data.remainingSeconds == STAGE * 1.5, 'server: the whole crop, 25 %, 1.5 stages to harvest')
check(a.data.x == 10 and a.data.y == 40 and a.data.z == 20, 'server: the answer says which block it is for')
check(a.data.timeLabel == 'Ready in 1h 34m' and a.data.stageLabel == 'Seedling' and a.data.label == 'Corn (Growing)', 'server: time to harvest, stage and name')
check(setInfo == 0, 'server: no SetBlockInfo or ClearBlockInfo, even with the old option on')
handlers['d8-crops:queryCrop'](1, 2, 3)
a = toClient[#toClient]
check(a.data.isCrop == false and a.data.x == 1 and a.data.z == 3, 'server: not a crop, for that block')
serverCrops['500:40:500'] = corn(1, STAGE / 2)
handlers['d8-crops:queryCrop'](500, 40, 500)
a = toClient[#toClient]
check(a.data.isCrop == false, 'server: a crop 700 m away is not told about (no farm map for a game that asks)')
source = 5
handlers['d8-crops:queryCrop'](10, 40, 20)
a = toClient[#toClient]
check(a.data.isCrop == false, 'server: a player without a known position is not told either')
source = 4

-- ==== the client of a player on a dedicated server ====
handlers, toClient = {}, {}
local commands, nui, toServer, now, aim, hud = {}, {}, {}, 0, nil, {}
local clientCrops = {}       -- what this game reads: every stage from its start, as GetCropGrowthInfo does remotely
local thread
function RegisterCommand(name, fn) commands[name] = fn end
function CreateThread(fn) thread = coroutine.create(fn) end
function Wait(ms) now = now + ms; coroutine.yield() end
function GetGameTimer() return now end
function IsNuiFocused() return false end
function SendNUIMessage(m) nui[#nui + 1] = m end
function TriggerServerEvent(name, ...) toServer[#toServer + 1] = { name = name, args = { ... } } end
function GetAimTarget() return aim end
function SetHudComponentVisible(part, visible) hud[#hud + 1] = { part = part, visible = visible } end
function GetCropGrowthInfo(x, y, z) return clientCrops[x .. ':' .. y .. ':' .. z] end
assert(loadfile(R .. 'config.default.lua'))()
assert(loadfile(R .. 'client/main.lua'))()
local function tick() assert(coroutine.resume(thread)) end
local function lastNui() return nui[#nui] end
local function blockHit(x, y, z) return { kind = 'block', block = 'plantedCorn1', name = 'Corn', distance = 2, pos = { x = x + 0.5, y = y + 0.3, z = z + 0.5 }, blockPos = { x = x, y = y, z = z } } end

tick()                                                     -- the loop starts and waits
local growing = corn(1, STAGE / 2)
local remote = corn(1, STAGE)                              -- this game: the stage just started, 0 %
clientCrops['10:40:20'] = remote
aim = blockHit(10, 40, 20)
local nuiBefore = #nui
tick()
check(#toServer == 1 and toServer[1].name == 'd8-crops:queryCrop' and toServer[1].args[1] == 10, 'a growing crop: the server is asked')
check(#nui == nuiBefore, 'and the 0 % this game reads is not shown')
handlers['d8-crops:cropInfo'] = handlers['d8-crops:cropInfo']
local answer = { isCrop = true, x = 10, y = 40, z = 20, label = 'Corn (Growing)', stageLabel = 'Seedling', percent = 25, timeLabel = 'Ready in 1h 34m' }
handlers['d8-crops:cropInfo'](answer)
local m = lastNui()
check(m and m.type == 'showCrop' and m.percent == 25 and m.timeLabel == 'Ready in 1h 34m' and m.label == 'Corn', 'the server\'s answer is shown: 25 %, ready in 1h 34m')
check(hud[#hud] and hud[#hud].part == 'gamePrompt' and hud[#hud].visible == false, 'the game\'s "(Growing)" text is hidden meanwhile')

-- looking away before an answer comes: that answer is not shown
clientCrops['12:40:20'] = corn(2, STAGE)
aim = blockHit(12, 40, 20)
tick()
aim = { kind = 'block', block = 'terrDirt', name = 'Dirt', distance = 2, pos = { x = 30, y = 40, z = 30 }, blockPos = { x = 30, y = 40, z = 30 } }
local asked = #toServer
tick()
check(#toServer == asked, 'dirt is no crop: no question to the server')
check(lastNui().type == 'hideCrop', 'and the tooltip goes')
nuiBefore = #nui
handlers['d8-crops:cropInfo']({ isCrop = true, x = 12, y = 40, z = 20, label = 'Corn', stageLabel = 'Growing', percent = 60, timeLabel = 'Ready in 25m' })
check(#nui == nuiBefore, 'a late answer for the crop looked at before is ignored')

-- a ripe crop: this game knows enough, no question
clientCrops['14:40:20'] = corn(3, 0)
aim = blockHit(14, 40, 20)
asked = #toServer
tick()
m = lastNui()
check(#toServer == asked and m.type == 'showCrop' and m.percent == 100 and m.mature, 'a ripe crop is shown at once, no question to the server')

-- a game without GetCropGrowthInfo: the server is asked for every block
GetCropGrowthInfo = nil
aim = blockHit(16, 40, 20)
asked = #toServer
tick()
check(#toServer == asked + 1, 'no local reading: the server is asked')

io.write(('d8-crops_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
