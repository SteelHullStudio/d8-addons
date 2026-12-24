-- d8-zipline client: the other riders. Every game works out their ride by itself, from the last message about them: the
-- message only says where they were, how fast, and which key they hold. What is a little off is made up for gently, so
-- another rider never jumps or stops for a late message.
Others = { list = {} } -- [source] = rider

local list = Others.list
local C = Config
local EASE = 4  -- how quickly a difference is made up for (1/s)
local MOST = 12 -- and at most this much faster or slower (m/s2)
local min, max = math.min, math.max

-- A message about a rider. d = { source, ent, id, s, v, mode, mass, t }.
function Others.Say(d, now)
    if type(d) ~= 'table' or not d.source then return end
    local c = Zip.cables[d.id]
    if not c then return end
    local o = list[d.source]
    if o and (o.id ~= d.id or o.ent ~= d.ent) then Others.Gone(d.source) o = nil end
    if not o then
        local x, feet, z, top = Cable.Feet(c, d.s, C.Way.Hang)
        o = { source = d.source, id = d.id, ent = d.ent, ride = { s = d.s, v = d.v, mode = d.mode, mass = d.mass }, off = 0, offV = 0, show = d.s, showV = d.v, lean = 0 }
        o.trolley = Look.NewTrolley(x, feet, z, top, c.heading)
        o.sound = { name = 'o' .. d.source, ent = d.ent }
        o.dir = d.v < 0 and -1 or 1
        o.turn = o.dir < 0 and 180 or 0
        o.wait = d.t and now - d.t or nil
        list[d.source] = o
        Look.Once('hook', d.ent, x, top, z)
        return
    end
    -- how old is it? The quickest message says how far the two clocks are apart; one that took longer is worked on that much
    local late = 0
    if d.t and o.wait then
        local wait = now - d.t
        if wait < o.wait then o.wait = wait else o.wait = o.wait + math.min(1, (wait - o.wait) * 0.01) end
        late = math.max(0, math.min(500, wait - o.wait)) / 1000
    end
    local r = o.ride
    r.mode, r.mass = d.mode, d.mass
    Ride.Put(r, d.s, d.v)
    local lo, hi = Ride.Limits(c, r.s, C)
    local s, v = Ride.Go(c, r, late, C, lo, hi)
    o.off, o.offV = o.show - s, o.showV - v
    if math.abs(o.off) > 12 then o.off, o.offV = 0, 0 end -- (from far away: just there)
end

function Others.Gone(source)
    local o = list[source]
    if not o then return end
    list[source] = nil
    if SeatPlayerOnObject and o.seated then SeatPlayerOnObject(o.ent, nil) end
    Look.Silence(o.sound)
    Look.DropTrolley(o.trolley)
end

function Others.OffCable(id) for source, o in pairs(list) do if o.id == id then o.lost = true end end end

-- The places of the others on a cable, for who rides behind them.
local places = {}
function Others.On(id)
    for i = #places, 1, -1 do places[i] = nil end
    for _, o in pairs(list) do if o.id == id then places[#places + 1] = o.show end end
    return places
end

function Others.Frame(dt, now)
    for source, o in pairs(list) do
        local c = Zip.cables[o.id]
        if not c or o.lost then
            Others.Gone(source)
        else
            local lo, hi = Ride.Limits(c, o.ride.s, C)
            local s, v = Ride.Go(c, o.ride, dt, C, lo, hi)
            -- the difference fades away, never quicker than a body can speed up or brake
            local left = dt
            while left > 0 do
                local h = min(left, 1 / 60)
                left = left - h
                local push = max(-MOST, min(MOST, -EASE * EASE * o.off - 2 * EASE * o.offV))
                o.offV = o.offV + push * h
                o.off = o.off + o.offV * h
            end
            local was = o.showV
            o.show, o.showV = math.max(0, math.min(c.len, s + o.off)), v + o.offV
            local mode = o.ride.mode
            local dir = o.showV > 0.3 and 1 or o.showV < -0.3 and -1 or o.dir
            if Ride.Way(mode) ~= 0 then dir = Ride.Way(mode) end
            o.dir = dir
            local goal = dir < 0 and 180 or 0
            o.turn = o.turn + (goal - o.turn) * (1 - math.exp(-6 * dt))
            o.lean = o.lean + (Look.Lean((o.showV - was) / math.max(dt, 0.001) * dir) - o.lean) * (1 - math.exp(-4 * dt))
            local x, feet, z, top, slope = Cable.Feet(c, o.show, C.Way.Hang)
            Look.MoveTrolley(o.trolley, x, feet, z, top, c.heading + o.turn, math.deg(math.asin(slope)) * dir, o.lean)
            if SeatPlayerOnObject and not o.seated and now >= (o.try or 0) then
                o.seated = SeatPlayerOnObject(o.ent, o.trolley.feet, nil, { hands = false }) == true
                o.try = now + 500 -- (their body may not be here yet)
            end
            if now >= (o.soundAt or 0) then o.soundAt = now + 100 Look.Sound(o.sound, o.showV, mode) end
        end
    end
end
