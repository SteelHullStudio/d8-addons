-- d8-farming server: grow trays under a roof. A seed of the game planted on a farm plot inside grows here, from
-- in-game time: water, food, light, warmth, health, sickness and quality. A tank (a dew collector) with power pumps
-- its water into the trays around it. Plants wake from a due-time queue and looking at one computes it at once;
-- nothing loops over all trays. They are kept in KVP, one entry per region.

local F, G = D8Farming, D8FarmingGrow
local RES = GetCurrentResourceName()

local plants = {}         -- plant key (the block the plant stands in, the tray is under it) -> plant
local regionKeys = {}     -- KVP region -> { [key] = true }
local dirty = {}          -- KVP region -> true: something a player did or saw changed (saved within SaveSeconds)
local stale = {}          -- KVP region -> true: only computed further (saved every StaleSaveSeconds, and on stop)
local lastStaleSave = 0
local expect = {}         -- key -> the block SetBlock just put there (our own change, not the game's)
local tanks = {}          -- tank key -> { x, y, z, grid = its pump is a node, link = feed key, feed = kind, feedDistance }
local queue = nil
local count = 0
local available = false
local warned = {}
local weather = {}        -- biome -> { at = GetGameTimer(), temp }
local LOOK = { 0, 1, -1, -2 }

local GROW_DEFAULTS = {
    StepMinutes = 30, CheckMinutes = 360, MinDueMinutes = 10, BucketMinutes = 10, WaterGood = 0.3, FoodGood = 0.4,
    FoodMin = 0.35, TempSpan = 12, SickSpeed = 0.5, HealPerDay = 0.5, DryDamagePerDay = 0.8, TempDamagePerDay = 0.6,
    SickDamagePerDay = 0.35, SickChancePerHour = 0.04, HeatThirst = 0.25, PumpBelow = 0.6,
}

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end
local function warnOnce(id, msg)
    if not warned[id] then
        warned[id] = true
        print('[d8-farming] ' .. msg)
    end
end
local function cfg(k, d) return F.Cfg(k, d) end
local function sub(s, k, d) return F.Sub(s, k, d) end
local function txt(k) return cfg('Text', {})[k] end
local function say(k, ...)
    local s = txt(k)
    if type(s) ~= 'string' then s = k end
    if select('#', ...) > 0 then return s:format(...) end
    return s
end
local function trigger(name, ...)
    local f = native('TriggerEvent')
    if f then pcall(f, name, ...) end
end
local function notify(src, text, kind)
    local n = native('Notify')
    if n and src then pcall(n, src, text, { type = kind or 'info' }) end
end

local function rules()
    local g = cfg('Grow')
    if type(g) ~= 'table' then return GROW_DEFAULTS end
    if getmetatable(g) == nil then setmetatable(g, { __index = GROW_DEFAULTS }) end
    return g
end
local function cap() return tonumber(cfg('TrayWater', 4)) or 4 end
local function cropOf(p) return cfg('Crops', {})[p.crop] end
local function dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
local function round(v, n)
    local m = 10 ^ (n or 3)
    return math.floor((tonumber(v) or 0) * m + 0.5) / m
end

local function now()
    local ok, day, hour, minute = pcall(GetWorldTime)
    if not ok or not day then return 0 end
    return ((tonumber(day) or 1) - 1) * 1440 + (tonumber(hour) or 0) * 60 + (tonumber(minute) or 0)
end

-- =============================================================================
-- Storage: one KVP entry per region, written only when something in it changed
-- =============================================================================
local function regionOf(p) return F.Region(p.x, p.z) end

local function add(key, p)
    if not plants[key] then count = count + 1 end
    plants[key] = p
    local rk = regionOf(p)
    local set = regionKeys[rk]
    if not set then
        set = {}
        regionKeys[rk] = set
    end
    set[key] = true
    dirty[rk] = true
end

local function drop(key)
    local p = plants[key]
    if not p then return end
    plants[key] = nil
    count = count - 1
    queue:remove(key)
    local rk = regionOf(p)
    local set = regionKeys[rk]
    if set then
        set[key] = nil
        if next(set) == nil then regionKeys[rk] = nil end
    end
    dirty[rk] = true
end

local function encode(key, p)
    return { p.x, p.y, p.z, p.crop, round(p.t, 1), round(p.g, 4), round(p.w, 3), round(p.n, 3), round(p.h, 3), p.sick and 1 or 0,
        round(p.q, 4), round(p.qw, 4), p.dead and 1 or 0, p.shown or '', p.owner or '', round(p.planted, 1), p.cause or '',
        round(queue:dueOf(key) or 0, 1) }
end

local function decode(t)
    if type(t) ~= 'table' or type(t[4]) ~= 'string' or not cfg('Crops', {})[t[4]] then return nil end
    local function num(i, d) return tonumber(t[i]) or d end
    local function str(i) return (type(t[i]) == 'string' and t[i] ~= '') and t[i] or nil end
    return { x = num(1, 0), y = num(2, 0), z = num(3, 0), crop = t[4], t = num(5, 0), g = num(6, 0), w = num(7, 0), n = num(8, 0),
        h = num(9, 1), sick = t[10] == 1 or nil, q = num(11, 0), qw = num(12, 0), dead = t[13] == 1 or nil, shown = str(14),
        owner = str(15), planted = num(16, 0), cause = str(17) }, num(18, 0)
end

local function saveRegion(rk)
    local list = {}
    for key in pairs(regionKeys[rk] or {}) do
        local p = plants[key]
        if p then list[#list + 1] = encode(key, p) end
    end
    if #list > 0 then SetResourceKvp(rk, list) else DeleteResourceKvp(rk) end
end

-- The regions where something changed; with all, also the ones only computed further
local function saveDirty(all)
    for rk in pairs(dirty) do
        saveRegion(rk)
        dirty[rk], stale[rk] = nil, nil
    end
    if all then
        for rk in pairs(stale) do
            saveRegion(rk)
            stale[rk] = nil
        end
    end
end

-- =============================================================================
-- Around a tray: lamps, warmth, the pump
-- =============================================================================
-- The best lit lamp within Side blocks around and Above blocks over the plant, and the heat of all lit ones. Where
-- the lamps are is looked up once (Light.RescanMinutes, or when a block near it changes); after that only those
-- few blocks are read, for whether they have power.
local function lampsAt(p, pos, t)
    local lamps = cfg('Lamps', {})
    if not p.lamps or t - (p.lampScan or 0) > sub('Light', 'RescanMinutes', 360) or t < (p.lampScan or 0) then
        local side, above, found = sub('Light', 'Side', 1), sub('Light', 'Above', 3), {}
        for dy = 0, above do
            for dx = -side, side do
                for dz = -side, side do
                    local b = GetBlock(pos.x + dx, pos.y + dy, pos.z + dz)
                    if b and lamps[b.name] then found[#found + 1] = { dx, dy, dz } end
                end
            end
        end
        p.lamps, p.lampScan = found, t
    end
    local light, heat, best = 0, 0, nil
    for _, o in ipairs(p.lamps) do
        local b = GetBlock(pos.x + o[1], pos.y + o[2], pos.z + o[3])
        local lamp = b and lamps[b.name] or nil
        if not lamp then
            p.lamps = nil   -- a lamp was taken away: look again next time
        elseif b.powered or lamp.noPower then
            heat = heat + (lamp.heat or 0)
            if (lamp.light or 0) > light then light, best = lamp.light or 0, { label = lamp.label or b.name, up = o[2] } end
        end
    end
    return light, heat, best
end

-- A block changed near plants (a lamp placed or broken): they look for their lamps again
local function lampsChanged(x, y, z)
    local set = regionKeys[F.Region(x, z)]
    if not set then return end
    local side, above = sub('Light', 'Side', 1) + 0.5, sub('Light', 'Above', 3) + 0.5
    for key in pairs(set) do
        local p = plants[key]
        if p and math.abs(p.x - x) <= side and math.abs(p.z - z) <= side and y >= p.y - 0.5 and y - p.y <= above then p.lamps = nil end
    end
end

-- The biome's temperature (read at most once a minute a biome), moved toward IndoorTemp, plus the lamps' heat
local function tempAt(pos, lampHeat)
    local t = 20
    local biomeAt, weatherOf = native('GetBiomeAt'), native('GetBiomeWeather')
    if biomeAt and weatherOf then
        local okB, biome = pcall(biomeAt, pos.x, pos.z)
        local w = okB and biome and weather[biome] or nil
        local clock = GetGameTimer()
        if okB and biome and (not w or clock - w.at > 60000) then
            local ok, wt = pcall(weatherOf, biome)
            w = { at = clock, temp = ok and type(wt) == 'table' and tonumber(wt.temp) or nil }
            weather[biome] = w
        end
        if w and w.temp then
            t = w.temp
            if sub('Warmth', 'Fahrenheit', true) ~= false then t = (t - 32) * 5 / 9 end
        end
    end
    t = t + (sub('Warmth', 'IndoorTemp', 18) - t) * sub('Warmth', 'IndoorBlend', 0.6)
    return t + math.min(sub('Warmth', 'MaxLampHeat', 8), lampHeat or 0)
end

local function isTank(name)
    for _, n in ipairs(sub('Pump', 'Tanks', {})) do
        if n == name then return true end
    end
    return false
end

-- The pump is a node on the Day8 power grid, linked to the nearest feed (a relay, generator, battery, solar bank)
local function linkTank(key, t)
    local addNode, link, near = native('AddPowerNode'), native('LinkPower'), native('GetPowerNodesNear')
    local pos = { x = t.x, y = t.y, z = t.z }
    t.grid = addNode ~= nil and addNode(pos, { kind = 'consumer', watts = sub('Pump', 'Watts', 30) }) == true
    t.link, t.feed, t.feedDistance = nil, nil, nil
    if not t.grid or not link or not near then return end
    local feeds = {}
    for _, k in ipairs(sub('Pump', 'Feeds', {})) do feeds[k] = true end
    for _, n in ipairs(near(pos, sub('Pump', 'LinkReach', 12)) or {}) do
        if feeds[n.kind] and n.resource ~= RES and not (n.x == t.x and n.y == t.y and n.z == t.z) then
            local from = { x = n.x, y = n.y, z = n.z }
            if link('d8-farming:pump:' .. key, from, pos) then
                t.link, t.feed, t.feedDistance = F.Key(n.x, n.y, n.z), n.kind, math.floor((n.distance or dist(from, pos)) + 0.5)
                return
            end
        end
    end
end

local function saveTanks()
    local list = {}
    for key in pairs(tanks) do list[#list + 1] = key end
    if #list > 0 then SetResourceKvp('tanks', list) else DeleteResourceKvp('tanks') end
end

local function addTank(x, y, z)
    local key = F.Key(x, y, z)
    if tanks[key] then return tanks[key] end
    local t = { x = math.floor(x), y = math.floor(y), z = math.floor(z) }
    tanks[key] = t
    linkTank(key, t)
    saveTanks()
    trigger('d8-farming:tank', key, true)
    return t
end

local function removeTank(key)
    if not tanks[key] then return end
    tanks[key] = nil
    local unlink, rm = native('UnlinkPower'), native('RemovePowerNode')
    if unlink then pcall(unlink, 'd8-farming:pump:' .. key) end
    if rm then pcall(rm, F.Pos(key)) end
    saveTanks()
    trigger('d8-farming:tank', key, false)
end

-- Tanks a player already had around a place (placed before this resource ran), found once when a seed is planted
local function discoverTanks(pos)
    local near = native('GetNearbyContainers')
    if not near then return end
    local ok, list = pcall(near, pos.x, pos.y, pos.z, sub('Pump', 'Reach', 6), { collectors = true })
    if not ok or type(list) ~= 'table' then return end
    for _, c in ipairs(list) do
        if isTank(c.name) then addTank(c.x, c.y, c.z) end
    end
end

local function pumpPowered(t)
    if not sub('Pump', 'NeedsPower', true) or not t.grid then return true end
    local get = native('GetPowerNode')
    local node = get and get({ x = t.x, y = t.y, z = t.z }) or nil
    return node ~= nil and node.powered == true
end

-- Water left in a tank, in units (for the page); nil when the tank is not in the answer: a core older than 0.7.243
-- does not list collectors (or its chunk is not loaded)
local function tankWater(t)
    local near = native('GetNearbyContainers')
    if not near then return nil end
    local ok, list = pcall(near, t.x, t.y, t.z, 1, { collectors = true })
    if not ok or type(list) ~= 'table' then return nil end
    local units = {}
    for _, w in ipairs(cfg('Water', {})) do units[w.item] = w.units or 1 end
    for _, c in ipairs(list) do
        if c.x == t.x and c.y == t.y and c.z == t.z then
            local total = 0
            for _, it in ipairs(c.items or {}) do total = total + (units[it.name] or 0) * (it.count or 0) end
            return total
        end
    end
    return nil
end

-- The nearest tank around a plant, and (when its pump has power) a function that takes water from it
local function pumpFor(pos)
    local reach, best, bestD = sub('Pump', 'Reach', 6), nil, nil
    for _, t in pairs(tanks) do
        local d = dist(t, pos)
        if d <= reach and (not bestD or d < bestD) then best, bestD = t, d end
    end
    if not best then return nil, nil end
    local info = { tank = best, distance = math.floor(bestD + 0.5), powered = pumpPowered(best) }
    if not info.powered then return nil, info end
    return function(want)
        local given = 0
        for _, w in ipairs(cfg('Water', {})) do
            local units = w.units or 1
            local n = math.floor((want - given) / units + 0.5)
            if n > 0 then
                local took = tonumber(TakeContainerItem(best.x, best.y, best.z, w.item, n)) or 0
                if took > 0 then
                    given = given + took * units
                    if w.back and sub('Pump', 'EmptiesBack', false) then pcall(AddContainerItem, best.x, best.y, best.z, w.back, took) end
                end
            end
            if given >= want then break end
        end
        return given
    end, info
end

local function envFor(key, p, t)
    local pos = F.Pos(key)
    local light, heat, lamp = lampsAt(p, pos, t)
    local sky = 0
    local exposure = native('GetSkyExposure')
    if exposure then
        local ok, e = pcall(exposure, pos.x, pos.y + 1, pos.z)
        if ok and tonumber(e) then sky = tonumber(e) * sub('Light', 'SkyLight', 0.6) * sub('Light', 'DayHours', 14) / 24 end
    end
    local refill, pump = pumpFor(pos)
    return { light = math.min(1, math.max(light, sky)), lampLight = light, sky = sky, temp = tempAt(pos, heat), lamp = lamp, refill = refill, pump = pump }
end

-- =============================================================================
-- Growing
-- =============================================================================
local function wantedBlock(p, c)
    if p.dead then return c.dead end
    return c.stages[G.Stage(p, c)]
end

-- The block for its stage (or the dead plant). When its chunk is not loaded it is put there at a later look.
local function show(key, p, c)
    local want = wantedBlock(p, c)
    if not want or p.shown == want then return end
    local pos = F.Pos(key)
    expect[key] = want
    if SetBlock(pos.x, pos.y, pos.z, want) == true then p.shown = want else expect[key] = nil end
end

local function fire(key, p, e)
    local kind = e[1]
    if kind == 'watered' then trigger('d8-farming:watered', key, e[2], 'pump')
    elseif kind == 'stage' then trigger('d8-farming:stage', key, p.crop, e[2])
    elseif kind == 'sick' then trigger('d8-farming:sick', key, p.crop)
    elseif kind == 'died' then trigger('d8-farming:died', key, p.crop, e[2]) end
end

-- Computes a plant to now. Returns the plant and what is around it; only the plant (env nil) when its chunk is not
-- loaded: its lamps and tank cannot be read then, so it waits and is computed for the whole time once somebody is near.
local function compute(key, t)
    local p = plants[key]
    if not p then return nil end
    local c = cropOf(p)
    local pos = F.Pos(key)
    local b = GetBlock(pos.x, pos.y, pos.z)
    t = t or now()
    if c and b == nil then
        queue:add(key, t + rules().CheckMinutes)
        return p, nil
    end
    if not c or not F.IsCropBlock(b.name, p.crop) then
        drop(key)   -- an unknown crop, or the plant was taken away while nobody listened (the resource stopped)
        return nil
    end
    local R, env = rules(), envFor(key, p, t)
    local events, shown = G.Advance(p, t, c, env, R, cap()), p.shown
    for _, e in ipairs(events) do fire(key, p, e) end
    show(key, p, c)
    local due = G.NextDue(p, t, c, env, R, cap())
    if due then queue:add(key, due) else queue:remove(key) end
    -- a stage, sickness, death or a pump's water is saved soon; only growing further can wait
    if #events > 0 or p.shown ~= shown then dirty[regionOf(p)] = true else stale[regionOf(p)] = true end
    return p, env
end

local function steamOf(src)
    local f = native('GetPlayerSteamId')
    if f and src then
        local ok, id = pcall(f, src)
        if ok then return id end
    end
    return nil
end

local function underRoof(pos)
    if not cfg('NeedRoof', true) then return true end
    local roof = native('IsUnderRoof')
    if not roof then return true end
    local ok, r = pcall(roof, pos.x, pos.y, pos.z)
    return ok and r == true
end

local function plantAt(source, b, info)
    local below = GetBlock(b.x, b.y - 1, b.z)
    if not below or not F.IsTray(below.name) or not underRoof(b) then return nil end
    local key, t = F.Key(b.x, b.y, b.z), now()
    local p = { x = math.floor(b.x), y = math.floor(b.y), z = math.floor(b.z), crop = info.crop, t = t, planted = t, g = 0,
        w = tonumber(cfg('StartWater', 1)) or 1, n = tonumber(cfg('StartFood', 0.5)) or 0.5, h = 1, q = 0, qw = 0,
        shown = b.name, owner = steamOf(source) }
    add(key, p)
    discoverTanks(p)
    compute(key, t)
    trigger('d8-farming:planted', key, p.crop, source)
    return p
end

-- A seed a player planted under a roof that we did not take (not on a tray) would grow in the dark by the game's
-- own rules: it is taken away and goes back to the player.
local function refuseSeed(source, b)
    if not cfg('RefuseOtherIndoorSeeds', true) or type(source) ~= 'number' or source <= 0 then return end
    local roof = native('IsUnderRoof')
    local ok, inside = false, false
    if roof then ok, inside = pcall(roof, b.x, b.y, b.z) end
    if not ok or inside ~= true then return end
    if SetBlock(b.x, b.y, b.z, 'air') == true then
        if native('GiveItem') then GiveItem(source, b.name, 1) end
        notify(source, say('SeedRefused'), 'error')
    end
end

-- A ripe plant was harvested (hit by a player: the game gave its crops): good care adds the difference. A player's
-- hit reaches the server as their client's block change, so it comes with their source; source 0 is a zombie, an
-- explosion, a collapse or a script, and gets nothing.
local function harvested(source, key, p)
    local c = cropOf(p)
    if not c then return end
    local tier = G.Quality(p, cfg('Quality', {}))
    local yield = G.Yield(c, tier)
    local bonus = math.max(0, yield - (c.yield or 2))
    local who = (type(source) == 'number' and source > 0) and source or nil
    if bonus > 0 and who and cfg('HarvestBonus', true) and native('GiveItem') then
        GiveItem(who, c.harvest, bonus)
        notify(who, say('Bonus', bonus, c.label, tier and tier.name or ''), 'success')
    end
    trigger('d8-farming:harvested', key, p.crop, who, tier and tier.name or nil, yield, bonus)
end

AddEventHandler('blockPlaced', function(source, b)
    if not available or type(b) ~= 'table' or not b.name then return end
    local key = F.Key(b.x, b.y, b.z)
    if expect[key] == b.name then
        expect[key] = nil
        return
    end
    local info = F.Plant(b.name)
    local p = plants[key]
    if cfg('Lamps', {})[b.name] then lampsChanged(b.x, b.y, b.z) end
    if p then
        if info and info.crop == p.crop and not (info.stage == 1 and p.g >= 1) then
            -- the game grew (or changed) our plant by itself: what was computed decides
            local c = cropOf(p)
            local want = c and wantedBlock(p, c) or nil
            if want and want ~= b.name then
                expect[key] = want
                SetBlock(b.x, b.y, b.z, want)
            end
            return
        end
        if info and info.stage == 1 and p.g >= 1 and not p.dead then harvested(source, key, p) end   -- harvested and planted again
        drop(key)
    end
    if info and info.stage == 1 and not plantAt(source, b, info) then refuseSeed(source, b) end
    if isTank(b.name) then addTank(b.x, b.y, b.z) end
end)

AddEventHandler('blockDestroyed', function(source, b)
    if not available or type(b) ~= 'table' or not b.x then return end
    local key = F.Key(b.x, b.y, b.z)
    lampsChanged(b.x, b.y, b.z)
    local p = plants[key]
    if p then
        if not p.dead and p.g >= 1 then harvested(source, key, p) end
        drop(key)
        return
    end
    local above = F.Key(b.x, b.y + 1, b.z)
    if plants[above] then drop(above) end   -- the tray under a plant is gone
    if tanks[key] then removeTank(key) end
end)

-- =============================================================================
-- What the player sees: the prompt and the tray page
-- =============================================================================
local function itemList(list)
    local names = {}
    for _, it in ipairs(list or {}) do names[#names + 1] = it.label or it.item end
    return table.concat(names, say('Or'))
end

local function timeWords(minutes)
    local m = math.max(1, math.floor(minutes + 0.5))
    local d, h = math.floor(m / 1440), math.floor((m % 1440) / 60)
    local function unit(n, one, many) return n .. ' ' .. (n == 1 and say(one) or say(many)) end
    if d > 0 and h > 0 then return unit(d, 'Day', 'Days') .. ' ' .. unit(h, 'Hour', 'Hours') end
    if d > 0 then return unit(d, 'Day', 'Days') end
    return unit(math.max(1, h), 'Hour', 'Hours')
end

local function headline(p, env)
    local c, R = cropOf(p), rules()
    local H = txt('Head') or {}
    local word = H.fine
    if p.dead then word = H.dead
    elseif p.g >= 1 then word = H.ripe
    else
        local _, _, light, warm, wf = G.Factors(p, c, env, R, cap())
        local lo = (c.temp or {})[1] or 10
        if p.w <= 0 then word = H.dry
        elseif p.sick then word = H.sick
        elseif wf < R.WaterGood then word = H.thirsty
        elseif light < 0.5 then word = H.dark
        elseif warm < 1 then word = (env.temp < lo) and H.cold or H.hot
        elseif p.n < R.FoodGood * 0.5 then word = H.hungry end
    end
    return say('Prompt', c.label, word or '')
end

local function tone(v, good, ok)
    if v >= good then return 'ok' elseif v >= ok then return 'warn' end
    return 'bad'
end

local function payload(source, key, p, env)
    local c, R = cropOf(p), rules()
    local T = cfg('Text', {})
    local rate, water, _, light, warm, wf = G.Rate(p, c, env, R, cap())
    local lo, hi = (c.temp or {})[1] or 10, (c.temp or {})[2] or 30
    local names, stage, n = T.Stages or {}, G.Stage(p, c), #c.stages
    local stageName = p.dead and say('Dead') or (stage >= n and names[#names]) or names[math.min(stage, math.max(1, #names - 1))] or ''
    local out = { key = key, crop = c.label, stage = stageName, growth = math.floor(p.g * 100 + 0.5), ripe = p.g >= 1 and not p.dead,
        dead = p.dead == true, sick = p.sick == true, weak = p.h < 1, needs = {}, words = T.Page or {} }
    local causes, head = T.Causes or {}, T.Head or {}
    if p.dead then out.note = say('DeadTip', causes[p.cause or 'neglect'] or '')
    elseif p.g >= 1 then out.note = say('RipeNow')
    elseif rate > 0 then out.note = say('RipeIn', timeWords((1 - p.g) / rate))
    else
        local why = (water <= 0 and causes.dry) or (light <= 0 and head.dark) or (warm <= 0 and (env.temp < lo and head.cold or head.hot)) or ''
        out.note = say('NotGrowing', why)
    end
    local function need(id, level, t, word, tip)
        out.needs[#out.needs + 1] = { id = id, level = math.floor(math.max(0, math.min(1, level)) * 100 + 0.5), tone = t, word = word, tip = tip }
    end
    local pump = env.pump
    local tankName = say('TankName')
    local wt = (wf >= 0.5 and 'ok') or (p.w > 0 and 'warn') or 'bad'
    need('water', wf, wt, (T.Water or {})[wt] or wt,
        (pump and env.refill and say('PumpTip', tankName, pump.distance)) or (pump and say('PumpOff', tankName, pump.distance)) or say('WaterTip', itemList(cfg('Water'))))
    local ft = tone(p.n, R.FoodGood, R.FoodGood * 0.25)
    need('food', p.n, ft, (T.Food or {})[ft] or ft, ft == 'ok' and say('FoodOk') or say('FoodTip', itemList(cfg('Food'))))
    local lt = tone(light, 0.95, 0.4)
    local lampTip = ((c.light or 0.6) < 0.2 and say('DarkLoving')) or (env.lamp and (light >= 0.95 and say('LampTip', env.lamp.label, env.lamp.up) or say('LampWeak', env.lamp.label, env.lamp.up))) or say('NoLamp')
    need('light', light, lt, (T.Light or {})[lt] or lt, lampTip)
    local warmWords = T.Warmth or {}
    need('warmth', warm, tone(warm, 1, 0.5), warm >= 1 and warmWords.ok or (env.temp < lo and warmWords.cold or warmWords.hot),
        say('WarmTip', math.floor(env.temp + 0.5), c.label, lo, hi))
    local hw = T.Health or {}
    if p.sick then need('health', p.h, 'bad', hw.bad, say('SickTip', itemList(cfg('Cures'))))
    elseif p.h < 0.6 then need('health', p.h, 'warn', hw.warn, say('WeakTip'))
    else need('health', p.h, 'ok', hw.ok, say('HealthyTip')) end
    local tier = G.Quality(p, cfg('Quality', {}))
    local yield = G.Yield(c, tier)
    local cropWord = (c.label or ''):lower()
    out.quality = { word = tier and tier.name or '', tip = yield > (c.yield or 2) and say('YieldBonus', yield, cropWord, yield - (c.yield or 2)) or say('Yield', yield, cropWord) }
    local P = T.Pump or {}
    if pump then
        local t = pump.tank
        local left = tankWater(t)
        if left == nil then
            out.pump = { word = P.off, tone = 'warn', tip = say('PumpOldCore', tankName) }
            left = false
        end
        local word = (not pump.powered and P.off) or (left == 0 and P.empty) or P.on
        local power = (not t.grid and say('PumpNoGrid')) or (t.link and say('PumpPower', t.feed or '', t.feedDistance or 0)) or say('PumpNoFeed', sub('Pump', 'LinkReach', 12))
        if left ~= false then out.pump = { word = word, tone = (word == P.on) and 'ok' or 'warn', tip = say('PumpInfo', tankName, pump.distance, left or 0) .. ' ' .. power } end
    else
        out.pump = { word = P.none, tone = 'none', tip = say('PumpNone', tankName, sub('Pump', 'Reach', 6)) }
    end
    local can = native('CanPlayerBuildAt')
    out.canAct = not can or can(source, p.x, p.y - 1, p.z) == true
    return out
end

local function playerNear(source, pos)
    local pl = GetPlayer(source)
    local at = pl and pl.position or nil
    return at ~= nil and dist(at, { x = pos.x + 0.5, y = pos.y + 0.5, z = pos.z + 0.5 }) <= sub('Client', 'Reach', 4) + 2.5
end

-- The plant at a block a player looks at: the plant, the tray under it, or the upper part of a tall plant
local function plantKeyAt(x, y, z)
    for _, dy in ipairs(LOOK) do
        local key = F.Key(x, y + dy, z)
        if plants[key] then return key end
    end
    return nil
end

RegisterNetEvent('d8-farming:aim', { rate = 5, burst = 10, maxBytes = 96, args = { 'number', 'number', 'number' } }, function(x, y, z)
    local source = source
    if not available then return end
    local key = plantKeyAt(math.floor(x), math.floor(y), math.floor(z))
    local p, env = nil, nil
    if key and playerNear(source, F.Pos(key)) then p, env = compute(key) end
    if not p or not env then
        TriggerClientEvent('d8-farming:hint', source, false)
        return
    end
    TriggerClientEvent('d8-farming:hint', source, { key = key, x = p.x + 0.5, y = p.y + 0.5, z = p.z + 0.5, text = headline(p, env) })
end)

RegisterNetEvent('d8-farming:open', { rate = 2, burst = 4, maxBytes = 64, args = { 'string' } }, function(key)
    local source = source
    if not available or not plants[key] or not playerNear(source, F.Pos(key)) then return end
    local p, env = compute(key)
    if p and env then TriggerClientEvent('d8-farming:page', source, payload(source, key, p, env)) end
end)

-- Tries the items of a list in order: the first one the player has is taken
local function takeFirst(source, list, i, done, none)
    local it = list[i]
    if not it then
        none()
        return
    end
    TakeItem(source, it.item, 1, function(ok)
        if ok then done(it) else takeFirst(source, list, i + 1, done, none) end
    end)
end

RegisterNetEvent('d8-farming:act', { rate = 3, burst = 6, maxBytes = 96, args = { 'string', 'string' } }, function(key, action)
    local source = source
    if not available or not plants[key] or not playerNear(source, F.Pos(key)) then return end
    local pos = F.Pos(key)
    local can = native('CanPlayerBuildAt')
    if can and can(source, pos.x, pos.y - 1, pos.z) ~= true then
        notify(source, say('NotYours'), 'error')
        return
    end
    local p = compute(key)
    if not p then return end
    if action == 'pull' then
        drop(key)
        SetBlock(pos.x, pos.y, pos.z, 'air')
        notify(source, say('Pulled'))
        trigger('d8-farming:pulled', key, source)
        TriggerClientEvent('d8-farming:close', source)
        return
    end
    if p.dead or p.g >= 1 then return end
    if action == 'cure' and not p.sick and p.h >= 1 then return end
    local list = (action == 'water' and cfg('Water')) or (action == 'feed' and cfg('Food')) or (action == 'cure' and cfg('Cures')) or nil
    if type(list) ~= 'table' or not native('TakeItem') then return end
    takeFirst(source, list, 1, function(it)
        local q = plants[key]
        if not q then return end
        if action == 'water' then
            q.w = math.min(cap(), q.w + (it.units or 1))
            if it.back and native('GiveItem') then GiveItem(source, it.back, 1) end
            notify(source, say('Watered'), 'success')
            trigger('d8-farming:watered', key, it.units or 1, 'hand', source)
        elseif action == 'feed' then
            q.n = math.min(1, q.n + (it.amount or 0.3))
            notify(source, say('Fed'), 'success')
            trigger('d8-farming:fed', key, it.item, source)
        else
            q.sick, q.h = nil, math.min(1, q.h + (it.health or 0.2))
            notify(source, say('Cured'), 'success')
            trigger('d8-farming:cured', key, source)
        end
        dirty[regionOf(q)] = true
        local _, env = compute(key)
        if env then TriggerClientEvent('d8-farming:page', source, payload(source, key, q, env)) end
    end, function()
        notify(source, say('NeedItem', itemList(list)), 'error')
    end)
end)

-- =============================================================================
-- Ticks, start, exports
-- =============================================================================
local function tick()
    if available then
        local t = now()
        for _, key in ipairs(queue:popDue(t, sub('Server', 'MaxPerTick', 60))) do
            compute(key, t)
        end
    end
    SetTimeout(math.max(1, sub('Server', 'TickSeconds', 5)) * 1000, tick)
end

local function saveLoop()
    if available then
        local clock = GetGameTimer()
        local all = clock - lastStaleSave >= sub('Server', 'StaleSaveSeconds', 300) * 1000
        if all then lastStaleSave = clock end
        saveDirty(all)
    end
    SetTimeout(math.max(5, sub('Server', 'SaveSeconds', 30)) * 1000, saveLoop)
end

local function load()
    local t = now()
    for _, rk in ipairs(GetResourceKvpKeys('r:') or {}) do
        local list = GetResourceKvp(rk)
        if type(list) == 'table' then
            for _, rec in ipairs(list) do
                local p, due = decode(rec)
                if p then
                    local key = F.Key(p.x, p.y, p.z)
                    add(key, p)
                    if not p.dead and p.g < 1 then queue:add(key, (due and due > 0) and due or t) end
                end
            end
        end
        dirty[rk] = nil
    end
    local saved = GetResourceKvp('tanks')
    for _, key in ipairs(type(saved) == 'table' and saved or {}) do
        local pos = F.Pos(key)
        if pos then tanks[key] = { x = pos.x, y = pos.y, z = pos.z } end
    end
    for key, t in pairs(tanks) do linkTank(key, t) end
end

local function registerRecipes()
    local reg = native('RegisterRecipe')
    if not reg then return end
    for _, r in ipairs(cfg('Recipes', {})) do
        local def = {}
        for k, v in pairs(r) do
            if k ~= 'item' then def[k] = v end
        end
        local ok, done, why = pcall(reg, r.item, def)
        if not ok or done ~= true then warnOnce('recipe:' .. tostring(r.item), ('no recipe for %s: %s'):format(tostring(r.item), tostring(ok and why or done))) end
    end
end

local function start()
    available = native('GetBlock') ~= nil and native('SetBlock') ~= nil and native('GetWorldTime') ~= nil
    if not available then
        warnOnce('core', 'needs Day8Core 0.7.214 or newer (GetBlock, SetBlock, GetWorldTime): no farming on this server')
        return
    end
    queue = D8FarmingQueue.new(rules().BucketMinutes)
    lastStaleSave = GetGameTimer()
    load()
    registerRecipes()
    local n = 0
    for _ in pairs(tanks) do n = n + 1 end
    print(('[d8-farming] %d plant(s) in grow trays, %d tank(s)'):format(count, n))
    SetTimeout(1000, tick)
    SetTimeout(math.max(5, sub('Server', 'SaveSeconds', 30)) * 1000, saveLoop)
end

AddEventHandler('onResourceStart', function(name)
    if name == RES then start() end
end)

AddEventHandler('onResourceStop', function(name)
    if name == RES and available then saveDirty(true) end
end)

local function copy(p)
    local o = {}
    for k, v in pairs(p) do o[k] = v end
    return o
end

-- A plant computed to now (a copy), or nil
exports('GetPlant', function(key)
    local p = available and compute(key) or nil
    return p and copy(p) or nil
end)

-- The plants around a place (or all): key, crop, stage, growth, ripe, dead, sick; not computed (cheap)
exports('GetPlants', function(center, radius)
    local out = {}
    for key, p in pairs(plants) do
        if not center or dist(p, center) <= (radius or 32) then
            local c = cropOf(p)
            out[#out + 1] = { key = key, crop = p.crop, stage = c and G.Stage(p, c) or 1, growth = p.g, ripe = p.g >= 1 and not p.dead,
                dead = p.dead == true, sick = p.sick == true, x = p.x, y = p.y, z = p.z }
        end
    end
    return out
end)

local function change(key, fn)
    local p = available and compute(key) or nil
    if not p or p.dead then return false end
    fn(p)
    dirty[regionOf(p)] = true
    compute(key)
    return true
end

exports('Water', function(key, units) return change(key, function(p) p.w = math.min(cap(), p.w + (tonumber(units) or 1)) end) end)
exports('Feed', function(key, amount) return change(key, function(p) p.n = math.min(1, p.n + (tonumber(amount) or 0.3)) end) end)
exports('Cure', function(key) return change(key, function(p) p.sick = nil end) end)

-- Plants a crop on a tray from a script (an ORP job): x, y, z is the block above the tray
exports('Plant', function(x, y, z, cropId, source)
    local c = available and cfg('Crops', {})[cropId] or nil
    if not c then return false end
    local key = F.Key(x, y, z)
    if plants[key] then return false end
    expect[key] = c.stages[1]
    if SetBlock(x, y, z, c.stages[1]) ~= true then
        expect[key] = nil
        return false
    end
    return plantAt(source, { x = x, y = y, z = z, name = c.stages[1] }, F.Plant(c.stages[1])) ~= nil
end)

exports('Count', function() return count end)

exports('GetTanks', function()
    local out = {}
    for key, t in pairs(tanks) do out[#out + 1] = { key = key, x = t.x, y = t.y, z = t.z, powered = pumpPowered(t), link = t.link } end
    return out
end)
