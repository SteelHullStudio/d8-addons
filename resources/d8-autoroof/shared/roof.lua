-- d8-autoroof shape maths: plain functions without natives, so the tests run them and other scripts can use them.
--
-- The steps, each a function of its own:
--   Outline   the wall tops around the block you point at (any outline: rectangle, L, T, a courtyard)
--   Footprint the cells the roof covers: the walls, what they enclose, minus courtyards, plus the overhang
--   Heights   per cell how many layers up the roof is there, from the kind of roof (flat, shed, gable, hip, pyramid
--             or a kind of one's own)
--   Pieces    per cell the block: a slope towards the higher side, an outer or inner corner, a cap, fills below
--   Stability an estimate of what would fall, the way the game counts it (support straight down, one less per side step)
--   Boxes     the cells merged into few boxes for the preview
--
-- Coordinates: x east, z north, y up. A column key is "x,z", a cell key "x,y,z".

D8Roof = {}

local DIRS = { n = { 0, 1 }, e = { 1, 0 }, s = { 0, -1 }, w = { -1, 0 } }
local ORDER = { 'n', 'e', 's', 'w' }
local DIAG = { ne = { 1, 1, 'n', 'e' }, se = { 1, -1, 's', 'e' }, sw = { -1, -1, 's', 'w' }, nw = { -1, 1, 'n', 'w' } }
local DIAG_ORDER = { 'ne', 'se', 'sw', 'nw' }
D8Roof.Dirs, D8Roof.DirOrder = DIRS, ORDER

-- Column and cell keys are numbers: the server's Lua engine joins text slowly (a roof has thousands of keys).
local function ck(x, z) return (x + 32768) * 65536 + (z + 32768) end
local function xzOf(k) local x = math.floor(k / 65536); return x - 32768, k - x * 65536 - 32768 end
D8Roof.ColumnKey = ck
D8Roof.ColumnXZ = xzOf
--- A key for one cell (x, y, z), as Stability's answer uses.
local function cellKey(x, y, z) return ((x + 32768) * 1024 + (y + 256)) * 65536 + (z + 32768) end
D8Roof.CellKey = cellKey
-- the key of a neighbour is the key plus an offset (keys are linear in x and z)
local X1 = 65536
local OFF = { n = 1, e = X1, s = -1, w = -X1 }
local OFF4 = { 1, X1, -1, -X1 }
local DX4, DZ4 = { 0, 1, 0, -1 }, { 1, 0, -1, 0 }
local DOFF = { ne = X1 + 1, se = X1 - 1, sw = -X1 - 1, nw = -X1 + 1 }

-- Long loops call step(); every 8 steps D8Roof.Pause() runs when set. The server sets it inside a coroutine to
-- yield when its time budget for this tick is spent, so a large roof is worked out over several ticks.
D8Roof.Pause = nil
local steps = 0
local function step()
    steps = steps + 1
    if steps >= 8 then
        steps = 0
        local p = D8Roof.Pause
        if p then p() end
    end
end
D8Roof.Step = step

-- ---------------------------------------------------------------------------------------------------------------
-- Outline
-- ---------------------------------------------------------------------------------------------------------------

--- solid(x, y, z) -> true (a block a roof can rest on), false (air or something else), nil (not loaded).
--- From the block pointed at: up to the top of that wall, then along the wall tops at that height.
--- Returns { topY, walls = { "x,z" = true }, count, minX, maxX, minZ, maxZ } or nil, why.
function D8Roof.Outline(solid, x, y, z, opts)
    opts = opts or {}
    local maxUp = opts.maxWallHeight or 32
    local maxCells = opts.maxWallCells or 2000
    local maxSize = opts.maxSize or 64
    if solid(x, y, z) ~= true then return nil, 'nowall' end
    local top = y
    for _ = 1, maxUp do
        local up = solid(x, top + 1, z)
        if up == nil then return nil, 'notloaded' end
        if not up then break end
        top = top + 1
    end
    local walls, count = {}, 0
    local minX, maxX, minZ, maxZ = x, x, z, z
    local queue, head, qn = { { x, z } }, 1, 1
    walls[ck(x, z)] = true
    count = 1
    while queue[head] do
        step()
        local c = queue[head]
        head = head + 1
        for _, d in ipairs(ORDER) do
            local nx, nz = c[1] + DIRS[d][1], c[2] + DIRS[d][2]
            local k = ck(nx, nz)
            if not walls[k] then
                local s = solid(nx, top, nz)
                if s == nil then return nil, 'notloaded' end
                -- a wall top: solid here and the roof's first layer free above it (a taller part still counts)
                if s then
                    walls[k] = true
                    count = count + 1
                    if count > maxCells then return nil, 'toolarge' end
                    if nx < minX then minX = nx end
                    if nx > maxX then maxX = nx end
                    if nz < minZ then minZ = nz end
                    if nz > maxZ then maxZ = nz end
                    if maxX - minX + 1 > maxSize or maxZ - minZ + 1 > maxSize then return nil, 'toolarge' end
                    qn = qn + 1; queue[qn] = { nx, nz }
                end
            end
        end
    end
    -- walls at the same height inside that do not touch these (the ring around a courtyard, a pillar): they count too
    if opts.scanInside ~= false then
        for sx = minX, maxX do
            for sz = minZ, maxZ do
                step()
                local k = ck(sx, sz)
                if not walls[k] then
                    local s = solid(sx, top, sz)
                    if s == nil then return nil, 'notloaded' end
                    if s then
                        walls[k] = true
                        count = count + 1
                        if count > maxCells then return nil, 'toolarge' end
                    end
                end
            end
        end
    end
    return { topY = top, walls = walls, count = count, minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

-- ---------------------------------------------------------------------------------------------------------------
-- Footprint
-- ---------------------------------------------------------------------------------------------------------------

--- How many walls one crosses from outside to reach each cell (0-1 search: leaving a wall costs 1).
local function crossings(o)
    local x0, x1, z0, z1 = o.minX - 1, o.maxX + 1, o.minZ - 1, o.maxZ + 1
    local walls = o.walls
    local dist = {}
    local fx, fz, fk = { x0 }, { z0 }, { ck(x0, z0) }
    local bx, bz, bk = {}, {}, {}
    local fn, bn = 1, 0
    dist[fk[1]] = 0
    local level = 0
    while fn > 0 do
        local i = 1
        while fk[i] do
            step()
            local x, z, k = fx[i], fz[i], fk[i]
            i = i + 1
            if dist[k] == level then
                local inWall = walls[k]
                for d = 1, 4 do
                    local nx, nz = x + DX4[d], z + DZ4[d]
                    if nx >= x0 and nx <= x1 and nz >= z0 and nz <= z1 then
                        local nk = k + OFF4[d]
                        local cost = (inWall and not walls[nk]) and 1 or 0
                        local nd = level + cost
                        local old = dist[nk]
                        if old == nil or nd < old then
                            dist[nk] = nd
                            if cost == 0 then
                                fn = fn + 1; fx[fn], fz[fn], fk[fn] = nx, nz, nk
                            else
                                bn = bn + 1; bx[bn], bz[bn], bk[bn] = nx, nz, nk
                            end
                        end
                    end
                end
            end
        end
        fx, fz, fk, bx, bz, bk = bx, bz, bk, {}, {}, {}
        fn, bn = bn, 0
        level = level + 1
    end
    return dist
end

--- The open areas enclosed by walls, as lists of column keys, with how many walls lie between them and the outside.
local function enclosed(o, dist)
    local seen, areas, an = {}, {}, 0
    local walls = o.walls
    local minX, maxX, minZ, maxZ = o.minX, o.maxX, o.minZ, o.maxZ
    for x = minX, maxX do
        local k = ck(x, minZ) - 1
        for z = minZ, maxZ do
            step()
            k = k + 1
            if not walls[k] and not seen[k] and (dist[k] or 0) > 0 then
                local cells, cn = {}, 0
                local area = { cells = cells, depth = dist[k] }
                local qx, qz, qk, h, qm = { x }, { z }, { k }, 1, 1
                seen[k] = true
                while qk[h] do
                    step()
                    local cx, cz, c = qx[h], qz[h], qk[h]
                    h = h + 1
                    cn = cn + 1; cells[cn] = c
                    for d = 1, 4 do
                        local nx, nz = cx + DX4[d], cz + DZ4[d]
                        local nk = c + OFF4[d]
                        if not seen[nk] and not walls[nk] and nx >= minX and nx <= maxX and nz >= minZ and nz <= maxZ then
                            seen[nk] = true
                            qm = qm + 1; qx[qm], qz[qm], qk[qm] = nx, nz, nk
                        end
                    end
                end
                an = an + 1; areas[an] = area
            end
        end
    end
    return areas
end

--- opts = { overhang = 0.., courtyards = 'auto' | 'roof', courtyardMinCells = 16 }
--- Returns { cells = { "x,z" = 'wall' | 'inside' | 'eave' }, list = { {x, z} }, courtyards = n, minX.. } (sorted list).
function D8Roof.Footprint(o, opts)
    opts = opts or {}
    local dist = crossings(o)
    local cells = {}
    for k in pairs(o.walls) do cells[k] = 'wall' end
    local courtyards = 0
    local blocked = {}
    for _, a in ipairs(enclosed(o, dist)) do
        -- behind an even number of walls (2, 4..) and big enough: an open courtyard inside the building
        local yard = opts.courtyards ~= 'roof' and a.depth % 2 == 0 and #a.cells >= (opts.courtyardMinCells or 16)
        if yard then
            courtyards = courtyards + 1
            for _, k in ipairs(a.cells) do blocked[k] = true end
        else
            for _, k in ipairs(a.cells) do cells[k] = 'inside' end
        end
    end
    local over = math.max(0, math.floor(opts.overhang or 0))
    local minX, maxX, minZ, maxZ = o.minX, o.maxX, o.minZ, o.maxZ
    -- grow by one ring per block of overhang (8 neighbours); the box grows by the same
    local edge, en = {}, 0
    for k in pairs(cells) do step(); en = en + 1; edge[en] = k end
    for _ = 1, over do
        local add, ad = {}, 0
        for i = 1, en do
            step()
            local k = edge[i]
            for dx = -X1, X1, X1 do
                for dz = -1, 1 do
                    local nk = k + dx + dz
                    if not cells[nk] then cells[nk] = 'eave'; ad = ad + 1; add[ad] = nk end
                end
            end
        end
        edge, en = add, ad
    end
    minX, maxX, minZ, maxZ = minX - over, maxX + over, minZ - over, maxZ + over
    local list, ln = {}, 0
    for x = minX, maxX do
        local k = ck(x, minZ) - 1
        for z = minZ, maxZ do
            step()
            k = k + 1
            if cells[k] then ln = ln + 1; list[ln] = { x, z, k } end
        end
    end
    return { cells = cells, list = list, courtyards = courtyards, minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

-- ---------------------------------------------------------------------------------------------------------------
-- Heights: the distance a kind of roof measures, then layers = floor(distance * pitch)
-- ---------------------------------------------------------------------------------------------------------------

--- From the edge: 0 at the cells next to the outside, one more per step inwards (4 neighbours).
function D8Roof.EdgeDistance(f)
    local d, q, h, qn = {}, {}, 1, 0
    local cells = f.cells
    for _, c in ipairs(f.list) do
        step()
        local k = c[3] or ck(c[1], c[2])
        for i = 1, 4 do
            if not cells[k + OFF4[i]] then
                d[k] = 0
                qn = qn + 1; q[qn] = k
                break
            end
        end
    end
    while q[h] do
        step()
        local k = q[h]
        h = h + 1
        local v = d[k] + 1
        for i = 1, 4 do
            local nk = k + OFF4[i]
            if cells[nk] and d[nk] == nil then
                d[nk] = v
                qn = qn + 1; q[qn] = nk
            end
        end
    end
    return d
end

--- For every cell the run of roof cells through it along x and along z: cells before and after. Worked out once
--- per footprint (f.runs), one pass per row and per column.
local function runs(f)
    if f.runs then return f.runs end
    local R = {}
    for _, c in ipairs(f.list) do step(); R[c[3] or ck(c[1], c[2])] = { 0, 0, 0, 0 } end
    for z = f.minZ, f.maxZ do
        local start, k0 = nil, ck(f.minX, z)
        for x = f.minX, f.maxX + 1 do
            step()
            local r = x <= f.maxX and R[k0 + (x - f.minX) * X1]
            if r and not start then start = x end
            if not r and start then
                for sx = start, x - 1 do local q = R[k0 + (sx - f.minX) * X1]; q[1] = sx - start; q[2] = x - 1 - sx end
                start = nil
            end
        end
    end
    for x = f.minX, f.maxX do
        local start, k0 = nil, ck(x, f.minZ)
        for z = f.minZ, f.maxZ + 1 do
            step()
            local r = z <= f.maxZ and R[k0 + z - f.minZ]
            if r and not start then start = z end
            if not r and start then
                for sz = start, z - 1 do local q = R[k0 + sz - f.minZ]; q[3] = sz - start; q[4] = z - 1 - sz end
                start = nil
            end
        end
    end
    f.runs = R
    return R
end

--- The run of roof cells through (x, z) along one axis: cells before and after.
local function run(f, x, z, ax)
    local r = runs(f)[ck(x, z)]
    if not r then return 0, 0 end
    if ax == 'x' then return r[1], r[2] end
    return r[3], r[4]
end
D8Roof.Run = run

--- Built-in distances. info = { ridge = 'auto'|'x'|'z', low = 'n'|'e'|'s'|'w' (shed: the low side) }
D8Roof.Distance = {}

function D8Roof.Distance.none() return function() return 0 end end

function D8Roof.Distance.edge(f)
    local d = D8Roof.EdgeDistance(f)
    return function(x, z) return d[ck(x, z)] or 0 end
end

--- Gable: the ridge runs along the longer side of each wing; the distance is to the eaves across it.
function D8Roof.Distance.ridge(f, info)
    local R = runs(f)
    local along = info.ridge
    return function(x, z, k)
        local r = R[k or ck(x, z)]
        if not r then return 0 end
        local xa, xb, za, zb = r[1], r[2], r[3], r[4]
        local ax = along
        if ax ~= 'x' and ax ~= 'z' then ax = (xa + xb) >= (za + zb) and 'x' or 'z' end
        if ax == 'x' then return za < zb and za or zb end
        return xa < xb and xa or xb
    end
end

--- Shed: one slope, low on the side info.low, rising across the building.
function D8Roof.Distance.side(f, info)
    local low = info.low or 's'
    return function(x, z)
        if low == 'n' or low == 's' then
            local a, b = run(f, x, z, 'z')
            return low == 's' and a or b
        end
        local a, b = run(f, x, z, 'x')
        return low == 'w' and a or b
    end
end

--- Pyramid: one peak over the middle, all four sides rising to it (a long building gets filled triangles at the
--- long sides, like gable ends).
function D8Roof.Distance.center(f)
    local cx, cz = (f.minX + f.maxX) / 2, (f.minZ + f.maxZ) / 2
    local r = math.max(f.maxX - f.minX, f.maxZ - f.minZ) / 2
    return function(x, z)
        local m = math.max(math.abs(x - cx), math.abs(z - cz))
        return math.max(0, math.floor(r - m + 0.0001))
    end
end

--- kind = { distance = 'none'|'edge'|'ridge'|'side'|'center' } or { height = function(x, z, ctx) -> layers }.
--- Returns { "x,z" = layers } and the highest.
function D8Roof.Heights(f, kind, info)
    info = info or {}
    local pitch = tonumber(info.pitch) or 1
    local maxH = info.maxHeight or 24
    local H, top = {}, 0
    local measure
    if type(kind.height) == 'function' then
        local ctx = { footprint = f, edge = D8Roof.EdgeDistance(f), run = function(x, z, ax) return run(f, x, z, ax) end, info = info }
        measure = function(x, z) return kind.height(x, z, ctx) end
        pitch = 1
    else
        local make = D8Roof.Distance[kind.distance or 'edge'] or D8Roof.Distance.edge
        measure = make(f, info)
    end
    for _, c in ipairs(f.list) do
        step()
        local v = math.floor((tonumber(measure(c[1], c[2], c[3])) or 0) * pitch + 0.0001)
        if v < 0 then v = 0 end
        if v > maxH then v = maxH end
        H[c[3] or ck(c[1], c[2])] = v
        if v > top then top = v end
    end
    return H, top
end

-- ---------------------------------------------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------------------------------------------

--- What goes on a column with layers h, from its neighbours: 'slope' (face = the higher side), 'inner' (two sides
--- higher, face between them), 'outer' (only a corner higher), 'cap' (nothing higher), or 'flat' (a flat roof).
function D8Roof.PieceAt(H, x, z, flat, k)
    if flat then return 'flat' end
    k = k or ck(x, z)
    local h = H[k]
    local up1, up2, n = nil, nil, 0
    for i = 1, 4 do
        local v = H[k + OFF4[i]]
        if v and v > h then
            n = n + 1
            if n == 1 then up1 = ORDER[i] else up2 = ORDER[i] end
        end
    end
    if n == 1 then return 'slope', up1 end
    if n == 2 then
        for _, dg in ipairs(DIAG_ORDER) do
            local t = DIAG[dg]
            if (up1 == t[3] and up2 == t[4]) or (up1 == t[4] and up2 == t[3]) then return 'inner', dg end
        end
        return 'cap'   -- both opposite sides higher: a trough
    end
    if n > 2 then return 'cap' end
    for _, dg in ipairs(DIAG_ORDER) do
        local v = H[k + DOFF[dg]]
        if v and v > h then return 'outer', dg end
    end
    return 'cap'
end

--- f = Footprint, H = Heights, y0 = the first layer (wall top + 1).
--- opts = { flat = bool, fillEnds = bool (gable ends and pyramid sides closed down to the walls), underlay = bool
---          (a block under each slope, so every piece rests on something) }
--- Returns a list of { x, y, z, piece, face, column = 'wall'|'inside'|'eave' }, sorted from low to high.
function D8Roof.Pieces(f, H, y0, opts)
    opts = opts or {}
    local out, on = {}, 0
    for _, c in ipairs(f.list) do
        step()
        local x, z = c[1], c[2]
        local k = c[3] or ck(x, z)
        local h = H[k]
        local piece, face = D8Roof.PieceAt(H, x, z, opts.flat, k)
        on = on + 1; out[on] = { x = x, y = y0 + h, z = z, piece = piece, face = face, column = f.cells[k] }
        -- below the piece: down to the lowest roof neighbour's layer (steep pitches), the walls' own top for closed
        -- ends, one block when underlaid
        local low = h
        for i = 1, 4 do
            local n = H[k + OFF4[i]]
            if n and n < low then low = n end
        end
        local from = low + 1
        if opts.fillEnds and f.cells[k] == 'wall' then from = 0 end
        if opts.underlay and h > 0 and from > h - 1 then from = h - 1 end
        for y = from, h - 1 do
            on = on + 1; out[on] = { x = x, y = y0 + y, z = z, piece = 'fill', column = f.cells[k] }
        end
    end
    -- bottom layer first (in the order the columns were made), without a sort: few layers, many cells
    local byY, ys, nY = {}, {}, {}
    for i = 1, on do
        step()
        local c = out[i]
        local b = byY[c.y]
        if not b then b = {}; byY[c.y] = b; nY[c.y] = 0; ys[#ys + 1] = c.y end
        local m = nY[c.y] + 1
        nY[c.y] = m
        b[m] = c
    end
    table.sort(ys)
    local sorted, sn = {}, 0
    for _, y in ipairs(ys) do
        local b = byY[y]
        for i = 1, nY[y] do step(); sn = sn + 1; sorted[sn] = b[i] end
    end
    return sorted
end

-- ---------------------------------------------------------------------------------------------------------------
-- Stability (an estimate)
-- ---------------------------------------------------------------------------------------------------------------

--- cells = the roof's cells; standsOn(x, y, z) -> true for a cell resting on something that holds (a wall top).
--- Straight up keeps the value, a side step costs `step`; a cell at 0 or below would fall.
--- Returns { "x,y,z" = value } and how many would fall.
function D8Roof.Stability(cells, standsOn, max, cost)
    max, cost = max or 15, cost or 1
    -- number keys: x and z offset into 0..4095, y 0..511
    local function key(x, y, z) return ((x + 2048) * 512 + y) * 4096 + (z + 2048) end
    local at, val, buckets = {}, {}, {}
    for _, c in ipairs(cells) do step(); at[key(c.x, c.y, c.z)] = c end
    local function push(k, v)
        if v <= 0 or (val[k] or 0) >= v then return end
        val[k] = v
        local b = buckets[v]
        if not b then b = { n = 0 }; buckets[v] = b end
        local m = b.n + 1
        b.n = m
        b[m] = k
    end
    for k, c in pairs(at) do step(); if standsOn(c.x, c.y, c.z) then push(k, max) end end
    local UP, X, Z = 4096, 512 * 4096, 1
    for v = max, 1, -1 do
        local list = buckets[v]
        local i = 1
        while list and list[i] do
            step()
            local k = list[i]
            i = i + 1
            if val[k] == v then
                if at[k + UP] then push(k + UP, v) end
                local w = v - cost
                if at[k - UP] then push(k - UP, w) end
                if at[k + X] then push(k + X, w) end
                if at[k - X] then push(k - X, w) end
                if at[k + Z] then push(k + Z, w) end
                if at[k - Z] then push(k - Z, w) end
            end
        end
    end
    local out, falls = {}, 0
    for k, c in pairs(at) do
        step()
        local v = val[k]
        if v then out[cellKey(c.x, c.y, c.z)] = v else falls = falls + 1 end
    end
    return out, falls
end

-- ---------------------------------------------------------------------------------------------------------------
-- Boxes for the preview
-- ---------------------------------------------------------------------------------------------------------------

--- Merges cells into boxes { min = {x,y,z}, max = {x+1,y+1,z+1} }: runs along x, then equal runs along z, per layer.
--- When there are still more than maxBoxes, each layer becomes one box around it.
function D8Roof.Boxes(cells, maxBoxes)
    local layers, ys = {}, {}
    for _, c in ipairs(cells) do
        step()
        local L = layers[c.y]
        if not L then L = {}; layers[c.y] = L; ys[#ys + 1] = c.y end
        L[ck(c.x, c.z)] = true
    end
    table.sort(ys)
    local boxes, bn = {}, 0
    for _, y in ipairs(ys) do
        local L = layers[y]
        local runs = {}   -- z -> list of { x0, x1 }
        local zs, minX, maxX = {}, math.huge, -math.huge
        for k in pairs(L) do
            step()
            local x, z = xzOf(k)
            x, z = tonumber(x), tonumber(z)
            if not runs[z] then runs[z] = { n = 0 }; zs[#zs + 1] = z end
            if x < minX then minX = x end
            if x > maxX then maxX = x end
        end
        table.sort(zs)
        for _, z in ipairs(zs) do
            step()
            local x = minX
            while x <= maxX do
                if L[ck(x, z)] then
                    local x1 = x
                    while L[ck(x1 + 1, z)] do x1 = x1 + 1 end
                    local rz = runs[z]; rz.n = rz.n + 1; rz[rz.n] = { x, x1 }
                    x = x1 + 1
                else
                    x = x + 1
                end
            end
        end
        local open = {}   -- "x0,x1" -> box still growing along z
        for _, z in ipairs(zs) do
            local now = {}
            for _, r in ipairs(runs[z]) do
                local key = ck(r[1], r[2])
                local b = open[key]
                if b and b.max[3] == z then
                    b.max[3] = z + 1
                else
                    b = { min = { r[1], y, z }, max = { r[2] + 1, y + 1, z + 1 } }
                    bn = bn + 1; boxes[bn] = b
                end
                now[key] = b
            end
            open = now
        end
    end
    if maxBoxes and #boxes > maxBoxes then
        local merged, byY = {}, {}
        for _, b in ipairs(boxes) do
            local m = byY[b.min[2]]
            if not m then
                m = { min = { b.min[1], b.min[2], b.min[3] }, max = { b.max[1], b.max[2], b.max[3] } }
                byY[b.min[2]] = m
                merged[#merged + 1] = m
            else
                for i = 1, 3 do
                    if b.min[i] < m.min[i] then m.min[i] = b.min[i] end
                    if b.max[i] > m.max[i] then m.max[i] = b.max[i] end
                end
            end
        end
        boxes = merged
        while #boxes > maxBoxes do table.remove(boxes) end
    end
    return boxes
end

-- ---------------------------------------------------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------------------------------------------------

function D8Roof.Fill(text, values)
    return (tostring(text or ''):gsub('{(%w+)}', function(k)
        local v = values and values[k]
        if v == nil then return '{' .. k .. '}' end
        return tostring(v)
    end))
end

--- The side a player looks towards, from a yaw in degrees (0 = north, 90 = east, the game's own way).
function D8Roof.Facing(yaw)
    local a = ((tonumber(yaw) or 0) % 360 + 360) % 360
    if a < 45 or a >= 315 then return 'n' end
    if a < 135 then return 'e' end
    if a < 225 then return 's' end
    return 'w'
end
