-- d8-sit: the server script on stub natives (requests from the client, the pose it sets, seats taken, old cores).
-- Run from the repository root: luajit tests/d8-sit_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; print('FAIL ' .. what) end
end
local function near(a, b, tol) return type(a) == 'number' and math.abs(a - b) <= (tol or 1e-6) end

-- ---- stub natives ----
local handlers, toClient, notes, poses, printed = {}, {}, {}, {}, {}
local blocks = {}            -- 'x:y:z' -> block name
local players = {}           -- source -> { position = {x,y,z} }
local keepsLean = true       -- Day8Core 0.7.189+ keeps options.lean; older cores do not
function RegisterNetEvent(name, opts, fn) handlers[name] = fn end
function AddEventHandler(name, fn) handlers[name] = handlers[name] or fn end
function TriggerClientEvent(name, target, data) toClient[#toClient + 1] = { name = name, target = target, data = data } end
function GetPlayer(src) return players[src] end
function GetBlock(x, y, z) local n = blocks[x .. ':' .. y .. ':' .. z]; return n and { x = x, y = y, z = z, name = n } or nil end
function Notify(src, text) notes[#notes + 1] = text end
function SetPlayerPose(src, pose, pos, yaw, options)
    if pose == 'none' then poses[src] = nil; return true end
    poses[src] = { pose = pose, pos = pos, yaw = yaw, options = options }
    return true
end
function ClearPlayerPose(src) poses[src] = nil; return true end
function GetPlayerPose(src)
    local p = poses[src]
    if not p then return nil end
    return { pose = p.pose, x = p.pos.x, y = p.pos.y, z = p.pos.z, yaw = p.yaw, floor = p.options and p.options.floor or nil,
             lean = keepsLean and p.options and p.options.lean or nil }
end
function GetCurrentResourceName() return 'd8-sit' end
local own, threads, buffs = {}, {}, {}
function exports(name, fn) own[name] = fn end
function CreateThread(fn) threads[#threads + 1] = coroutine.create(fn) end
function Wait(ms) coroutine.yield(ms) end
function GetPlayerBuffs(src) return buffs[src] or {} end
local plays = {}
function PlayAnimation(e, anim, opts) plays[#plays + 1] = { e, anim, opts }; return true end
function RemovePlayerBuff(src, name) for i, b in ipairs(buffs[src]) do if b.name == name then table.remove(buffs[src], i) return true end end end
local function tick() for _, t in ipairs(threads) do assert(coroutine.resume(t)) end end
function SendChatMessage() end
local realPrint = print
print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, ' ') end

for _, f in ipairs({ 'resources/d8-sit/config.default.lua', 'resources/d8-sit/shared/matcher.lua', 'resources/d8-sit/shared/furniture.lua', 'resources/d8-sit/server/main.lua' }) do
    assert(loadfile(f))()
end
check(handlers['d8-sit:requestPose'] and handlers['d8-sit:requestPoseAt'] and handlers['d8-sit:requestStand'], 'the server registers its three requests')

local function call(name, src, ...)
    source = src
    handlers[name](...)
end

-- the showcase studio: a sofa at (0,1,1) turned south (3 blocks along x), a bunk bed at (0,0,1)+(0,0,2) turned south
blocks['-1:1:1'], blocks['0:1:1'], blocks['1:1:1'] = 'couchUglyLargeBrown', 'couchUglyLargeBrown', 'couchUglyLargeBrown'
blocks['0:0:1'], blocks['0:0:2'] = 'bunkBedMade', 'bunkBedMade'
players[1] = { position = { x = 0.5, y = 1, z = -0.6 } }
players[2] = { position = { x = 1.5, y = 1, z = -0.6 }, entityId = 42 }
local couch = { rot = 2, cx = 0.5, cz = 1.5, floor = 1, sx = 3, sy = 1, sz = 1, px = 0, py = 1, pz = 1, mminy = 1.0 }
local bunk = { rot = 2, cx = 0.5, cz = 2.0, floor = 0, sx = 1, sy = 1, sz = 2, px = 0, py = 0, pz = 1, mminy = -0.08 }

-- an older core: the seat still works, the log says it could be better, once
keepsLean = false
call('d8-sit:requestPoseAt', 1, 0, 1, 1, 0, 'sit', couch)
local p = poses[1]
check(p and p.pose == 'sit' and near(p.pos.x, 0.5) and near(p.pos.y, 1.38) and near(p.pos.z, 1.48) and near(p.yaw, 180) and p.options and p.options.floor == 1 and p.options.lean == 16,
    'scripted seat on the sofa: SetPlayerPose(sit, hips over the middle seat, facing south, floor 1, lean 16)')
local warned = 0
for _, line in ipairs(printed) do if line:find('older than 0.7.189', 1, true) then warned = warned + 1 end end
check(warned == 1, 'an older core is reported once in the server log (' .. warned .. ')')
check(toClient[#toClient] and toClient[#toClient].name == 'd8-sit:poseState' and toClient[#toClient].data.active, 'the client hears it is seated')

Config.UseNextFreeSeat = false
-- the same seat for a second player: refused; the next seat of the sofa: fine
call('d8-sit:requestPose', 2, 'couchUglyLargeBrown', 0, 1, 1, 0, nil, couch)
check(poses[2] == nil and notes[#notes]:find('already using', 1, true), 'a taken seat is refused')
call('d8-sit:requestPose', 2, 'couchUglyLargeBrown', 1, 1, 1, 0, nil, couch)
check(poses[2] and near(poses[2].pos.x, 1.5) and near(poses[2].yaw, 180), 'the next seat of the sofa is free')

-- UseNextFreeSeat: aiming at the taken seat gives the nearest free one
Config.UseNextFreeSeat = true
call('d8-sit:requestStand', 2)
call('d8-sit:requestPose', 2, 'couchUglyLargeBrown', 0, 1, 1, 0, nil, couch)
check(poses[2] and not near(poses[2].pos.x, 0.5), 'with UseNextFreeSeat the second player gets a free seat next to it')

-- changing seats: past the taken one, by number, and back where they first stood
local first = poses[2].pos.x
call('d8-sit:changeSeat', 2, 0)
check(poses[2] and not near(poses[2].pos.x, first) and not near(poses[2].pos.x, 0.5), '/seat: the next free seat, past the taken one')
call('d8-sit:changeSeat', 2, 7)
check(poses[2] and notes[#notes]:find('no seat with that number', 1, true), '/seat 7 on a sofa of three: refused, still seated')
local set, moves = SetPlayerPose, {}
SetPlayerPose = function(src, pose, pos, ...) moves[#moves + 1] = pos; return set(src, pose, pos, ...) end
call('d8-sit:requestStand', 2)
check(plays[#plays] and plays[#plays][1] == 42 and plays[#plays][2] == 'd8-sit:anims/stand.json#stand', 'and straight, so the look-at keys keep working')
check(poses[2] == nil and moves[#moves] and near(moves[#moves].x, 1.5) and near(moves[#moves].z, -0.6), 'standing up: back beside the sofa where they stood')
-- the player's game hears where that is, so it can put them there in the frame of the key
call('d8-sit:requestPose', 2, 'couchUglyLargeBrown', 1, 1, 1, 0, nil, couch)
local told = toClient[#toClient].data
check(told.active and told.back and near(told.back.x, 1.5) and near(told.back.z, -0.6), 'the client hears where standing up puts the player')
-- teleported away while seated: the seat is free again, and nothing pulls the player back to it
moves = {}
call('d8-sit:requestStand', 2, true)
check(poses[2] == nil and #moves == 0 and own.IsPlayerSitting(2) == false, 'no longer at the seat: they stay where they are')
Config.StandBack = false
call('d8-sit:requestPose', 2, 'couchUglyLargeBrown', 1, 1, 1, 0, nil, couch)
moves = {}
check(toClient[#toClient].data.back == nil, 'StandBack = false: the client hears no place')
call('d8-sit:requestStand', 2)
check(poses[2] == nil and #moves == 0, 'StandBack = false: up at the seat')
Config.StandBack = true
SetPlayerPose = set

-- a shape that does not fit the block is ignored (no rotation trusted): the middle of the block, facing back
call('d8-sit:requestStand', 2)
local fake = { rot = 1, cx = 9, cz = 9, floor = 1, sx = 1, sy = 1, sz = 1, px = 0, py = 1, pz = 1 }
call('d8-sit:requestPose', 2, 'couchUglyLargeBrown', -1, 1, 1, 0, nil, fake)
check(poses[2] and near(poses[2].pos.x, -0.5) and near(poses[2].pos.z, 1.5) and near(poses[2].yaw, 180), 'a forged shape is not used: the block centre at the keyword height')

-- a forged floor or size does not move the seat metres away (through a floor or a wall)
call('d8-sit:requestStand', 2)
call('d8-sit:requestStand', 1)
local high = { rot = 2, cx = 0.5, cz = 1.5, floor = 4, sx = 3, sy = 1, sz = 1, px = 0, py = 1, pz = 1, mminy = 4.0 }
call('d8-sit:requestPose', 1, 'couchUglyLargeBrown', 0, 1, 1, 0, nil, high)
check(not poses[1] or poses[1].pos.y < 2.5, 'a shape whose floor is three blocks up does not lift the seat to the room above')
call('d8-sit:requestStand', 1)
players[3] = { position = { x = -3, y = 1, z = -0.6 } }
local wide = { rot = 2, cx = -4, cz = 1.5, floor = 1, sx = 8, sy = 1, sz = 1, px = -1, py = 1, pz = 1 }
call('d8-sit:requestPose', 3, 'couchUglyLargeBrown', -1, 1, 1, 0, nil, wide)
check(not poses[3] or math.abs(poses[3].pos.x - (-0.5)) <= 1.6, 'an 8-block "sofa" does not seat a player metres from the block (got ' .. tostring(poses[3] and poses[3].pos.x) .. ')')
call('d8-sit:requestStand', 3)
players[4] = { }
call('d8-sit:requestPose', 4, 'couchUglyLargeBrown', 0, 1, 1, 0, nil, couch)
check(poses[4] == nil, 'a player without a known position is not seated')

-- a block the client names wrongly is refused
call('d8-sit:requestStand', 2)
call('d8-sit:requestPose', 2, 'bunkBedMade', 1, 1, 1, 0, nil, couch)
check(poses[2] == nil and notes[#notes]:find('no seat there', 1, true), 'the block must really be what the client says')

-- Day8Core 0.7.189: lying on the bunk bed, no warning
keepsLean = true
printed = {}
call('d8-sit:requestStand', 1)
check(poses[1] == nil, 'standing up clears the pose')
players[1].position = { x = 0.5, y = 0, z = -0.8 }
call('d8-sit:requestPoseAt', 1, 0, 0, 1, 0, 'lie', bunk)
p = poses[1]
check(p and p.pose == 'lie' and near(p.pos.x, 0.5) and near(p.pos.y, 0.65) and near(p.pos.z, 2.0) and near(p.yaw, 0) and p.options.floor == 0,
    'lying on the bunk bed: the middle of the bed, head to the pillow (north)')
check(#printed == 0, 'nothing about old cores on a 0.7.189 core')

-- resting heals a sprain sooner; the time left comes from the client, the rest is counted here
local realTime, clock = os.time, 1000000
os.time = function() return clock end
call('d8-sit:requestStand', 1)
call('d8-sit:requestPoseAt', 1, 0, 0, 1, 0, 'lie', bunk)
buffs[1] = { { name = 'bufflegsprained', label = 'Sprained Leg', kind = 'injury' }, { name = 'buffbrokenlimbstatus', kind = 'injury' }, { name = 'buffflu', kind = 'illness', secondsLeft = 3 } }
tick() -- to their first Wait
call('d8-sit:injuries', 1, 18, 0)
tick()
check(#buffs[1] == 3, 'no healing before Rest.Delay')
clock = clock + 20
tick(); tick(); tick()
check(#buffs[1] == 3, 'fifteen seconds gained of eighteen: the sprain is still there')
tick()
check(#buffs[1] == 2 and buffs[1][1].name == 'buffbrokenlimbstatus' and notes[#notes]:find('Sprained Leg has healed', 1, true), 'twenty: healed, and only the sprain')
buffs[1] = { { name = 'bufflegsprained', kind = 'injury' } }
call('d8-sit:injuries', 1, -5, 1e300)
tick(); tick()
check(#buffs[1] == 1, 'nonsense from the client heals nothing')
os.time = realTime

-- the bed is taken away: nobody stays lying in the air
check(poses[1] ~= nil, 'still lying')
blocks['0:0:1'], blocks['0:0:2'] = nil, nil
tick()
check(poses[1] == nil, 'the furniture is gone: the player stands up')
blocks['0:0:1'], blocks['0:0:2'] = 'bunkBedMade', 'bunkBedMade'
call('d8-sit:requestPoseAt', 1, 0, 0, 1, 0, 'lie', bunk)

-- the resource stops: everyone seated is released
local cleared = 0
ClearPlayerPose = function(src) cleared = cleared + 1; poses[src] = nil; return true end
handlers['onResourceStop']('d8-sit')
check(cleared >= 1, 'stopping d8-sit releases seated players')

print = realPrint
print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then os.exit(1) end
