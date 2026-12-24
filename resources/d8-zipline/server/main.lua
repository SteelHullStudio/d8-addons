-- d8-zipline server: the anchors and the cables. Who may build what, whether the way is clear, and what is remembered.
-- The rides are in rides.lua.
local T = Config.Text

local ANCHOR, WINCH = 'd8ziplineanchor', 'd8ziplinewinch' -- (names are compared without capitals)

Zip = { cables = {}, anchors = {}, rides = {} }
local cables, anchors = Zip.cables, Zip.anchors -- [id] = cable, ['x,y,z'] = { x, y, z, winch }
local running = {}  -- [source] = { key, at }: who runs a cable from which anchor
local busy = {}     -- [source] = true while the items are taken
local nextId = 1

local floor, sqrt, abs = math.floor, math.sqrt, math.abs

function Zip.now() return GetGameTimer() end

local function whole(n) return type(n) == 'number' and n == n and abs(n) < 1e6 and n % 1 == 0 end
local function keyOf(x, y, z) return ('%d,%d,%d'):format(x, y, z) end

function Zip.tell(source, text, kind) if source and source > 0 then Notify(source, text, { type = kind or 'info', seconds = 6 }) else print('[d8-zipline] ' .. text) end end
local tell = Zip.tell

function Zip.isAdmin(source)
    if not source or source <= 0 then return true end
    return IsPlayerAdmin(source) or (IsPlayerAceAllowed and Config.AdminAce and IsPlayerAceAllowed(source, Config.AdminAce)) or false
end

local function who(source)
    local p = GetPlayer(source)
    return p and (p.steamId or p.ownerSteamId or p.name) or nil
end
Zip.who = who

-- nil: not loaded. false: no anchor.
local function anchorAt(x, y, z)
    local b = GetBlock(x, y, z)
    if not b then return nil end
    local n = tostring(b.name):lower()
    if n == ANCHOR then return 'anchor' elseif n == WINCH then return 'winch' end
    return false
end

local function fastenedAt(a) return { x = a.x + 0.5, y = a.y + Config.Cable.Height, z = a.z + 0.5 } end

-- ---- what stops a rider ------------------------------------------------------------------------------------------------

local known = {} -- [block name] = true when it stops a player
local function stops(name)
    local k = known[name]
    if k ~= nil then return k end
    local low = tostring(name):lower()
    k = true
    local info = low ~= 'air' and GetBlockTypeInfo(name) or nil
    if low == 'air' then k = false
    elseif info and info.stopsPlayers ~= nil then k = info.stopsPlayers
    else
        for _, part in ipairs(Config.Way.Pass) do if low:find(part, 1, true) then k = false break end end
    end
    known[name] = k
    return k
end

-- true, false, or nil when that part of the world is not loaded.
local function solid(x, y, z)
    x, y, z = floor(x), floor(y), floor(z)
    local b = GetBlock(x, y, z)
    if not b then return nil end
    local n = tostring(b.name):lower()
    if n == ANCHOR or n == WINCH then return false end
    return stops(b.name)
end

-- The cells a rider at s goes through, from the feet to above the trolley: calls each(x, y, z) until it returns something.
local function body(c, s, each)
    local x, feet, z, top = Cable.Feet(c, s, Config.Way.Hang)
    local a, half = math.rad(c.heading), Config.Way.Width / 2
    local rx, rz = math.cos(a) * half, -math.sin(a) * half
    for side = -1, 1 do
        local px, pz = floor(x + rx * side), floor(z + rz * side)
        for y = floor(feet + 0.15), floor(top + 0.1) do
            local r = each(px, y, pz)
            if r ~= nil then return r end
        end
    end
end

-- The floor under an end: its height and how many metres of cable it lasts. nil when there is none within reach of the feet.
local function floorUnder(c, fromB)
    local W, R = Config.Way, Config.Ride
    local top, hold = nil, 0
    for i = 0, floor(W.MaxPlatform * 2) do
        local s = R.EndGap + i * 0.5
        if s > c.len / 2 then break end
        local x, y, z = Cable.At(c, fromB and c.len - s or s)
        local found = nil
        -- from under the cable down to a step below the feet
        for cell = floor(y - 0.6), floor(y - W.Hang - 0.45), -1 do
            local is = solid(x, cell, z)
            if is == nil then return nil, nil, 'NotLoaded' end
            if is then found = cell + 1 break end
        end
        if not found or (top and abs(found - top) > 0.01) then break end
        top, hold = found, s
    end
    return top, hold
end

-- Looks along the whole way. true, or false with the text that says what is wrong.
function Zip.checkWay(c)
    local W, R = Config.Way, Config.Ride
    c.floorA, c.holdA, c.floorB, c.holdB = nil, nil, nil, nil
    for end_ = 1, 2 do
        local top, hold, bad = floorUnder(c, end_ == 2)
        if bad then return false, T[bad] end
        if top then
            local _, y = Cable.At(c, end_ == 2 and c.len - R.EndGap or R.EndGap)
            if top - (y - W.Hang) > W.MaxLift then
                return false, T.TooLow:format(end_ == 1 and T.LowStart or T.LowEnd, ('%.1f'):format(W.Hang - W.MaxLift))
            end
            if end_ == 1 then c.floorA, c.holdA = top, hold else c.floorB, c.holdB = top, hold end
        end
    end
    local n = math.ceil((c.len - 2 * R.EndGap) * 2)
    for i = 0, n do
        local s = R.EndGap + (c.len - 2 * R.EndGap) * i / n
        local r = body(c, s, function(x, y, z)
            local is = solid(x, y, z)
            if is == nil then return 'NotLoaded' elseif is then return 'InTheWay' end
        end)
        if r == 'NotLoaded' then return false, T.NotLoaded end
        if r then return false, T.InTheWay:format(floor(s + 0.5)) end
    end
    return true
end

-- Where along a cable a block would hit a rider; nil when it is beside the way.
local function hits(c, bx, by, bz)
    local s, away = Cable.Nearest(c, bx + 0.5, by + 0.5, bz + 0.5)
    if away > Config.Way.Hang + 2 then return nil end
    local R = Config.Ride
    for at = math.max(R.EndGap, s - 3), math.min(c.len - R.EndGap, s + 3), 0.25 do
        if body(c, at, function(x, y, z) if x == bx and y == by and z == bz then return true end end) then return at end
    end
end

-- ---- telling and remembering -------------------------------------------------------------------------------------------

-- What a game needs to know of a cable.
local function wire(c)
    local stopsAt = {}
    for _, s in pairs(c.stops) do stopsAt[#stopsAt + 1] = s end
    return {
        id = c.id, a = { x = c.x, y = c.y, z = c.z }, b = { x = c.x + c.dx, y = c.y + c.dy, z = c.z + c.dz }, sag = c.sag, owner = c.owner,
        floorA = c.floorA, holdA = c.holdA, floorB = c.floorB, holdB = c.holdB, stops = stopsAt, power = c.power,
    }
end

local function save(c)
    SetResourceKvp('c:' .. c.id, {
        a = c.from, b = c.to, sag = c.sag, owner = c.owner, ownerName = c.ownerName, paid = c.paid,
        floorA = c.floorA, holdA = c.holdA, floorB = c.floorB, holdB = c.holdB, stops = c.stops,
    })
end

local function put(id, d)
    local c = Cable.New(fastenedAt(d.a), fastenedAt(d.b), d.sag)
    if not c then return nil end
    c.id, c.from, c.to, c.owner, c.ownerName, c.paid = id, d.a, d.b, d.owner, d.ownerName, d.paid
    c.floorA, c.holdA, c.floorB, c.holdB = d.floorA, d.holdA, d.floorB, d.holdB
    c.stops = {}
    for k, v in pairs(d.stops or {}) do if type(v) == 'number' then c.stops[tostring(k)] = v end end
    cables[id] = c
    return c
end

local function rememberAnchor(x, y, z, kind)
    local key = keyOf(x, y, z)
    local a = anchors[key]
    local winch = kind == 'winch'
    if a and a.winch == winch then return key end
    anchors[key] = { x = x, y = y, z = z, winch = winch }
    SetResourceKvp('a:' .. key, { x = x, y = y, z = z, winch = winch })
    TriggerClientEvent('d8-zipline:anchor', -1, key, anchors[key])
    return key
end

function Zip.cablesAt(key)
    local list = {}
    for id, c in pairs(cables) do if keyOf(c.from.x, c.from.y, c.from.z) == key or keyOf(c.to.x, c.to.y, c.to.z) == key then list[#list + 1] = id end end
    table.sort(list)
    return list
end

-- Takes a cable down. Whoever hangs on it falls. why: a word for the event ('broken', 'removed', 'script').
function Zip.remove(id, why)
    local c = cables[id]
    if not c then return false end
    cables[id] = nil
    Zip.endRidesOn(id, 'Broken')
    DeleteResourceKvp('c:' .. id)
    TriggerClientEvent('d8-zipline:gone', -1, id)
    TriggerEvent('d8-zipline:removed', id, why or 'script')
    return true
end

local function forgetAnchor(key)
    if not anchors[key] then return end
    anchors[key] = nil
    DeleteResourceKvp('a:' .. key)
    for _, id in ipairs(Zip.cablesAt(key)) do Zip.remove(id, 'broken') end
    for source, r in pairs(running) do if r.key == key then running[source] = nil TriggerClientEvent('d8-zipline:running', source, nil) end end
    TriggerClientEvent('d8-zipline:anchor', -1, key, nil)
end

-- ---- building ----------------------------------------------------------------------------------------------------------

local function near(source, a)
    local p = GetPlayer(source)
    if not p or not p.position then return false end
    local q = p.position
    return sqrt((q.x - a.x - 0.5) ^ 2 + (q.y + 1 - a.y - 0.5) ^ 2 + (q.z - a.z - 0.5) ^ 2) <= Config.Link.Reach + 1.5
end

local function mayBuild(source, a)
    if not Config.Link.BuildRights or Zip.isAdmin(source) then return true end
    return CanPlayerBuildAt(source, a.x, a.y, a.z) == true
end
Zip.mayBuild = mayBuild

-- Works out the cable between two anchors. The cable, or nil and what is wrong.
local function plan(a, b)
    local L = Config.Link
    local pa, pb = fastenedAt(a), fastenedAt(b)
    local flat = sqrt((pb.x - pa.x) ^ 2 + (pb.z - pa.z) ^ 2)
    local chord = sqrt(flat * flat + (pb.y - pa.y) ^ 2)
    if chord > math.min(120, L.MaxLength) then return nil, T.TooLong:format(math.ceil(chord), math.min(120, L.MaxLength)) end
    if chord < L.MinLength or flat < 2 then return nil, T.TooShort end
    local slope = math.deg(math.atan(abs(pb.y - pa.y) / flat))
    if slope > L.MaxSlope then return nil, T.TooSteep:format(math.ceil(slope), L.MaxSlope) end
    local c = Cable.New(pa, pb, Cable.Sag(chord, Config.Cable.Sag))
    if not c then return nil, T.TooShort end
    local ok, why = Zip.checkWay(c)
    if not ok then return nil, why end
    return c
end

local function pairLinked(ka, kb)
    for _, id in ipairs(Zip.cablesAt(ka)) do
        local c = cables[id]
        local other = keyOf(c.from.x, c.from.y, c.from.z)
        if other == ka then other = keyOf(c.to.x, c.to.y, c.to.z) end
        if other == kb then return true end
    end
    return false
end

local function add(a, b, c, owner, ownerName, paid)
    while cables[nextId] do nextId = nextId + 1 end
    local id = nextId
    nextId = nextId + 1
    local made = put(id, {
        a = { x = a.x, y = a.y, z = a.z }, b = { x = b.x, y = b.y, z = b.z }, sag = c.sag, owner = owner, ownerName = ownerName, paid = paid,
        floorA = c.floorA, holdA = c.holdA, floorB = c.floorB, holdB = c.holdB,
    })
    save(made)
    Zip.power(made)
    TriggerClientEvent('d8-zipline:cable', -1, wire(made))
    TriggerEvent('d8-zipline:linked', id, owner)
    return id
end

local function price(len)
    local list = {}
    for _, it in ipairs(Config.Link.Items or {}) do
        local n = math.ceil(len * (tonumber(it[2]) or 0) - 1e-6)
        if it[1] and n > 0 then list[#list + 1] = { it[1], n } end
    end
    return list
end

local function takeAll(source, list, i, done)
    local it = list[i]
    if not it then return done(true) end
    TakeItem(source, it[1], it[2], function(ok)
        if ok then return takeAll(source, list, i + 1, done) end
        for k = 1, i - 1 do GiveItem(source, list[k][1], list[k][2]) end -- what was taken before it goes back
        done(false)
    end)
end

local function linkProblem(source, ka, kb)
    local L = Config.Link
    if ka == kb then return T.Same end
    if not anchors[ka] or not anchors[kb] then return T.NoAnchor end
    if pairLinked(ka, kb) then return T.AlreadyLinked end
    if #Zip.cablesAt(ka) >= L.PerAnchor or #Zip.cablesAt(kb) >= L.PerAnchor then return T.Full end
    if not (mayBuild(source, anchors[ka]) and mayBuild(source, anchors[kb])) then return T.MayNotBuild end
    if L.PerPlayer > 0 and not Zip.isAdmin(source) then
        local me, n = who(source), 0
        for _, c in pairs(cables) do if c.owner == me then n = n + 1 end end
        if n >= L.PerPlayer then return T.TooMany:format(L.PerPlayer) end
    end
end

local function stopRunning(source)
    running[source] = nil
    TriggerClientEvent('d8-zipline:running', source, nil)
end

-- The use key at an anchor: the first takes the end of a cable along, the second fastens it.
local function use(source, x, y, z)
    if busy[source] or not (whole(x) and whole(y) and whole(z)) then return end
    local kind = anchorAt(x, y, z)
    if not kind then
        if kind == false then forgetAnchor(keyOf(x, y, z)) end
        return tell(source, T.NoAnchor, 'error')
    end
    if not near(source, { x = x, y = y, z = z }) then return tell(source, T.TooFar, 'error') end
    local key = rememberAnchor(x, y, z, kind)
    local r = running[source]
    if r and not anchors[r.key] then r = nil end
    if not r then
        if not mayBuild(source, anchors[key]) then return tell(source, T.MayNotBuild, 'error') end
        if #Zip.cablesAt(key) >= Config.Link.PerAnchor then return tell(source, T.Full, 'error') end
        running[source] = { key = key, at = Zip.now() }
        TriggerClientEvent('d8-zipline:running', source, key)
        return tell(source, T.Started)
    end
    local bad = linkProblem(source, r.key, key)
    if bad then return tell(source, bad, 'error') end
    local a, b = anchors[r.key], anchors[key]
    if anchorAt(a.x, a.y, a.z) == nil then return tell(source, T.NotLoaded, 'error') end
    local c, why = plan(a, b)
    if not c then return tell(source, why, 'error') end
    local cost = price(c.len)
    busy[source] = true
    takeAll(source, cost, 1, function(ok)
        busy[source] = nil
        if not ok then
            local names = {}
            for _, it in ipairs(cost) do names[#names + 1] = it[2] .. ' ' .. it[1] end
            return tell(source, T.NeedItems:format(table.concat(names, ', ')), 'error')
        end
        -- somebody may have broken or used one of them in the meantime
        bad = linkProblem(source, r.key, key)
        if bad then
            for _, it in ipairs(cost) do GiveItem(source, it[1], it[2]) end
            return tell(source, bad, 'error')
        end
        local p = GetPlayer(source)
        add(a, b, c, who(source), p and p.name, cost)
        stopRunning(source)
        tell(source, T.Linked:format(floor(c.len + 0.5)), 'success')
    end)
end

RegisterNetEvent('d8-zipline:use', function(x, y, z) local source = source use(source, x, y, z) end)

-- The nearest anchor to a player; also one that was put down while this resource did not run.
local function nearestAnchor(source)
    local p = GetPlayer(source)
    if not p or not p.position then return nil end
    local best, d = nil, nil
    local q, reach = p.position, Config.Link.Reach
    local r = math.ceil(reach)
    for x = floor(q.x) - r, floor(q.x) + r do for y = floor(q.y) - r, floor(q.y) + r + 1 do for z = floor(q.z) - r, floor(q.z) + r do
        local away = (q.x - x - 0.5) ^ 2 + (q.y + 1 - y - 0.5) ^ 2 + (q.z - z - 0.5) ^ 2
        if away <= reach * reach and (not d or away < d) and anchorAt(x, y, z) then best, d = { x = x, y = y, z = z }, away end
    end end end
    return best
end

local function takeDown(source, a)
    local mine, me, admin = nil, who(source), Zip.isAdmin(source)
    for _, id in ipairs(a and Zip.cablesAt(keyOf(a.x, a.y, a.z)) or {}) do
        if admin or cables[id].owner == me then mine = id end -- the newest first
    end
    if not mine then return tell(source, T.NoCable, 'error') end
    local paid = cables[mine].paid
    Zip.remove(mine, 'removed')
    for _, it in ipairs(paid or {}) do
        local n = floor(it[2] * math.max(0, math.min(1, Config.Link.GiveBack or 0)))
        if n > 0 then GiveItem(source, it[1], n) end
    end
    tell(source, T.Removed, 'success')
end

RegisterCommand('zipline', function(source, args)
    local what = tostring(args[1] or ''):lower()
    if what == 'list' then
        if not Zip.isAdmin(source) then return tell(source, T.Usage) end
        local n = 0
        for id, c in pairs(cables) do
            n = n + 1
            print(('[d8-zipline] %d: %d m from %d,%d,%d to %d,%d,%d by %s'):format(id, floor(c.len + 0.5), c.from.x, c.from.y, c.from.z, c.to.x, c.to.y, c.to.z, tostring(c.ownerName or c.owner or '-')))
        end
        return tell(source, n .. ' ziplines (see the server console)')
    end
    if not source or source <= 0 then return print(T.Usage) end
    if what == 'stop' then
        if running[source] then stopRunning(source) tell(source, T.Stopped) end
    elseif what == 'start' or what == 'remove' then
        local a = nearestAnchor(source)
        if not a then return tell(source, T.NoAnchor, 'error') end
        if what == 'start' then use(source, a.x, a.y, a.z) else takeDown(source, a) end
    else
        tell(source, T.Usage)
    end
end, { help = 'Build and remove ziplines', params = { { name = 'what', help = 'start, stop, remove or list' } } })

-- ---- what happens in the world -------------------------------------------------------------------------------------------

AddEventHandler('blockPlaced', function(source, b)
    if type(b) ~= 'table' then return end
    local name, key = tostring(b.name):lower(), keyOf(b.x, b.y, b.z)
    if name == ANCHOR or name == WINCH then return rememberAnchor(b.x, b.y, b.z, name == WINCH and 'winch' or 'anchor') end
    if anchors[key] then forgetAnchor(key) end
    if next(cables) == nil then return end
    local is = stops(b.name)
    for _, c in pairs(cables) do
        local was, at = c.stops[key], is and hits(c, b.x, b.y, b.z) or nil
        if was ~= at then
            c.stops[key] = at
            save(c)
            TriggerClientEvent('d8-zipline:cable', -1, wire(c))
        end
    end
end)

AddEventHandler('blockDestroyed', function(source, b)
    if type(b) ~= 'table' then return end
    local key = keyOf(b.x, b.y, b.z)
    if anchors[key] then forgetAnchor(key) end
    for _, c in pairs(cables) do
        if c.stops[key] then
            c.stops[key] = nil
            save(c)
            TriggerClientEvent('d8-zipline:cable', -1, wire(c))
        end
    end
end)

-- Which way the winch of a cable pulls now: -1 to A, 1 to B, nil when there is none or it has no power.
function Zip.power(c)
    local now = nil
    if Config.Winch.Enabled then
        for way, a in pairs({ [-1] = c.from, [1] = c.to }) do
            local k = anchors[keyOf(a.x, a.y, a.z)]
            if k and k.winch then
                local b = GetBlock(a.x, a.y, a.z)
                -- (a part of the world that is not loaded keeps what it was)
                local on = not Config.Winch.NeedsPower or (b and b.powered == true) or (not b and c.power == way)
                -- with two winches the higher one pulls
                if on and (not now or (way == 1) == (c.dy > 0)) then now = way end
            end
        end
    end
    if c.power == now then return false end
    if c.power then c.lostPower, c.lostAt = c.power, Zip.now() end -- (a rider hears of it a moment later)
    c.power = now
    return true
end

CreateThread(function()
    while true do
        Wait(2000)
        for _, c in pairs(cables) do
            if Zip.power(c) then TriggerClientEvent('d8-zipline:power', -1, c.id, c.power) end
        end
        local t = Zip.now()
        for source, r in pairs(running) do
            if t - r.at > Config.Link.GiveUpSeconds * 1000 then stopRunning(source) tell(source, T.Stopped) end
        end
    end
end)

RegisterNetEvent('d8-zipline:hello', function()
    local source = source
    local list = {}
    for _, c in pairs(cables) do list[#list + 1] = wire(c) end
    TriggerClientEvent('d8-zipline:all', source, list, anchors, running[source] and running[source].key or nil)
    Zip.showAll(source)
end)

AddEventHandler('playerDropped', function(player)
    local source = type(player) == 'table' and player.source or player
    running[source], busy[source] = nil, nil
end)

-- ---- the start: what was there --------------------------------------------------------------------------------------------

for _, k in ipairs(GetResourceKvpKeys('a:') or {}) do
    local a = GetResourceKvp(k)
    if k:sub(1, 2) == 'a:' and type(a) == 'table' and whole(a.x) and whole(a.y) and whole(a.z) then anchors[keyOf(a.x, a.y, a.z)] = { x = a.x, y = a.y, z = a.z, winch = a.winch == true } end
end
for _, k in ipairs(GetResourceKvpKeys('c:') or {}) do
    local d, id = GetResourceKvp(k), tonumber(k:match('^c:(%d+)$'))
    if id and type(d) == 'table' and type(d.a) == 'table' and type(d.b) == 'table' then
        put(id, d)
        nextId = math.max(nextId, id + 1)
    end
end

-- An anchor that went while the resource did not run (or that belongs to another world) is found out once its chunk is loaded.
CreateThread(function()
    while true do
        local lost = {}
        for key, a in pairs(anchors) do if anchorAt(a.x, a.y, a.z) == false then lost[#lost + 1] = key end end
        for _, key in ipairs(lost) do forgetAnchor(key) end
        Wait(60000)
    end
end)

-- ---- for other scripts ----------------------------------------------------------------------------------------------------

-- Every zipline: { id, a, b, length, owner, ownerName, power, riders }.
exports('GetZiplines', function()
    local list = {}
    for id, c in pairs(cables) do
        list[#list + 1] = { id = id, a = c.from, b = c.to, length = c.len, owner = c.owner, ownerName = c.ownerName, power = c.power, riders = Zip.ridersOn(id) }
    end
    table.sort(list, function(p, q) return p.id < q.id end)
    return list
end)

-- Connects two anchor blocks that are there, without cost and without a builder. The id, or nil and why not.
exports('LinkAnchors', function(a, b, owner)
    if type(a) ~= 'table' or type(b) ~= 'table' or not (whole(a.x) and whole(a.y) and whole(a.z) and whole(b.x) and whole(b.y) and whole(b.z)) then return nil, 'a and b must be { x, y, z } of two blocks' end
    local ka, kb = keyOf(a.x, a.y, a.z), keyOf(b.x, b.y, b.z)
    local kindA, kindB = anchorAt(a.x, a.y, a.z), anchorAt(b.x, b.y, b.z)
    if not kindA or not kindB then return nil, T.NoAnchor end
    if ka == kb then return nil, T.Same end
    if pairLinked(ka, kb) then return nil, T.AlreadyLinked end
    rememberAnchor(a.x, a.y, a.z, kindA) rememberAnchor(b.x, b.y, b.z, kindB)
    local c, why = plan(a, b)
    if not c then return nil, why end
    return add(a, b, c, owner, nil, nil)
end)

exports('RemoveZipline', function(id) return Zip.remove(tonumber(id), 'script') end)
