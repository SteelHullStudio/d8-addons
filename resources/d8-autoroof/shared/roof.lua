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

local function ck(x, z) return x .. ',' .. z end
D8Roof.ColumnKey = ck

-- Long loops call step(); every 64 steps D8Roof.Pause() runs when set. The server sets it inside a coroutine to
-- yield when its time budget for this tick is spent, so a large roof is worked out over several ticks.
D8Roof.Pause = nil
local steps = 0
local function step()
    steps = steps + 1
    if steps >= 64 then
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
    local queue, head = { { x, z } }, 1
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
                    queue[#queue + 1] = { nx, nz }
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
    local dist = {}
    local front, back = { { x0, z0 } }, {}
    dist[ck(x0, z0)] = 0
    local level = 0
    while #front > 0 do
        local i = 1
        while front[i] do
            step()
            local c = front[i]
            i = i + 1
            local k = ck(c[1], c[2])
            if dist[k] == level then
                local inWall = o.walls[k]
                for _, d in ipairs(ORDER) do
                    local nx, nz = c[1] + DIRS[d][1], c[2] + DIRS[d][2]
                    if nx >= x0 and nx <= x1 and nz >= z0 and nz <= z1 then
                        local nk = ck(nx, nz)
                        local cost = (inWall and not o.walls[nk]) and 1 or 0
                        local nd = level + cost
                        if dist[nk] == nil or nd < dist[nk] then
                            dist[nk] = nd
                            if cost == 0 then front[#front + 1] = { nx, nz } else back[#back + 1] = { nx, nz } end
                        end
                    end
                end
            end
        end
        front, back = back, {}
        level = level + 1
    end
    return dist
end

--- The open areas enclosed by walls, as lists of column keys, with how many walls lie between them and the outside.
local function enclosed(o, dist)
    local seen, areas = {}, {}
    for x = o.minX, o.maxX do
        for z = o.minZ, o.maxZ do
            local k = ck(x, z)
            if not o.walls[k] and not seen[k] and (dist[k] or 0) > 0 then
                local area = { cells = {}, depth = dist[k] }
                local q, h = { { x, z } }, 1
                seen[k] = true
                while q[h] do
                    step()
                    local c = q[h]
                    h = h + 1
                    area.cells[#area.cells + 1] = ck(c[1], c[2])
                    for _, d in ipairs(ORDER) do
                        local nx, nz = c[1] + DIRS[d][1], c[2] + DIRS[d][2]
                        local nk = ck(nx, nz)
                        if not seen[nk] and not o.walls[nk] and nx >= o.minX and nx <= o.maxX and nz >= o.minZ and nz <= o.maxZ then
                            seen[nk] = true
                            q[#q + 1] = { nx, nz }
                        end
                    end
                end
                areas[#areas + 1] = area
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
    local coords = {}
    for x = o.minX, o.maxX do
        for z = o.minZ, o.maxZ do if cells[ck(x, z)] then coords[#coords + 1] = { x, z } end end
    end
    for _ = 1, over do
        local add = {}
        for _, c in ipairs(coords) do
            step()
            local x, z = c[1], c[2]
            for dx = -1, 1 do
                for dz = -1, 1 do
                    local nk = ck(x + dx, z + dz)
                    if not cells[nk] then add[nk] = { x + dx, z + dz } end
                end
            end
        end
        for nk, c in pairs(add) do
            cells[nk] = 'eave'
            coords[#coords + 1] = c
            if c[1] < minX then minX = c[1] end
            if c[1] > maxX then maxX = c[1] end
            if c[2] < minZ then minZ = c[2] end
            if c[2] > maxZ then maxZ = c[2] end
        end
    end
    local list = {}
    for x = minX, maxX do
        for z = minZ, maxZ do
            if cells[ck(x, z)] then list[#list + 1] = { x, z } end
        end
    end
    return { cells = cells, list = list, courtyards = courtyards, minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }
end

-- ---------------------------------------------------------------------------------------------------------------
-- Heights: the distance a kind of roof measures, then layers = floor(distance * pitch)
-- ---------------------------------------------------------------------------------------------------------------

--- From the edge: 0 at the cells next to the outside, one more per step inwards (4 neighbours).
function D8Roof.EdgeDistance(f)
    local d, q, h = {}, {}, 1
    for _, c in ipairs(f.list) do
        for _, dir in ipairs(ORDER) do
            if not f.cells[ck(c[1] + DIRS[dir][1], c[2] + DIRS[dir][2])] then
                d[ck(c[1], c[2])] = 0
                q[#q + 1] = c
                break
            end
        end
    end
    while q[h] do
        step()
        local c = q[h]
        h = h + 1
        local v = d[ck(c[1], c[2])]
        for _, dir in ipairs(ORDER) do
            local nx, nz = c[1] + DIRS[dir][1], c[2] + DIRS[dir][2]
            local nk = ck(nx, nz)
            if f.cells[nk] and d[nk] == nil then
                d[nk] = v + 1
                q[#q + 1] = { nx, nz }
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
    for _, c in ipairs(f.list) do R[ck(c[1], c[2])] = { 0, 0, 0, 0 } end
    for z = f.minZ, f.maxZ do
        local start = nil
        for x = f.minX, f.maxX + 1 do
            step()
            local r = x <= f.maxX and R[ck(x, z)]
            if r and not start then start = x end
            if not r and start then
                for sx = start, x - 1 do local q = R[ck(sx, z)]; q[1] = sx - start; q[2] = x - 1 - sx end
                start = nil
            end
        end
    end
    for x = f.minX, f.maxX do
        local start = nil
        for z = f.minZ, f.maxZ + 1 do
            step()
            local r = z <= f.maxZ and R[ck(x, z)]
            if r and not start then start = z end
            if not r and start then
                for sz = start, z - 1 do local q = R[ck(x, sz)]; q[3] = sz - start; q[4] = z - 1 - sz end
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
    return function(x, z)
        local xa, xb = run(f, x, z, 'x')
        local za, zb = run(f, x, z, 'z')
        local along = info.ridge
        if along ~= 'x' and along ~= 'z' then along = (xa + xb) >= (za + zb) and 'x' or 'z' end
        if along == 'x' then return math.min(za, zb) end
        return math.min(xa, xb)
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
        local v = math.floor((tonumber(measure(c[1], c[2])) or 0) * pitch + 0.0001)
        if v < 0 then v = 0 end
        if v > maxH then v = maxH end
        H[ck(c[1], c[2])] = v
        if v > top then top = v end
    end
    return H, top
end

-- ---------------------------------------------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------------------------------------------

--- What goes on a column with layers h, from its neighbours: 'slope' (face = the higher side), 'inner' (two sides
--- higher, face between them), 'outer' (only a corner higher), 'cap' (nothing higher), or 'flat' (a flat roof).
function D8Roof.PieceAt(H, x, z, flat)
    local h = H[ck(x, z)]
    if flat then return 'flat' end
    local up = {}
    for _, d in ipairs(ORDER) do
        local n = H[ck(x + DIRS[d][1], z + DIRS[d][2])]
        if n and n > h then up[#up + 1] = d end
    end
    if #up == 1 then return 'slope', up[1] end
    if #up == 2 then
        local a, b = up[1], up[2]
        for _, dg in ipairs(DIAG_ORDER) do
            local t = DIAG[dg]
            if (a == t[3] and b == t[4]) or (a == t[4] and b == t[3]) then return 'inner', dg end
        end
        return 'cap'   -- both opposite sides higher: a trough
    end
    if #up > 2 then return 'cap' end
    for _, dg in ipairs(DIAG_ORDER) do
        local t = DIAG[dg]
        local n = H[ck(x + t[1], z + t[2])]
        if n and n > h then return 'outer', dg end
    end
    return 'cap'
end

--- f = Footprint, H = Heights, y0 = the first layer (wall top + 1).
--- opts = { flat = bool, fillEnds = bool (gable ends and pyramid sides closed down to the walls), underlay = bool
---          (a block under each slope, so every piece rests on something) }
--- Returns a list of { x, y, z, piece, face, column = 'wall'|'inside'|'eave' }, sorted from low to high.
function D8Roof.Pieces(f, H, y0, opts)
    opts = opts or {}
    local out = {}
    for _, c in ipairs(f.list) do
        step()
        local x, z = c[1], c[2]
        local k = ck(x, z)
        local h = H[k]
        local piece, face = D8Roof.PieceAt(H, x, z, opts.flat)
        out[#out + 1] = { x = x, y = y0 + h, z = z, piece = piece, face = face, column = f.cells[k] }
        -- below the piece: down to the lowest roof neighbour's layer (steep pitches), the walls' own top for closed
        -- ends, one block when underlaid
        local low = h
        for _, d in ipairs(ORDER) do
            local n = H[ck(x + DIRS[d][1], z + DIRS[d][2])]
            if n and n < low then low = n end
        end
        local from = low + 1
        if opts.fillEnds and f.cells[k] == 'wall' then from = 0 end
        if opts.underlay and h > 0 and from > h - 1 then from = h - 1 end
        for y = from, h - 1 do
            out[#out + 1] = { x = x, y = y0 + y, z = z, piece = 'fill', column = f.cells[k] }
        end
    end
    table.sort(out, function(a, b)
        if a.y ~= b.y then return a.y < b.y end
        if a.x ~= b.x then return a.x < b.x end
        return a.z < b.z
    end)
    return out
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
    for _, c in ipairs(cells) do at[key(c.x, c.y, c.z)] = c end
    local function push(k, v)
        if v <= 0 or (val[k] or 0) >= v then return end
        val[k] = v
        local b = buckets[v]
        if not b then b = {}; buckets[v] = b end
        b[#b + 1] = k
    end
    for k, c in pairs(at) do if standsOn(c.x, c.y, c.z) then push(k, max) end end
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
        local v = val[k]
        if v then out[c.x .. ',' .. c.y .. ',' .. c.z] = v else falls = falls + 1 end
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
        local L = layers[c.y]
        if not L then L = {}; layers[c.y] = L; ys[#ys + 1] = c.y end
        L[c.x .. ',' .. c.z] = true
    end
    table.sort(ys)
    local boxes = {}
    for _, y in ipairs(ys) do
        local L = layers[y]
        local runs = {}   -- z -> list of { x0, x1 }
        local zs, minX, maxX = {}, math.huge, -math.huge
        for k in pairs(L) do
            local x, z = k:match('^(-?%d+),(-?%d+)$')
            x, z = tonumber(x), tonumber(z)
            if not runs[z] then runs[z] = {}; zs[#zs + 1] = z end
            if x < minX then minX = x end
            if x > maxX then maxX = x end
        end
        table.sort(zs)
        for _, z in ipairs(zs) do
            step()
            local x = minX
            while x <= maxX do
                if L[x .. ',' .. z] then
                    local x1 = x
                    while L[(x1 + 1) .. ',' .. z] do x1 = x1 + 1 end
                    runs[z][#runs[z] + 1] = { x, x1 }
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
                local key = r[1] .. ',' .. r[2]
                local b = open[key]
                if b and b.max[3] == z then
                    b.max[3] = z + 1
                else
                    b = { min = { r[1], y, z }, max = { r[2] + 1, y + 1, z + 1 } }
                    boxes[#boxes + 1] = b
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
