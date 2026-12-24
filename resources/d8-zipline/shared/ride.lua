-- d8-zipline: the ride. The rider's own game, the games of those who watch and the tests all use this one step.
--
-- A ride is r = { s = metres along the cable, v = m/s (above 0: towards B), mode = one of Ride.* , mass = kg }.
-- It is worked out in steps of 1/120 second, whatever the frame rate, and shown in between two steps: so everybody slides
-- the same ride and nothing trembles.

Ride = { GLIDE = 0, BRAKE = 1, PULL_A = 2, PULL_B = 3, WINCH_A = 4, WINCH_B = 5 }

local G, STEP = 9.81, 1 / 120
local sqrt, abs, max, min = math.sqrt, math.abs, math.max, math.min

-- Which way a mode goes: -1 to A, 1 to B, 0 by gravity.
function Ride.Way(mode)
    if mode == 2 or mode == 4 then return -1 elseif mode == 3 or mode == 5 then return 1 end
    return 0
end

function Ride.Speed(mode, o)
    if mode == 2 or mode == 3 then return o.Hand.Speed elseif mode == 4 or mode == 5 then return o.Winch.Speed end
    return 0
end

-- The weight that counts: the player and what is in the backpack.
function Ride.Mass(slots, o)
    return o.Ride.Weight + max(0, min(200, tonumber(slots) or 0)) * o.Ride.WeightPerSlot
end

-- One step of dt seconds. lo and hi: how far the rider can go (the ends, a wall, somebody else).
function Ride.Step(c, r, dt, o, lo, hi)
    local R = o.Ride
    local _, _, _, slope = Cable.At(c, r.s)
    local v, was = r.v, r.v
    local way = Ride.Way(r.mode)
    if way ~= 0 and v * way < Ride.Speed(r.mode, o) then
        -- hand over hand, or drawn by the winch: up to its own speed, against gravity too
        v = v + way * R.PullPower * dt
        local top = way * Ride.Speed(r.mode, o)
        if v * way > top * way then v = top end
    else
        local down = -G * slope
        local hold = R.Friction * G * sqrt(max(0, 1 - slope * slope)) + (r.mode == Ride.BRAKE and R.Brake or 0) + R.AirDrag * v * v / r.mass
        if abs(v) < 1e-4 and abs(down) <= hold then
            v = 0 -- too flat to start by itself
        else
            v = v + down * dt
            local lost = hold * dt
            if v > 0 then v = max(0, v - lost) elseif v < 0 then v = min(0, v + lost) end
        end
    end
    -- the trolley itself holds back a rider who goes too fast, and before the end
    local top = R.MaxSpeed
    if v > top then v = max(top, v - 12 * dt) elseif v < -top then v = min(-top, v + 12 * dt) end
    if v > 0 then v = min(v, sqrt(2 * R.EndBrake * max(0, hi - r.s)))
    elseif v < 0 then v = max(v, -sqrt(2 * R.EndBrake * max(0, r.s - lo))) end
    local s = r.s + (was + v) / 2 * dt
    if s > hi and v >= 0 then s, v = max(hi, min(r.s, s)), 0 elseif s < lo and v <= 0 then s, v = min(lo, max(r.s, s)), 0 end
    -- the last centimetres before a stop: there
    if abs(v) < 0.12 and v > 0 and hi - s < 0.02 then s, v = hi, 0 elseif abs(v) < 0.12 and v < 0 and s - lo < 0.02 then s, v = lo, 0 end
    r.s, r.v = s, v
end

-- Puts a ride at a place. What is shown is always between two steps, so it needs the step before it as well: without it the
-- next frame would go only half as far.
function Ride.Put(r, s, v)
    r.s, r.v, r.rest = s, v, 0
    r.ps, r.pv = s - v * STEP, v
end

-- Goes on by dt seconds (a frame). Gives the place to show now: s and v between the last two steps.
function Ride.Go(c, r, dt, o, lo, hi)
    r.rest = (r.rest or 0) + max(0, min(0.5, dt)) -- (after a hitch of more than half a second the ride waited)
    while r.rest >= STEP do
        r.rest = r.rest - STEP
        r.ps, r.pv = r.s, r.v
        Ride.Step(c, r, STEP, o, lo, hi)
    end
    local k = r.rest / STEP
    local ps, pv = r.ps or r.s, r.pv or r.v
    return ps + (r.s - ps) * k, pv + (r.v - pv) * k
end

-- How far a rider can go: the ends, what stands in the way (c.stops: places along the cable), and the riders next to them.
-- others(i) gives the place of rider i, or nil when there are no more.
function Ride.Limits(c, s, o, others)
    local R = o.Ride
    local lo, hi = min(R.EndGap, c.len / 2), max(c.len - R.EndGap, c.len / 2)
    for _, at in pairs(c.stops or {}) do
        if at >= s then hi = min(hi, max(s, at - R.StopGap)) else lo = max(lo, min(s, at + R.StopGap)) end
    end
    if others then
        for i = 1, #others do
            local at = others[i]
            if at >= s then hi = min(hi, max(s, at - R.RiderGap)) else lo = max(lo, min(s, at + R.RiderGap)) end
        end
    end
    if lo > hi then lo, hi = s, s end
    return lo, hi
end

-- ---- what the server accepts -------------------------------------------------------------------------------------------

local function number(x) return type(x) == 'number' and x == x and x > -1e6 and x < 1e6 end

-- was = { s, v, room }: the last place it accepted. dt: seconds since then, by the server's clock. winch: the way it may
-- pull now (-1, 1 or nil). Gives true and keeps the new place in `was`, or false and why.
function Ride.Accept(c, was, s, v, mode, dt, o, winch)
    if not (number(s) and number(v) and number(mode)) or mode % 1 ~= 0 or mode < 0 or mode > 5 then return false, 'nonsense' end
    if s < 0 or s > c.len then return false, 'off the cable' end
    local way = Ride.Way(mode)
    if mode >= 4 and way ~= winch then return false, 'no winch' end
    local K = o.Check
    local _, y0 = Cable.At(c, was.s)
    local _, y1 = Cable.At(c, s)
    -- what gravity gives at most on the way there, or what the arms or the winch do
    local top = sqrt(max(0, was.v * was.v + 2 * G * (y0 - y1 + K.Height)))
    local pull = Ride.Speed(mode, o)
    -- (the message before may have been sent in the pull)
    if was.mode then pull = max(pull, Ride.Speed(was.mode, o)) end
    top = min(max(top, pull), o.Ride.MaxSpeed) + K.Speed
    if abs(v) > top then return false, 'too fast' end
    -- the way it may have gone since then; what is left over is kept for a late line, up to a second and a half
    local most = max(top, abs(was.v))
    was.room = min((was.room or 0) + most * dt, most * 1.5 + K.Metres)
    local gone = abs(s - was.s)
    if gone > was.room + K.Metres then return false, 'too far' end
    was.room = max(0, was.room - gone)
    was.s, was.v, was.mode = s, v, mode
    return true
end
