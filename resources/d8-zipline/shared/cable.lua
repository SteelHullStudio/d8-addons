-- d8-zipline: the shape of a cable. The same sums on the server and in every game, so all agree where a rider hangs.
--
-- A cable hangs from A to B like a parabola: in the middle it is `sag` metres under the straight line. A place on it is s:
-- metres along the cable, 0 at A and c.len at B. All sums are exact, so a ride has no seams, however slow it goes.

Cable = {}

local sqrt, log, max, min = math.sqrt, math.log, math.max, math.min

-- the antiderivative of sqrt(D^2 + u^2)
local function area(u, D)
    return (u * sqrt(D * D + u * u) + D * D * log(u / D + sqrt(1 + u * u / (D * D)))) / 2
end

-- a and b: { x, y, z }. sag: metres. nil when the ends are above each other (less than half a metre apart, seen from above).
function Cable.New(a, b, sag)
    local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
    local flat = sqrt(dx * dx + dz * dz)
    if not (flat >= 0.5) then return nil end
    local c = {
        x = a.x, y = a.y, z = a.z, dx = dx, dy = dy, dz = dz,
        flat = flat, sag = max(0, sag or 0), chord = sqrt(flat * flat + dy * dy),
    }
    c.u0, c.k = dy - 4 * c.sag, 8 * c.sag -- the climb at part t of the way is u0 + k t
    c.zero = c.k > 1e-6 and area(c.u0, flat) or 0
    c.len = Cable.Length(c, 1)
    c.heading = math.deg(math.atan2 and math.atan2(dx, dz) or math.atan(dx, dz)) % 360
    return c
end

-- The sag that belongs to a length, as in the config: { PerMetre, Min, Max }.
function Cable.Sag(chord, o)
    return max(o.Min or 0, min(o.Max or 5, chord * (o.PerMetre or 0.03)))
end

-- Metres of cable from A to part t (0 to 1).
function Cable.Length(c, t)
    if c.k <= 1e-6 then return t * c.chord end
    return (area(c.u0 + c.k * t, c.flat) - c.zero) / c.k
end

-- The part t that belongs to s metres.
function Cable.Part(c, s)
    if s <= 0 then return 0 elseif s >= c.len then return 1 end
    local t = s / c.len
    if c.k <= 1e-6 then return t end
    for _ = 1, 6 do
        local u = c.u0 + c.k * t
        local off = Cable.Length(c, t) - s
        t = t - off / sqrt(c.flat * c.flat + u * u)
        if off < 1e-7 and off > -1e-7 then break end
    end
    return max(0, min(1, t))
end

-- x, y, z of the cable at s, and how steep it is there: the sine of the slope, above 0 when it climbs towards B.
function Cable.At(c, s)
    local t = Cable.Part(c, s)
    local u = c.u0 + c.k * t
    return c.x + c.dx * t, c.y + c.dy * t - 4 * c.sag * t * (1 - t), c.z + c.dz * t, u / sqrt(c.flat * c.flat + u * u)
end

-- The place on the cable that is nearest to a point: s and the distance.
function Cable.Nearest(c, x, y, z)
    -- the plane the cable hangs in first, then a few steps to the foot of the perpendicular
    local t = max(0, min(1, ((x - c.x) * c.dx + (z - c.z) * c.dz) / (c.flat * c.flat)))
    for _ = 1, 8 do
        local u = c.u0 + c.k * t
        local px, py, pz = c.x + c.dx * t, c.y + c.dy * t - 4 * c.sag * t * (1 - t), c.z + c.dz * t
        local along = (x - px) * c.dx + (y - py) * u + (z - pz) * c.dz
        t = max(0, min(1, t + along / (c.flat * c.flat + u * u)))
    end
    local s = Cable.Length(c, t)
    local px, py, pz = Cable.At(c, s)
    return s, sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2)
end

local function smooth(x)
    if x <= 0 then return 0 elseif x >= 1 then return 1 end
    return x * x * x * (x * (x * 6 - 15) + 10)
end

-- Where the feet of a rider are at s. `hang`: metres from the cable to the feet. Over the platform at an end the rider walks
-- with bent arms: c.floorA / c.floorB is the height of that floor and c.holdA / c.holdB how many metres of cable it lasts.
local FADE = 2.5
function Cable.Feet(c, s, hang)
    local x, y, z, slope = Cable.At(c, s)
    local feet = y - hang
    if c.floorA and c.floorA > feet then feet = feet + (c.floorA - feet) * (1 - smooth((s - (c.holdA or 0)) / FADE)) end
    if c.floorB and c.floorB > feet then feet = feet + (c.floorB - feet) * (1 - smooth((c.len - s - (c.holdB or 0)) / FADE)) end
    return x, feet, z, y, slope
end

-- Points to draw it with, from its middle: straight bits of about `step` metres.
function Cable.Points(c, step)
    local n = max(4, min(120, math.ceil(c.len / (step or 1.5))))
    if c.sag < 0.01 then n = 1 end
    local list = {}
    local mx, my, mz = c.x + c.dx / 2, c.y + c.dy / 2, c.z + c.dz / 2
    for i = 0, n do
        local t = i / n
        list[i + 1] = { x = c.x + c.dx * t - mx, y = c.y + c.dy * t - 4 * c.sag * t * (1 - t) - my, z = c.z + c.dz * t - mz }
    end
    return list, { x = mx, y = my, z = mz }
end
