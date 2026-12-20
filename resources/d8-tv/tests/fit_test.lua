-- d8-tv: checks the TV model table (shared/models.lua) and the screen fit (shared/fit.lua).
-- usage: luajit tests/fit_test.lua <path to resources/d8-tv> [<7 Days To Die folder>]   (LuaJIT or Lua 5.1+)
-- With the game folder (or D8_GAME_DIR) it also checks the table against the game's Data/Config/blocks.xml: every
-- block that shows one of the table's models or counts as a TV must be in the table, with the game's own Model,
-- ModelOffset and MultiBlockDim.
local dir = arg[1] or '.'
local game = arg[2] or os.getenv('D8_GAME_DIR')
local failures, passes = 0, 0
local function check(ok, what)
    if ok then passes = passes + 1 else failures = failures + 1; print('FAIL ' .. what) end
end

dofile(dir .. '/config.default.lua')
dofile(dir .. '/shared/models.lua')
dofile(dir .. '/shared/fit.lua')
dofile(dir .. '/shared/util.lua')

-- =====================================================================================================================
-- The vanilla blocks of 7 Days to Die 3.5
-- =====================================================================================================================
local VANILLA_TVS = {
    'tvSmallStand1x1', 'tvSmallStand1x1EBS', 'tvSmallWall1x1', 'tvSmallWall1x1EBS',
    'tvSmallStand2x1', 'tvSmallStand2x1EBS', 'tvSmallWall2x1', 'tvSmallWall2x1EBS',
    'tvLargeStand2x2', 'tvLargeStand2x2EBS', 'tvLargeWall2x2', 'tvLargeWall2x2EBS',
    'tvLargeStand3x2', 'tvLargeStand3x2EBS', 'tvLargeWall3x2', 'tvLargeWall3x2EBS',
    'tvExtraSmallStand1x1', 'tvExtraSmallStand1x1EBS', 'tvExtraSmallWall1x1', 'tvExtraSmallWall1x1EBS',
    'tvCRT', 'tvCRT_PlayerOff', 'tvCRT_PlayerOn', 'tvCRTNoGndAlign', 'tvBlockVariantHelper',
}
local FALLEN = { 'tvSmallStand1x1Fallen', 'tvExtraSmallStandFallen1x1' }
local SCREENS = {
    'decoComputerMonitor', 'decoComputerMonitorScreen2', 'decoComputerMonitorKeyboardMouse',
    'decoComputerMonitorKeyboardMouseScreen2', 'decoComputerMonitorKeyboardMouse2', 'decoComputerMonitorKeyboardMouse2Screen2',
    'decoComputerMonitorKeyboardMousePC', 'decoComputerMonitorKeyboardMousePCScreen2', 'decoLaptop', 'decoLaptopScreen2',
}
-- vanilla names the old substring match took for TVs
local NOT_TVS = {
    'cntVendingMachine', 'cntVendingMachine2', 'cntVendingMachineEnergy', 'cntVendingMachineSnacksFull',
    'cntVendingTraderWaterRandomLootHelper', 'heatVentIndustrial', 'cntStoreElectronicsPalletTvFallen',
    'cntStoreElectronicsPalletTvStanding', 'decoComputerDeskTopPC', 'exteriorScreenDoor', 'concreteShapes:cube',
}

local isTv = {}
for _, n in ipairs(VANILLA_TVS) do isTv[n] = true end

for _, n in ipairs(VANILLA_TVS) do
    local b, m = D8Tv.KnownBlock(n)
    check(b ~= nil and m ~= nil, n .. ': in the table with a model')
    check(D8Tv.IsTvBlock(n), n .. ': counts as a TV')
    check(D8Tv.IsFitted(n), n .. ': its screen goes on the measured glass')
    check(D8Tv.IsTvBlock(n:lower()) and D8Tv.IsTvBlock(n:upper()), n .. ': found in any case')
    local w, h = D8Tv.ScreenSize(n)
    local want = m and (m.opening or m.size) or {}
    check(m ~= nil and w == want[1] and h == want[2], n .. ': the server sends the glass size (the opening on a curved glass)')
end
for _, n in ipairs(FALLEN) do
    check(D8Tv.KnownBlock(n) ~= nil, n .. ': measured')
    check(not D8Tv.IsTvBlock(n), n .. ': lies face down, not a TV by default')
end
for _, n in ipairs(SCREENS) do
    check(D8Tv.KnownBlock(n) ~= nil, n .. ': measured')
    check(not D8Tv.IsTvBlock(n), n .. ': not a TV by default')
end
for _, n in ipairs(NOT_TVS) do check(not D8Tv.IsTvBlock(n), n .. ': not a TV') end
for _, n in ipairs({ 'decoRetroTV', 'myTelevisionSet', 'TV_Flatscreen', 'modTvWall2x2', 'oldtelevision' }) do
    check(D8Tv.IsTvBlock(n), n .. ': a modded TV by keyword')
    check(not D8Tv.IsFitted(n), n .. ': not measured, keeps the guessed screen')
end
check(not D8Tv.IsTvBlock('cntModdedTvCabinet'), 'a modded container with TV in its name keeps its own use')
check(table.concat(D8Tv.NameWords('tvCRT_PlayerOff'), ' ') == 'tv crt player off', 'name words: tvCRT_PlayerOff')
check(table.concat(D8Tv.NameWords('TVLargeWall3BlockEBS'), ' ') == 'tv large wall 3 block ebs', 'name words: TVLargeWall3BlockEBS')

-- owners can turn a monitor into a TV, exclude a kind of TV, or add a modded TV
Config.TvBlockNames = { 'decoComputerMonitor' }
Config.ExcludeBlockKeywords = { 'cnt', 'ebs' }
Config.TvModels = { myTvModel = { glass = { 0, 0.6, 0.1 }, size = { 1.0, 0.5 }, box = { -0.6, 0, -0.1, 0.6, 1, 0.12 } } }
Config.TvBlocks = { myModTv = { model = 'myTvModel', offset = { 0, 0, 0 } } }
D8Tv.ResetIndex()
check(D8Tv.IsTvBlock('decoComputerMonitor') and D8Tv.IsFitted('decoComputerMonitor'), 'TvBlockNames turns a monitor into a TV on its glass')
check(not D8Tv.IsTvBlock('tvSmallStand1x1EBS'), 'ExcludeBlockKeywords wins over the table')
check(D8Tv.IsTvBlock('myModTv') and D8Tv.IsFitted('myModTv'), 'a modded TV from Config.TvBlocks / TvModels')
Config.TvBlockNames, Config.ExcludeBlockKeywords, Config.TvModels, Config.TvBlocks = {}, { 'cnt' }, {}, {}
D8Tv.ResetIndex()

-- every model in use, every model used
local used = {}
for name, b in pairs(D8Tv.Blocks) do
    check(D8Tv.Models[b.model] ~= nil, name .. ': model ' .. tostring(b.model) .. ' is in the table')
    used[b.model] = true
end
for name, m in pairs(D8Tv.Models) do
    check(used[name], name .. ': used by a block')
    check(m.size[1] > 0.1 and m.size[2] > 0.1, name .. ': glass size')
    local bx, g = m.box, m.glass
    check(bx[1] < bx[4] and bx[2] < bx[5] and bx[3] < bx[6], name .. ': model box')
    check(g[1] >= bx[1] and g[1] <= bx[4] and g[2] >= bx[2] and g[2] <= bx[5] and g[3] >= bx[3] - 0.001 and g[3] <= bx[6] + 0.001,
        name .. ': the glass lies in the model')
    local sz = m.opening or m.size
    local res = D8Tv.Resolution(sz[1], sz[2])
    check(res.w <= 1920 and res.h <= 1080 and math.abs(res.w / res.h - sz[1] / sz[2]) < 0.005,
        name .. ': the page has the glass aspect (' .. res.w .. 'x' .. res.h .. ')')
    check((m.opening ~= nil) == (m.curved == true), name .. ': an opening exactly when the glass is curved')
    if m.opening then
        check(m.opening[1] > m.size[1] and m.opening[2] > m.size[2] and m.opening[1] - m.size[1] < 0.06 and m.opening[2] - m.size[2] < 0.06,
            name .. ': the opening is a little larger than the glass it holds')
    end
end

-- =====================================================================================================================
-- The fit against the game's own way of placing a model, done again here with quaternions
-- =====================================================================================================================
local function qAxis(deg, ax)
    local a = math.rad(deg) / 2
    local s = math.sin(a)
    return { ax[1] * s, ax[2] * s, ax[3] * s, math.cos(a) }
end
local function qMul(a, b)
    return {
        a[4] * b[1] + a[1] * b[4] + a[2] * b[3] - a[3] * b[2],
        a[4] * b[2] - a[1] * b[3] + a[2] * b[4] + a[3] * b[1],
        a[4] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[4],
        a[4] * b[4] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3],
    }
end
local function qRot(q, v)
    local p = qMul(qMul(q, { v[1], v[2], v[3], 0 }), { -q[1], -q[2], -q[3], q[4] })
    return { p[1], p[2], p[3] }
end
local UP, RIGHT, FWD = { 0, 1, 0 }, { 1, 0, 0 }, { 0, 0, 1 }
-- the game's block rotations, as it builds them
local GAME_Q = {
    [0] = qAxis(0, UP), qAxis(90, UP), qAxis(180, UP), qAxis(270, UP),
    qMul(qAxis(180, RIGHT), qAxis(180, UP)), qMul(qAxis(180, RIGHT), qAxis(270, UP)),
    qMul(qAxis(180, RIGHT), qAxis(360, UP)), qMul(qAxis(180, RIGHT), qAxis(450, UP)),
    qMul(qAxis(90, RIGHT), qAxis(180, UP)), qMul(qAxis(90, RIGHT), qAxis(270, UP)),
    qMul(qAxis(90, RIGHT), qAxis(360, UP)), qMul(qAxis(90, RIGHT), qAxis(450, UP)),
    qMul(qAxis(90, FWD), qAxis(0, UP)), qMul(qAxis(90, FWD), qAxis(90, UP)),
    qMul(qAxis(90, FWD), qAxis(180, UP)), qMul(qAxis(90, FWD), qAxis(270, UP)),
    qMul(qAxis(270, RIGHT), qAxis(0, UP)), qMul(qAxis(270, RIGHT), qAxis(90, UP)),
    qMul(qAxis(270, RIGHT), qAxis(180, UP)), qMul(qAxis(270, RIGHT), qAxis(270, UP)),
    qMul(qAxis(270, FWD), qAxis(0, UP)), qMul(qAxis(270, FWD), qAxis(90, UP)),
    qMul(qAxis(270, FWD), qAxis(180, UP)), qMul(qAxis(270, FWD), qAxis(270, UP)),
    qAxis(45, UP), qAxis(135, UP), qAxis(225, UP), qAxis(315, UP),
}
-- Unity's Quaternion.Euler(x, y, z): z first, then x, then y
local function qEuler(x, y, z) return qMul(qAxis(y, UP), qMul(qAxis(x, RIGHT), qAxis(z, FWD))) end
local function add(a, b) return { a[1] + b[1], a[2] + b[2], a[3] + b[3] } end

-- The glass corners in the world as the game draws them: the model at parent + (0.5, 0, 0.5) + the turned offset.
-- (On a curved glass the corners of the opening around it, which the flat screen fills.)
local function gameGlass(b, m, parent, rot)
    local q = GAME_Q[rot]
    local mo = b.offset or { 0, 0.5, 0 }
    local d = b.dim or { 1, 1, 1 }
    local zero = { d[1] % 2 == 0 and -0.5 or 0, -0.5, d[3] % 2 == 0 and -0.5 or 0 }
    local off = add(add(qRot(q, mo), qRot(q, zero)), { 0, 0.5, 0 })
    local pivot = add({ parent[1] + 0.5, parent[2], parent[3] + 0.5 }, off)
    local t = m.tilt or { 0, 0, 0 }
    local qg = qMul(q, qEuler(t[1], t[2], t[3]))
    local corners = {}
    for _, sx in ipairs({ -1, 1 }) do
        for _, sy in ipairs({ -1, 1 }) do
            local sz = m.opening or m.size
            local c = add(m.glass, qRot(qEuler(t[1], t[2], t[3]), { sx * sz[1] / 2, sy * sz[2] / 2, 0 }))
            corners[#corners + 1] = add(pivot, qRot(q, c))
        end
    end
    return corners, qRot(qg, FWD)
end

-- The screen's corners as the core draws the quad: the middle, turned by the Euler angles it is given.
local function screenCorners(fit, offset)
    local q = qEuler(fit.rot.x, fit.rot.y, fit.rot.z)
    local n = qRot(q, FWD)
    local mid = { fit.pos.x - n[1] * offset, fit.pos.y - n[2] * offset, fit.pos.z - n[3] * offset }
    local corners = {}
    for _, sx in ipairs({ -1, 1 }) do
        for _, sy in ipairs({ -1, 1 }) do
            corners[#corners + 1] = add(mid, qRot(q, { sx * fit.width / 2, sy * fit.height / 2, 0 }))
        end
    end
    return corners, n
end

local function far(a, b) return math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3])) end

-- every vanilla entry, plus made-up ones for what no vanilla TV has: an even depth, an odd width of 3, no ModelOffset
-- (the game's default 0,0.5,0) and a glass turned every way
local SYNTH = {
    synthEvenDeep = { model = 'TVSmallWall3Block', offset = { 0.1, 0.2, 0.3 }, dim = { 1, 1, 2 } },
    synthWide = { model = 'TVLargeStand3Block', offset = { -0.25, 0, 0.4 }, dim = { 3, 2, 2 } },
    synthNoOffset = { model = 'tvCRT' },
    synthTilted = { model = 'synthTiltedModel', offset = { 0, 0, 0 }, dim = { 2, 1, 2 } },
}
Config.TvModels = { synthTiltedModel = { glass = { 0.2, 0.5, -0.1 }, size = { 0.8, 0.45 }, tilt = { 23, -61, 37 },
    box = { -0.5, 0, -0.3, 0.5, 1, 0.3 } } }
Config.TvBlocks = SYNTH
D8Tv.ResetIndex()
local all = {}
for name, b in pairs(D8Tv.Blocks) do all[name] = b end
for name, b in pairs(SYNTH) do all[name] = b end

local parents = { { 0, 0, 0 }, { 1234, 61, -987 }, { -3071, 200, 2950 } }
local worst, cases = 0, 0
for name, b in pairs(all) do
    local m = D8Tv.Models[b.model] or Config.TvModels[b.model]
    for _, p in ipairs(parents) do
        for rot = 0, 27 do
            local fit = D8Tv.FitGlass(name, { x = p[1], y = p[2], z = p[3] }, rot, 0.003)
            local want, wantN = gameGlass(b, m, p, rot)
            local have, haveN = screenCorners(fit, 0.003)
            local d = far(wantN, haveN)
            for i = 1, 4 do d = math.max(d, far(want[i], have[i])) end
            worst = math.max(worst, d)
            cases = cases + 1
            check(d < 1e-6, ('%s rotation %d at %d %d %d: screen on the glass (off by %.2g m)'):format(name, rot, p[1], p[2], p[3], d))
        end
    end
end
print(('fit: %d blocks x 3 places x 28 rotations = %d cases, largest difference %.1e m'):format(
    (function() local n = 0 for _ in pairs(all) do n = n + 1 end return n end)(), cases, worst))
Config.TvModels, Config.TvBlocks = {}, {}
D8Tv.ResetIndex()

-- one case worked out by hand: tvLargeStand2x2 (2 x 2 blocks) at 100 50 200, turned to face south (rotation 2)
do
    local fit = D8Tv.FitGlass('tvLargeStand2x2', { x = 100, y = 50, z = 200 }, 2, 0.003)
    -- model origin: 100.5 + 0.5, 50, 200.5; glass (0.009, 0.893, -0.2843) turned half round: (-0.009, 0.893, 0.2843)
    check(math.abs(fit.pos.x - 100.991) < 1e-9 and math.abs(fit.pos.y - 50.893) < 1e-9 and math.abs(fit.pos.z - 200.7813) < 1e-9,
        ('by hand: tvLargeStand2x2 glass middle (got %.4f %.4f %.4f)'):format(fit.pos.x, fit.pos.y, fit.pos.z))
    check(math.abs(math.abs(fit.rot.y) - 180) < 1e-9 and math.abs(fit.rot.x) < 1e-9 and math.abs(fit.rot.z) < 1e-9, 'by hand: it faces south')
    check(math.abs(fit.width - 2.4397) < 1e-9 and math.abs(fit.height - 1.2702) < 1e-9, 'by hand: the glass size')
end
-- upright rotations give a plain yaw
for rot, yaw in pairs({ [0] = 0, [1] = 90, [2] = 180, [3] = -90, [24] = 45, [25] = 135, [26] = -135, [27] = -45 }) do
    local fit = D8Tv.FitGlass('tvSmallWall1x1', { x = 0, y = 0, z = 0 }, rot)
    check(math.abs(fit.rot.x) < 1e-9 and math.abs(fit.rot.z) < 1e-9 and math.abs(((fit.rot.y - yaw + 540) % 360) - 180) < 1e-9,
        ('rotation %d is yaw %d (got %.3f %.3f %.3f)'):format(rot, yaw, fit.rot.x, fit.rot.y, fit.rot.z))
end
check(D8Tv.FitGlass('decoRetroTV', { x = 0, y = 0, z = 0 }, 0) == nil, 'no fit for a TV the table does not know')

-- =====================================================================================================================
-- The ground offset from the model as the game draws it
-- =====================================================================================================================
for _, case in ipairs({ { 'tvSmallStand1x1', 0 }, { 'tvLargeWall2x2', 3 }, { 'tvCRT', 25 }, { 'tvSmallStand2x1', 9 } }) do
    local name, rot = case[1], case[2]
    local p = { x = 50, y = 40, z = -20 }
    local box = D8Tv.ModelBox(name, p, rot)
    local function shifted(dx, dy, dz, grow)
        return { min = { x = box.min.x + dx, y = box.min.y + dy, z = box.min.z + dz },
                 max = { x = box.max.x + dx, y = box.max.y + dy + (grow or 0), z = box.max.z + dz } }
    end
    local dy = D8Tv.ModelShift(name, p, rot, shifted(0, -0.23, 0))
    check(dy and math.abs(dy + 0.23) < 1e-9, name .. ' rotation ' .. rot .. ': a TV on soil 0.23 m lower')
    check(math.abs(D8Tv.ModelShift(name, p, rot, shifted(0, 0, 0)) or 1) < 1e-9, name .. ': no offset on a floor')
    check(D8Tv.ModelShift(name, p, rot, shifted(0, 0, 0, 0.3)) == nil, name .. ': another model (taller) is noticed')
    check(D8Tv.ModelShift(name, p, rot, shifted(0, 0.8, 0)) == nil, name .. ': a model far off is noticed')
    if rot < 24 then
        check(D8Tv.ModelShift(name, p, rot, shifted(0.2, 0, 0)) == nil, name .. ': a model moved sideways is noticed')
    end
end

-- =====================================================================================================================
-- The table against the game's blocks.xml
-- =====================================================================================================================
local function readFile(p)
    local f = io.open(p, 'rb')
    if not f then return nil end
    local s = f:read('*a')
    f:close()
    return s
end

local xml = game and (readFile(game .. '/Data/Config/blocks.xml') or readFile(game))
if not xml then
    print('blocks.xml: skipped (give the game folder as the second argument or in D8_GAME_DIR)')
else
    xml = xml:gsub('<!%-%-.-%-%->', '')
    local blocks, order, cur, nest = {}, {}, nil, 0
    for tag in xml:gmatch('<[^>]+>') do
        local closing, el = tag:match('^<(/?)([%w_]+)')
        if el == 'block' then
            if closing == '/' then cur = nil
            else
                local name = tag:match('name="([^"]*)"')
                cur = { props = {}, ext = nil, skip = {} }
                blocks[name] = cur
                order[#order + 1] = name
                nest = 0
            end
        elseif el == 'property' and cur then
            if closing == '/' then
                if nest > 0 then nest = nest - 1 end
            elseif tag:find('class="') and not tag:find('/>$') then
                nest = nest + 1
            elseif nest == 0 then
                local pn, pv = tag:match('name="([^"]*)"'), tag:match('value="([^"]*)"')
                if pn == 'Extends' then
                    cur.ext = pv
                    for s in (tag:match('param1="([^"]*)"') or ''):gmatch('[^,%s]+') do cur.skip[s] = true end
                elseif pn then
                    cur.props[pn] = pv
                end
            end
        end
    end
    local function prop(name, key, depth)
        local b = blocks[name]
        if not b or (depth or 0) > 30 then return nil end
        if b.props[key] ~= nil then return b.props[key] end
        if b.ext and not b.skip[key] then return prop(b.ext, key, (depth or 0) + 1) end
        return nil
    end
    local function nums(s, default)
        if not s then return default end
        local t = {}
        for n in s:gmatch('[^,]+') do t[#t + 1] = tonumber(n) end
        return t
    end
    local function modelName(s)
        if not s then return nil end
        return (s:match('([^/]+)$') or s):gsub('%.prefab$', ''):gsub('Prefab$', '')
    end
    local function same(a, b)
        for i = 1, 3 do if math.abs((a[i] or 0) - (b[i] or 0)) > 1e-9 then return false end end
        return true
    end
    check(#order > 1000, 'blocks.xml: read (' .. #order .. ' blocks)')

    local tvsInGame = {}
    for _, name in ipairs(order) do
        local model = modelName(prop(name, 'Model'))
        local shows = model and D8Tv.Models[model] ~= nil
        if D8Tv.IsTvBlock(name) then tvsInGame[#tvsInGame + 1] = name end
        if shows or D8Tv.IsTvBlock(name) then
            local b = D8Tv.Blocks[name]
            check(b ~= nil, name .. ': shows a measured model or counts as a TV, so it must be in D8Tv.Blocks')
            if b then
                check(b.model == model, ('%s: model %s in the table, %s in blocks.xml'):format(name, tostring(b.model), tostring(model)))
                check(same(b.offset or { 0, 0.5, 0 }, nums(prop(name, 'ModelOffset'), { 0, 0.5, 0 })),
                    name .. ': ModelOffset as in blocks.xml (' .. tostring(prop(name, 'ModelOffset')) .. ')')
                check(same(b.dim or { 1, 1, 1 }, nums(prop(name, 'MultiBlockDim'), { 1, 1, 1 })),
                    name .. ': MultiBlockDim as in blocks.xml (' .. tostring(prop(name, 'MultiBlockDim')) .. ')')
                check(prop(name, 'Shape') == 'ModelEntity', name .. ': a model block')
            end
        end
    end
    for name in pairs(D8Tv.Blocks) do check(blocks[name] ~= nil, name .. ': exists in blocks.xml') end
    table.sort(tvsInGame)
    local want = {}
    for _, n in ipairs(VANILLA_TVS) do want[#want + 1] = n end
    table.sort(want)
    check(table.concat(tvsInGame, ',') == table.concat(want, ','),
        'blocks.xml: exactly the vanilla TVs count as TVs (got ' .. table.concat(tvsInGame, ', ') .. ')')
end

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
