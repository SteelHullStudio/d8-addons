-- d8-autoroof shape maths: every kind of roof on a square, a long, an L, a T and a courtyard building.
-- Run from the repository root: luajit tests/d8-autoroof_shapes_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
assert(loadfile('resources/d8-autoroof/shared/roof.lua'))()

-- A building: walls 1 thick, 3 high (y 1..3) on ground at y 0, from rectangles of wall rings.
local function building(rects, inner)
    local wall = {}
    local function ring(x0, z0, x1, z1)
        for x = x0, x1 do wall[x .. ',' .. z0] = true; wall[x .. ',' .. z1] = true end
        for z = z0, z1 do wall[x0 .. ',' .. z] = true; wall[x1 .. ',' .. z] = true end
    end
    -- the union of the rectangles' outlines (cells of one rectangle inside another are no wall)
    local inside = {}
    for _, r in ipairs(rects) do for x = r[1], r[3] do for z = r[2], r[4] do inside[x .. ',' .. z] = true end end end
    for k in pairs(inside) do
        local x, z = k:match('(-?%d+),(-?%d+)'); x, z = tonumber(x), tonumber(z)
        if not (inside[(x + 1) .. ',' .. z] and inside[(x - 1) .. ',' .. z] and inside[x .. ',' .. (z + 1)] and inside[x .. ',' .. (z - 1)]
            and inside[(x + 1) .. ',' .. (z + 1)] and inside[(x - 1) .. ',' .. (z - 1)] and inside[(x + 1) .. ',' .. (z - 1)] and inside[(x - 1) .. ',' .. (z + 1)]) then
            wall[k] = true
        end
    end
    if inner then ring(inner[1], inner[2], inner[3], inner[4]) end
    local function solid(x, y, z)
        if y <= 0 then return true end
        if y <= 3 then return wall[x .. ',' .. z] == true end
        return false
    end
    return solid, wall
end

local SHAPES = {
    square = { rects = { { 0, 0, 7, 7 } }, aim = { 0, 2, 3 } },
    long = { rects = { { 0, 0, 13, 5 } }, aim = { 5, 2, 0 } },
    L = { rects = { { 0, 0, 11, 5 }, { 0, 0, 5, 11 } }, aim = { 0, 2, 8 } },
    T = { rects = { { 0, 6, 14, 11 }, { 5, 0, 9, 11 } }, aim = { 7, 2, 0 } },
    courtyard = { rects = { { 0, 0, 13, 13 } }, inner = { 4, 4, 9, 9 }, aim = { 0, 2, 6 } },
}
local KINDS = {
    flat = { distance = 'none', flat = true },
    shed = { distance = 'side' },
    gable = { distance = 'ridge' },
    hip = { distance = 'edge' },
    pyramid = { distance = 'center' },
}
local ck = D8Roof.ColumnKey

for _, shapeName in ipairs({ 'square', 'long', 'L', 'T', 'courtyard' }) do
    local sh = SHAPES[shapeName]
    local solid, wall = building(sh.rects, sh.inner)
    local o, why = D8Roof.Outline(solid, sh.aim[1], sh.aim[2], sh.aim[3], {})
    check(o and o.topY == 3, shapeName .. ': the wall tops at y 3 (' .. tostring(why) .. ')')
    if o then
        local walls = 0
        for _ in pairs(wall) do walls = walls + 1 end
        check(o.count == walls, shapeName .. ': every wall top found (' .. o.count .. ' of ' .. walls .. ')')
        local f = D8Roof.Footprint(o, { overhang = 0 })
        if shapeName == 'courtyard' then
            check(f.courtyards == 1 and not f.cells[ck(6, 6)] and f.cells[ck(2, 2)] == 'inside', 'courtyard: the yard stays open, the rooms around it are roofed')
            local roofAll = D8Roof.Footprint(o, { courtyards = 'roof' })
            check(roofAll.cells[ck(6, 6)] == 'inside', 'courtyard: courtyards = roof covers it too')
        else
            check(f.courtyards == 0, shapeName .. ': no courtyard')
        end
        local fo = D8Roof.Footprint(o, { overhang = 1 })
        check(fo.cells[ck(sh.aim[1], o.minZ - 1)] == 'eave' and #fo.list > #f.list, shapeName .. ': an overhang of 1 all round')
        for _, kindName in ipairs({ 'flat', 'shed', 'gable', 'hip', 'pyramid' }) do
            local kind = KINDS[kindName]
            local tag = shapeName .. ' ' .. kindName .. ': '
            local H, top = D8Roof.Heights(fo, kind, { pitch = 1, low = 's', ridge = 'auto' })
            local cells = D8Roof.Pieces(fo, H, o.topY + 1, { flat = kind.flat, fillEnds = true, underlay = true })
            -- one block per cell, never in a wall top, never in the yard
            local seen, twice, inWall, inYard = {}, 0, 0, 0
            for _, c in ipairs(cells) do
                local k = c.x .. ',' .. c.y .. ',' .. c.z
                if seen[k] then twice = twice + 1 end
                seen[k] = true
                if c.y <= o.topY then inWall = inWall + 1 end
                if shapeName == 'courtyard' and c.x >= 5 and c.x <= 8 and c.z >= 5 and c.z <= 8 and c.column ~= 'eave' then inYard = inYard + 1 end
            end
            check(twice == 0 and inWall == 0 and inYard == 0, tag .. 'one block per cell, above the walls, none in the yard')
            -- every slope rises towards a higher neighbour by one step
            local bad = 0
            for _, c in ipairs(cells) do
                if c.piece == 'slope' then
                    local d = D8Roof.Dirs[c.face]
                    local n = H[ck(c.x + d[1], c.z + d[2])]
                    if not n or n <= H[ck(c.x, c.z)] then bad = bad + 1 end
                end
            end
            check(bad == 0, tag .. 'every slope faces up the roof')
            local counts = {}
            for _, c in ipairs(cells) do counts[c.piece] = (counts[c.piece] or 0) + 1 end
            if kindName == 'flat' then
                check(top == 0 and counts.flat == #fo.list and #cells == #fo.list, tag .. 'one flat layer')
            elseif kindName == 'hip' then
                check((counts.outer or 0) >= 4, tag .. 'outer corners at the corners (' .. (counts.outer or 0) .. ')')
                if shapeName == 'L' or shapeName == 'T' then check((counts.inner or 0) >= 1, tag .. 'a valley where the wings meet') end
                if shapeName == 'square' then check(top == 4, tag .. 'square 8+2: up to 4 layers (' .. top .. ')') end
            elseif kindName == 'gable' then
                if shapeName == 'long' then
                    -- ridge along x: across z the layers rise, along x they stay the same (apart from the ends)
                    check(H[ck(3, 2)] == H[ck(9, 2)] and H[ck(3, 2)] > H[ck(3, -1)], tag .. 'the ridge runs along the long side')
                    check((counts.fill or 0) > 0, tag .. 'gable ends are filled')
                end
                if shapeName == 'square' then check(top == 4, tag .. 'square: ridge 4 layers up (' .. top .. ')') end
            elseif kindName == 'shed' then
                local x = sh.aim[1] == 0 and 3 or sh.aim[1]
                check(H[ck(x, o.minZ - 1)] == 0 and H[ck(x, o.minZ + 2)] == 3, tag .. 'low on the south side, one up per cell')
            elseif kindName == 'pyramid' then
                local peaks = 0
                for _, c in ipairs(fo.list) do if H[ck(c[1], c[2])] == top then peaks = peaks + 1 end end
                local rect = shapeName == 'square' or shapeName == 'long'
                check(top >= 3 and (not rect or peaks <= 4), tag .. 'one peak in the middle (' .. peaks .. ' cells at ' .. top .. ')')
            end
            -- stability: resting on the wall tops, nothing of these small roofs falls
            local _, falls = D8Roof.Stability(cells, function(x, y, z) return y == o.topY + 1 and wall[x .. ',' .. z] == true end, 15, 1)
            check(falls == 0, tag .. 'nothing falls (' .. falls .. ')')
            -- the boxes cover exactly the cells
            local boxes = D8Roof.Boxes(cells, 1000)
            local vol = 0
            for _, b in ipairs(boxes) do vol = vol + (b.max[1] - b.min[1]) * (b.max[2] - b.min[2]) * (b.max[3] - b.min[3]) end
            check(vol == #cells and #boxes < #cells, tag .. ('%d cells in %d boxes'):format(#cells, #boxes))
        end
    end
end

-- Without underlay a pitch-1 roof floats: every step up only touches the one below at an edge.
do
    local solid, wall = building({ { 0, 0, 7, 7 } })
    local o = D8Roof.Outline(solid, 0, 2, 3, {})
    local f = D8Roof.Footprint(o, { overhang = 0 })
    local H = D8Roof.Heights(f, KINDS.hip, { pitch = 1 })
    local bare = D8Roof.Pieces(f, H, 4, { underlay = false })
    local _, falls = D8Roof.Stability(bare, function(x, y, z) return y == 4 and wall[x .. ',' .. z] end, 15, 1)
    check(falls > 0, 'hip without underlay: the upper steps would fall (' .. falls .. ')')
end

-- A wide flat roof: the middle is too far from the walls.
do
    local solid, wall = building({ { 0, 0, 39, 39 } })
    local o = D8Roof.Outline(solid, 0, 2, 5, { maxSize = 64 })
    local f = D8Roof.Footprint(o, {})
    local H = D8Roof.Heights(f, KINDS.flat, {})
    local cells = D8Roof.Pieces(f, H, 4, { flat = true })
    local _, falls = D8Roof.Stability(cells, function(x, y, z) return y == 4 and wall[x .. ',' .. z] end, 15, 1)
    check(falls > 0, '40x40 flat: the middle would fall (' .. falls .. ')')
end

-- Steep pitch 2: the steps are closed below each piece.
do
    local solid = building({ { 0, 0, 7, 7 } })
    local o = D8Roof.Outline(solid, 0, 2, 3, {})
    local f = D8Roof.Footprint(o, {})
    local H = D8Roof.Heights(f, KINDS.gable, { pitch = 2 })
    local cells = D8Roof.Pieces(f, H, 4, {})
    local col = {}
    for _, c in ipairs(cells) do if c.x == 3 and c.z == 1 then col[#col + 1] = c.y end end
    check(H[ck(3, 1)] == 2 and #col == 2, 'pitch 2: a piece and one fill below it (' .. #col .. ')')
end

-- Errors and edge cases.
do
    local solid = building({ { 0, 0, 7, 7 } })
    check(select(2, D8Roof.Outline(solid, 3, 2, 3, {})) == 'nowall', 'pointing at air: no wall')
    check(select(2, D8Roof.Outline(solid, 0, 2, 3, { maxSize = 5 })) == 'toolarge', 'larger than maxSize: refused')
    check(select(2, D8Roof.Outline(function(x, y, z) if x > 3 then return nil end return solid(x, y, z) end, 0, 2, 3, {})) == 'notloaded', 'a part not loaded: refused')
    local own = { height = function(x, z, ctx) return ctx.edge[ck(x, z)] >= 2 and 2 or 0 end }
    local o = D8Roof.Outline(solid, 0, 2, 3, {})
    local f = D8Roof.Footprint(o, {})
    local H, top = D8Roof.Heights(f, own, {})
    check(top == 2 and H[ck(0, 0)] == 0 and H[ck(3, 3)] == 2, 'a kind of its own: a height function')
    check(D8Roof.Facing(10) == 'n' and D8Roof.Facing(100) == 'e' and D8Roof.Facing(-90) == 'w' and D8Roof.Facing(180) == 's', 'facing from yaw')
end

io.write(('d8-autoroof shapes: %d passed, %d failed\n'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
