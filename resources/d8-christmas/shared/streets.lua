-- d8-christmas: which lamp post of a town gets what. No natives here: the players' games and the tests use it.
--
-- Everything follows from where the posts stand and how they are turned, so every game comes to the same street by itself
-- and nothing has to be sent. A street has one kind of light from end to end; about one post in two takes part.
D8Xmas = D8Xmas or {}

-- arms: where the lamps of a post reach out, seen from the post before it is turned. top: where a string is tied, above
-- the middle of the block (the lamp blocks stand on top of a pole of 9 blocks, the classic one is a whole post).
local SIDE, BOTH, THREE, FOUR = { { -1, 0 } }, { { -1, 0 }, { 1, 0 } }, { { -1, 0 }, { 1, 0 }, { 0, 1 } }, { { -1, 0 }, { 1, 0 }, { 0, 1 }, { 0, -1 } }
D8Xmas.StreetPosts = {
    streetLight01 = { arms = SIDE, top = -0.35, pole = 9 },
    streetLight02 = { arms = BOTH, top = -0.35, pole = 9 },
    streetLight03 = { arms = THREE, top = -0.35, pole = 9 },
    streetLight04 = { arms = FOUR, top = -0.35, pole = 9 },
    streetLightBroken = { arms = SIDE, top = -0.35, pole = 9, broken = true },
    streetLightBrokenDestroyed = { arms = SIDE, top = -0.35, pole = 9, broken = true },
    streetLightClassic = { top = 4.1, pole = 0 },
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

local ACROSS, ALONG, CLASSIC, NEAREST = 32, 26, 16, 8      -- how far apart two posts of one string stand at the most, and at the least
D8Xmas.StreetReach = ACROSS + 2                            -- further than this no post has to do with another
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

-- posts: { name, x, y, z, rotation, key }, nearest first. more: also strings in the stretches in between (the last days
-- before Christmas). most: no more things than this. pause(): called now and then, so that the work is spread over frames.
-- Gives a list of { id, string = {...} or figure = {...}, x, z, along }.
function D8Xmas.StreetPlan(posts, more, most, pause)
    local work = 0
    local function did(n)
        work = work + n
        if pause and work >= 15 then
            work = 0
            pause()
        end
    end

    local all, cells = {}, {}
    for _, b in ipairs(posts) do
        local kind = D8Xmas.StreetPosts[b.name]
        if kind then
            local p = { key = b.key, x = b.x + 0.5, y = b.y + 0.5, z = b.z + 0.5, kind = kind, dirs = {} }
            for i, arm in ipairs(kind.arms or {}) do p.dirs[i] = turned(arm, b.rotation or 0) end
            p.cx, p.cz = floor(p.x / 32), floor(p.z / 32)
            all[#all + 1] = p
            local c = p.cx * 65536 + p.cz
            cells[c] = cells[c] or {}
            cells[c][#cells[c] + 1] = p
            did(6)
        end
    end

    -- the nearest post that fits, by a rule that gives the distance to go by, or nil
    local function best(p, rule)
        local found, least = nil, nil
        did(4)
        for gx = p.cx - 1, p.cx + 1 do
            for gz = p.cz - 1, p.cz + 1 do
                for _, q in ipairs(cells[gx * 65536 + gz] or {}) do
                    if q ~= p and abs(q.y - p.y) <= 4 then
                        did(1)
                        local d = rule(p, q, q.x - p.x, q.z - p.z)
                        if d and (not least or d < least or (d == least and q.key < found.key)) then found, least = q, d end
                    end
                    did(1)
                end
            end
        end
        return found
    end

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
    -- on along the same side of the street, for a post with nobody across; way: 1 further on, -1 back
    local function next_(way)
        return function(p, q, dx, dz)
            if q.over or not q.dirs[1] then return nil end
            local u, v = p.dirs[1], q.dirs[1]
            if u.x * v.x + u.z * v.z < 0.9 or abs(dx * u.x + dz * u.z) > 2 then return nil end
            local ax, az = axisOf(-u.z, u.x)
            local on = (dx * ax + dz * az) * way
            return on >= NEAREST and on <= ALONG and on or nil
        end
    end

    for _, p in ipairs(all) do p.want = best(p, p.kind.arms and across or classic) end
    for _, p in ipairs(all) do if p.want and p.want.want == p then p.over = p.want end end
    local ahead, back = next_(1), next_(-1)
    for _, p in ipairs(all) do if p.dirs[1] and not p.over then p.on, p.off = best(p, ahead), best(p, back) end end

    local out = {}
    local function add(t)
        if #out < most then out[#out + 1] = t end
        did(8)
    end

    -- a string between two posts, with the figure of the street in the middle
    local function garland(p, q, ax, az, kind, along, bare)
        if q.key < p.key then p, q = q, p end
        local mx, mz = (p.x + q.x) / 2, (p.z + q.z) / 2
        local dx, dz = q.x - p.x, q.z - p.z
        local long = sqrt(dx * dx + dz * dz)
        local low = p.kind.pole == 0 or q.kind.pole == 0
        local sag = long * (low and 0.03 or 0.07)
        local y1, y2 = p.y + p.kind.top, q.y + q.kind.top
        local pattern = (p.kind.broken or q.kind.broken) and 'broken' or 'steady'
        local name = p.key .. '/' .. q.key
        add({ id = 's' .. name, x = mx, z = mz, along = along, string = {
            from = { x = p.x, y = y1, z = p.z }, to = { x = q.x, y = y2, z = q.z }, sag = sag,
            spacing = 0.3, bulb = 0.08, colors = kind.colors, drop = low and 0 or kind.drop, pattern = pattern } })
        if low or bare then return end          -- a classic post is too low to hang something over the road
        add({ id = 'm' .. name, x = mx, z = mz, along = along, figure = {
            figure = kind.over, pos = { x = mx, y = (y1 + y2) / 2 - sag - kind.high * kind.scale - 0.1, z = mz },
            heading = headingOf(ax, az), scale = kind.scale, pattern = pattern } })
    end
    -- a figure beside a post, on the side of the road, high enough to walk and drive under
    local function onPost(p, ax, az, kind, along)
        local scale = kind.small or 0.8
        local u, off = p.dirs[1] or { x = az, z = -ax }, 1
        local y = p.kind.pole == 0 and p.y + 2.6 or p.y - p.kind.pole + 4.2
        add({ id = 'p' .. p.key, x = p.x, z = p.z, along = along, figure = {
            figure = kind.post, pos = { x = p.x + u.x * off, y = y - kind.low * scale, z = p.z + u.z * off },
            heading = headingOf(ax, az), scale = scale, pattern = p.kind.broken and 'broken' or 'steady' } })
    end

    for _, p in ipairs(all) do
        if #out >= most then break end
        local q = p.over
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
            if takes or more then
                -- in between, a string without a figure; made by whichever of the two comes first in the list; the other one finds it done
                -- (two strings cross over a crossing: one of them carries the star)
                if not q.done then garland(p, q, ax, az, kind, along, turn == -1 or not takes) end
                p.done = true
            end
            if not takes and first == (floor(along / STEP) % 4 == 1) then onPost(p, ax, az, kind, along) end
        elseif p.dirs[1] then
            local u = p.dirs[1]
            local ax, az = axisOf(-u.z, u.x)
            local kind, takes, along, turn = stretch(p.x + u.x * 8, p.z + u.z * 8, ax, az)
            local on = p.on and p.on.off == p and p.on or nil
            if turn % 2 ~= 0 then takes, on = false, nil end        -- a corner post with nobody across
            if takes or more then onPost(p, ax, az, kind, along) end
            if takes and on then garland(p, on, u.x, u.z, { colors = kind.colors, drop = kind.drop, over = kind.over, high = kind.high, scale = kind.scale * 0.7 }, along) end
        else
            local kind, takes, along = neighbourhood(p.x, p.z, 0, 1)
            if takes then onPost(p, 0, 1, kind, along) end
        end
        did(5)
    end
    return out
end

-- Dark enough? hour and the two hours of the config (the evening one may be later than the morning one, or not).
function D8Xmas.StreetNight(hour, on, off)
    if on <= off then return hour >= on and hour < off end
    return hour >= on or hour < off
end
