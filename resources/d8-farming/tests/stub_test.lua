-- d8-farming: the server on stub natives (planting, growth, light, neglect, sickness, the pump, restarts, removed
-- blocks, the game's own growth, the harvest bonus, the page). Run from the repository root:
--   luajit resources/d8-farming/tests/stub_test.lua            (FARM_BENCH=1 adds the 1000-tray bench)

local ROOT = 'resources/d8-farming/'
local failed, passed = 0, 0
local out = io.write
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1 out('FAIL ' .. what .. '\n') end
end
local function deepcopy(v)
    if type(v) ~= 'table' then return v end
    local o = {}
    for k, x in pairs(v) do o[k] = deepcopy(x) end
    return o
end
local function k3(x, y, z) return math.floor(x) .. '_' .. math.floor(y) .. '_' .. math.floor(z) end
local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end

local W
local function newWorld(kvp, setup, cfg)
    W = { blocks = {}, kvp = kvp or {}, minute = 600, timers = {}, handlers = {}, net = {}, exports = {}, toClient = {}, events = {},
          notes = {}, given = {}, bags = {}, players = {}, roof = true, sky = 0, temp = 64.4, containers = {}, nodes = {}, links = {},
          placed = {}, clock = 0, printed = {}, sets = 0, blockCalls = 0 }
    _G.GetBlock = function(x, y, z)
        W.blockCalls = W.blockCalls + 1
        local k = k3(x, y, z)
        if W.unloaded then return nil end
        local b = W.blocks[k]
        return { x = x, y = y, z = z, name = b and b.name or 'air', powered = b and b.powered or false }
    end
    _G.SetBlock = function(x, y, z, name)
        if W.unloaded then return false end
        W.sets = W.sets + 1
        W.blocks[k3(x, y, z)] = name ~= 'air' and { name = name } or nil
        W.schedule(x, y, z, name)
        W.placed[#W.placed + 1] = { x = x, y = y, z = z, name = name }
        return true
    end
    _G.GetWorldTime = function()
        local m = W.minute
        return math.floor(m / 1440) + 1, math.floor((m % 1440) / 60), math.floor(m % 60)
    end
    _G.IsUnderRoof = function() return W.roof end
    _G.GetSkyExposure = function() return W.sky end
    _G.GetBiomeAt = function() return 'pine_forest' end
    _G.GetBiomeWeather = function() return { temp = W.temp } end
    _G.GetGameTimer = function() return W.clock end
    _G.AddPowerNode = function(pos, opts) W.nodes[k3(pos.x, pos.y, pos.z)] = { x = pos.x, y = pos.y, z = pos.z, kind = opts.kind, resource = 'd8-farming' } return true end
    _G.RemovePowerNode = function(pos) W.nodes[k3(pos.x, pos.y, pos.z)] = nil return true end
    _G.GetPowerNodesNear = function(pos, r)
        local list = {}
        for _, n in pairs(W.nodes) do
            local d = dist(n, pos)
            if d <= r then local c = deepcopy(n) c.distance = d list[#list + 1] = c end
        end
        table.sort(list, function(a, b) return a.distance < b.distance end)
        return list
    end
    _G.LinkPower = function(id, from, to) W.links[id] = { from = deepcopy(from), to = deepcopy(to) } return true end
    _G.UnlinkPower = function(id) W.links[id] = nil return true end
    _G.GetPowerNode = function(pos)
        local n = W.nodes[k3(pos.x, pos.y, pos.z)]
        if not n then return nil end
        if n.resource == 'd8-farming' then   -- powered when linked to a powered feed
            for _, l in pairs(W.links) do
                if k3(l.to.x, l.to.y, l.to.z) == k3(pos.x, pos.y, pos.z) then
                    local f = W.nodes[k3(l.from.x, l.from.y, l.from.z)]
                    return { powered = f ~= nil and f.powered == true }
                end
            end
            return { powered = false }
        end
        return { powered = n.powered == true }
    end
    -- as the core: a dew collector is no storage box, listed only with { collectors = true } (Day8Core 0.7.243;
    -- W.oldCore: an older core that ignores the option and cannot reach a collector at all)
    local function collector(c) return c.name == 'cntDewCollector' end
    _G.GetNearbyContainers = function(x, y, z, r, opts)
        local list = {}
        for _, c in pairs(W.containers) do
            local seen = not collector(c) or (not W.oldCore and type(opts) == 'table' and opts.collectors == true)
            if seen and dist(c, { x = x, y = y, z = z }) <= r then
                local items = {}
                for name, n in pairs(c.items) do if n > 0 then items[#items + 1] = { name = name, count = n } end end
                list[#list + 1] = { x = c.x, y = c.y, z = c.z, name = c.name, items = items }
            end
        end
        return list
    end
    _G.TakeContainerItem = function(x, y, z, item, n)
        local c = W.containers[k3(x, y, z)]
        if not c or (W.oldCore and collector(c)) then return 0 end
        local took = math.min(c.items[item] or 0, n)
        c.items[item] = (c.items[item] or 0) - took
        return took
    end
    _G.AddContainerItem = function(x, y, z, item, n)
        local c = W.containers[k3(x, y, z)]
        if not c or (W.oldCore and collector(c)) then return 0 end
        c.items[item] = (c.items[item] or 0) + n
        return n
    end
    _G.TakeItem = function(src, item, n, cb)
        local bag = W.bags[src] or {}
        if (bag[item] or 0) >= n then bag[item] = bag[item] - n cb(true, n) else cb(false, 'not enough') end
    end
    _G.GiveItem = function(src, item, n)
        W.given[#W.given + 1] = { src = src, item = item, n = n or 1 }
        if W.bags[src] then W.bags[src][item] = (W.bags[src][item] or 0) + (n or 1) end
        return true
    end
    _G.Notify = function(src, text, o) W.notes[#W.notes + 1] = { src = src, text = text, kind = o and o.type } end
    _G.GetPlayers = function() local l = {} for s in pairs(W.players) do l[#l + 1] = s end table.sort(l) return l end
    _G.GetPlayer = function(s) local p = W.players[s] return p and deepcopy(p) or nil end
    _G.GetPlayerSteamId = function(s) return 'Steam_' .. s end
    _G.CanPlayerBuildAt = function(s) if W.claim and W.claim[s] then return false, 'land claim of another player' end return true end
    _G.RegisterRecipe = function(item, def) W.recipes = W.recipes or {} W.recipes[item] = def return true end
    _G.SetResourceKvp = function(k, v) W.kvp[k] = deepcopy(v) end
    _G.GetResourceKvp = function(k) return deepcopy(W.kvp[k]) end
    _G.DeleteResourceKvp = function(k) W.kvp[k] = nil end
    _G.GetResourceKvpKeys = function(prefix)
        local l = {}
        for k in pairs(W.kvp) do if k:sub(1, #prefix) == prefix then l[#l + 1] = k end end
        table.sort(l)
        return l
    end
    _G.SetTimeout = function(ms, fn) W.timers[#W.timers + 1] = { at = W.clock + (ms or 0), fn = fn } end
    _G.TriggerEvent = function(name, ...) W.events[#W.events + 1] = { name = name, args = { ... } } end
    _G.TriggerClientEvent = function(name, target, data) W.toClient[#W.toClient + 1] = { name = name, target = target, data = data } end
    _G.RegisterNetEvent = function(name, opts, fn) W.net[name] = fn or opts end
    _G.AddEventHandler = function(name, fn) W.handlers[name] = fn end
    _G.exports = function(name, fn) W.exports[name] = fn end
    _G.GetCurrentResourceName = function() return 'd8-farming' end
    _G.print = function(...) W.printed[#W.printed + 1] = table.concat({ ... }, ' ') end
    D8Farming, D8FarmingGrow, D8FarmingQueue = nil, nil, nil
    dofile(ROOT .. 'config.default.lua')
    for k, v in pairs(cfg or {}) do Config[k] = v end
    -- the content script, as the server runs it at start: which blocks may grow in the dark
    W.dark, W.patches = {}, 0
    _G.PatchXml = function(file, op, xpath, el)
        W.patches = W.patches + 1
        local name = xpath:match("@name='([^']+)'")
        if file == 'blocks.xml' and op == 'append' and name and el[1] == 'property' and el.name == 'LightLevelGrow' and el.value == '0' then W.dark[name] = true end
    end
    dofile(ROOT .. 'content/indoor.lua')
    _G.PatchXml = nil
    -- the game: LightLevelGrow 8 for a plant block unless patched; it grows a stage every 63 minutes when the sun
    -- light above it is enough
    W.sun, W.grow, W.gameGrew = 0, {}, 0
    W.next = {}
    for _, c in pairs(Config.Crops) do for i = 1, #c.stages - 1 do W.next[c.stages[i]] = c.stages[i + 1] end end
    W.schedule = function(x, y, z, name)
        local k = k3(x, y, z)
        if W.next[name] then W.grow[k] = { at = W.minute + 63, name = name, x = x, y = y, z = z } else W.grow[k] = nil end
    end
    W.lightOk = function(name) return W.sun >= (W.dark[name] and 0 or 8) end
    if setup then setup(W) end
    for _, f in ipairs({ 'shared/rules.lua', 'server/queue.lua', 'server/grow.lua', 'server/main.lua' }) do dofile(ROOT .. f) end
    W.handlers.onResourceStart('d8-farming')
    return W
end

-- the game's frame: what SetBlock changed reaches the events
local function flush()
    local q = W.placed
    W.placed = {}
    for _, e in ipairs(q) do
        if e.name == 'air' then W.handlers.blockDestroyed(0, { x = e.x, y = e.y, z = e.z, name = 'air' })
        else W.handlers.blockPlaced(0, { x = e.x, y = e.y, z = e.z, name = e.name }) end
    end
end
-- time goes on: every SetTimeout runs once a step of `step` in-game minutes
local function advance(minutes, step)
    step = step or minutes
    local left = minutes
    while left > 0 do
        local m = math.min(step, left)
        W.minute = W.minute + m
        W.clock = W.clock + 5000
        left = left - m
        local due, keep = W.timers, {}
        W.timers = {}
        for _, t in ipairs(due) do if t.at <= W.clock then t.fn() else keep[#keep + 1] = t end end
        for _, t in ipairs(W.timers) do keep[#keep + 1] = t end
        W.timers = keep
        flush()
        for k, g in pairs(W.grow) do
            local b = W.blocks[k]
            if W.minute >= g.at and not W.unloaded then
                if not b or b.name ~= g.name then W.grow[k] = nil
                elseif not W.lightOk(g.name) then g.at = W.minute + 63
                else
                    local nxt = W.next[g.name]
                    W.blocks[k] = { name = nxt }
                    W.gameGrew = W.gameGrew + 1
                    W.schedule(g.x, g.y, g.z, nxt)
                    W.handlers.blockPlaced(0, { x = g.x, y = g.y, z = g.z, name = nxt })
                end
            end
        end
        flush()
    end
end
local function from(src, name, ...)
    _G.source = src
    W.net[name](...)
end
local function lastTo(src, name)
    for i = #W.toClient, 1, -1 do
        local m = W.toClient[i]
        if m.target == src and m.name == name then return m.data end
    end
    return nil
end
local function fired(name)
    local n = 0
    for _, e in ipairs(W.events) do if e.name == name then n = n + 1 end end
    return n
end
local function noted(src, text)
    for _, n in ipairs(W.notes) do if n.src == src and n.text:find(text, 1, true) then return true end end
    return false
end

local TRAY, PLANT, LAMP = { x = 0, y = 60, z = 0 }, { x = 0, y = 61, z = 0 }, { x = 0, y = 63, z = 0 }
local KEY = '0_61_0'
-- a room: a farm plot under a roof, a powered spotlight two blocks above the plant, a player next to it
local function room(w, lamp)
    w.blocks[k3(TRAY.x, TRAY.y, TRAY.z)] = { name = 'farmPlotBlockPlayer' }
    if lamp ~= false then w.blocks[k3(LAMP.x, LAMP.y, LAMP.z)] = { name = lamp or 'spotlightPlayer', powered = true } end
    w.players[1] = { position = { x = 1, y = 61, z = 1 } }
    w.bags[1] = {}
end
-- a player plants a seed: the game refuses it where the sun light above is below the block's LightLevelGrow
local function plantSeed(src, seed, at)
    at, seed = at or PLANT, seed or 'plantedCorn1'
    if not W.lightOk(seed) then return false end
    W.blocks[k3(at.x, at.y, at.z)] = { name = seed }
    W.schedule(at.x, at.y, at.z, seed)
    W.handlers.blockPlaced(src, { x = at.x, y = at.y, z = at.z, name = seed })
    return true
end
local function plant() return W.exports.GetPlant(KEY) end
local function blockAt(p) local b = W.blocks[k3(p.x, p.y, p.z)] return b and b.name or 'air' end

-- 1. a seed on a farm plot under a roof is a grow tray's plant; outside, or not on a farm plot, the game keeps it
do
    newWorld(nil, room)
    plantSeed(1)
    local p = plant()
    check(p and p.crop == 'corn' and p.g == 0 and p.owner == 'Steam_1' and fired('d8-farming:planted') == 1, 'plant: a corn seed in a tray under a roof')
    newWorld(nil, function(w) room(w) w.roof = false end)
    plantSeed(1)
    check(plant() == nil, 'plant: not outside (no roof)')
    newWorld(nil, function(w) room(w) w.blocks[k3(TRAY.x, TRAY.y, TRAY.z)] = { name = 'terrDirt' } end)
    plantSeed(1)
    check(plant() == nil, 'plant: not on a block that is no tray')
    check(W.recipes and W.recipes.spotlightPlayer and W.recipes.spotlightPlayer.craft_area == 'workbench', 'recipe: the grow lamp at the workbench')
end

-- 2. with light, water, food and warmth corn is ripe in 2 in-game days: its stages are the game's blocks
do
    newWorld(nil, room, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    advance(1440 + 60, 30)
    local p = plant()
    check(p and p.g >= 0.5 and p.g < 1 and blockAt(PLANT) == 'plantedCorn2', 'grow: halfway after a day, the growing stage shown')
    W.exports.Water(KEY, 4)
    advance(1440, 30)
    p = plant()
    check(p and p.g >= 1 and blockAt(PLANT) == 'plantedCorn3HarvestPlayer' and fired('d8-farming:stage') == 2, 'grow: ripe after two days, the ripe block shown')
    check(p and p.h == 1 and not p.sick, 'grow: healthy with good care')
end

-- 3. in the dark nothing grows (the prompt says so); a weaker lamp grows slower
do
    newWorld(nil, function(w) room(w, false) end, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    advance(720, 30)
    check(plant().g == 0, 'light: nothing grows in the dark')
    from(1, 'd8-farming:aim', 0, 61, 0)
    local h = lastTo(1, 'd8-farming:hint')
    check(h and h.key == KEY and h.text == 'Corn: too dark', 'light: the prompt says it is too dark')
    newWorld(nil, function(w) room(w, 'ceilingLight01_player') end, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    advance(720, 30)
    local g = plant().g
    check(g > 0.15 and g < 0.25, 'light: a ceiling light grows corn at three quarters speed')
end

-- 4. neglect: without water it dries out, loses health and dies (the game's dead plant)
do
    newWorld(nil, room, { StartWater = 0.5, StartFood = 1, Grow = { SickChancePerHour = 0 } })
    plantSeed(1)
    advance(240, 30)
    check(plant().h == 1, 'dry: still healthy while it has water')
    advance(1440 * 2, 60)
    local p = plant()
    check(p and p.dead and p.cause == 'dry' and blockAt(PLANT) == 'plantedCornDead' and fired('d8-farming:died') == 1, 'dry: dead after a dry day and a half, the dead plant shown')
end

-- 5. stress makes it sick; a cure from the bag (aloe cream) heals it
do
    newWorld(nil, room, { StartWater = 0.6, StartFood = 1, Grow = { SickChancePerHour = 1 } })
    plantSeed(1)
    advance(360, 30)
    local p = plant()
    check(p and p.sick and fired('d8-farming:sick') == 1, 'sick: a thirsty plant gets sick')
    from(1, 'd8-farming:act', KEY, 'cure')
    check(noted(1, 'You need aloe cream or herbal antibiotics'), 'sick: without a cure the player reads what is needed')
    W.bags[1].medicalAloeCream = 1
    from(1, 'd8-farming:act', KEY, 'cure')
    p = plant()
    check(p and not p.sick and W.bags[1].medicalAloeCream == 0 and noted(1, 'Cured.'), 'sick: aloe cream cures it')
end

-- 6. water from the bag: a jar is taken, the empty jar comes back; food too
do
    newWorld(nil, room, { StartWater = 0, StartFood = 0 })
    plantSeed(1)
    W.bags[1].drinkJarRiverWater = 2
    W.bags[1].foodRottingFlesh = 1
    from(1, 'd8-farming:act', KEY, 'water')
    from(1, 'd8-farming:act', KEY, 'feed')
    local p = plant()
    check(p and p.w > 0.9 and W.bags[1].drinkJarRiverWater == 1 and W.bags[1].drinkJarEmpty == 1, 'water: a jar from the bag, the empty jar back')
    check(p and p.n > 0.45 and W.bags[1].foodRottingFlesh == 0, 'food: rotting flesh feeds it')
    local page = lastTo(1, 'd8-farming:page')
    check(page and page.crop == 'Corn' and page.needs[1].id == 'water', 'water: the page comes back up to date')
    W.claim = { [1] = true }
    from(1, 'd8-farming:act', KEY, 'water')
    check(noted(1, 'You may not change this tray.') and W.bags[1].drinkJarRiverWater == 1, 'water: not in somebody else\'s land claim')
end

-- 7. the pump: a dew collector within 6 m with power keeps the tray watered from its jars (a dew collector makes
--    its own jars, so no empty ones go back in); without power it does not pump; on an older core the page says so
do
    local TANK, RELAY = { x = 3, y = 60, z = 0 }, { x = 6, y = 60, z = 0 }
    local function farm(w, powered)
        room(w)
        w.containers[k3(TANK.x, TANK.y, TANK.z)] = { x = TANK.x, y = TANK.y, z = TANK.z, name = 'cntDewCollector', items = { drinkJarRiverWater = 10 } }
        w.nodes[k3(RELAY.x, RELAY.y, RELAY.z)] = { x = RELAY.x, y = RELAY.y, z = RELAY.z, kind = 'relay', powered = powered }
    end
    newWorld(nil, function(w) farm(w, true) end, { StartWater = 1, StartFood = 1 })
    plantSeed(1)
    check(W.links['d8-farming:pump:3_60_0'] ~= nil, 'pump: the dew collector found and linked to the relay')
    advance(1440 * 2, 30)
    local p = plant()
    local tank = W.containers['3_60_0'].items
    check(p and p.g >= 1 and not p.dead and tank.drinkJarRiverWater < 10 and tank.drinkJarEmpty == nil,
        'pump: ripe without a hand watering it, jars taken, no empty jars in the collector')
    newWorld(nil, function(w) farm(w, false) end, { StartWater = 1, StartFood = 1, Grow = { SickChancePerHour = 0 } })
    plantSeed(1)
    advance(1440 * 2, 30)
    check(plant().dead and W.containers['3_60_0'].items.drinkJarRiverWater == 10, 'pump: without power it pumps nothing')
    newWorld(nil, function(w) farm(w, true) w.oldCore = true end, { StartWater = 1, StartFood = 1 })
    W.handlers.blockPlaced(1, { x = TANK.x, y = TANK.y, z = TANK.z, name = 'cntDewCollector' })   -- placed: known without listing
    plantSeed(1)
    from(1, 'd8-farming:open', KEY)
    local page = lastTo(1, 'd8-farming:page')
    check(page and page.pump and page.pump.tip:find('needs Day8Core 0.7.243', 1, true) and W.containers['3_60_0'].items.drinkJarRiverWater == 10,
        'pump: on an older core the page says the pump needs a newer Day8 (not "tank empty")')
end

-- 8. a restart: the plant goes on where it was; time the world did not run does not count
do
    newWorld(nil, room, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    advance(720, 30)
    local before = plant().g
    W.handlers.onResourceStop('d8-farming')
    local saved, blocks = W.kvp, W.blocks
    newWorld(saved, function(w) room(w) w.blocks = deepcopy(blocks) end, { StartWater = 4, StartFood = 1 })
    local p = plant()
    check(p and math.abs(p.g - before) < 0.001, 'restart: the plant is back as it was')
    advance(720, 30)
    check(plant().g > before + 0.2, 'restart: and grows on')
end

-- 9. removed blocks: a broken tray or plant ends it; a plant gone while the resource was stopped is dropped
do
    newWorld(nil, room)
    plantSeed(1)
    W.handlers.blockDestroyed(1, { x = TRAY.x, y = TRAY.y, z = TRAY.z, name = 'air' })
    check(plant() == nil and W.exports.Count() == 0, 'removed: the tray broken, the plant gone')
    newWorld(nil, room)
    plantSeed(1)
    W.handlers.onResourceStop('d8-farming')
    local saved = W.kvp
    newWorld(saved, function(w) room(w) end)   -- the corn is not there any more
    from(1, 'd8-farming:aim', 0, 61, 0)
    check(W.exports.Count() == 0 and lastTo(1, 'd8-farming:hint') == false, 'removed: a plant gone while stopped is dropped at its first look')
    newWorld(nil, room, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    W.unloaded = true
    advance(720, 30)
    local waiting = plant()
    W.unloaded = nil
    check(W.exports.Count() == 1 and blockAt(PLANT) == 'plantedCorn1' and waiting and waiting.g == 0, 'unloaded: kept and waiting while its chunk is not loaded')
    advance(780, 30)
    check(blockAt(PLANT) == 'plantedCorn2' and plant().g > 0.5, 'unloaded: computed for the whole time once the chunk is there')
end

-- 10. the game grows the block by itself (sun through a window): what was computed decides
do
    newWorld(nil, room)
    plantSeed(1)
    W.blocks[k3(PLANT.x, PLANT.y, PLANT.z)] = { name = 'plantedCorn2' }
    W.handlers.blockPlaced(0, { x = PLANT.x, y = PLANT.y, z = PLANT.z, name = 'plantedCorn2' })
    check(blockAt(PLANT) == 'plantedCorn1' and plant().g < 0.5, 'game growth: set back to the computed stage')
end

-- 11. harvest: the game gives its crops, good care adds the difference (Perfect: 4 corn, 2 more)
do
    newWorld(nil, room, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    for _ = 1, 4 do
        W.exports.Water(KEY, 4)
        W.exports.Feed(KEY, 1)
        advance(720, 30)
    end
    local p = plant()
    check(p and p.g >= 1, 'harvest: ripe')
    W.blocks[k3(PLANT.x, PLANT.y, PLANT.z)] = nil
    W.handlers.blockDestroyed(1, { x = PLANT.x, y = PLANT.y, z = PLANT.z, name = 'air' })
    local g = W.given[#W.given]
    check(g and g.src == 1 and g.item == 'foodCropCorn' and g.n == 2 and noted(1, '2 more Corn for good care (Perfect)'), 'harvest: 2 more corn for perfect care')
    check(W.exports.Count() == 0 and fired('d8-farming:harvested') == 1, 'harvest: the tray is free again')
    -- a zombie, an explosion or a script (source 0) breaks a ripe plant with a player close by: no bonus
    newWorld(nil, room, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    for _ = 1, 4 do W.exports.Water(KEY, 4) W.exports.Feed(KEY, 1) advance(720, 30) end
    local given = #W.given
    W.blocks[k3(PLANT.x, PLANT.y, PLANT.z)] = nil
    W.handlers.blockDestroyed(0, { x = PLANT.x, y = PLANT.y, z = PLANT.z, name = 'air' })
    check(plant() == nil and #W.given == given and #W.notes == 0, 'harvest: a ripe plant broken by no player gives no bonus')
end

-- 13. planting in the dark: the game refuses a seed without sun unless the content script set its light to 0;
--     the game then grows the block in the dark by itself, and the computed stage wins without a loop
do
    newWorld(nil, room, { PlantInDark = false })
    check(plantSeed(1) == false and W.patches == 0, 'dark: without the content script the game refuses the seed in a closed room')
    newWorld(nil, room)
    local all = 0
    for _, c in pairs(Config.Crops) do all = all + #c.stages - 1 end
    check(W.dark.plantedCorn1 and W.dark.plantedCorn2 and not W.dark.plantedCorn3HarvestPlayer and W.patches <= all, 'dark: the growing stages of every crop may be planted in the dark, not the ripe one')
    check(plantSeed(1) == true and plant() ~= nil, 'dark: a seed planted in a closed room is a tray plant')
    -- a weak lamp: slower than the game's own 63 minutes a stage, so the game keeps growing it ahead
    newWorld(nil, function(w) room(w, 'ceilingLight01_player') end, { StartWater = 4, StartFood = 1 })
    plantSeed(1)
    local sets = W.sets
    advance(1440 * 2, 10)
    local p = plant()
    local want = p.g >= 1 and 'plantedCorn3HarvestPlayer' or (p.g >= 0.5 and 'plantedCorn2' or 'plantedCorn1')
    check(blockAt(PLANT) == want, 'dark: after two days the block is the computed stage (' .. blockAt(PLANT) .. ', ' .. want .. ')')
    check(W.gameGrew <= math.ceil(2880 / 63) + 1 and W.sets - sets <= W.gameGrew + 3, ('dark: the game grew it %d times and it was set back as often, no loop (%d sets)'):format(W.gameGrew, W.sets - sets))
    -- a seed under a roof that is not on a tray would grow in the dark by itself: refused, the seed back
    newWorld(nil, function(w) room(w) w.blocks[k3(TRAY.x, TRAY.y, TRAY.z)] = { name = 'terrDirt' } end)
    plantSeed(1)
    check(blockAt(PLANT) == 'air' and W.bags[1].plantedCorn1 == 1 and noted(1, 'farm plot'), 'dark: a seed indoors not on a tray is refused and given back')
    newWorld(nil, function(w) room(w) w.roof = false w.sun = 15 w.blocks[k3(TRAY.x, TRAY.y, TRAY.z)] = { name = 'terrDirt' } end)
    plantSeed(1)
    check(blockAt(PLANT) == 'plantedCorn1' and plant() == nil, 'dark: outside the game keeps its own plants')
end

-- 12. the page: words and what to do, not bare numbers
do
    newWorld(nil, room, { StartWater = 0.2, StartFood = 0 })
    plantSeed(1)
    from(1, 'd8-farming:open', KEY)
    local page = lastTo(1, 'd8-farming:page')
    local byId = {}
    for _, n in ipairs(page and page.needs or {}) do byId[n.id] = n end
    check(page and page.stage == 'Seedling' and page.note:find('Ripe in about', 1, true), 'page: stage and when it will be ripe')
    check(byId.water and byId.water.word == 'Thirsty' and byId.water.tip == 'Give it a jar of murky water or a jar of boiled water or a bucket of murky water.', 'page: thirsty, and with what to water it')
    check(byId.food and byId.food.word == 'Starving' and byId.light and byId.light.word == 'Bright' and byId.light.tip == 'Spotlight 2 m above: good light.', 'page: food and light in words')
    check(byId.warmth and byId.warmth.word == 'Comfortable' and byId.warmth.tip == '22 °C. Corn grows best between 12 and 32 °C.', 'page: warmth in words')
    check(page.pump and page.pump.word == 'No pump' and page.canAct == true, 'page: no pump yet, and the player may act')
    W.players[1].position = { x = 30, y = 61, z = 0 }
    W.toClient = {}
    from(1, 'd8-farming:open', KEY)
    check(lastTo(1, 'd8-farming:page') == nil, 'page: not from far away')
end

-- The bench (FARM_BENCH=1): 1000 trays under lamps, a player among them, two in-game days of 5-second ticks
if os.getenv('FARM_BENCH') == '1' then
    local function grid(w)
        for i = 0, 999 do
            local x, z = (i % 40) * 2, math.floor(i / 40) * 2
            w.blocks[k3(x, 60, z)] = { name = 'farmPlotBlockPlayer' }
            w.blocks[k3(x, 63, z)] = { name = 'spotlightPlayer', powered = true }
        end
        w.players[1] = { position = { x = 40, y = 61, z = 24 } }
        w.bags[1] = {}
    end
    collectgarbage() collectgarbage()
    newWorld(nil, grid, { TrayWater = 8, StartWater = 8, StartFood = 1 })
    local t0, m0 = os.clock(), collectgarbage('count')
    for i = 0, 999 do plantSeed(1, 'plantedCorn1', { x = (i % 40) * 2, y = 61, z = math.floor(i / 40) * 2 }) end
    local plantMs, plantKb = (os.clock() - t0) * 1000, collectgarbage('count') - m0
    W.blockCalls = 0
    local ticks, worst, computes = 0, 0, 0
    local function computeCount() return W.blockCalls end
    collectgarbage() collectgarbage()
    local tA, mA = os.clock(), collectgarbage('count')
    collectgarbage('stop')
    for _ = 1, 1440 do
        local s = os.clock()
        advance(2, 2)
        ticks = ticks + 1
        worst = math.max(worst, os.clock() - s)
    end
    local runMs, runKb = (os.clock() - tA) * 1000, collectgarbage('count') - mA
    collectgarbage('restart')
    computes = computeCount()
    local ripe = 0
    for _, p in ipairs(W.exports.GetPlants()) do if p.ripe then ripe = ripe + 1 end end
    local s = os.clock()
    from(1, 'd8-farming:aim', 40, 61, 24)
    from(1, 'd8-farming:open', '40_61_24')
    local pageMs = (os.clock() - s) * 1000
    s = os.clock()
    W.handlers.onResourceStop('d8-farming')
    local saveMs = (os.clock() - s) * 1000
    local bytes = 0
    local function size(v) if type(v) == 'table' then for k, x in pairs(v) do bytes = bytes + #tostring(k) + 1 size(x) end else bytes = bytes + #tostring(v) + 1 end end
    size(W.kvp)
    local saved = W.kvp
    s = os.clock()
    newWorld(saved, grid, { TrayWater = 8, StartWater = 8, StartFood = 1 })
    local loadMs = (os.clock() - s) * 1000
    out(('BENCH 1000 trays: planted in %.1f ms (%d kB); 2 days = %d ticks in %.1f ms = %.3f ms a tick (worst %.2f ms), %d kB garbage = %.1f kB a tick; GetBlock %d calls (%.1f a tick); aim + page %.2f ms; save all %.1f ms, kvp %d B; start %.1f ms\n')
        :format(plantMs, plantKb, ticks, runMs, runMs / ticks, worst * 1000, runKb, runKb / ticks, computes, computes / ticks, pageMs, saveMs, bytes, loadMs))
end

out(('%d passed, %d failed\n'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
