-- d8-sit: where the game's own chairs, sofas, benches and beds put a player.
--
-- The numbers were measured from the furniture models themselves (their meshes and colliders), in each piece's own
-- frame at rotation 0: x is east, z is north, the floor of its block is y = 0 and x = z = 0 is the middle of all the
-- blocks it takes (the middle of a 3-block sofa, of a 2-block bed).
--
--   front  = the way a seat faces at rotation 0 (degrees: 0 north, 90 east, 180 south, 270 west)
--   y      = height of the seat point (where the hips rest, cushions pressed a little) or of the mattress
--   seats  = { x, z, y =, front =, lean = } of each seat (y, front and lean only where a seat differs from the piece): where the hip joints go, about 12 cm in front of the backrest's face (the
--            bottom touches the backrest). A sofa has one per block.
--   lean   = degrees the upper body leans back against the backrest (a deep sofa more, a wooden chair less)
--   backless = 'line' (a bench: face the side the player came from) or 'round' (a stool: face where they came from)
--   lie    = { x, y, z, head }: lying along a long sofa or bench; head = the way the head points at rotation 0
--   beds   = { { x, y, z, head } ... }: where the middle of the body goes (a king size bed has two), and w = half
--            the width of the bed, for sitting on its edge (a bathtub has seats as well: sitting in it)
--   none   = true: matches the name but is not a seat (a sofa's arm piece, a folded chair, a pile of pews)
--   floor  = where the feet go above the block's floor (the step in front of a high bleacher row)
--   bottom = the lowest point of the model above its block's floor (bed legs reach 8 cm into the block below). The game
--            lifts or lowers a model that stands on terrain by up to 0.4 m; the client measures the drawn model
--            (GetBlockModelBounds) and the seat moves with it.
--
-- Blocks not listed here still work through the keywords in the config: the seat is then the middle of the block at
-- the keyword's height and the player faces back the way they came.

D8Sit = D8Sit or {}

D8Sit.Furniture = {
    -- sofas and armchairs (the soft ones are 2 cm lower than the cushion)
    { match = '^couchuglylarge', front = 0, lean = 16, y = 0.38, seats = { { -1, 0.02, y = 0.44 }, { 0, 0.02 }, { 1, 0.02, y = 0.43 } }, lie = { 0, 0.44, 0.21, 270 }, bottom = 0 },
    { match = '^couchuglysmall', front = 0, lean = 14, y = 0.45, seats = { { -0.5, 0.02 }, { 0.5, 0.02, y = 0.49 } }, bottom = 0 },
    { match = '^couchuglysingle', front = 0, lean = 12, y = 0.52, seats = { { 0, 0.02 } }, bottom = 0 },
    { match = '^couchmodernarm', none = true },
    { match = '^couchmoderncorner', front = 0, lean = 14, y = 0.50, seats = { { -0.2, 0.02 } }, bottom = 0 },
    { match = '^couchmodern', front = 0, lean = 14, y = 0.50, seats = { { 0, 0.02 } } },
    { match = '^sectional%a-couchsofaarm', none = true },
    { match = '^sectional%a-couchsofacorner', front = 0, lean = 12, y = 0.43, seats = { { -0.1, 0.02 } }, bottom = 0 },
    { match = '^sectional%a-couchsofa', front = 0, lean = 12, y = 0.47, seats = { { 0, 0.08 } }, bottom = 0 },
    { match = '^sectionalleatherchair', front = 0, lean = 12, y = 0.47, seats = { { 0, 0.17 } }, bottom = 0 },
    { match = '^sectionalplaidchair', front = 0, lean = 12, y = 0.42, seats = { { 0, 0.17 } }, bottom = 0 },
    { match = '^theaterseatup', none = true },
    { match = '^theaterseatdown', front = 0, lean = 10, y = 0.50, seats = { { 0, 0.02 } }, bottom = -0.01 },
    { match = '^decocarseatflipped', none = true },
    { match = '^decocarseatupright', front = 0, lean = 10, y = 0.17, seats = { { -0.5, -0.13 }, { 0.18, -0.13 } }, bottom = -0.07 },
    -- chairs and stools
    { match = '^chaircamping', front = 0, lean = 10, y = 0.49, seats = { { 0, -0.06 } }, bottom = 0 },
    { match = '^chairfoldingmetalunfolded', front = 0, lean = 4, y = 0.58, seats = { { 0, 0.04 } }, bottom = -0.01 },
    { match = '^chairfoldingmetalfolded', none = true },
    { match = '^chairwood', front = 0, lean = 4, y = 0.48, seats = { { 0, -0.06 } }, bottom = 0 },
    { match = '^woodchair%d*broken', none = true },
    { match = '^woodchair', front = 0, lean = 4, y = 0.48, seats = { { 0, -0.06 } } },
    { match = '^oldchair%d*broken', none = true },
    { match = '^oldchair', front = 180, lean = 5, y = 0.57, seats = { { 0, 0.06 } }, bottom = 0.01 },
    { match = '^officechair', front = 0, lean = 8, y = 0.60, seats = { { 0, 0.04 } }, bottom = 0 },
    { match = '^barstool', front = 0, lean = 0, y = 0.74, seats = { { 0, 0 } }, backless = 'round', bottom = 0 },
    { match = '^schoolseat01', front = 0, lean = 4, y = 0.56, seats = { { 0, -0.16 } }, bottom = 0 },
    { match = '^schoolseat02', front = 0, lean = 4, y = 0.76, seats = { { 0, -0.11 } }, bottom = 0 },
    { match = '^wheelchair', front = 0, lean = 6, y = 0.55, seats = { { 0, -0.06 } }, bottom = 0 },
    -- benches
    { match = '^churchpewpile', none = true },
    { match = '^churchpew', front = 0, lean = 5, y = 0.47, seats = { { 0, 0.04 } }, bottom = 0 },
    { match = '^parkbencha', front = 0, lean = 8, y = 0.49, seats = { { -0.5, -0.01 }, { 0.5, -0.01 } }, lie = { 0, 0.49, 0.15, 270 }, bottom = 0 },
    { match = '^parkbenchb', front = 0, lean = 0, y = 0.48, seats = { { -0.5, 0.12 }, { 0.5, 0.12 } }, backless = 'line', lie = { 0, 0.48, 0.12, 270 }, bottom = -0.01 },
    { match = '^restaurantboothcorner', front = 0, lean = 6, y = 0.58, seats = { { -0.05, -0.08 } }, bottom = 0 },
    { match = '^restaurantbooth', front = 0, lean = 6, y = 0.59, seats = { { 0, -0.08 } }, bottom = 0 },
    -- picnic table: two benches, everyone faces the table
    { match = '^decopicnictable', lean = 0, y = 0.45, seats = {
        { 0.98, -1, front = 270 }, { 0.98, 0, front = 270 }, { 0.98, 1, front = 270 },
        { -0.98, -1, front = 90 }, { -0.98, 0, front = 90 }, { -0.98, 1, front = 90 } }, bottom = 0 },
    { match = '^bleachersbottommiddle', front = 90, lean = 0, y = 0.49, seats = { { -0.2, 0 } }, bottom = 0.40 },
    { match = '^bleacherstopmiddle', front = 90, lean = 0, y = 0.99, floor = 0.5, seats = { { -0.2, 0 } }, bottom = 0 },
    { match = '^decoswingset', front = 0, lean = 0, y = 0.42, seats = { { -0.88, 0 }, { 0.83, 0 } }, backless = 'line', bottom = 0 },
    { match = '^fastfoodboothbench', front = 90, lean = 4, y = 0.68, seats = { { -0.28, -0.5 }, { -0.28, 0.5 } }, lie = { -0.17, 0.68, 0, 180 }, bottom = -0.01 },
    -- the booth with its own table: a seat on either side of it
    { match = '^fastfoodboothmiddle', lean = 4, y = 0.65, seats = { { -0.82, 0, front = 90 }, { 0.8, 0, front = 270 } }, bottom = 0.59 },
    { match = '^fastfoodbooth', lean = 4, y = 0.65, seats = { { -0.82, 0, front = 90 }, { 0.8, 0, front = 270 } }, bottom = -0.025 },
    -- bathroom
    { match = '^cnttoilet02', front = 180, lean = 0, y = 0.55, seats = { { 0, 0 } }, bottom = 0 },
    { match = '^cnttoilet', front = 180, lean = 0, y = 0.51, seats = { { 0, 0 } }, bottom = 0 },
    { match = '^cntbathtub[eg]', front = 180, lean = 20, y = 0.23, floor = 0.2, seats = { { 0, 0.42 } }, beds = { { 0, 0.22, 0, 0 } }, w = 0.4, bottom = 0 },
    { match = '^decoclawfootbathtub', front = 180, lean = 20, y = 0.25, floor = 0.22, seats = { { 0, 0.22 } }, bottom = -0.01 },
    -- beds (head at the pillow, the middle of the body halfway between the boards)
    { match = '^bunkbedmessy', beds = { { 0, 0.68, 0, 180 } }, w = 0.5, bottom = -0.08 },
    { match = '^bunkbedmattress', beds = { { 0, 0.64, 0, 180 } }, w = 0.5, bottom = -0.08 },
    { match = '^bunkbedframe', none = true },
    { match = '^bunkbed', beds = { { 0, 0.65, 0, 180 } }, w = 0.5, bottom = -0.08 },
    { match = '^bed02', beds = { { -0.5, 0.64, -0.09, 0 }, { 0.5, 0.64, -0.09, 0 } }, w = 1.1, bottom = -0.01 },
    { match = '^hospitalbed', beds = { { 0, 0.59, -0.03, 180 } }, w = 0.47, bottom = 0 },
    { match = '^gurneybed', beds = { { 0, 0.71, 0, 180 } }, w = 0.27, bottom = 0 },
    { match = '^mattressflat', beds = { { 0, 0.24, -0.5, 180 } }, w = 0.5, bottom = 0 },
    { match = '^bedmadenoframe', beds = { { 0, 0.25, 0, 0 } }, w = 0.5, bottom = -0.13 },
    { match = '^bedmessynoframe', beds = { { 0, 0.27, 0, 0 } }, w = 0.5, bottom = -0.07 },
    { match = '^bedroll', beds = { { 0, 0.11, 0, 90 } }, w = 0.4, bottom = 0 },
    { match = '^mattresscurled', none = true },
}

function D8Sit.FindFurniture(blockName)
    if type(blockName) ~= 'string' then return nil end
    local lower = blockName:lower()
    for _, f in ipairs(D8Sit.Furniture) do
        if lower:find(f.match) then return f end
    end
    return nil
end

-- Lua 5.2 (the game's Lua) has math.atan2; newer Lua has math.atan(y, x)
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function wrap(deg)
    deg = deg % 360
    if deg < 0 then deg = deg + 360 end
    return deg
end

--- Degrees a block is turned about the vertical (Unity: clockwise seen from above), or nil for tipped blocks.
function D8Sit.RotationYaw(rotation)
    rotation = tonumber(rotation)
    if not rotation then return nil end
    if rotation >= 0 and rotation <= 3 then return rotation * 90 end
    if rotation >= 24 and rotation <= 27 then return 45 + (rotation - 24) * 90 end
    return nil
end

-- A point of the furniture's own frame (x east, z north at rotation 0) in the world: turned by yaw about the middle.
local function toWorld(cx, cz, yaw, x, z)
    local r = math.rad(yaw)
    local c, s = math.cos(r), math.sin(r)
    return cx + x * c + z * s, cz - x * s + z * c
end

-- A world point in the furniture's own frame.
local function toLocal(cx, cz, yaw, wx, wz)
    local r = math.rad(yaw)
    local c, s = math.cos(r), math.sin(r)
    local dx, dz = wx - cx, wz - cz
    return dx * c - dz * s, dx * s + dz * c
end

local function headingVec(yaw)
    local r = math.rad(yaw)
    return math.sin(r), math.cos(r)
end

--- What the shape info from the client must look like: GetBlockBounds turned into plain numbers.
--- { rot = block rotation, cx, cz = middle of all its blocks (world metres), floor = lowest block y, sx, sy, sz = size in blocks,
---   px, py, pz = the parent block, mminy = the bottom of the drawn model (GetBlockModelBounds), when known }
function D8Sit.ShapeFromBounds(b, model)
    if type(b) ~= 'table' or type(b.center) ~= 'table' or type(b.min) ~= 'table' then return nil end
    local p = b.parent or b.min
    return {
        rot = tonumber(b.rotation) or 0,
        cx = tonumber(b.center.x), cz = tonumber(b.center.z), floor = tonumber(b.min.y),
        sx = tonumber(b.size and b.size.x) or 1, sy = tonumber(b.size and b.size.y) or 1, sz = tonumber(b.size and b.size.z) or 1,
        px = tonumber(p.x), py = tonumber(p.y), pz = tonumber(p.z),
        mminy = type(model) == 'table' and type(model.min) == 'table' and tonumber(model.min.y) or nil,
    }
end

local function validShape(shape)
    if type(shape) ~= 'table' then return false end
    for _, k in ipairs({ 'cx', 'cz', 'floor', 'sx', 'sy', 'sz' }) do
        local v = shape[k]
        if type(v) ~= 'number' or v ~= v or v == math.huge or v == -math.huge then return false end
    end
    return shape.sx >= 1 and shape.sx <= 8 and shape.sy >= 1 and shape.sy <= 8 and shape.sz >= 1 and shape.sz <= 8
end

--- Where the player goes for a seat or bed block.
--- cell: { x, y, z } the block that was aimed at (any block of a multi-block). shape: D8Sit.ShapeFromBounds (may be nil).
--- mode: 'sit' | 'lie' | nil (nil: beds lie, the rest sits). heading: the way the player faced when choosing it.
--- from: { x, z } where the player stands (optional; picks the side of a bed and the way to face on a bench).
--- opts: { taken = function(key) -> true when someone is there (then the nearest free place is used instead),
---         seat = the number of the seat or sleeping place to take instead of the nearest }.
--- Returns { pose, x, y, z, yaw, floor, lean, key, index, count, measured } or nil and a reason ('taken', 'no such seat', ...) (lean nil: Day8Core's default).
local function pickPlace(list, ax, az, zi, key, opts)
    opts = opts or {}
    local order = {}
    if opts.seat then
        if not list[opts.seat] then return nil, 'no such seat' end
        order[1] = { i = opts.seat, d = 0 }
    else
        for i, s in ipairs(list) do order[i] = { i = i, d = (ax - s[1]) ^ 2 + (az - s[zi]) ^ 2 } end
        table.sort(order, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.i < b.i end)
    end
    for _, o in ipairs(order) do
        if not (opts.taken and opts.taken(key .. o.i)) then return o.i end
    end
    return nil, 'taken'
end

--- Whether two place keys of D8Sit.Place are in each other's way: the same seat, someone lying along the whole sofa, or
--- someone in a single bed whose edge you want to sit on.
function D8Sit.KeysClash(a, b)
    if a == b then return true end
    local pa, sa = a:match('^(.*):(%a)[%d%-]*$')
    local pb, sb = b:match('^(.*):(%a)[%d%-]*$')
    if not pa or pa ~= pb then return false end
    return (sa == 'l' and sb == 's') or (sa == 's' and sb == 'l') or (sa == 'B' and sb == 'E') or (sa == 'E' and sb == 'B')
end

function D8Sit.Place(blockName, cell, shape, mode, heading, from, opts)
    if type(cell) ~= 'table' then return nil, 'no block' end
    local bx, by, bz = math.floor(tonumber(cell.x) or 0), math.floor(tonumber(cell.y) or 0), math.floor(tonumber(cell.z) or 0)
    heading = tonumber(heading) or 0
    local f = D8Sit.FindFurniture(blockName)
    if f and f.none then return nil, 'not a seat' end

    local turn = validShape(shape) and D8Sit.RotationYaw(shape.rot) or nil
    if f and turn then
        local cx, cz, floorY = shape.cx, shape.cz, shape.floor
        -- a model standing on terrain is drawn higher or lower than its block: follow the drawn model
        if f.bottom and type(shape.mminy) == 'number' then
            local off = shape.mminy - (floorY + f.bottom)
            if math.abs(off) >= 0.02 and math.abs(off) <= 0.45 then floorY = floorY + off end
        end
        -- the aimed block in the furniture's frame picks the seat (or the side of a wide bed)
        local ax, az = toLocal(cx, cz, turn, bx + 0.5, bz + 0.5)
        local fx, fz = ax, az
        if type(from) == 'table' and tonumber(from.x) and tonumber(from.z) then
            fx, fz = toLocal(cx, cz, turn, tonumber(from.x), tonumber(from.z))
        end
        local key = string.format('%d:%d:%d', math.floor(cx * 2), math.floor(floorY), math.floor(cz * 2))

        if f.beds and not (mode == 'sit' and f.seats) then
            if mode == 'sit' then
                -- on the edge of the bed, on the side the player stands, facing out
                local b = f.beds[1]
                local hx, hz = headingVec(b[4])               -- along the bed (towards the head), frame
                local sideX, sideZ = hz, -hx                    -- across the bed
                -- the middle of the whole bed (a king size bed has two sleeping places)
                local mx, mz = 0, 0
                for _, o in ipairs(f.beds) do mx, mz = mx + o[1] / #f.beds, mz + o[3] / #f.beds end
                local across = (fx - mx) * sideX + (fz - mz) * sideZ
                local sgn = across >= 0 and 1 or -1
                local ekey = key .. (#f.beds == 1 and ':E' or ':e')
                if opts and opts.seat then
                    if opts.seat ~= 1 and opts.seat ~= 2 then return nil, 'no such seat' end
                    sgn = opts.seat == 1 and 1 or -1
                end
                if opts and opts.taken and opts.taken(ekey .. sgn) then
                    if opts.seat or opts.taken(ekey .. -sgn) then return nil, 'taken' end
                    sgn = -sgn
                end
                local edge = math.max(0.1, (f.w or 0.5) - 0.22)
                local along = math.max(-0.5, math.min(0.5, (ax - mx) * hx + (az - mz) * hz))
                local lx = mx + sideX * edge * sgn + hx * along
                local lz = mz + sideZ * edge * sgn + hz * along
                local wx, wz = toWorld(cx, cz, turn, lx, lz)
                local faceFrame = math.deg(atan2(sideX * sgn, sideZ * sgn))
                return { pose = 'sit', x = wx, y = floorY + b[2], z = wz, yaw = wrap(faceFrame + turn), floor = floorY, lean = 0,
                         key = ekey .. sgn, index = sgn == 1 and 1 or 2, count = 2, measured = true }
            end
            -- lie: the nearest sleeping place of the bed
            local bkey = key .. (#f.beds == 1 and ':B' or ':b')
            local best, why = pickPlace(f.beds, ax, az, 3, bkey, opts)
            if not best then return nil, why end
            local b = f.beds[best]
            local wx, wz = toWorld(cx, cz, turn, b[1], b[3])
            return { pose = 'lie', x = wx, y = floorY + b[2], z = wz, yaw = wrap(b[4] + turn), floor = floorY,
                     key = bkey .. best, index = best, count = #f.beds, measured = true }
        end

        if mode == 'lie' then
            local l = f.lie
            if not l then return nil, 'too short to lie down on' end
            if opts and opts.taken and opts.taken(key .. ':l') then return nil, 'taken' end
            local wx, wz = toWorld(cx, cz, turn, l[1], l[3])
            return { pose = 'lie', x = wx, y = floorY + l[2], z = wz, yaw = wrap(l[4] + turn), floor = floorY,
                     key = key .. ':l', index = 1, count = 1, measured = true }
        end

        -- sit: the seat nearest to the aimed block
        local seats = f.seats or { { 0, 0 } }
        -- a picnic table or booth has seats on both sides of one block: the side the player stands on counts
        local px, pz = ax, az
        if seats[1].front then px, pz = ax + (fx - ax) * 0.5, az + (fz - az) * 0.5 end
        local best, why = pickPlace(seats, px, pz, 2, key .. ':s', opts)
        if not best then return nil, why end
        local s = seats[best]
        local front = s.front or f.front or 0
        local lx, lz = s[1], s[2]
        if f.backless == 'line' then
            -- a bench without a back: face the side the player is on (front or back)
            local fwx, fwz = headingVec(front)
            if (fx - lx) * fwx + (fz - lz) * fwz < 0 then front = front + 180 end
        end
        local wx, wz = toWorld(cx, cz, turn, lx, lz)
        local yaw = wrap(front + turn)
        if f.backless == 'round' then yaw = wrap(heading + 180) end
        return { pose = 'sit', x = wx, y = floorY + (s.y or f.y), z = wz, yaw = yaw, floor = floorY + (f.floor or 0), lean = s.lean or f.lean,
                 key = key .. ':s' .. best, index = best, count = #seats, measured = true }
    end

    -- Not measured (a modded block, or tipped over): the middle of the block at the keyword's height.
    if opts and opts.seat and opts.seat ~= 1 then return nil, 'no such seat' end
    local pose, offsetY = D8Sit.MatchBlock(blockName, mode)
    if not pose then return nil, 'not a seat' end
    local bkey = string.format('%d:%d:%d', bx, by, bz)
    if opts and opts.taken and opts.taken(bkey) then return nil, 'taken' end
    local cx, cz, floorY = bx + 0.5, bz + 0.5, by
    if validShape(shape) and pose == 'lie' then
        cx, cz, floorY = shape.cx, shape.cz, shape.floor
    end
    local yaw = wrap(heading + 180)
    if pose == 'lie' and validShape(shape) then
        -- along the bed's long side, the head at the end away from the player
        local alongX = shape.sx > shape.sz
        local px, pz = bx + 0.5, bz + 0.5
        if type(from) == 'table' and tonumber(from.x) then px, pz = tonumber(from.x), tonumber(from.z) end
        if alongX then yaw = (px <= cx) and 90 or 270 else yaw = (pz <= cz) and 0 or 180 end
    end
    return { pose = pose, x = cx, y = floorY + offsetY, z = cz, yaw = yaw, floor = floorY,
             key = bkey, index = 1, count = 1, measured = false }
end
