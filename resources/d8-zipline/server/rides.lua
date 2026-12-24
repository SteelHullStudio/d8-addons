-- d8-zipline server: the rides. The rider's own game moves the rider; here it is checked, and passed on to who is near.
local T = Config.Text
local rides = Zip.rides -- [source] = { source, ent, id, s, v, mode, mass, at, room, strikes, t }
local last = {}         -- [source] = when they last asked to hang on
local places, placesAt = {}, -1e9 -- where the players are, looked up once a second while somebody rides

local function number(x) return type(x) == 'number' and x == x and x > -1e6 and x < 1e6 end

local function here()
    local t = Zip.now()
    if t - placesAt > 1000 then
        placesAt, places = t, {}
        for _, source in ipairs(GetPlayers()) do
            local p = GetPlayer(source)
            if p and p.position then places[source] = p.position end
        end
    end
    return places
end

local function wire(r) return { source = r.source, ent = r.ent, id = r.id, s = r.s, v = r.v, mode = r.mode, mass = r.mass, t = r.t } end

local function show(r)
    local c = Zip.cables[r.id]
    local x, _, z = Cable.At(c, r.s)
    local far, w = Config.Net.ShowWithin ^ 2, wire(r)
    for source, p in pairs(here()) do
        if source ~= r.source and (p.x - x) ^ 2 + (p.z - z) ^ 2 <= far then TriggerClientEvent('d8-zipline:rider', source, w) end
    end
end

function Zip.showAll(source)
    for _, r in pairs(rides) do if r.source ~= source then TriggerClientEvent('d8-zipline:rider', source, wire(r)) end end
end

function Zip.ridersOn(id)
    local list = {}
    for source, r in pairs(rides) do if r.id == id then list[#list + 1] = source end end
    return list
end

-- Ends a ride. text: which of Config.Text the rider reads (nil: nothing). known: the rider's own game ended it already.
local function stop(source, reason, text, known)
    local r = rides[source]
    if not r then return false end
    rides[source] = nil
    if not known then TriggerClientEvent('d8-zipline:off', source, text and T[text] or nil) end
    TriggerClientEvent('d8-zipline:riderOff', -1, source)
    TriggerEvent('d8-zipline:ended', source, r.id, reason)
    return true
end
Zip.stop = stop

function Zip.endRidesOn(id, text) for _, source in ipairs(Zip.ridersOn(id)) do stop(source, 'broken', text) end end

local function mayRide(source, c)
    if Zip.isAdmin(source) then return true end
    if Config.Ride.BuilderOnly and c.owner ~= Zip.who(source) then return false end
    return not Config.Ride.BuildRights or Zip.mayBuild(source, c.from) or Zip.mayBuild(source, c.to)
end

local function away(p, c, s)
    local x, feet, z = Cable.Feet(c, s, Config.Way.Hang)
    return math.sqrt((p.x - x) ^ 2 + (p.y - feet) ^ 2 + (p.z - z) ^ 2)
end

RegisterNetEvent('d8-zipline:grab', function(id, s, slots, t)
    local source = source
    local function no(text) TriggerClientEvent('d8-zipline:no', source, id, text and T[text] or nil) end
    local now = Zip.now()
    if last[source] and now - last[source] < 300 then return no() end
    last[source] = now
    local c = number(id) and Zip.cables[id] or nil
    if not c or not number(s) or s < 0 or s > c.len or not number(t or 0) then return no('Refused') end
    if rides[source] then return no() end
    local p = GetPlayer(source)
    if not p or not p.position or (p.entityId or -1) < 0 then return no('Refused') end
    if (IsPlayerDowned and IsPlayerDowned(source)) or GetPlayerVehicle(source) then return no('Refused') end
    if not mayRide(source, c) then return no('NotYours') end
    -- where the server sees them is a little behind; a jump to the cable is fine
    if away(p.position, c, s) > Config.Ride.Reach + 4 then return no('Refused') end
    for _, o in pairs(rides) do if o.id == id and math.abs(o.s - s) < Config.Ride.RiderGap * 0.8 then return no('Taken') end end
    local r = { source = source, ent = p.entityId, id = id, s = s, v = 0, mode = 0, mass = Ride.Mass(slots, Config), at = now, seen = now, room = 0, strikes = 0, t = t or 0 }
    rides[source] = r
    TriggerEvent('d8-zipline:started', source, id)
    show(r)
end)

RegisterNetEvent('d8-zipline:move', function(s, v, mode, t)
    local source = source
    local r = rides[source]
    if not r then return end
    local c, now = Zip.cables[r.id], Zip.now()
    if not c or not number(t) then return stop(source, 'refused', 'Refused') end
    local winch = c.power
    if not winch and c.lostAt and now - c.lostAt < 3000 then winch = c.lostPower end
    if (mode == Ride.PULL_A or mode == Ride.PULL_B) and not Config.Hand.Enabled then return stop(source, 'refused', 'Refused') end
    local ok, why = Ride.Accept(c, r, s, v, mode, math.max(0, now - r.at) / 1000, Config, winch)
    if not ok then
        print(('[d8-zipline] the ride of player %s was ended: %s'):format(source, why))
        return stop(source, 'refused', 'Refused')
    end
    r.at, r.seen, r.t = now, now, t
    -- they must really hang there: the server knows where every player is, a moment late
    local p = GetPlayer(source)
    if p and p.position and away(p.position, c, s) > Config.Check.Place + math.abs(v) * 0.8 then
        r.strikes = r.strikes + 1
        if r.strikes >= Config.Check.Strikes then return stop(source, 'refused', 'Refused') end
    else
        r.strikes = 0
    end
    show(r)
end)

RegisterNetEvent('d8-zipline:let', function(s, v, how)
    local source = source
    if rides[source] then stop(source, how == 'end' and 'end' or 'let go', nil, true) end
end)

AddEventHandler('playerDied', function(player) stop(player.source, 'died') end)
AddEventHandler('playerDowned', function(player) stop(type(player) == 'table' and player.source or player, 'died') end)
AddEventHandler('playerDropped', function(player)
    local source = type(player) == 'table' and player.source or player
    last[source], places[source] = nil, nil
    stop(source, 'left', nil, true)
end)

if Config.Ride.LetGoWhenHit then
    AddEventHandler('playerDamaged', function(player, info)
        if type(player) ~= 'table' or not rides[player.source] or type(info) ~= 'table' then return end
        -- hunger, cold and an old wound do not open a hand
        if info.attacker and (tonumber(info.amount) or 0) >= Config.Ride.LetGoWhenHit then stop(player.source, 'hit', 'Hit') end
    end)
end

-- Whoever is not heard of any more is not riding.
CreateThread(function()
    while true do
        Wait(1000)
        local now = Zip.now()
        for _, source in ipairs(GetPlayers()) do
            local r = rides[source]
            if r and now - r.seen > Config.Net.Silence * 1000 then stop(source, 'silent') end
        end
    end
end)

exports('IsRiding', function(source) return rides[source] ~= nil and rides[source].id or false end)
exports('LetGo', function(source) return stop(source, 'script') end)
