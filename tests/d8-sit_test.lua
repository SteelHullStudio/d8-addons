-- d8-sit: word matching and where the player goes on the game's furniture.
-- Run from the repository root: luajit tests/d8-sit_test.lua   (any Lua 5.1 to 5.4 works)

local function load(path)
    local f = assert(loadfile(path))
    f()
end

load('resources/d8-sit/config.default.lua')
load('resources/d8-sit/shared/matcher.lua')
load('resources/d8-sit/shared/furniture.lua')

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; print('FAIL ' .. what) end
end
local function near(a, b, tol) return type(a) == 'number' and math.abs(a - b) <= (tol or 1e-6) end

-- ---- words ----
local w = D8Sit.Words('banditWallRibbed2x1Blue')
check(table.concat(w, ' ') == 'bandit wall ribbed 2 x 1 blue', 'words split camelCase and digits: ' .. table.concat(w, ' '))
check(table.concat(D8Sit.Words('bunkBedMade'), ' ') == 'bunk bed made', 'bunkBedMade -> bunk bed made')

-- ---- matching: the keyword false hits are gone ----
for _, name in ipairs({ 'banditWallRibbed2x1Blue', 'barbedFence', 'barbedWireSpindle', 'semiFlatbedBack', 'cntSemiTruck01ModularRearEndFlatbedStraight',
                        'decoTableRound', 'decoToolSetOpen', 'decoTreadmill', 'plantedCotton1', 'workbench', 'cntCollapsedWorkbench',
                        'chairFoldingMetalFoldedFallenArmy', 'chairFoldingMetalFoldedLeaningBlue', 'churchPewPile', 'decoBenchPress',
                        'decoCarSeatFlipped', 'couchModernArmBlack', 'sectionalLeatherCouchSofaArm', 'theaterSeatUpFullArmsUpBlack',
                        'mattressCurled', 'flowerbedBlock' }) do
    check(D8Sit.MatchBlock(name, nil) == nil and D8Sit.MatchBlock(name, 'sit') == nil and D8Sit.MatchBlock(name, 'lie') == nil, 'not a seat: ' .. name)
end
for name, pose in pairs({ bunkBedMade = 'lie', bed02Blue = 'lie', gurneyBed = 'lie', hospitalBed = 'lie', mattressFlatThin = 'lie',
                          couchUglyLargeBrown = 'sit', officeChair01Black = 'sit', barStool = 'sit', wheelchairRed = 'sit', parkBenchA = 'sit',
                          churchPewCenterBlue = 'sit', schoolSeat01Blue = 'sit', oldChair1 = 'sit', theaterSeatDownFullBlack = 'sit',
                          mySofaDeluxe = 'sit', sunloungerWhite = 'lie', ArmchairLeather = 'sit' }) do
    check(D8Sit.MatchBlock(name, nil) == pose, 'matches ' .. name .. ' as ' .. pose .. ' (got ' .. tostring(D8Sit.MatchBlock(name, nil)) .. ')')
end

-- ---- the showcase scenes (studio at the origin) ----
-- d8-sit: couchUglyLargeBrown at (0, 1, 1) rotation 2 (faces south), 3 blocks along x; sitAt the middle block
local couch = { rot = 2, cx = 0.5, cz = 1.5, floor = 1, sx = 3, sy = 1, sz = 1, px = 0, py = 1, pz = 1 }
local p = D8Sit.Place('couchUglyLargeBrown', { x = 0, y = 1, z = 1 }, couch, 'sit', 0, { x = 0.5, z = -0.6 })
check(p and p.pose == 'sit' and near(p.yaw, 180) and near(p.x, 0.5) and near(p.z, 1.48) and near(p.y, 1.38) and p.floor == 1 and p.lean == 16 and p.measured,
    'sofa facing south: the hips 12 cm in front of the backrest, leaning back 16 degrees, facing away from it (' .. (p and string.format('%.3f %.3f %.3f yaw %.0f', p.x, p.y, p.z, p.yaw) or '-') .. ')')
local stoolLean = D8Sit.Place('barStoolBlue', { x = 0, y = 0, z = 0 }, { rot = 0, cx = 0.5, cz = 0.5, floor = 0, sx = 1, sy = 1, sz = 1, px = 0, py = 0, pz = 0 }, nil, 0)
check(stoolLean and stoolLean.lean == 0, 'a stool has no backrest: no lean')
local leanless = 0
for _, f in ipairs(D8Sit.Furniture) do if f.seats and type(f.lean) ~= 'number' then leanless = leanless + 1 end end
check(leanless == 0, 'every seat in the table says how far the back leans (' .. leanless .. ' without)')
local left = D8Sit.Place('couchUglyLargeBrown', { x = -1, y = 1, z = 1 }, couch, 'sit', 0)
local right = D8Sit.Place('couchUglyLargeBrown', { x = 1, y = 1, z = 1 }, couch, 'sit', 0)
check(near(left.x, -0.5) and near(right.x, 1.5) and left.key ~= right.key and left.key ~= p.key, 'each block of the sofa is its own seat')
local lieSofa = D8Sit.Place('couchUglyLargeBrown', { x = 0, y = 1, z = 1 }, couch, 'lie', 0)
check(lieSofa and lieSofa.pose == 'lie' and near(lieSofa.yaw, 90) and near(lieSofa.z, 1.5 - 0.21) and near(lieSofa.x, 0.5),
    'lying along the long sofa, on the middle of the cushion (yaw ' .. tostring(lieSofa and lieSofa.yaw) .. ')')

-- d8-sit-bed: bunkBedMade at (0, 0, 1) rotation 2: the bed takes (0,0,1) and (0,0,2), its pillow to the north
local bunk = { rot = 2, cx = 0.5, cz = 2.0, floor = 0, sx = 1, sy = 1, sz = 2, px = 0, py = 0, pz = 1 }
local b = D8Sit.Place('bunkBedMade', { x = 0, y = 0, z = 1 }, bunk, 'lie', 0)
check(b and b.pose == 'lie' and near(b.yaw, 0) and near(b.x, 0.5) and near(b.z, 2.0) and near(b.y, 0.65),
    'bunk bed: lying in the middle of the bed, head to the pillow (' .. (b and string.format('%.2f %.2f %.2f yaw %.0f', b.x, b.y, b.z, b.yaw) or '-') .. ')')
local b2 = D8Sit.Place('bunkBedMade', { x = 0, y = 0, z = 2 }, bunk, nil, 0)
check(b2 and b2.pose == 'lie' and b2.key == b.key, 'either block of the bed is the same sleeping place')

-- ---- rotations ----
local east = D8Sit.Place('officeChair01Black', { x = 10, y = 5, z = 10 }, { rot = 1, cx = 10.5, cz = 10.5, floor = 5, sx = 1, sy = 1, sz = 1, px = 10, py = 5, pz = 10 }, nil, 0)
check(near(east.yaw, 90) and near(east.x, 10.54) and near(east.z, 10.5) and near(east.y, 5.6), 'office chair at rotation 1 faces east, hips 4 cm east of the middle')
local old = D8Sit.Place('oldChair1', { x = 0, y = 0, z = 0 }, { rot = 0, cx = 0.5, cz = 0.5, floor = 0, sx = 1, sy = 1, sz = 1, px = 0, py = 0, pz = 0 }, nil, 0)
check(near(old.yaw, 180) and near(old.z, 0.56), 'the old chair is built facing south')
local diag = D8Sit.Place('chairWood01', { x = 0, y = 0, z = 0 }, { rot = 25, cx = 0.5, cz = 0.5, floor = 0, sx = 1, sy = 1, sz = 1, px = 0, py = 0, pz = 0 }, nil, 0)
check(near(diag.yaw, 135), 'a chair turned 135 degrees (rotation 25) faces south-east')

-- ---- beds ----
local king = { rot = 0, cx = 0, cz = 0, floor = 0, sx = 2, sy = 1, sz = 2, px = 0, py = 0, pz = 0 }
local k1 = D8Sit.Place('bed02Blue', { x = -1, y = 0, z = -1 }, king, nil, 0)
local k2 = D8Sit.Place('bed02Blue', { x = 0, y = 0, z = 0 }, king, nil, 0)
check(near(k1.x, -0.5) and near(k2.x, 0.5) and near(k1.yaw, 0) and k1.key ~= k2.key, 'a king size bed has two sleeping places, heads to the headboard')
local edge = D8Sit.Place('bunkBedMade', { x = 0, y = 0, z = 0 }, { rot = 0, cx = 0.5, cz = 0.0, floor = 0, sx = 1, sy = 1, sz = 2, px = 0, py = 0, pz = 0 }, 'sit', 0, { x = -1.5, z = 0 })
check(edge and edge.pose == 'sit' and near(edge.yaw, 270) and near(edge.x, 0.5 - 0.28) and near(edge.y, 0.65),
    'sitting on a bed: on the edge on the player\'s side, facing out (' .. (edge and string.format('%.2f yaw %.0f', edge.x, edge.yaw) or '-') .. ')')
local hosp = D8Sit.Place('hospitalBed', { x = 0, y = 0, z = 0 }, { rot = 0, cx = 0.5, cz = 0, floor = 0, sx = 1, sy = 1, sz = 2, px = 0, py = 0, pz = 0 }, nil, 0)
check(hosp and near(hosp.yaw, 180) and near(hosp.y, 0.59), 'hospital bed: head to the raised end')

-- ---- benches and stools ----
local bench = { rot = 0, cx = 0, cz = 0.5, floor = 0, sx = 2, sy = 1, sz = 1, px = 0, py = 0, pz = 0 }
local front = D8Sit.Place('parkBenchB', { x = 0, y = 0, z = 0 }, bench, nil, 0, { x = 0.3, z = 2 })
local back = D8Sit.Place('parkBenchB', { x = 0, y = 0, z = 0 }, bench, nil, 180, { x = 0.3, z = -1 })
check(near(front.yaw, 0) and near(back.yaw, 180), 'a bench without a back: the player faces the side they came from')
local stool = D8Sit.Place('barStoolBlue', { x = 0, y = 0, z = 0 }, { rot = 3, cx = 0.5, cz = 0.5, floor = 0, sx = 1, sy = 1, sz = 1, px = 0, py = 0, pz = 0 }, nil, 30)
check(near(stool.yaw, 210) and near(stool.y, 0.74), 'a stool: face back the way the player came (heading 30 -> 210)')
local chairLie, why = D8Sit.Place('officeChair01Black', { x = 0, y = 0, z = 0 }, { rot = 0, cx = 0.5, cz = 0.5, floor = 0, sx = 1, sy = 1, sz = 1, px = 0, py = 0, pz = 0 }, 'lie', 0)
check(chairLie == nil and why == 'too short to lie down on', 'no lying on a chair')

-- ---- a model the game drew higher or lower (on terrain) ----
local cs = { rot = 0, cx = 0.5, cz = 0.5, floor = 10, sx = 1, sy = 1, sz = 1, px = 0, py = 10, pz = 0 }
cs.mminy = 10.2
local lifted = D8Sit.Place('chairCampingBlue', { x = 0, y = 10, z = 0 }, cs, nil, 0)
check(near(lifted.y, 10.69) and near(lifted.floor, 10.2), 'a camping chair the game drew 20 cm higher: the seat and the floor go up with it')
cs.mminy = 9.0
local wrong = D8Sit.Place('chairCampingBlue', { x = 0, y = 10, z = 0 }, cs, nil, 0)
check(near(wrong.y, 10.49) and near(wrong.floor, 10), 'a model bottom far from the block (not what was measured) is not trusted')
cs.mminy = 9.92
local bunkLegs = D8Sit.Place('bunkBedMade', { x = 0, y = 10, z = 0 }, { rot = 0, cx = 0.5, cz = 0, floor = 10, sx = 1, sy = 1, sz = 2, px = 0, py = 10, pz = 0, mminy = 9.92 }, nil, 0)
check(near(bunkLegs.y, 10.65), 'bed legs reaching 8 cm into the block below are the bed as measured, not a lowered bed')
check(D8Sit.ShapeFromBounds({ rotation = 2, center = { x = 1, y = 2, z = 3 }, min = { x = 0, y = 2, z = 3 }, size = { x = 2, y = 1, z = 1 }, parent = { x = 1, y = 2, z = 3 } },
      { min = { x = 0, y = 1.95, z = 3 } }).mminy == 1.95, 'the client passes the drawn model\'s bottom on')

-- ---- not measured: modded furniture and missing shapes ----
local mod = D8Sit.Place('mySofaDeluxe', { x = 3, y = 4, z = 5 }, nil, nil, 90)
check(mod and mod.pose == 'sit' and near(mod.x, 3.5) and near(mod.z, 5.5) and near(mod.y, 4.45) and near(mod.yaw, 270) and not mod.measured,
    'a modded sofa: the middle of the block at the keyword height, facing back the way the player came')
local noShape = D8Sit.Place('couchUglyLargeBrown', { x = 0, y = 1, z = 1 }, nil, nil, 0)
check(noShape and noShape.pose == 'sit' and not noShape.measured, 'without a shape the game\'s sofa still works by its keyword')
check(D8Sit.Place('couchModernArmBlack', { x = 0, y = 0, z = 0 }, nil, nil, 0) == nil, 'a sofa arm piece is not a seat')

-- ---- furniture added in 0.3.0, on rotation 0 at the origin ----
local function box(sx, sz, cx, cz) return { rot = 0, cx = cx or 0.5, cz = cz or 0.5, floor = 0, sx = sx or 1, sy = 1, sz = sz or 1, px = 0, py = 0, pz = 0 } end
local O = { x = 0, y = 0, z = 0 }
for name, want in pairs({
    decoPicnicTable = { 6, box(3, 3) }, fastFoodBoothRed = { 2, box(2, 1, 0) }, fastFoodBoothMiddleRed = { 2, box(2, 1, 0) },
    decoCarSeatUpright = { 2, box(1, 1) }, decoSwingSet = { 2, box(5, 3) }, cntToilet01 = { 1, box() }, couchUglyLargeRed = { 3, box(3, 1) },
}) do
    local keys, n = {}, 0
    for i = 1, want[1] do
        local s = D8Sit.Place(name, O, want[2], 'sit', 0, { x = 0.5, z = 3 }, { seat = i })
        if s and s.index == i and s.count == want[1] and not keys[s.key] then keys[s.key] = true; n = n + 1 end
    end
    local none, reason = D8Sit.Place(name, O, want[2], 'sit', 0, { x = 0.5, z = 3 }, { seat = want[1] + 1 })
    check(n == want[1] and none == nil and reason == 'no such seat', name .. ' has ' .. want[1] .. ' numbered seats (' .. n .. ')')
end
for _, name in ipairs({ 'oldChair1BrokenRed', 'woodChair1Broken', 'bunkBedFrame' }) do
    check(D8Sit.Place(name, O, box(), nil, 0) == nil, 'not a seat: ' .. name)
end
local tubSit = D8Sit.Place('cntBathTubEmpty', O, box(1, 2, 0.5, 0), 'sit', 0, { x = 2, z = 0 })
local tubLie = D8Sit.Place('cntBathTubEmpty', O, box(1, 2, 0.5, 0), nil, 0, { x = 2, z = 0 })
check(tubSit and tubSit.pose == 'sit' and near(tubSit.yaw, 180) and near(tubSit.x, 0.5) and tubLie and tubLie.pose == 'lie' and near(tubLie.yaw, 0),
    'a bathtub: sit in it (not on its edge) or lie down')
local bedEdge = D8Sit.Place('bed02Brown', O, box(2, 2, 0, 0), 'sit', 0, { x = 3, z = 0 })
check(bedEdge and near(bedEdge.yaw, 90) and bedEdge.x > 0.5, 'a king size bed: sitting on the outer edge, not in the middle')

-- ---- taken seats ----
local cbox = box(3, 1)
local from = { x = 0.5, z = 3 }
local near1 = D8Sit.Place('couchUglyLargeRed', O, cbox, 'sit', 0, from)
local next1 = D8Sit.Place('couchUglyLargeRed', O, cbox, 'sit', 0, from, { taken = function(k) return k == near1.key end })
check(next1 and next1.key ~= near1.key, 'the seat aimed at is taken: the next free one of the sofa')
local full, whyFull = D8Sit.Place('couchUglyLargeRed', O, cbox, 'sit', 0, from, { taken = function() return true end })
check(full == nil and whyFull == 'taken', 'a full sofa: taken')
local along = D8Sit.Place('couchUglyLargeRed', O, cbox, 'lie', 0, from)
check(D8Sit.KeysClash(along.key, near1.key) and D8Sit.KeysClash(near1.key, along.key) and not D8Sit.KeysClash(near1.key, next1.key),
    'someone lying along the sofa takes every seat; two seats next to each other do not clash')

print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then os.exit(1) end
