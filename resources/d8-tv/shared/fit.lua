-- d8-tv: puts a screen exactly on a TV's glass (shared/models.lua), for every way the game can turn a block.
-- Plain math, no natives: the client feeds it what GetBlockBounds and GetBlockModelBounds report, and the tests feed
-- it made-up blocks.

D8Tv = D8Tv or {}

local abs, sqrt, rad, deg, sin, cos, asin = math.abs, math.sqrt, math.rad, math.deg, math.sin, math.cos, math.asin
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

-- =============================================================================
-- 3x3 matrices (rows), turned the way Unity turns: x = east, y = up, z = north
-- =============================================================================
local function snap(v)
    if abs(v) < 1e-12 then return 0 end
    if abs(v - 1) < 1e-12 then return 1 end
    if abs(v + 1) < 1e-12 then return -1 end
    return v
end

local function rotX(d)
    local c, s = snap(cos(rad(d))), snap(sin(rad(d)))
    return { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } }
end

local function rotY(d)
    local c, s = snap(cos(rad(d))), snap(sin(rad(d)))
    return { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } }
end

local function rotZ(d)
    local c, s = snap(cos(rad(d))), snap(sin(rad(d)))
    return { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } }
end

local function mul(a, b)
    local m = {}
    for i = 1, 3 do
        m[i] = {}
        for j = 1, 3 do m[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j] end
    end
    return m
end

local function apply(m, v)
    return {
        m[1][1] * v[1] + m[1][2] * v[2] + m[1][3] * v[3],
        m[2][1] * v[1] + m[2][2] * v[2] + m[2][3] * v[3],
        m[3][1] * v[1] + m[3][2] * v[2] + m[3][3] * v[3],
    }
end

D8Tv.MatMul, D8Tv.MatApply = mul, apply

-- The game's 28 block rotations (0-3: upright, turned 90 degrees at a time; 4-7: upside down; 8-23: on a side;
-- 24-27: upright at 45 degrees). Each is "turn about y first, then about x or z", as the game builds them.
local ROTATIONS = {}
for r = 0, 3 do ROTATIONS[r] = rotY(90 * r) end
for r = 4, 7 do ROTATIONS[r] = mul(rotX(180), rotY(180 + 90 * (r - 4))) end
for r = 8, 11 do ROTATIONS[r] = mul(rotX(90), rotY(180 + 90 * (r - 8))) end
for r = 12, 15 do ROTATIONS[r] = mul(rotZ(90), rotY(90 * (r - 12))) end
for r = 16, 19 do ROTATIONS[r] = mul(rotX(270), rotY(90 * (r - 16))) end
for r = 20, 23 do ROTATIONS[r] = mul(rotZ(270), rotY(90 * (r - 20))) end
for r = 24, 27 do ROTATIONS[r] = rotY(45 + 90 * (r - 24)) end

function D8Tv.BlockRotation(r)
    r = math.floor(tonumber(r) or 0)
    return ROTATIONS[r] or ROTATIONS[0]
end

-- Unity's Euler angles (pitch x, yaw y, roll z; the screen natives take these): roll first, then pitch, then yaw.
function D8Tv.EulerMatrix(pitch, yaw, roll)
    return mul(rotY(yaw or 0), mul(rotX(pitch or 0), rotZ(roll or 0)))
end

-- The Euler angles of a turn (the inverse of EulerMatrix), in degrees.
function D8Tv.Euler(m)
    local sx = -m[2][3]
    if sx > 1 then sx = 1 elseif sx < -1 then sx = -1 end
    local x = asin(sx)
    local y, z
    if abs(cos(x)) > 1e-6 then
        y = atan2(m[1][3], m[3][3])
        z = atan2(m[2][1], m[2][2])
    else
        y = atan2(-m[3][1], m[1][1])
        z = 0
    end
    return deg(x), deg(y), deg(z)
end

-- =============================================================================
-- The table: vanilla models and blocks, plus the ones in config.lua
-- =============================================================================
local blockIndex, indexBuilt = {}, false

local function buildIndex()
    blockIndex = {}
    for name, b in pairs(D8Tv.Blocks or {}) do blockIndex[name:lower()] = b end
    local extra = Config and Config.TvBlocks
    if type(extra) == 'table' then
        for name, b in pairs(extra) do
            if type(name) == 'string' and type(b) == 'table' then blockIndex[name:lower()] = b end
        end
    end
    indexBuilt = true
end

local function modelOf(b)
    local name = b and b.model
    if type(name) ~= 'string' then return nil end
    local extra = Config and Config.TvModels
    local m = (type(extra) == 'table' and extra[name]) or (D8Tv.Models or {})[name]
    if type(m) ~= 'table' or type(m.glass) ~= 'table' or type(m.size) ~= 'table' then return nil end
    return m
end

-- The table entry of a block name (any case) and its model, or nil for a block the table does not know.
function D8Tv.KnownBlock(name)
    if type(name) ~= 'string' or name == '' then return nil end
    if not indexBuilt then buildIndex() end
    local b = blockIndex[name:lower()]
    local m = modelOf(b)
    if not m then return nil end
    return b, m
end

-- For tests and config reloads.
function D8Tv.ResetIndex()
    indexBuilt = false
    if D8Tv.ClearTvCache then D8Tv.ClearTvCache() end
end

-- The size the screen gets on a model: its glass, or on a curved glass the opening in the bezel around it.
local function screenSize(m)
    local s = (type(m.opening) == 'table' and tonumber(m.opening[1]) and tonumber(m.opening[2])) and m.opening or m.size
    return tonumber(s[1]) or 1, tonumber(s[2]) or 0.5625
end

-- The screen size w, h in metres for a block name (the glass; on a curved glass the opening in the bezel around it),
-- or nil when the model is not in the table.
function D8Tv.GlassSize(name)
    local _, m = D8Tv.KnownBlock(name)
    if not m then return nil end
    return screenSize(m)
end

-- A page resolution with the glass's own aspect: the configured height (720 by default) and as wide as the glass is,
-- within the engine's limits (1920 x 1080).
function D8Tv.Resolution(w, h)
    local base = (Config and Config.Screen and Config.Screen.Resolution) or {}
    local rh = tonumber(base.h or base.height or base[2]) or 720
    local rw = tonumber(base.w or base.width or base[1]) or 1280
    w, h = tonumber(w), tonumber(h)
    if not w or not h or w <= 0 or h <= 0 then return { w = rw, h = rh } end
    rh = math.min(rh, 1080)
    rw = math.floor(rh * w / h + 0.5)
    if rw > 1920 then
        rh = math.floor(rh * 1920 / rw + 0.5)
        rw = 1920
    end
    if rw < 64 then rw = 64 end
    if rh < 64 then rh = 64 end
    return { w = rw, h = rh }
end

-- Where the game puts the model's origin, relative to the middle of the TV's parent block, before turning:
-- the block's ModelOffset plus half a block for a TV an even number of blocks wide or deep, and down to the floor.
local function modelBase(b)
    local o = type(b.offset) == 'table' and b.offset or { 0, 0.5, 0 }   -- the game's default ModelOffset is 0,0.5,0
    local d = type(b.dim) == 'table' and b.dim or { 1, 1, 1 }
    local dx = (math.floor(tonumber(d[1]) or 1) % 2 == 0) and -0.5 or 0
    local dz = (math.floor(tonumber(d[3]) or 1) % 2 == 0) and -0.5 or 0
    return { (tonumber(o[1]) or 0) + dx, (tonumber(o[2]) or 0) - 0.5, (tonumber(o[3]) or 0) + dz }
end

local function vec(p)
    if type(p) ~= 'table' then return nil end
    local x, y, z = tonumber(p.x or p[1]), tonumber(p.y or p[2]), tonumber(p.z or p[3])
    if not (x and y and z) then return nil end
    return { x, y, z }
end

-- The screen on the glass of a known TV.
--   name     block name (GetBlockBounds(...).name)
--   parent   the TV's parent block { x, y, z } (GetBlockBounds(...).parent; a TV of one block is its own parent)
--   rotation the block's rotation 0..27 (GetBlockBounds(...).rotation)
--   offset   metres in front of the glass (default 0.003)
-- Returns { pos = { x, y, z } (the middle), rot = { x = pitch, y = yaw, z = roll }, width, height, normal = { x, y, z } }
-- for CreateWorldScreen / SetWorldScreenTransform, or nil for a block the table does not know.
function D8Tv.FitGlass(name, parent, rotation, offset)
    local b, m = D8Tv.KnownBlock(name)
    local p = vec(parent)
    if not b or not p then return nil end
    local R = D8Tv.BlockRotation(rotation)
    local base, g = modelBase(b), m.glass
    local c = apply(R, { base[1] + (tonumber(g[1]) or 0), base[2] + (tonumber(g[2]) or 0), base[3] + (tonumber(g[3]) or 0) })
    local tilt = type(m.tilt) == 'table' and m.tilt or nil
    local F = tilt and mul(R, D8Tv.EulerMatrix(tonumber(tilt[1]) or 0, tonumber(tilt[2]) or 0, tonumber(tilt[3]) or 0)) or R
    local n = { F[1][3], F[2][3], F[3][3] }
    local off = tonumber(offset) or 0.003
    local pitch, yaw, roll = D8Tv.Euler(F)
    local w, h = screenSize(m)
    return {
        pos = {
            x = p[1] + 0.5 + c[1] + n[1] * off,
            y = p[2] + 0.5 + c[2] + n[2] * off,
            z = p[3] + 0.5 + c[3] + n[3] * off,
        },
        rot = { x = pitch, y = yaw, z = roll },
        width = w,
        height = h,
        normal = { x = n[1], y = n[2], z = n[3] },
    }
end

-- The model's box in the world as the table expects it (no ground offset), { min = {x,y,z}, max = {x,y,z} }.
-- Exact for rotations 0-23; at 45 degrees (24-27) only its height is.
function D8Tv.ModelBox(name, parent, rotation)
    local b, m = D8Tv.KnownBlock(name)
    local p = vec(parent)
    if not b or not p or type(m.box) ~= 'table' then return nil end
    local R = D8Tv.BlockRotation(rotation)
    local base, bx = modelBase(b), m.box
    local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for _, x in ipairs({ bx[1], bx[4] }) do
        for _, y in ipairs({ bx[2], bx[5] }) do
            for _, z in ipairs({ bx[3], bx[6] }) do
                local w = apply(R, { base[1] + x, base[2] + y, base[3] + z })
                for i = 1, 3 do
                    if w[i] < lo[i] then lo[i] = w[i] end
                    if w[i] > hi[i] then hi[i] = w[i] end
                end
            end
        end
    end
    local function at(v) return { x = p[1] + 0.5 + v[1], y = p[2] + 0.5 + v[2], z = p[3] + 0.5 + v[3] } end
    return { min = at(lo), max = at(hi) }
end

-- How far up (+) or down (-) the game moved the model from where the table puts it: a TV standing on soil follows
-- the ground by up to 0.4 m. measured = GetBlockModelBounds(x, y, z, 0). nil and why when the model in this game is
-- not the one in the table (another size or place: a mod changed it).
function D8Tv.ModelShift(name, parent, rotation, measured)
    local want = D8Tv.ModelBox(name, parent, rotation)
    if not want then return nil, 'not in the table' end
    local mn, mx = vec(measured and measured.min), vec(measured and measured.max)
    if not mn or not mx then return nil, 'no model bounds' end
    local hWant, hHave = want.max.y - want.min.y, mx[2] - mn[2]
    if abs(hWant - hHave) > 0.03 then
        return nil, ('the model is %.2f m high here, the table says %.2f m'):format(hHave, hWant)
    end
    local dy = mn[2] - want.min.y
    if abs(dy) > 0.45 then return nil, ('the model sits %.2f m higher than the table says'):format(dy) end
    local r = math.floor(tonumber(rotation) or 0)
    if r < 24 then
        local dx = (mn[1] + mx[1]) / 2 - (want.min.x + want.max.x) / 2
        local dz = (mn[3] + mx[3]) / 2 - (want.min.z + want.max.z) / 2
        if abs(dx) > 0.03 or abs(dz) > 0.03 then
            return nil, ('the model is %.2f m east and %.2f m north of where the table says'):format(dx, dz)
        end
    end
    return dy
end
