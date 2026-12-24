-- d8-zipline client: the cables, the prompt, and your own ride. Your own game moves you, every frame, from the moment you
-- press the key; the server checks it and can end the ride.
local C, T = Config, Config.Text

Zip = { cables = {}, anchors = {} }
local cables, anchors = Zip.cables, Zip.anchors
local running = nil     -- the anchor ('x,y,z') you run a cable from
local ride = nil        -- your ride
local prompt = nil      -- what the use key does now
local held = { pull = false, brake = false }
local told = 0

local abs, max, min, exp = math.abs, math.max, math.min, math.exp

local function me() return GetEntityCoords(PlayerPedId()) end

-- ---- what the server says of cables ----------------------------------------------------------------------------------------

local function put(d)
    local c = Cable.New(d.a, d.b, d.sag)
    if not c then return end
    c.id, c.owner, c.stops, c.power = d.id, d.owner, d.stops or {}, d.power
    c.floorA, c.holdA, c.floorB, c.holdB = d.floorA, d.holdA, d.floorB, d.holdB
    cables[d.id] = c -- (something was built in the way or taken away: the line itself stays as it is drawn)
end

RegisterNetEvent('d8-zipline:all', function(list, points, from)
    for id in pairs(cables) do Look.HideCable(id) end
    for k in pairs(cables) do cables[k] = nil end
    for k in pairs(anchors) do anchors[k] = nil end
    for _, d in ipairs(list or {}) do put(d) end
    for k, a in pairs(points or {}) do anchors[k] = a end
    running = from
end)
RegisterNetEvent('d8-zipline:cable', function(d) put(d) end)
RegisterNetEvent('d8-zipline:power', function(id, way) if cables[id] then cables[id].power = way end end)
RegisterNetEvent('d8-zipline:anchor', function(key, a) anchors[key] = a end)
RegisterNetEvent('d8-zipline:running', function(key) running = key end)

-- ---- the frame -------------------------------------------------------------------------------------------------------------

local lastAt, even = nil, nil

-- Seconds since the last frame. Without GetFrameTime there are only whole milliseconds: their mean is taken, and what that
-- is off is made up for over the next frames, so that a ride does not tremble at a high frame rate.
local debt = 0
local function frameTime()
    if GetFrameTime then return GetFrameTime() end
    local now = GetGameTimer()
    local dt = (now - (lastAt or now)) / 1000
    lastAt = now
    if not even or abs(dt - even) > 0.006 then even, debt = dt, 0 return dt end
    even = even + (dt - even) * 0.08
    debt = debt + dt - even
    local pay = debt * 0.05
    debt = debt - pay
    return even + pay
end

local function lookOf() return C.Look.Animation end

local function finish(how, velocity)
    local r = ride
    if not r then return end
    ride = nil
    ClearStatModifier('d8-zipline')
    if lookOf() then StopAnimation(PlayerPedId(), lookOf()) end
    if how == 'back' then DetachPlayer({ back = true }) else DetachPlayer(velocity and { velocity = velocity } or nil) end
    Look.Silence(r.sound)
    Look.DropTrolley(r.trolley)
    TriggerEvent('d8-zipline:ended', r.id, how)
end

-- The speed that goes along when the hands open.
local function thrown(r)
    local c = cables[r.id] or r.cable
    local _, _, _, slope = Cable.At(c, r.show)
    local v, flat = r.showV * C.Ride.KeepSpeed, math.sqrt(max(0, 1 - slope * slope))
    local a = math.rad(c.heading)
    return vector3(math.sin(a) * v * flat, v * slope, math.cos(a) * v * flat)
end

local function letGo(how)
    local r = ride
    if not r then return end
    TriggerServerEvent('d8-zipline:let', r.show, r.showV, how)
    local x, y, z = Cable.At(cables[r.id] or r.cable, r.show)
    Look.Once(how == 'end' and 'stop' or 'let', r.ent, x, y, z)
    finish(how, how ~= 'end' and thrown(r) or nil)
end

local function pulling(r, c, now)
    if not held.pull or held.brake then return false end
    if c.power == r.dir then return r.dir < 0 and Ride.WINCH_A or Ride.WINCH_B end
    if not C.Hand.Enabled then return false end
    if now >= (r.staminaAt or 0) then
        r.staminaAt = now + 250
        local st = GetPlayerStats()
        local left = st and tonumber(st.stamina) or 100
        if left <= C.Hand.MinStamina then
            if not r.tired then r.tired = true Notify(T.Tired) end
        elseif left > C.Hand.MinStamina * 4 then r.tired = false end
    end
    if r.tired then return false end
    return r.dir < 0 and Ride.PULL_A or Ride.PULL_B
end

local function frameOwn(dt, now)
    local r = ride
    local c = cables[r.id]
    if not c then return letGo('broken') end
    local mode = held.brake and Ride.BRAKE or pulling(r, c, now) or Ride.GLIDE
    if mode ~= r.mode then
        local byHand = mode == Ride.PULL_A or mode == Ride.PULL_B
        if byHand ~= (r.costs or false) then
            r.costs = byHand
            if byHand then SetStatModifier('d8-zipline', 'StaminaChangeOT', 1, nil, -C.Hand.Stamina) else ClearStatModifier('d8-zipline') end
        end
        r.mode = mode
    end
    local lo, hi = Ride.Limits(c, r.s, C, Others.On(r.id))
    local s, v = Ride.Go(c, r, dt, C, lo, hi)
    local faster = (v - r.showV) / max(dt, 0.001)
    r.gone = r.gone + abs(s - r.show)
    r.show, r.showV = s, v

    -- holding the brake while hanging still turns the rider round
    if mode == Ride.BRAKE and abs(v) < 0.05 then
        r.still = (r.still or 0) + dt
        if r.still > 0.45 and not r.turned then r.turned = true r.dir = -r.dir end
    else
        r.still = 0
        if not held.brake then r.turned = false end
    end
    r.turn = r.turn + ((r.dir < 0 and 180 or 0) - r.turn) * (1 - exp(-6 * dt))

    local lean = 0
    if now >= (r.viewAt or 0) then r.viewAt = now + 300 r.outside = GetCameraView() == 'third' end
    if r.outside then lean = Look.Lean(faster * r.dir) end
    r.lean = r.lean + (lean - r.lean) * (1 - exp(-4 * dt))

    local x, feet, z, top, slope = Cable.Feet(c, s, C.Way.Hang)
    -- from where you stood to under the cable in a quarter of a second, without a jump
    if r.join > 0 then
        r.join = max(0, r.join - dt / 0.25)
        local k = r.join * r.join * (3 - 2 * r.join)
        x, feet, z = x + r.fromX * k, feet + r.fromY * k, z + r.fromZ * k
    end
    local tx, ty, tz = Cable.At(c, s)
    Look.MoveTrolley(r.trolley, x, feet, z, top, c.heading + r.turn, math.deg(math.asin(slope)) * r.dir, r.lean)
    if r.join > 0 then SetObjectPosition(r.trolley.block, vector3(tx, ty, tz)) end

    if now >= r.soundAt then r.soundAt = now + 100 Look.Sound(r.sound, v, mode) end
    if now - r.sentAt >= C.Net.Report or (mode ~= r.sentMode and now - r.sentAt >= 50) then
        r.sentAt, r.sentMode = now, mode
        TriggerServerEvent('d8-zipline:move', r.s, r.v, mode, now)
    end

    -- there: off, when there is a floor to stand on
    if C.Ride.StepOff and v == 0 and r.gone > 2 and mode ~= Ride.BRAKE then
        local atB, atA = s >= c.len - C.Ride.EndGap - 0.05, s <= C.Ride.EndGap + 0.05
        if (atB and c.floorB) or (atA and c.floorA) then letGo('end') end
    end
end

local looping = false
local function loop()
    if looping then return end
    looping, lastAt, even, debt = true, nil, nil, 0
    CreateThread(function()
        while ride or next(Others.list) do
            local dt, now = frameTime(), GetGameTimer()
            Others.Frame(dt, now)
            if ride then frameOwn(dt, now) end
            Wait(0)
        end
        looping = false
    end)
end

-- ---- hanging on ------------------------------------------------------------------------------------------------------------

local function keys()
    if told >= 2 then return end
    told = told + 1
    Notify(T.Riding:format(C.Keys.LetGo, C.Keys.Brake, C.Keys.Pull), { seconds = 8 })
end

local function hangOn(id)
    local c = cables[id]
    if ride or not c or GetPlayerVehicle() then return end
    local p = me()
    if not p then return end
    local s, away = Cable.Nearest(c, p.x, p.y + 2.1, p.z)
    if away > C.Ride.Reach + 0.4 then return end
    local lo, hi = min(C.Ride.EndGap, c.len / 2), max(c.len - C.Ride.EndGap, c.len / 2)
    s = max(lo, min(hi, s))
    local others = Others.On(id)
    for i = 1, #others do if abs(others[i] - s) < C.Ride.RiderGap then return Notify(T.Taken, { type = 'error' }) end end

    local x, feet, z, top, slope = Cable.Feet(c, s, C.Way.Hang)
    -- facing the way you will slide; at the end of the line, back along it
    local dir = slope > 0 and -1 or 1
    if dir > 0 and hi - s < 2 then dir = -1 elseif dir < 0 and s - lo < 2 then dir = 1 end
    local stats = GetPlayerStats()
    local slots = stats and tonumber(stats.bagUsedSlots) or 0
    local now = GetGameTimer()
    local r = {
        id = id, cable = c, ent = PlayerPedId(), s = s, v = 0, mode = Ride.GLIDE, mass = Ride.Mass(slots, C),
        show = s, showV = 0, gone = 0, dir = dir, turn = dir < 0 and 180 or 0, lean = 0,
        join = 1, fromX = p.x - x, fromY = p.y - feet, fromZ = p.z - z, sentAt = now, sentMode = 0, soundAt = 0,
    }
    r.trolley = Look.NewTrolley(p.x, p.y, p.z, top, c.heading + r.turn)
    local third = nil
    if C.Look.View == 'first' then third = false elseif C.Look.View == 'third' then third = true end
    local ok = AttachPlayerToObject(r.trolley.feet, nil, { hands = false, thirdPerson = third })
    if ok == false then Look.DropTrolley(r.trolley) return Notify(T.Refused, { type = 'error' }) end
    r.sound = { name = 'me', ent = r.ent }
    held.pull, held.brake = false, false
    ride = r
    TriggerServerEvent('d8-zipline:grab', id, s, slots, now)
    if lookOf() then PlayAnimation(PlayerPedId(), lookOf(), { loop = true }) end
    Look.Once('hook', r.ent, x, top, z)
    TriggerEvent('d8-zipline:started', id)
    keys()
    loop()
end

RegisterNetEvent('d8-zipline:no', function(id, text)
    if ride and ride.id == id then finish('back') end
    if text then Notify(text, { type = 'error' }) end
end)
RegisterNetEvent('d8-zipline:off', function(text)
    if ride then finish('off', thrown(ride)) end
    if text then Notify(text, { type = 'error' }) end
end)
RegisterNetEvent('d8-zipline:rider', function(d) Others.Say(d, GetGameTimer()) if next(Others.list) then loop() end end)
RegisterNetEvent('d8-zipline:riderOff', function(source) Others.Gone(source) end)
RegisterNetEvent('d8-zipline:gone', function(id)
    Look.HideCable(id)
    Others.OffCable(id)
    if ride and ride.id == id then letGo('broken') end
    cables[id] = nil
end)

-- ---- the prompt ------------------------------------------------------------------------------------------------------------

-- What the use key does where you stand: { kind, ref, x, y, z }.
local function choice(p)
    local reach = C.Link.Reach
    local bestA, dA = nil, reach * reach
    for key, a in pairs(anchors) do
        local d = (p.x - a.x - 0.5) ^ 2 + (p.y + 1 - a.y - 0.5) ^ 2 + (p.z - a.z - 0.5) ^ 2
        if d < dA then bestA, dA = key, d end
    end
    if running and bestA and bestA ~= running then return 'end', bestA end
    local best, d = nil, C.Ride.Reach
    for id, c in pairs(cables) do
        -- (a quick look first: is it near at all?)
        local r = c.chord / 2 + 4
        if (p.x - c.x - c.dx / 2) ^ 2 + (p.z - c.z - c.dz / 2) ^ 2 < r * r then
            local _, away = Cable.Nearest(c, p.x, p.y + 2.1, p.z)
            if away < d then best, d = id, away end
        end
    end
    if best then return 'ride', best end
    if bestA and not running then
        local a = anchors[bestA]
        for _, c in pairs(cables) do
            local q = { x = a.x + 0.5, z = a.z + 0.5 }
            if abs(c.x - q.x) < 0.1 and abs(c.z - q.z) < 0.1 and abs(c.y - a.y) < 1 then return nil end
            if abs(c.x + c.dx - q.x) < 0.1 and abs(c.z + c.dz - q.z) < 0.1 and abs(c.y + c.dy - a.y) < 1 then return nil end
        end
        return 'start', bestA
    end
end

local TEXT = { start = T.PromptStart, ['end'] = T.PromptEnd, ride = T.PromptRide }

local function setPrompt(kind, ref, p)
    if prompt and (prompt.kind ~= kind or prompt.ref ~= ref) or (prompt and (p.x - prompt.x) ^ 2 + (p.z - prompt.z) ^ 2 > 9) then
        RemoveInteraction('zipline')
        prompt = nil
    end
    if kind and not prompt then
        prompt = { kind = kind, ref = ref, x = p.x, z = p.z }
        AddInteraction('zipline', { pos = { x = p.x, y = p.y + 1, z = p.z }, radius = 5, text = TEXT[kind], marker = false })
    end
end

AddEventHandler('interactionPressed', function(id)
    if id ~= 'zipline' or not prompt then return end
    if prompt.kind == 'ride' then return hangOn(prompt.ref) end
    local a = anchors[prompt.ref]
    if a then TriggerServerEvent('d8-zipline:use', a.x, a.y, a.z) end
end)

CreateThread(function()
    TriggerServerEvent('d8-zipline:hello')
    local far, n = C.Cable.ShowWithin, 0
    while true do
        local p = me()
        if p then
            if ride then setPrompt(nil, nil, p) else local kind, ref = choice(p) setPrompt(kind, ref, p) end
            n = n + 1
            if n % 5 == 1 then
                for id, c in pairs(cables) do
                    local d = math.sqrt((p.x - c.x - c.dx / 2) ^ 2 + (p.z - c.z - c.dz / 2) ^ 2) - c.flat / 2
                    if d < far then Look.ShowCable(id, c) elseif d > far + 20 then Look.HideCable(id) end
                end
            end
        end
        -- nothing to look for: now and then is enough
        Wait((next(cables) or next(anchors)) and 200 or 1000)
    end
end)

-- ---- keys ------------------------------------------------------------------------------------------------------------------

RegisterCommand('+d8zip_pull', function() held.pull = true end)
RegisterCommand('-d8zip_pull', function() held.pull = false end)
RegisterCommand('+d8zip_brake', function() held.brake = true end)
RegisterCommand('-d8zip_brake', function() held.brake = false end)
RegisterCommand('d8zip_letgo', function() if ride and ride.join < 0.5 then letGo('let go') end end)
local K = C.Keys
RegisterKeyMapping('+d8zip_pull', 'Zipline: pull yourself along', 'keyboard', K.Pull)
RegisterKeyMapping('+d8zip_brake', 'Zipline: brake, turn round', 'keyboard', K.Brake)
RegisterKeyMapping('d8zip_letgo', 'Zipline: let go', 'keyboard', K.LetGo)
if K.PadPull then RegisterKeyMapping('+d8zip_pull', 'Zipline: pull yourself along', 'pad_analogbutton', K.PadPull) end
if K.PadBrake then RegisterKeyMapping('+d8zip_brake', 'Zipline: brake, turn round', 'pad_analogbutton', K.PadBrake) end
if K.PadLetGo then RegisterKeyMapping('d8zip_letgo', 'Zipline: let go', 'pad_digitalbutton', K.PadLetGo) end

AddEventHandler('onClientResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if ride then
        ClearStatModifier('d8-zipline')
        if lookOf() then StopAnimation(PlayerPedId(), lookOf()) end
    end
end)

exports('IsRiding', function() return ride and ride.id or false end)
exports('LetGo', function() if ride then letGo('let go') return true end return false end)
-- { id, speed (m/s), metres, length } of your own ride, or nil. For a speed bar of your own.
exports('GetRide', function()
    if not ride then return nil end
    return { id = ride.id, speed = abs(ride.showV), metres = ride.show, length = (cables[ride.id] or ride.cable).len }
end)
