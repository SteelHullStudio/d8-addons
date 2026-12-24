-- d8-christmas: which lamp post of a town gets what. No natives here: the players' games and the tests use it.
--
-- Everything follows from where the posts stand and how they are turned, so every game comes to the same street by itself
-- and nothing has to be sent. A street has one kind of light from end to end; about one post in two takes part.
D8Xmas = D8Xmas or {}

-- All of it measured from the game's own models, in metres from the middle of the lamp block (docs: README, "Lamp posts").
-- arms: where the lamps of a post reach out, seen from the post before it is turned. top: where a string is tied: at the
-- head of a tall pole, and just under the lantern of a classic post. thick: from the middle of the pole to its side.
-- bracket: how high the iron arm sits that carries a figure: under the lamp and its arm. size: how large a figure may be.
-- The tall lamp blocks stand on a pole of half a metre thick, mostly 7 to 9 blocks; the classic one is a whole post.
local SIDE, BOTH, THREE, FOUR = { { -1, 0 } }, { { -1, 0 }, { 1, 0 } }, { { -1, 0 }, { 1, 0 }, { 0, 1 } }, { { -1, 0 }, { 1, 0 }, { 0, 1 }, { 0, -1 } }
D8Xmas.StreetPosts = {
    streetLight01 = { arms = SIDE, top = -0.35, pole = 9, thick = 0.25, bracket = -2, size = 1 },
    streetLight02 = { arms = BOTH, top = -0.35, pole = 9, thick = 0.25, bracket = -2, size = 1 },
    streetLight03 = { arms = THREE, top = -0.35, pole = 9, thick = 0.25, bracket = -2, size = 1 },
    streetLight04 = { arms = FOUR, top = -0.35, pole = 9, thick = 0.25, bracket = -2, size = 1 },
    streetLightBroken = { arms = SIDE, top = -0.35, pole = 9, thick = 0.25, bracket = -2, size = 1, broken = true },
    streetLightBrokenDestroyed = { arms = SIDE, top = -0.35, pole = 9, thick = 0.25, bracket = -2, size = 1, broken = true },
    streetLightClassic = { top = 3.35, pole = 0, thick = 0.07, bracket = 3.05, size = 0.55 },
}
D8Xmas.StreetPostNames = {}
for name in pairs(D8Xmas.StreetPosts) do D8Xmas.StreetPostNames[#D8Xmas.StreetPostNames + 1] = name end
table.sort(D8Xmas.StreetPostNames)

-- One kind per street. over: the figure in the middle of the string. post: the figure on a post. low, high: how far that
-- figure reaches below and above its own zero, in metres.
local GOLD, WARM, ICE, RED, GREEN, WHITE = '#ffb03a', '#ffd99a', '#bfe0ff', '#ff3b2a', '#2fd45a', '#fff3e0'
D8Xmas.StreetKinds = {
    { over = 'star', high = 0.8, scale = 1.3, post = 'star', low = -0.65, tall = 0.8, colors = { WARM }, drop = 0 },
    { over = 'snowflake', high = 1.02, scale = 1.1, post = 'snowflake', low = -1.02, tall = 1.02, colors = { WHITE, ICE }, drop = 0.7 },
    { over = 'bell', high = 0.84, scale = 1.2, post = 'bell', low = -0.8, tall = 0.84, colors = { WARM, RED, WARM, GREEN }, drop = 0 },
    { over = 'comet', high = 0.91, scale = 1, post = 'comet', low = -0.65, tall = 0.91, colors = { WARM, GOLD }, drop = 0.4, small = 0.6 },
    { over = 'wreath', high = 1, scale = 1.1, post = 'candycane', low = 0, tall = 2.26, colors = { RED, WHITE }, drop = 0, small = 0.8 },
}

-- The figures on a post. left, right: how far they reach to both sides of their own zero. ties: where they hang on the
-- arm: points on their upper edge.
local HANG = {
    star = { left = -0.76, right = 0.76, ties = { { 0, 0.8 } } },
    snowflake = { left = -0.88, right = 0.88, ties = { { 0, 1.02 } } },
    bell = { left = -0.62, right = 0.62, ties = { { 0, 0.62 } } },
    comet = { left = -1.76, right = 1.95, ties = { { -1.236, 0.714 }, { 0.8, 0.47 } } },
    candycane = { left = -0.96, right = 0.12, ties = { { -0.42, 2.26 } } },
}
local IRON, GAP, HOOK = '#1c1c1e', 0.1, 0.1            -- colour of the arm, room beside the pole, length of a hook

local ACROSS, ALONG, CLASSIC, NEAREST = 32, 26, 16, 8      -- how far apart two posts of one string stand at the most, and at the least
D8Xmas.StreetReach = ACROSS                                -- further than this no post has to do with another
local STREET, STEP = 100, 25

local floor, abs, sqrt = math.floor, math.abs, math.sqrt

local function turned(arm, rotation)
    local deg = rotation >= 24 and rotation <= 27 and (rotation - 24) * 90 + 45 or (rotation % 4) * 90
    local a = math.rad(deg)
    local c, s = math.cos(a), math.sin(a)
    return { x = arm[1] * c + arm[2] * s, z = -arm[1] * s + arm[2] * c }
end

-- The direction of a street without a sense: east or north, never west or south.
local function axisOf(x, z)
    local long = sqrt(x * x + z * z)
    x, z = x / long, z / long
    if x < -0.01 or (abs(x) <= 0.01 and z < 0) then x, z = -x, -z end
    return x, z
end

-- What a stretch of street gets. ax, az: along the street. Gives the kind, whether this stretch takes part, and how far
-- along the street it is (for the lamps that go on one after the other).
local function stretch(x, z, ax, az)
    local along = x * ax + z * az
    local side = x * az - z * ax
    local turn = floor(math.atan2(az, ax) / (math.pi / 4) + 0.5)
    local street = floor((side + 27) / STREET)
    -- slanting posts stand on the corners of a crossing: those always take part, with a star in the middle
    if turn % 2 ~= 0 then return D8Xmas.StreetKinds[1], true, along, turn end
    local n = (street * 7 + turn * 3 + 1000003) % 5 + 1
    return D8Xmas.StreetKinds[n], floor(along / STEP) % 2 == 0, along, turn
end

-- Classic posts do not tell which way their street runs: one kind for the squares and pavements of one neighbourhood.
local function neighbourhood(x, z, ax, az)
    local along = x * ax + z * az
    local n = (floor((x + 11) / 120) * 3 + floor((z + 11) / 120) * 2 + 1000003) % 5 + 1
    return D8Xmas.StreetKinds[n], floor((x + z) / STEP) % 2 == 0, along, 0
end

local function headingOf(x, z) return floor(math.deg(math.atan2(x, z)) + 0.5) % 360 end

-- The rules for two posts. Each gives the distance to go by, or nil when they do not belong together.

-- over the street: each reaches its arm out to the other
local function across(p, q, dx, dz)
    for _, u in ipairs(p.dirs) do
        local ahead, aside = dx * u.x + dz * u.z, abs(dx * u.z - dz * u.x)
        if ahead >= NEAREST and ahead <= ACROSS and aside <= 4 then
            for _, v in ipairs(q.dirs) do
                if u.x * v.x + u.z * v.z < -0.9 then return ahead + aside * 3 end
            end
        end
    end
    return nil
end

-- classic posts have no arm: the nearest one straight across or straight on
local function classic(p, q, dx, dz)
    if q.kind ~= p.kind then return nil end
    dx, dz = abs(dx), abs(dz)
    local long, off = math.max(dx, dz), math.min(dx, dz)
    if off > 1.5 or long < NEAREST or long > CLASSIC then return nil end
    return long + off * 3
end

-- somebody across: the two chose each other
local function pairOf(p)
    local q = p.want
    return q and q.want == p and q or nil
end

-- on along the same side of the street, how far; less than 0 is back. nil: not on the same side.
local function onward(p, q, dx, dz)
    local u, v = p.dirs[1], q.dirs[1]
    if not v or u.x * v.x + u.z * v.z < 0.9 or abs(dx * u.x + dz * u.z) > 2 then return nil end
    local on = dx * p.ax + dz * p.az
    local long = abs(on)
    if long < NEAREST or long > ALONG then return nil end
    return on
end

-- A street plan remembers the posts it knows. New posts only touch the posts around them, so that walking on costs
-- little and leaves little garbage.
function D8Xmas.NewStreets() return { posts = {}, cells = {}, count = 0 } end

local function cellsAround(plan, p, long, visit)
    local far2 = long * long + 16
    for gx = p.cx - 1, p.cx + 1 do
        for gz = p.cz - 1, p.cz + 1 do
            local cell = plan.cells[gx * 65536 + gz]
            if cell then
                for i = 1, #cell do
                    local q = cell[i]
                    local dx, dz = q.x - p.x, q.z - p.z
                    if dx * dx + dz * dz <= far2 and q ~= p and abs(q.y - p.y) <= 4 then visit(p, q, dx, dz) end
                end
            end
        end
    end
end

local function newPost(b, kind)
    local p = { key = b.key, x = b.x + 0.5, y = b.y + 0.5, z = b.z + 0.5, kind = kind, dirs = {} }
    for i, arm in ipairs(kind.arms or {}) do p.dirs[i] = turned(arm, b.rotation or 0) end
    p.slant = (b.rotation or 0) >= 24
    p.cx, p.cz = floor(p.x / 32), floor(p.z / 32)
    if p.dirs[1] then p.ax, p.az = axisOf(-p.dirs[1].z, p.dirs[1].x) end
    return p
end

-- the best so far, by distance and then by name, so that the order in which posts come makes no difference
local function choose(p, q, d)
    if d and (not p.want or q.key == p.want.key or d < p.least or (d == p.least and q.key < p.want.key)) then
        p.want, p.least = q, d
        return true
    end
    return false
end

-- Adds posts ({ name, x, y, z, rotation, key }). pause(n): called with the work done, so that it can be spread over frames.
function D8Xmas.StreetAdd(plan, blocks, pause)
    local fresh, changed = {}, {}
    pause = pause or function() end
    for _, b in ipairs(blocks) do
        local kind = D8Xmas.StreetPosts[b.name]
        local turn = b.rotation or 0
        -- a lamp that is mounted lying down on a wall or a ceiling is no post
        if kind and (turn < 4 or turn >= 24) and not plan.posts[b.key] then
            local p = newPost(b, kind)
            plan.posts[p.key] = p
            plan.count = plan.count + 1
            local c = p.cx * 65536 + p.cz
            plan.cells[c] = plan.cells[c] or {}
            table.insert(plan.cells[c], p)
            fresh[#fresh + 1] = p
            pause(4)
        end
    end
    local function touch(p) changed[p.key] = p end
    -- who belongs to whom: the new post chooses, and those around it look whether it suits them better
    local function meet(p, q, dx, dz)
        local rule = p.kind.arms and across or classic
        local d = rule(p, q, dx, dz)
        if not d then return end
        choose(p, q, d)
        local was = q.want
        if choose(q, p, rule(q, p, -dx, -dz)) then
            touch(q)
            if was then touch(was) end
        end
    end
    for _, p in ipairs(fresh) do
        touch(p)
        cellsAround(plan, p, p.kind.arms and ACROSS or CLASSIC, meet)
        if p.want then touch(p.want) end
        pause(8)
    end
    -- who comes next along the street, for all that are near something that changed
    local lines = {}
    local function mark(_, q)
        if q.dirs[1] and not pairOf(q) then lines[q.key] = q end
    end
    for key, p in pairs(changed) do
        lines[key] = p
        cellsAround(plan, p, ALONG, mark)
        pause(4)
    end
    local function line(p, q, dx, dz)
        if pairOf(q) then return end
        local on = onward(p, q, dx, dz)
        if not on then return end
        if on > 0 then
            if not p.on or on < p.onLong or (on == p.onLong and q.key < p.on.key) then p.on, p.onLong = q, on end
        elseif not p.off or -on < p.offLong or (-on == p.offLong and q.key < p.off.key) then p.off, p.offLong = q, -on end
    end
    for _, p in pairs(lines) do
        local on, off = p.on, p.off
        p.on, p.off, p.things = nil, nil, nil
        if p.dirs[1] and not pairOf(p) then cellsAround(plan, p, ALONG, line) end
        if on then on.things = nil end
        if off then off.things = nil end
        if p.on then p.on.things = nil end
        if p.off then p.off.things = nil end
        pause(6)
    end
end

-- Forgets posts that are too far away. What the others decided with them stays right.
function D8Xmas.StreetForget(plan, p)
    if not plan.posts[p.key] then return end
    plan.posts[p.key] = nil
    plan.count = plan.count - 1
    local c = p.cx * 65536 + p.cz
    local cell = plan.cells[c]
    for i = #cell, 1, -1 do if cell[i] == p then table.remove(cell, i) end end
    if #cell == 0 then plan.cells[c] = nil end
end

-- a string between two posts, with the figure of the street in the middle
local function garland(out, p, q, ax, az, kind, along, bare)
    if q.key < p.key then p, q = q, p end
    local mx, mz = (p.x + q.x) / 2, (p.z + q.z) / 2
    local dx, dz = q.x - p.x, q.z - p.z
    local long = sqrt(dx * dx + dz * dz)
    local low = p.kind.pole == 0 or q.kind.pole == 0
    local sag = long * (low and 0.03 or 0.07)
    local y1, y2 = p.y + p.kind.top, q.y + q.kind.top
    local pattern = (p.kind.broken or q.kind.broken) and 'broken' or 'steady'
    local name = p.key .. '/' .. q.key
    out[#out + 1] = { id = 's' .. name, x = mx, z = mz, along = along, string = {
        from = { x = p.x, y = y1, z = p.z }, to = { x = q.x, y = y2, z = q.z }, sag = sag,
        spacing = 0.3, bulb = 0.08, colors = kind.colors, drop = low and 0 or kind.drop, pattern = pattern } }
    if low or bare then return end          -- a classic post is too low to hang something over the road
    out[#out + 1] = { id = 'm' .. name, x = mx, z = mz, along = along, figure = {
        figure = kind.over, pos = { x = mx, y = (y1 + y2) / 2 - sag - kind.high * kind.scale - 0.1, z = mz },
        heading = headingOf(ax, az), scale = kind.scale, pattern = pattern } }
end

-- The iron arm on a post, as a figure of wires around the middle of the pole. out: 1 or -1, the side it reaches to.
local function bracket(thick, out, far, hooks)
    local k = thick > 0.2 and 1.8 or 1            -- heavier on a heavy pole
    local strokes = {
        { kind = 'wire', color = IRON, width = 0.035 * k, points = { { 0, 0, 0 }, { out * far, 0, 0 } } },
        { kind = 'wire', color = IRON, width = 0.025 * k, points = { { 0, 0.35, 0 }, { out * (thick + (far - thick) * 0.6), 0, 0 } } },
        -- a band around the pole
        { kind = 'wire', color = IRON, width = 0.04 * k, closed = true, points = {
            { -thick - 0.01, 0, -thick - 0.01 }, { thick + 0.01, 0, -thick - 0.01 }, { thick + 0.01, 0, thick + 0.01 }, { -thick - 0.01, 0, thick + 0.01 } } },
    }
    for _, h in ipairs(hooks) do
        strokes[#strokes + 1] = { kind = 'wire', color = IRON, width = 0.018 * k, points = { { h[1], 0, 0 }, { h[1], h[2], 0 } } }
    end
    return { strokes = strokes }
end

-- A figure on a post: it hangs on an iron arm, close beside the pole, over the road and not over the houses. ax, az: along
-- the street, the way it looks. to: the post across, when there is one.
local function onPost(out, p, ax, az, kind, along, to)
    local post, hang = p.kind, HANG[kind.post]
    local scale = (kind.small or 0.8) * post.size * (kind.post == 'comet' and post.size < 1 and 0.8 or 1)
    local u = { x = az, z = -ax }
    if to then
        if (to.x - p.x) * u.x + (to.z - p.z) * u.z < 0 then u = { x = -u.x, z = -u.z } end
    else
        local best = 0.3
        for _, d in ipairs(p.dirs) do          -- the arm of the lamp that reaches most over the road
            local side = d.x * az - d.z * ax
            if abs(side) > best then
                best = abs(side)
                u = side > 0 and { x = az, z = -ax } or { x = -az, z = ax }
            end
        end
    end
    local heading = headingOf(ax, az)
    local a = math.rad(heading)
    local side = (-math.cos(a) * u.x + math.sin(a) * u.z) > 0 and 1 or -1     -- is that the right or the left of the figure
    local thick = post.thick * (p.slant and 1.42 or 1)
    local near = side > 0 and -hang.left or hang.right
    local d = thick + GAP + near * scale                                        -- from the pole to the zero of the figure
    local top = -math.huge
    for _, t in ipairs(hang.ties) do top = math.max(top, t[2]) end
    local far, hooks = 0, {}
    for i, t in ipairs(hang.ties) do
        local x = side * d + t[1] * scale
        far = math.max(far, abs(x) + 0.06)
        hooks[i] = { x, (t[2] - top) * scale - HOOK }
    end
    local y = p.y + post.bracket
    out[#out + 1] = { id = 'p' .. p.key, x = p.x, z = p.z, along = along, figure = {
        figure = kind.post, pos = { x = p.x + u.x * d, y = y - HOOK - top * scale, z = p.z + u.z * d },
        heading = heading, scale = scale, pattern = post.broken and 'broken' or 'steady' },
        iron = { figure = bracket(thick, side, far, hooks), pos = { x = p.x, y = y, z = p.z }, heading = heading } }
end

-- What hangs on this post, and on the string for which it is the first of the two: a list of
-- { id, string = {...} or figure = {...}, iron = the arm that carries it, x, z, along }. more: also strings in the stretches in between (the last days
-- before Christmas).
function D8Xmas.StreetThings(p, more)
    if p.things and p.more == more then return p.things end
    local out = {}
    p.things, p.more = out, more
    local q = pairOf(p)
    if q then
        local first = p.key < q.key
        local ax, az = nil, nil
        -- the posts of a street are not all in one line: go by the way the arms point, not by the two posts
        if p.dirs[1] then
            local u = p.dirs[1]
            for _, d in ipairs(p.dirs) do
                if abs(d.x * (q.x - p.x) + d.z * (q.z - p.z)) > abs(u.x * (q.x - p.x) + u.z * (q.z - p.z)) then u = d end
            end
            ax, az = axisOf(-u.z, u.x)
        elseif abs(q.x - p.x) > abs(q.z - p.z) then ax, az = 0, 1
        else ax, az = 1, 0 end
        local kind, takes, along, turn = (p.dirs[1] and stretch or neighbourhood)((p.x + q.x) / 2, (p.z + q.z) / 2, ax, az)
        -- in between, a string without a figure (two strings cross over a crossing: one of them carries the star)
        if first and (takes or more) then garland(out, p, q, ax, az, kind, along, turn == -1 or not takes) end
        if not takes and first == (floor(along / STEP) % 4 == 1) then onPost(out, p, ax, az, kind, along, q) end
    elseif p.dirs[1] then
        local u, ax, az = p.dirs[1], p.ax, p.az
        local kind, takes, along, turn = stretch(p.x + u.x * 8, p.z + u.z * 8, ax, az)
        local on = p.on and p.on.off == p and p.on or nil
        if turn % 2 ~= 0 then takes, on = false, nil end        -- a corner post with nobody across
        if takes or more then onPost(out, p, ax, az, kind, along) end
        if takes and on then garland(out, p, on, u.x, u.z, { colors = kind.colors, drop = kind.drop, over = kind.over, high = kind.high, scale = kind.scale * 0.7 }, along) end
    else
        local kind, takes, along = neighbourhood(p.x, p.z, 0, 1)
        if takes then onPost(out, p, 0, 1, kind, along) end
    end
    return out
end

-- Everything for a list of posts at once.
function D8Xmas.StreetPlan(blocks, more)
    local plan, out = D8Xmas.NewStreets(), {}
    D8Xmas.StreetAdd(plan, blocks)
    for _, b in ipairs(blocks) do
        local p = plan.posts[b.key]
        if p then for _, t in ipairs(D8Xmas.StreetThings(p, more == true)) do out[#out + 1] = t end end
    end
    return out
end

-- Dark enough? hour and the two hours of the config (the evening one may be later than the morning one, or not).
function D8Xmas.StreetNight(hour, on, off)
    if on <= off then return hour >= on and hour < off end
    return hour >= on or hour < off
end
