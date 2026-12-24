-- d8-autoroof: the block rotations in the config follow from the game's own shape data, not from a guess.
-- From Data/Config/shapes.xml at rotation 0: the slope plane (WaterClipPlane: normal x, y, z) and the faces water
-- flows through (WaterFlow; the other sides are closed). From the game code: rotation k turns a block by k * 90
-- degrees about the vertical (Quaternion.AngleAxis(90 * k, up)), which turns north (+z) to east (+x).
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
Config = {}
assert(loadfile('resources/d8-autoroof/config.default.lua'))()

local GAME = {
    ramp = { normal = { 0, 0.7071068, 0.7071068 }, flow = { 'T', 'N', 'W', 'E' } },
    rampInsideCornerFull = { normal = { 0.3837562, 0.8215573, 0.4216335 }, flow = { 'T', 'N', 'E' } },
}

-- one step of 90 degrees about up: (x, z) -> (z, -x)
local function turn(x, z, k)
    for _ = 1, k do x, z = z, -x end
    return x, z
end
local function sideOf(x, z)
    local s = ''
    if z > 0.1 then s = 'n' elseif z < -0.1 then s = 's' end
    if x > 0.1 then s = s .. 'e' elseif x < -0.1 then s = s .. 'w' end
    return s
end
local VEC = { n = { 0, 1 }, e = { 1, 0 }, s = { 0, -1 }, w = { -1, 0 } }

check(sideOf(turn(0, 1, 1)) == 'e' and sideOf(turn(0, 1, 2)) == 's' and sideOf(turn(0, 1, 3)) == 'w', 'one rotation step turns north to east')

-- the slope faces where its plane's normal points (the low side); it rises to the other side
for name, table_ in pairs({ ramp = Config.Facing, rampInsideCornerFull = Config.InnerFacing }) do
    local g = GAME[name]
    for k = 0, 3 do
        local lx, lz = turn(g.normal[1], g.normal[3], k)
        local high = sideOf(-lx, -lz)
        check(table_[high] == k, ('%s rising to %s: rotation %d (config %s)'):format(name, high, k, tostring(table_[high])))
    end
    -- cross-check at rotation 0: the closed faces are the high sides
    local open = {}
    for _, f in ipairs(g.flow) do open[f:lower()] = true end
    local closed = {}
    for _, d in ipairs({ 'n', 'e', 's', 'w' }) do if not open[d] then closed[#closed + 1] = d end end
    local hx, hz = 0, 0
    for _, d in ipairs(closed) do hx, hz = hx + VEC[d][1], hz + VEC[d][2] end
    local lx, lz = g.normal[1], g.normal[3]
    check(sideOf(hx, hz) == sideOf(-lx, -lz), ('%s: closed sides (%s) are the high side of its plane'):format(name, table.concat(closed, ',')))
end

-- every side and corner has a rotation, all four different
for name, t in pairs({ Facing = Config.Facing, InnerFacing = Config.InnerFacing, CornerFacing = Config.CornerFacing }) do
    local seen, n = {}, 0
    for _, v in pairs(t) do if not seen[v] and v >= 0 and v <= 3 then seen[v] = true; n = n + 1 end end
    check(n == 4, name .. ': four different rotations')
end

io.write(('d8-autoroof rotation: %d passed, %d failed\n'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
