-- d8-concrete server: tracks poured concrete, cures it stage by stage over
-- in-game time (slower in the rain), keeps the queue in KVP across restarts and
-- answers the curing tooltip and the finishing tool.

local C = D8Concrete
local Cure = D8ConcreteCure

local entries = {}        -- key -> entry (see server/cure.lua)
local regionKeys = {}     -- region -> { [key] = true }
local regionCount = {}    -- region -> number
local tracked = 0
local dirty = {}          -- region -> true
local queue = D8ConcreteQueue.new(C.Sub('Tick', 'BucketMinutes', 10))
local rainCounters = {}   -- biome -> rain minutes since tracking began
local rainingNow = {}     -- biome -> boolean (last sample)
local rainDirty = false
local lastRainSample = nil
local biomesInUse = {}    -- biome -> number of entries
local typeCache = {}      -- block name -> type info | false
local finishCooldown = {} -- source -> GetGameTimer() ms
local warned = {}
local available = false

local function warnOnce(id, text)
    if warned[id] then return end
    warned[id] = true
    print('[d8-concrete] ' .. text)
end

local function notify(source, text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(source, text, { type = kind or 'info', seconds = 4 })
    else
        SendChatMessage(source, '[d8-concrete] ' .. text)
    end
end

local function checkNatives()
    for _, n in ipairs({ 'GetBlockState', 'GetBlockTypeInfo', 'SetBlock', 'SetBlockDamage' }) do
        if type(rawget(_G, n)) ~= 'function' then
            warnOnce('natives', 'Concrete curing needs the Wave 3B block natives (' .. n .. ' is missing; Day8Core newer than 0.7.161). Curing is off.')
            return false
        end
    end
    return true
end

local function now()
    local ok, day, hour, minute = pcall(GetWorldTime)
    if not ok or not day then return 0 end
    return Cure.WorldMinutes(day, hour, minute)
end

local function blockState(x, y, z)
    local ok, st = pcall(GetBlockState, x, y, z)
    if ok then return st end
    return nil
end

local function typeInfo(name)
    if typeCache[name] == nil then
        local ok, info = pcall(GetBlockTypeInfo, name)
        typeCache[name] = (ok and info) or false
    end
    return typeCache[name] or nil
end

local function biomeAt(x, z)
    local fn = rawget(_G, 'GetBiomeAt')
    if type(fn) ~= 'function' then return nil end
    local ok, b = pcall(fn, x, z)
    if ok and type(b) == 'string' and b ~= '' then return b end
    return nil
end

local function rainEnabled()
    return C.Sub('Rain', 'Enabled', true) ~= false
end

local function rainRate()
    return C.Clamp(C.Sub('Rain', 'CureRate', 0.5), 0, 1)
end

local function isExposed(e)
    local fn = rawget(_G, 'GetSkyExposure')
    if type(fn) == 'function' then
        local ok, v = pcall(fn, e.x + 0.5, e.y + 1.2, e.z + 0.5)
        if ok and type(v) == 'number' then
            return v >= C.Clamp(C.Sub('Rain', 'MinSkyExposure', 0.3), 0, 1)
        end
    end
    local roof = rawget(_G, 'IsUnderRoof')
    if type(roof) == 'function' then
        local ok, under = pcall(roof, e.x + 0.5, e.y + 1.2, e.z + 0.5)
        if ok then return not under end
    end
    return false
end

--- The biome's rain minutes up to now, including the rain since the last sample.
local function rainCounter(biome, t)
    if not biome then return nil end
    local c = rainCounters[biome] or 0
    if rainingNow[biome] and lastRainSample and t > lastRainSample then c = c + (t - lastRainSample) end
    return c
end

--- Is it raining on this entry right now (biome rain and open sky)?
local function rainedOn(e)
    return rainEnabled() and e.biome ~= nil and rainingNow[e.biome] == true and isExposed(e)
end

-- =============================================================================
-- Entries, regions and saving
-- =============================================================================
local function markDirty(e)
    dirty[Cure.RegionKey(e.x, e.y, e.z)] = true
end

local function addEntry(key, e)
    entries[key] = e
    local rk = Cure.RegionKey(e.x, e.y, e.z)
    local set = regionKeys[rk]
    if not set then
        set = {}
        regionKeys[rk] = set
    end
    if not set[key] then
        set[key] = true
        regionCount[rk] = (regionCount[rk] or 0) + 1
        tracked = tracked + 1
        if e.biome then biomesInUse[e.biome] = (biomesInUse[e.biome] or 0) + 1 end
    end
    dirty[rk] = true
end

local function drop(key)
    local e = entries[key]
    if not e then return end
    entries[key] = nil
    queue:remove(key)
    local rk = Cure.RegionKey(e.x, e.y, e.z)
    local set = regionKeys[rk]
    if set and set[key] then
        set[key] = nil
        regionCount[rk] = math.max(0, (regionCount[rk] or 1) - 1)
        if regionCount[rk] == 0 then
            regionKeys[rk] = nil
            regionCount[rk] = nil
        end
        tracked = math.max(0, tracked - 1)
        if e.biome and biomesInUse[e.biome] then
            biomesInUse[e.biome] = biomesInUse[e.biome] - 1
            if biomesInUse[e.biome] <= 0 then biomesInUse[e.biome] = nil end
        end
    end
    dirty[rk] = true
end

local function saveDirty()
    for rk in pairs(dirty) do
        local list = {}
        local set = regionKeys[rk]
        if set then
            for key in pairs(set) do
                local e = entries[key]
                if e then list[#list + 1] = Cure.Encode(e) end
            end
        end
        pcall(SetResourceKvp, rk, #list > 0 and list or nil)
        dirty[rk] = nil
    end
    if rainDirty then
        rainDirty = false
        pcall(SetResourceKvp, 'rain', rainCounters)
    end
end

local function schedule(key, e, t)
    queue:add(key, Cure.NextDue(e, t, rainedOn(e) and rainRate() or nil))
end

local function loadAll()
    local ok, counters = pcall(GetResourceKvp, 'rain')
    if ok and type(counters) == 'table' then
        for b, v in pairs(counters) do
            if type(b) == 'string' and tonumber(v) then rainCounters[b] = tonumber(v) end
        end
    end
    local okKeys, keys = pcall(GetResourceKvpKeys, 'r:')
    if not okKeys or type(keys) ~= 'table' then return end
    local loaded = 0
    for _, rk in ipairs(keys) do
        local okList, list = pcall(GetResourceKvp, rk)
        if okList and type(list) == 'table' then
            for _, s in ipairs(list) do
                local e = Cure.Decode(s)
                if e then
                    local key = C.Key(e.x, e.y, e.z)
                    addEntry(key, e)
                    queue:add(key, Cure.NextDue(e, e.last, nil))
                    loaded = loaded + 1
                end
            end
        end
        dirty[rk] = nil
    end
    if loaded > 0 then print(('[d8-concrete] %d curing blocks loaded.'):format(loaded)) end
end

-- =============================================================================
-- Curing
-- =============================================================================
local function expectedName(e)
    return e.mode == 'standin' and e.wet or e.name
end

local function sameName(a, b)
    return type(a) == 'string' and type(b) == 'string' and a:lower() == b:lower()
end

--- The paint names of the textured stages ('wet', 'drying'): the resource's texture when it is registered, else the
--- fallback paint of the game.
local TEXTURES = {
    wet = { name = 'd8_wet_concrete', cfg = 'WetTexture', fallback = 'WetFallback', default = 'Concrete_dark_grey' },
    drying = { name = 'd8_drying_concrete', cfg = 'DryingTexture', fallback = 'DryingFallback', default = 'Concrete_grey' },
}
local texturePaint = {}
local function registerTexture(key)
    local t = TEXTURES[key]
    texturePaint[key] = C.Cfg(t.fallback, t.default)
    local reg = rawget(_G, 'RegisterBlockTexture')
    local files = C.Cfg(t.cfg, nil)
    if not reg or type(files) ~= 'table' or type(files.diffuse) ~= 'string' then return end
    local ok, id, why = pcall(reg, t.name, { diffuse = files.diffuse, normal = files.normal, specular = files.specular, base = 'Concrete' })
    if ok and id then
        texturePaint[key] = t.name
        print(('[d8-concrete] %s concrete texture is paint %s (%s)'):format(key, tostring(id), t.name))
    else
        warnOnce('tex:' .. key, key .. ' concrete texture not added (' .. tostring(ok and why or id) .. '): it uses ' .. tostring(texturePaint[key]))
    end
end
local function registerTextures() for key in pairs(TEXTURES) do registerTexture(key) end end

--- The stage's look: its paint, or the block's own texture (nil). Needs SetBlockPaint (Day8Core 0.7.180).
local function paint(e, which)
    if not C.Cfg('PaintStages', true) then return end
    if TEXTURES[which] then
        if texturePaint[which] == nil then registerTexture(which) end
        which = texturePaint[which]
    end
    local set = rawget(_G, 'SetBlockPaint')
    if not set then
        warnOnce('paint', 'This Day8Core has no SetBlockPaint (0.7.180 or newer): curing concrete keeps its texture.')
        return
    end
    local ok, done, why = pcall(set, e.x, e.y, e.z, which)
    if ok and not done and which ~= nil then warnOnce('paint:' .. tostring(which), 'paint ' .. tostring(which) .. ': ' .. tostring(why)) end
end

local function weaknessAsDamage() return C.Cfg('WeaknessAsDamage', false) == true end

--- Sets the stage's weakness (damage mode, when WeaknessAsDamage is on) and its look. Stand-ins keep their own hit
--- points.
local function applyStage(e, st, idx)
    local stage = C.Stages()[idx]
    if stage then paint(e, stage.paint) end
    if e.mode == 'damage' and weaknessAsDamage() and stage and (tonumber(st.maxDamage) or 0) > 0 then
        local d, weakness = Cure.StageDamage(st.damage, e.wd, st.maxDamage, stage.strength)
        local ok, done = pcall(SetBlockDamage, e.x, e.y, e.z, d)
        if ok and done then e.wd = weakness end
    end
    e.stage = idx
end

--- Cured: full strength (hits taken while curing stay), the real block back for stand-ins.
local function finish(e, st)
    if e.mode == 'standin' then
        local info = typeInfo(e.name)
        local share = 0
        if (tonumber(st.maxDamage) or 0) > 0 then share = (tonumber(st.damage) or 0) / st.maxDamage end
        local damage = info and math.floor(share * (info.maxDamage or 0)) or 0
        pcall(SetBlock, e.x, e.y, e.z, e.name, { rotation = st.rotation or 0, damage = damage })
    else
        if (e.wd or 0) > 0 then
            local hits = math.max(0, (tonumber(st.damage) or 0) - (e.wd or 0))
            pcall(SetBlockDamage, e.x, e.y, e.z, hits)
        end
        paint(e, nil)
    end
end

--- Brings one entry up to now: progress, stage change, cure, next due time.
local function process(key, t)
    local e = entries[key]
    if not e then return end
    queue:remove(key)
    local progress = Cure.Advance(e, t, rainCounter(e.biome, t), rainEnabled() and e.biome ~= nil and isExposed(e), rainRate())
    markDirty(e)
    local st = blockState(e.x, e.y, e.z)
    if st == nil then
        -- Chunk not loaded: the time still counts, the block changes when it is back.
        queue:add(key, t + math.max(1, math.floor(tonumber(C.Sub('Tick', 'RetryMinutes', 30)) or 30)))
        return
    end
    if st.isAir or not sameName(st.name, expectedName(e)) then
        drop(key)
        return
    end
    if progress >= 1 then
        drop(key)
        finish(e, st)
        return
    end
    local idx = C.StageIndex(progress)
    if idx ~= e.stage then applyStage(e, st, idx) end
    schedule(key, e, t)
end

local function start(source, b)
    local need = math.floor((tonumber(C.Cfg('CureHours', 24)) or 24) * 60)
    if need <= 0 then return end
    local key = C.Key(b.x, b.y, b.z)
    if entries[key] then return end
    if tracked >= (tonumber(C.Cfg('MaxTracked', 40000)) or 40000) then
        warnOnce('max', 'MaxTracked reached: new concrete cures at once until older blocks are done.')
        return
    end
    local rk = Cure.RegionKey(b.x, b.y, b.z)
    if (regionCount[rk] or 0) >= (tonumber(C.Cfg('MaxPerRegion', 600)) or 600) then
        warnOnce('region:' .. rk, 'MaxPerRegion reached in ' .. rk .. ': more concrete there cures at once.')
        return
    end
    local t = now()
    local e = {
        x = math.floor(b.x), y = math.floor(b.y), z = math.floor(b.z),
        name = b.name, need = need, done = 0, last = t,
        biome = biomeAt(b.x, b.z), stage = 1, wd = 0, fin = false, mode = 'damage',
    }
    e.r0 = rainCounter(e.biome, t) or 0

    local wet = C.WetFor(b.name)
    if wet and typeInfo(wet) then
        local ok, done = pcall(SetBlock, e.x, e.y, e.z, wet, { rotation = tonumber(b.rotation) or 0 })
        if ok and done then
            e.mode = 'standin'
            e.wet = (typeInfo(wet) or {}).name or wet
        end
    elseif wet then
        warnOnce('wet:' .. wet, 'Wet stand-in block ' .. wet .. ' does not exist in this game; using damage instead.')
    end

    if e.mode == 'damage' then
        local st = blockState(e.x, e.y, e.z)
        if not st or st.isAir or not sameName(st.name, b.name) or (tonumber(st.maxDamage) or 0) <= 0 then return end
        local first = C.Stages()[1]
        if weaknessAsDamage() then
            local d, weakness = Cure.StageDamage(st.damage, 0, st.maxDamage, first.strength)
            local ok, done = pcall(SetBlockDamage, e.x, e.y, e.z, d)
            if not ok or not done then return end
            e.wd = weakness
        end
        paint(e, first.paint)
    else
        paint(e, (C.Stages()[1] or {}).paint)
    end

    addEntry(key, e)
    schedule(key, e, t)
end

-- =============================================================================
-- Events
-- =============================================================================
AddEventHandler('blockPlaced', function(source, b)
    if not available or type(b) ~= 'table' or type(b.name) ~= 'string' then return end
    local key = C.Key(b.x, b.y, b.z)
    local e = entries[key]
    if e then
        if sameName(b.name, expectedName(e)) then return end
        drop(key)   -- replaced or upgraded while curing
    end
    if (tonumber(source) or 0) == 0 and C.Cfg('OnlyPlayerPlacements', true) ~= false then return end
    if C.IsConcrete(b.name) then start(source, b) end
end)

AddEventHandler('blockDestroyed', function(source, b)
    if not available or type(b) ~= 'table' then return end
    drop(C.Key(b.x, b.y, b.z))
end)

-- =============================================================================
-- Tooltip and finishing tool
-- =============================================================================
local function playerPos(source)
    local p = GetPlayer(source)
    if p and p.position and (p.position.x ~= 0 or p.position.y ~= 0 or p.position.z ~= 0) then return p.position end
    return nil
end

local function info(key)
    local e = entries[key]
    if not e then return nil end
    local t = now()
    local due = queue:dueOf(key)
    if due and due <= t then process(key, t) end
    e = entries[key]
    if not e then return nil end
    -- A projection to now that does not change the entry.
    local view = { need = e.need, done = e.done, last = e.last, r0 = e.r0 }
    local raining = rainedOn(e)
    local progress = Cure.Advance(view, t, rainCounter(e.biome, t), raining, rainRate())
    local stage = C.Stages()[C.StageIndex(progress)] or {}
    local left = Cure.Remaining(view, raining and rainRate() or nil)
    return {
        curing = true,
        x = e.x, y = e.y, z = e.z,
        label = C.PrettyName(e.name),
        stage = stage.label or 'Curing',
        percent = math.floor(progress * 100),
        remaining = left and C.FormatMinutes(left) or 'stopped',
        raining = raining,
        finished = e.fin == true,
        canFinish = C.Sub('Finishing', 'Enabled', true) ~= false and not e.fin,
    }
end

RegisterNetEvent('d8-concrete:query', {
    rate = 4,
    burst = 8,
    maxBytes = 96,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    local source = source
    if not available then return end
    local key = C.Key(x, y, z)
    -- Only about a block the player can look at: no map of curing concrete (where people build) for a game that asks.
    local pos = playerPos(source)
    local reach = (tonumber(C.Sub('Tooltip', 'MaxDistance', 5.0)) or 5.0) + 3
    local dx, dy, dz = pos and pos.x - (math.floor(x) + 0.5), pos and pos.y - (math.floor(y) + 0.5), pos and pos.z - (math.floor(z) + 0.5)
    local near = pos ~= nil and dx * dx + dy * dy + dz * dz <= reach * reach
    TriggerClientEvent('d8-concrete:info', source, (near and info(key)) or { curing = false, x = math.floor(x), y = math.floor(y), z = math.floor(z) })
end)

local function applyFinish(source, key)
    local e = entries[key]
    if not e or e.fin then return end
    local t = now()
    Cure.Advance(e, t, rainCounter(e.biome, t), rainEnabled() and e.biome ~= nil and isExposed(e), rainRate())
    local share = C.Clamp(C.Sub('Finishing', 'Speedup', 0.5), 0, 1)
    e.done = math.min(e.need, e.done + (e.need - e.done) * share)
    e.fin = true
    markDirty(e)
    process(key, t)
    notify(source, 'Concrete finished: it cures faster now.', 'success')
    local data = info(key)
    if data then TriggerClientEvent('d8-concrete:info', source, data) end
end

local function hasAnyItem(source, items, i, cb)
    local item = items[i]
    if not item then cb(nil) return end
    local ok = pcall(GetItemCount, source, item, function(count)
        if (tonumber(count) or 0) > 0 then cb(item) else hasAnyItem(source, items, i + 1, cb) end
    end)
    if not ok then hasAnyItem(source, items, i + 1, cb) end
end

RegisterNetEvent('d8-concrete:finish', {
    rate = 1,
    burst = 3,
    maxBytes = 96,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    local source = source
    if not available or C.Sub('Finishing', 'Enabled', true) == false then return end
    local nowMs = GetGameTimer()
    if finishCooldown[source] and nowMs - finishCooldown[source] < 1000 then return end
    finishCooldown[source] = nowMs
    local key = C.Key(x, y, z)
    local e = entries[key]
    if not e then
        notify(source, 'That concrete is not curing.', 'info')
        return
    end
    if e.fin then
        notify(source, 'This concrete was already finished.', 'info')
        return
    end
    local pos = playerPos(source)
    local maxD = (tonumber(C.Sub('Finishing', 'MaxDistance', 4.0)) or 4.0) + 1.5
    if not pos then return end
    local dx, dy, dz = pos.x - (e.x + 0.5), (pos.y + 1.0) - (e.y + 0.5), pos.z - (e.z + 0.5)
    if dx * dx + dy * dy + dz * dz > maxD * maxD then
        notify(source, 'Get closer to the concrete.', 'error')
        return
    end
    local items = C.Sub('Finishing', 'Items', {})
    local function afterTool()
        local consume = C.Sub('Finishing', 'Consume', nil)
        if type(consume) == 'table' and type(consume.item) == 'string' and (tonumber(consume.count) or 0) > 0 then
            local ok = pcall(TakeItem, source, consume.item, math.floor(consume.count), function(took, why)
                if took then
                    applyFinish(source, key)
                else
                    notify(source, ('You need %dx %s to finish concrete.'):format(math.floor(consume.count), consume.item), 'error')
                end
            end)
            if not ok then notify(source, 'Finishing is not set up right (unknown item ' .. consume.item .. ').', 'error') end
        else
            applyFinish(source, key)
        end
    end
    if type(items) ~= 'table' or #items == 0 then
        afterTool()
        return
    end
    hasAnyItem(source, items, 1, function(found)
        if found then
            afterTool()
        else
            notify(source, 'You need a finishing tool: ' .. table.concat(items, ', ') .. '.', 'error')
        end
    end)
end)

-- =============================================================================
-- Admin
-- =============================================================================
local function isAdmin(source)
    local ace = C.Cfg('AdminAce', 'd8concrete.admin')
    if type(ace) == 'string' and ace ~= '' then
        local ok, allowed = pcall(IsPlayerAceAllowed, source, ace)
        if ok and allowed then return true end
    end
    local p = GetPlayer(source)
    return p ~= nil and p.isAdmin == true
end

local function cureNow(key)
    local e = entries[key]
    if not e then return false end
    e.done = e.need
    process(key, now())
    return entries[key] == nil
end

RegisterNetEvent('d8-concrete:admin', {
    rate = 2,
    burst = 4,
    maxBytes = 128,
    args = { 'string', 'table?' },
}, function(sub, pos)
    local source = source
    if not isAdmin(source) then
        notify(source, 'Only admins may do that.', 'error')
        return
    end
    if sub == 'stats' then
        local biomes = 0
        for _ in pairs(biomesInUse) do biomes = biomes + 1 end
        notify(source, ('%d blocks curing (%d in the queue, %d biomes). Curing is %s.'):format(tracked, queue.count, biomes, available and 'on' or 'off'), 'info')
    elseif sub == 'cure' and type(pos) == 'table' and tonumber(pos.x) then
        local ok = cureNow(C.Key(pos.x, pos.y, pos.z))
        notify(source, ok and 'Cured.' or 'That block is not curing (or its chunk is not loaded).', ok and 'success' or 'info')
    elseif sub == 'cureall' then
        local keys = {}
        for key in pairs(entries) do keys[#keys + 1] = key end
        local cured = 0
        for _, key in ipairs(keys) do
            if cureNow(key) then cured = cured + 1 end
        end
        notify(source, ('Cured %d blocks; %d wait for their chunk to load.'):format(cured, tracked), 'success')
    else
        notify(source, 'Use /concrete stats, /concrete cure (look at a block) or /concrete cureall.', 'info')
    end
end)

-- =============================================================================
-- Threads and lifecycle
-- =============================================================================
CreateThread(function()
    Wait(500)
    available = checkNatives()
    if not available then return end
    loadAll()
    lastRainSample = now()
    while true do
        Wait(math.max(500, tonumber(C.Sub('Tick', 'IntervalMs', 3000)) or 3000))
        local t = now()
        local keys = queue:popDue(t, math.max(1, tonumber(C.Sub('Tick', 'MaxPerTick', 200)) or 200))
        for _, key in ipairs(keys) do
            local ok, err = pcall(process, key, t)
            if not ok then
                print('[d8-concrete] ' .. tostring(err))
                drop(key)
            end
        end
    end
end)

-- Biome rain: a counter of rain minutes per biome that has curing blocks.
CreateThread(function()
    Wait(1000)
    while true do
        Wait(math.max(5, tonumber(C.Sub('Rain', 'SampleSeconds', 30)) or 30) * 1000)
        if available and rainEnabled() and type(rawget(_G, 'GetBiomeWeather')) == 'function' then
            local t = now()
            local step = lastRainSample and math.max(0, t - lastRainSample) or 0
            lastRainSample = t
            local minRain = C.Clamp(C.Sub('Rain', 'MinRain', 0.2), 0, 1)
            for biome in pairs(biomesInUse) do
                if rainingNow[biome] and step > 0 then
                    rainCounters[biome] = (rainCounters[biome] or 0) + step
                    rainDirty = true
                end
                local ok, w = pcall(GetBiomeWeather, biome)
                rainingNow[biome] = ok and type(w) == 'table' and (tonumber(w.rain) or 0) >= minRain
            end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(math.max(1000, tonumber(C.Sub('Tick', 'SaveIntervalMs', 5000)) or 5000))
        if available then saveDirty() end
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() and available then saveDirty() end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then finishCooldown[src] = nil end
end)

-- =============================================================================
-- Exports
-- =============================================================================
exports('IsCuring', function(x, y, z)
    return entries[C.Key(x, y, z)] ~= nil
end)

exports('GetCuringInfo', function(x, y, z)
    return info(C.Key(x, y, z))
end)

exports('CureNow', function(x, y, z)
    return cureNow(C.Key(x, y, z))
end)

exports('GetTrackedCount', function()
    return tracked
end)

-- The wet texture is registered as the resource starts (players get it when they join).
CreateThread(function() Wait(0); registerTextures() end)
