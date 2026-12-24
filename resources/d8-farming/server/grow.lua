-- d8-farming growth: a plant's water, food, health, sickness, growth and quality over in-game minutes, computed in
-- steps from the last time it was looked at. Pure Lua (no natives): the server passes what is around the tray
-- (env: light 0..1, temp in degrees C, refill = a pump, random = a function giving 0..1).
--
-- A plant: { crop, t = minute last computed, g = growth 0..1, w = water units, n = food 0..1, h = health 0..1,
--            sick = true|nil, dead = true|nil, q, qw = care over its growth (quality), cause = why it died }

D8FarmingGrow = {}
local G = D8FarmingGrow

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end
G.Clamp = clamp

local function range(crop)
    local t = crop.temp or {}
    return t[1] or 10, t[2] or 30
end

-- How well each need is met right now (0..1), and the part of a full tray it has
function G.Factors(p, crop, env, R, cap)
    local wf = cap > 0 and clamp(p.w / cap, 0, 1) or 0
    local water = wf >= R.WaterGood and 1 or clamp(wf / R.WaterGood, 0, 1)
    local food = p.n >= R.FoodGood and 1 or R.FoodMin + (1 - R.FoodMin) * clamp(p.n / R.FoodGood, 0, 1)
    local light = clamp((env.light or 0) / math.max(0.05, crop.light or 0.6), 0, 1)
    local lo, hi = range(crop)
    local t = env.temp or 20
    local off = t < lo and lo - t or (t > hi and t - hi or 0)
    local warm = clamp(1 - off / math.max(1, R.TempSpan), 0, 1)
    return water, food, light, warm, wf
end

-- Growth a minute, with the factors that make it
function G.Rate(p, crop, env, R, cap)
    local water, food, light, warm, wf = G.Factors(p, crop, env, R, cap)
    local speed = water * food * light * warm * (p.sick and R.SickSpeed or 1)
    return speed / (math.max(0.05, crop.days or 2) * 1440), water, food, light, warm, wf
end

-- The stage it shows: 1 (seed) up to #stages (ripe, only at full growth)
function G.Stage(p, crop)
    local n = #(crop.stages or {})
    if n <= 1 then return 1 end
    if p.g >= 1 then return n end
    return clamp(1 + math.floor(p.g * (n - 1)), 1, n - 1)
end

local function thirst(crop, env, R)
    return (crop.water or 1.5) * (1 + R.HeatThirst * math.max(0, (env.temp or 20) - 20) / 10)
end

local function hurtPerDay(p, warm, R)
    return (p.w <= 0 and R.DryDamagePerDay or 0) + (1 - warm) * R.TempDamagePerDay + (p.sick and R.SickDamagePerDay or 0)
end

local function step(p, dt, crop, env, R, cap, ev)
    -- a pump tops the tray up before it runs low
    if env.refill and p.w < cap * R.PumpBelow then
        local got = tonumber(env.refill(cap - p.w)) or 0
        if got > 0 then
            p.w = math.min(cap, p.w + got)
            ev[#ev + 1] = { 'watered', got }
        end
    end
    local rate, water, food, light, warm = G.Rate(p, crop, env, R, cap)
    local days = dt / 1440
    p.w = math.max(0, p.w - thirst(crop, env, R) * days)
    p.n = math.max(0, p.n - (crop.food or 0.25) * days)
    local hurt = hurtPerDay(p, warm, R)
    if hurt > 0 then p.h = p.h - hurt * days else p.h = math.min(1, p.h + R.HealPerDay * days) end
    -- dry, hungry, cold or hot: it may get sick
    local stress = math.max(1 - water, 1 - warm, p.n < R.FoodGood and (1 - p.n / R.FoodGood) * 0.5 or 0)
    if not p.sick and stress > 0 then
        local chance = 1 - (1 - clamp(R.SickChancePerHour * stress, 0, 1)) ^ (dt / 60)
        if (env.random or math.random)() < chance then
            p.sick = true
            ev[#ev + 1] = { 'sick' }
        end
    end
    if p.h <= 0 then
        local lo = range(crop)
        p.h, p.dead = 0, true
        p.cause = p.w <= 0 and 'dry' or (warm < 1 and ((env.temp or 20) < lo and 'cold' or 'hot')) or (p.sick and 'sick') or 'neglect'
        ev[#ev + 1] = { 'died', p.cause }
        return
    end
    -- the care while it grows makes its quality
    local gain = rate * dt
    local care = water * food * math.sqrt(light) * warm * (p.sick and 0.6 or 1)
    p.q, p.qw = (p.q or 0) + care * gain, (p.qw or 0) + gain
    local before = G.Stage(p, crop)
    p.g = math.min(1, p.g + gain)
    if p.g > 0.999999 then p.g = 1 end   -- steps that add up to exactly ripe
    local after = G.Stage(p, crop)
    if after ~= before then ev[#ev + 1] = { 'stage', after } end
end

-- Computes the plant up to now. Returns what happened: { 'watered', units }, { 'sick' }, { 'stage', n }, { 'died', cause }
function G.Advance(p, now, crop, env, R, cap)
    local ev = {}
    local left = now - (p.t or now)
    while left > 0 and not p.dead and p.g < 1 do
        local dt = math.min(left, R.StepMinutes)
        step(p, dt, crop, env, R, cap, ev)
        left = left - dt
    end
    p.t = now   -- also when the world's time was set back: nothing grows backwards
    return ev
end

-- When it should be looked at again: its next stage, the pump's turn, dry-out, death, or the check; nil when it
-- is ripe or dead (nothing changes any more)
function G.NextDue(p, now, crop, env, R, cap)
    if p.dead or p.g >= 1 then return nil end
    local soonest = R.CheckMinutes
    local rate, _, _, _, warm = G.Rate(p, crop, env, R, cap)
    if rate > 0 then
        local n = #(crop.stages or {})
        local nextG = n > 1 and G.Stage(p, crop) / (n - 1) or 1
        soonest = math.min(soonest, (nextG - p.g) / rate)
    end
    local use = thirst(crop, env, R) / 1440
    local low = env.refill and cap * R.PumpBelow or 0
    if use > 0 and p.w > low then soonest = math.min(soonest, (p.w - low) / use) end
    local hurt = hurtPerDay(p, warm, R) / 1440
    if hurt > 0 then soonest = math.min(soonest, p.h / hurt) end
    return now + math.max(R.MinDueMinutes, soonest)
end

-- Its quality (an entry of the Quality list) from the care so far
function G.Quality(p, list)
    local care = (p.qw or 0) > 0 and p.q / p.qw or 1
    local best = list[1]
    for _, tier in ipairs(list) do
        if care >= (tier.from or 0) then best = tier end
    end
    return best, care
end

-- What it gives when ripe, with its quality
function G.Yield(crop, tier)
    return math.max(0, math.floor((crop.yield or 2) * ((tier and tier.yield) or 1) + 0.5))
end
