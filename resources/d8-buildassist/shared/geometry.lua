-- d8-buildassist shared geometry: block positions, directions, lines and boxes,
-- and the action a player sends. Pure Lua (no natives), used on both sides so
-- the client's ghost preview shows exactly the cells the server will check.

D8BA = D8BA or {}

D8BA.Modes = { 'line', 'fill', 'upgrade', 'rotate' }

D8BA.Dirs = {
    up = { x = 0, y = 1, z = 0 },
    down = { x = 0, y = -1, z = 0 },
    north = { x = 0, y = 0, z = 1 },
    south = { x = 0, y = 0, z = -1 },
    east = { x = 1, y = 0, z = 0 },
    west = { x = -1, y = 0, z = 0 },
}

function D8BA.Cfg(key, default)
    local v = Config and Config[key]
    if v == nil then return default end
    return v
end

function D8BA.Clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

--- A whole-block position { x, y, z } from a table, or nil.
function D8BA.Vec(t)
    if type(t) ~= 'table' then return nil end
    local x, y, z = tonumber(t.x or t[1]), tonumber(t.y or t[2]), tonumber(t.z or t[3])
    if not (x and y and z) then return nil end
    if x ~= x or y ~= y or z ~= z or math.abs(x) > 1e6 or math.abs(y) > 1e6 or math.abs(z) > 1e6 then return nil end
    return { x = math.floor(x), y = math.floor(y), z = math.floor(z) }
end

function D8BA.Key(x, y, z)
    if type(x) == 'table' then x, y, z = x.x, x.y, x.z end
    return math.floor(x) .. ',' .. math.floor(y) .. ',' .. math.floor(z)
end

--- A unit axis direction from a table or a name, or nil.
function D8BA.Dir(d)
    if type(d) == 'string' then
        local v = D8BA.Dirs[d:lower()]
        return v and { x = v.x, y = v.y, z = v.z } or nil
    end
    local v = D8BA.Vec(d)
    if not v then return nil end
    local n = math.abs(v.x) + math.abs(v.y) + math.abs(v.z)
    if n ~= 1 then return nil end
    return v
end

--- The face of a block a hit point lies on, as an outward direction.
function D8BA.FaceDir(hitPos, blockPos)
    if type(hitPos) ~= 'table' or type(blockPos) ~= 'table' then return nil end
    local dx = (tonumber(hitPos.x) or 0) - (math.floor(blockPos.x) + 0.5)
    local dy = (tonumber(hitPos.y) or 0) - (math.floor(blockPos.y) + 0.5)
    local dz = (tonumber(hitPos.z) or 0) - (math.floor(blockPos.z) + 0.5)
    local ax, ay, az = math.abs(dx), math.abs(dy), math.abs(dz)
    if ax >= ay and ax >= az then return { x = dx >= 0 and 1 or -1, y = 0, z = 0 } end
    if ay >= az then return { x = 0, y = dy >= 0 and 1 or -1, z = 0 } end
    return { x = 0, y = 0, z = dz >= 0 and 1 or -1 }
end

function D8BA.DirName(d)
    if type(d) ~= 'table' then return '?' end
    for name, v in pairs(D8BA.Dirs) do
        if v.x == d.x and v.y == d.y and v.z == d.z then return name end
    end
    return '?'
end

--- Cells of a line from (not including) origin along dir; both = also the other way.
function D8BA.LineCells(origin, dir, length, both)
    local out = {}
    for i = 1, length do
        out[#out + 1] = { x = origin.x + dir.x * i, y = origin.y + dir.y * i, z = origin.z + dir.z * i }
        if both then
            out[#out + 1] = { x = origin.x - dir.x * i, y = origin.y - dir.y * i, z = origin.z - dir.z * i }
        end
    end
    return out
end

--- min, max corners and size { x, y, z } of the box spanned by two blocks.
function D8BA.Box(a, b)
    local min = { x = math.min(a.x, b.x), y = math.min(a.y, b.y), z = math.min(a.z, b.z) }
    local max = { x = math.max(a.x, b.x), y = math.max(a.y, b.y), z = math.max(a.z, b.z) }
    return min, max, { x = max.x - min.x + 1, y = max.y - min.y + 1, z = max.z - min.z + 1 }
end

--- Every cell of a box, bottom layer first (so fills build from the ground up).
function D8BA.BoxCells(min, max)
    local out = {}
    for y = min.y, max.y do
        for z = min.z, max.z do
            for x = min.x, max.x do
                out[#out + 1] = { x = x, y = y, z = z }
            end
        end
    end
    return out
end

local function limitBox(size, lim)
    lim = type(lim) == 'table' and lim or {}
    return size.x <= (tonumber(lim.x) or 8) and size.y <= (tonumber(lim.y) or 8) and size.z <= (tonumber(lim.z) or 8)
end

local function enabled(mode)
    local m = D8BA.Cfg('Modes', nil)
    if type(m) ~= 'table' then return true end
    return m[mode] ~= false
end

--- Checks and normalises an action from a player. Returns the action, or nil and why.
--- line:    { mode, origin = {x,y,z}, dir = {x,y,z} | 'up'.., length, both }
--- fill:    { mode, a, b, template = {x,y,z} }
--- upgrade: { mode, a, b }
--- rotate:  { mode, a, b, turns = 1..3 }
function D8BA.ParseAction(raw)
    if type(raw) ~= 'table' then return nil, 'no action' end
    local mode = type(raw.mode) == 'string' and raw.mode:lower() or nil
    local known = false
    for _, m in ipairs(D8BA.Modes) do if m == mode then known = true end end
    if not known then return nil, 'unknown mode' end
    if not enabled(mode) then return nil, 'the ' .. mode .. ' mode is switched off on this server' end
    local act = { mode = mode }
    if mode == 'line' then
        act.origin = D8BA.Vec(raw.origin)
        act.dir = D8BA.Dir(raw.dir)
        if not act.origin then return nil, 'pick a block to repeat first' end
        if not act.dir then return nil, 'choose a direction' end
        local maxLine = math.max(1, math.floor(tonumber(D8BA.Cfg('MaxLine', 16)) or 16))
        act.length = math.floor(tonumber(raw.length) or 0)
        if act.length < 1 then return nil, 'the line needs at least 1 block' end
        if act.length > maxLine then return nil, 'the line may be at most ' .. maxLine .. ' blocks' end
        act.both = raw.both == true
        return act
    end
    act.a, act.b = D8BA.Vec(raw.a), D8BA.Vec(raw.b)
    if not act.a or not act.b then return nil, 'set both corners first' end
    local _, _, size = D8BA.Box(act.a, act.b)
    if mode == 'fill' then
        act.template = D8BA.Vec(raw.template)
        if not act.template then return nil, 'pick a block to fill with first' end
        if not limitBox(size, D8BA.Cfg('MaxFill', { x = 8, y = 6, z = 8 })) then
            local l = D8BA.Cfg('MaxFill', { x = 8, y = 6, z = 8 })
            return nil, ('the fill area may be at most %dx%dx%d'):format(l.x or 8, l.y or 6, l.z or 8)
        end
    else
        if not limitBox(size, D8BA.Cfg('MaxSelection', { x = 16, y = 8, z = 16 })) then
            local l = D8BA.Cfg('MaxSelection', { x = 16, y = 8, z = 16 })
            return nil, ('the selection may be at most %dx%dx%d'):format(l.x or 16, l.y or 8, l.z or 16)
        end
        if mode == 'rotate' then
            act.turns = math.floor(tonumber(raw.turns) or 1) % 4
            if act.turns == 0 then return nil, 'choose 90, 180 or 270 degrees' end
        end
    end
    return act
end

--- The cells an action touches (for the preview and the plan).
function D8BA.ActionCells(act)
    if act.mode == 'line' then return D8BA.LineCells(act.origin, act.dir, act.length, act.both) end
    local min, max = D8BA.Box(act.a, act.b)
    return D8BA.BoxCells(min, max)
end

--- 'Concrete - Cube' for 'concreteShapes:cube'.
function D8BA.PrettyName(name)
    if type(name) ~= 'string' or name == '' then return '?' end
    local fam, shape = name:match('^([^:]+):(.+)$')
    local base = (fam or name):gsub('Shapes$', ''):gsub('(%l)(%u)', '%1 %2')
    base = base:sub(1, 1):upper() .. base:sub(2)
    if shape and shape ~= 'VariantHelper' then
        shape = shape:gsub('(%l)(%u)', '%1 %2')
        return base .. ' - ' .. shape:sub(1, 1):upper() .. shape:sub(2)
    end
    return base
end
