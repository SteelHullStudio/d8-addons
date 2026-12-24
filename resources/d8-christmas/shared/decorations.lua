-- d8-christmas: what the block Christmas Decorations can become. No natives here: content scripts, the server, the players'
-- games and the tests use this one list.
--
-- The game keeps the choice of a player as a NUMBER in the item, the place in this list. So: only add at the end, and
-- never take one out or change the order, or items people already have turn into something else.
D8Xmas = D8Xmas or {}

D8Xmas.DecorationItem = 'd8xmasDecoration'

-- figure: one of Day8's figures of light, drawn scale times as large. low and high: how far the figure reaches below and
-- above its own zero (metres, before the scale), so that it stands on a floor and hangs under a ceiling.
D8Xmas.Decorations = {
    { block = 'd8xmasDecoStar', figure = 'star', scale = 1, low = -0.65, high = 0.8 },
    { block = 'd8xmasDecoComet', figure = 'comet', scale = 0.7, low = -0.65, high = 0.91 },
    { block = 'd8xmasDecoSnowflake', figure = 'snowflake', scale = 0.9, low = -1.02, high = 1.02 },
    { block = 'd8xmasDecoBell', figure = 'bell', scale = 0.9, low = -0.8, high = 0.84 },
    { block = 'd8xmasDecoSleigh', figure = 'sleigh', scale = 0.6, low = 0, high = 2.5 },
    { block = 'd8xmasDecoTree', figure = 'tree', scale = 0.85, low = 0, high = 3.13 },
    { block = 'd8xmasDecoSnowman', figure = 'snowman', scale = 0.7, low = 0, high = 3.05 },
    { block = 'd8xmasDecoPresent', figure = 'present', scale = 0.85, low = 0, high = 1.2 },
    { block = 'd8xmasDecoIcicles', figure = 'icicles', scale = 0.97, low = -0.9, high = 0, edge = true },
    { block = 'd8xmasDecoHook', hook = true },
}

D8Xmas.DecorationOf = {}
D8Xmas.DecorationBlocks = {}
for i, d in ipairs(D8Xmas.Decorations) do
    D8Xmas.DecorationOf[d.block] = d
    D8Xmas.DecorationBlocks[i] = d.block
end

-- ---------------------------------------------------------------------------------------------------------------
-- How a block is turned. The game has 28 ways: 0-3 and 24-27 stand on a floor, 4-7 hang under a ceiling, the others sit
-- on a wall. Per way: which way it points out of what it sits on, and where its front looks.
-- ---------------------------------------------------------------------------------------------------------------
local function aboutX(a, v)
    local c, s = math.cos(a), math.sin(a)
    return { v[1], v[2] * c - v[3] * s, v[2] * s + v[3] * c }
end
local function aboutZ(a, v)
    local c, s = math.cos(a), math.sin(a)
    return { v[1] * c - v[2] * s, v[1] * s + v[2] * c, v[3] }
end
local function aboutY(a, v)
    local c, s = math.cos(a), math.sin(a)
    return { v[1] * c + v[3] * s, v[2], -v[1] * s + v[3] * c }
end
local function round(n) return math.floor(n + 0.5) end

local TILT = {
    [1] = function(v) return aboutX(math.pi, v) end, [2] = function(v) return aboutX(math.pi / 2, v) end,
    [3] = function(v) return aboutZ(math.pi / 2, v) end, [4] = function(v) return aboutX(-math.pi / 2, v) end,
    [5] = function(v) return aboutZ(-math.pi / 2, v) end,
}
local START = { [1] = 180, [2] = 180, [3] = 0, [4] = 0, [5] = 0 }

local TURNS = {}
for r = 0, 27 do
    local face, step = math.floor(r / 4), r % 4
    local yaw = step * 90 + (r >= 24 and 45 or START[face] or 0)
    local up, front = { 0, 1, 0 }, aboutY(math.rad(yaw), { 0, 0, 1 })
    local tilt = r < 24 and TILT[face]
    if tilt then up, front = tilt(up), tilt(front) end
    local n = { round(up[1]), round(up[2]), round(up[3]) }
    local look = n[2] == 0 and n or front       -- on a wall it looks away from the wall
    TURNS[r] = { x = n[1], y = n[2], z = n[3], heading = round(math.deg(math.atan2(look[1], look[3]))) % 360 }
end

function D8Xmas.TurnOf(rotation) return TURNS[rotation] or TURNS[0] end

-- Where a figure of light belongs for a block at x, y, z: the position of its zero, and its heading.
function D8Xmas.FigurePlace(d, x, y, z, rotation)
    local t = D8Xmas.TurnOf(rotation)
    local low, high = d.low * d.scale, d.high * d.scale
    local px, py, pz = x + 0.5, y, z + 0.5
    if t.y == 0 then                            -- on a wall: just off it, its middle at the middle of the block
        px, pz = px - t.x * 0.36, pz - t.z * 0.36
        py = d.edge and y + 1 or y + 0.5 - (low + high) / 2
    elseif d.edge then                          -- along the edge that its front looks at
        local a = math.rad(t.heading)
        px, pz = px + math.sin(a) * 0.52, pz + math.cos(a) * 0.52
        py = t.y > 0 and y or y + 1
    elseif t.y > 0 then py = y + 0.02 - low     -- on a floor
    else py = y + 0.98 - high end               -- under a ceiling
    return px, py, pz, t.heading
end

-- Where the string is tied to a hook.
function D8Xmas.HookPlace(x, y, z, rotation)
    local t = D8Xmas.TurnOf(rotation)
    return x + 0.5 - t.x * 0.2, y + 0.5 - t.y * 0.2, z + 0.5 - t.z * 0.2
end

-- ---------------------------------------------------------------------------------------------------------------
-- Which hooks get a string. Two hooks within reach do, unless a third hook is nearer to both of them: a row of hooks
-- becomes one garland and a square gets its four sides. Every game comes to the same answer by itself.
-- pause() is called now and then during a long list, so that the work can be spread over frames.
-- ---------------------------------------------------------------------------------------------------------------
D8Xmas.HookReach = 16
local MOST = 12         -- more strings than this never come together in one hook

function D8Xmas.HookPairs(hooks, pause)
    local reach = D8Xmas.HookReach
    local reach2, near, out, work, cells = reach * reach, {}, {}, 0, {}
    local floor = math.floor
    local function did(n)
        work = work + n
        if pause and work >= 50 then
            work = 0
            pause()
        end
    end
    local function d2(a, b)
        local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
        return dx * dx + dy * dy + dz * dz
    end
    -- hooks by the square of ground they are in, so that each is only held against those around it
    for i, a in ipairs(hooks) do
        local key = floor(a.x / reach) * 65536 + floor(a.z / reach)
        local cell = cells[key]
        if not cell then
            cell = {}
            cells[key] = cell
        end
        cell[#cell + 1] = i
        did(1)
    end
    for i, a in ipairs(hooks) do
        local list = {}
        local cx, cz = floor(a.x / reach), floor(a.z / reach)
        for gx = cx - 1, cx + 1 do
            for gz = cz - 1, cz + 1 do
                for _, j in ipairs(cells[gx * 65536 + gz] or {}) do
                    if i ~= j then
                        local d = d2(a, hooks[j])
                        if d <= reach2 and (#list < MOST or d < list[#list].d) then
                            local at = #list + 1
                            while at > 1 and list[at - 1].d > d do at = at - 1 end
                            table.insert(list, at, { j = j, d = d })
                            if #list > MOST then list[#list] = nil end
                        end
                    end
                    did(1)
                end
            end
        end
        near[i] = list
    end
    local have = {}
    for i, list in ipairs(near) do
        for _, n in ipairs(list) do
            local free = true
            for _, k in ipairs(list) do
                if k.d >= n.d then break end    -- sorted: the rest is further away
                did(1)
                if d2(hooks[k.j], hooks[n.j]) < n.d then
                    free = false
                    break
                end
            end
            local a, b = math.min(i, n.j), math.max(i, n.j)
            local key = a * 4096 + b
            if free and not have[key] then
                have[key] = true
                out[#out + 1] = { hooks[a], hooks[b] }
            end
            did(1)
        end
    end
    return out
end
