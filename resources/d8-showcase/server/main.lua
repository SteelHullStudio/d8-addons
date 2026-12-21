-- d8-showcase server: who may run the showcase, and everything a scene changes in the shared world (teleport,
-- clock, weather, placed blocks, parked vehicles, the player kept safe). All of it is put back when the run ends,
-- when the player leaves and when this resource stops.

local sessions = {}   -- source -> session
local RES = GetCurrentResourceName()

local function cfg(name, default)
    local v = Config and Config[name]
    if v == nil then return default end
    return v
end

local function log(msg) print('[d8-showcase] ' .. msg) end

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end

local function allowed(source)
    if source == 0 then return true end
    local p = GetPlayer(source)
    if p and p.isAdmin then return true end
    local ok, res = pcall(IsPlayerAceAllowed, source, cfg('Ace', 'd8showcase.run'))
    return ok and res == true
end

local function present(name)
    if type(name) ~= 'string' or name == '' then return false end
    local state = native('GetResourceState')
    if state then
        local ok, st = pcall(state, name)
        if ok and type(st) == 'string' then return st == 'started' end
    end
    local ok, text = pcall(LoadResourceFile, name, 'resource.lua')
    return ok and text ~= nil
end

local function playerPos(source)
    local p = GetPlayer(source)
    if p and p.position and (p.position.x ~= 0 or p.position.z ~= 0) then return p.position end
    if p and p.entityId and p.entityId >= 0 then
        local ok, v = pcall(GetEntityCoords, p.entityId)
        if ok then return v end
    end
    return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- Ground: the first free block above solid ground at (x, z) (the y a player's feet stand on)
-- ---------------------------------------------------------------------------------------------------------------
local tidy   -- defined with the scene steps below; prepare uses it
local layRailBed   -- defined with the railway step below
local d8WeatherPreset   -- defined with the scene steps below

local function isAir(name)
    return name == nil or name == 'air' or name == 'Air'
end

local function groundAt(x, z)
    x, z = math.floor(x), math.floor(z)
    local th = 0
    local tf = native('GetTerrainHeight')
    if tf then
        local ok, h = pcall(tf, x + 0.5, z + 0.5)
        if ok and type(h) == 'number' then th = h end
    end
    local gb = native('GetBlock')
    if gb and th > 2 then
        local start = math.floor(th) - 3
        local below = nil
        for y = start, start + 12 do
            local ok, b = pcall(gb, x, y, z)
            if not ok or b == nil then break end      -- chunk not loaded
            local air = isAir(b.name)
            if air and below == false then return y end
            below = air
        end
    end
    if th > 2 then return math.floor(th + 0.5) end
    return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- Restore
-- ---------------------------------------------------------------------------------------------------------------
-- Blocks that could not be put back (the player left mid-run, a crash: nobody is near, so that part of the world is
-- not loaded and SetBlock fails) are kept on disk and put back at the next run, when the area is loaded again.
local PENDING_KEY = 'pendingRestore'
local function kvpGet(k) local f = native('GetResourceKvp') if not f then return nil end local ok, v = pcall(f, k) return ok and v or nil end
local function kvpSet(k, v) local f = native('SetResourceKvp') if f then pcall(f, k, v) end end
local function rememberRestore(x, y, z, name)
    local list = kvpGet(PENDING_KEY)
    if type(list) ~= 'table' then list = {} end
    if #list < 20000 then list[#list + 1] = { x = x, y = y, z = z, name = name or 'air' } end
    kvpSet(PENDING_KEY, list)
end

local function putBack(x, y, z, name)
    local setBlock = native('SetBlock')
    if not setBlock then return false end
    local ok, done = pcall(setBlock, x, y, z, name or 'air', { force = true })
    if ok and done ~= false then return true end
    rememberRestore(x, y, z, name)
    return false
end

-- Put back what earlier runs could not; what still fails stays for the next time.
local function applyPendingRestores()
    local list = kvpGet(PENDING_KEY)
    if type(list) ~= 'table' or #list == 0 then return 0 end
    local setBlock = native('SetBlock')
    if not setBlock then return 0 end
    local left, done = {}, 0
    for _, b in ipairs(list) do
        local ok, r = pcall(setBlock, b.x, b.y, b.z, b.name or 'air', { force = true })
        if ok and r ~= false then done = done + 1 else left[#left + 1] = b end
    end
    kvpSet(PENDING_KEY, #left > 0 and left or nil)
    if done > 0 then log(('put back %d block(s) an earlier run could not (%d still waiting)'):format(done, #left)) end
    return done
end

local function clearScene(s)
    for i = #s.blocks, 1, -1 do
        local b = s.blocks[i]
        if b.painted then
            local paint = native('SetBlockPaint')
            if paint then pcall(paint, b.x, b.y, b.z, nil) end
        end
        if not putBack(b.x, b.y, b.z, b.old or 'air') then
            log(('could not put back the block at %d %d %d now; it is put back at the next run'):format(b.x, b.y, b.z))
        end
    end
    s.blocks = {}
    for _, id in ipairs(s.vehicles) do pcall(DeleteVehicle, id) end
    s.vehicles = {}
end

local takeUpRailway   -- below, with ops.railway

local function finish(source, why)
    local s = sessions[source]
    if not s then return end
    sessions[source] = nil
    clearScene(s)
    if s.studioBlocks then
        for i = #s.studioBlocks, 1, -1 do
            local b = s.studioBlocks[i]
            putBack(b.x, b.y, b.z, b.old or 'air')
        end
        s.studioBlocks = nil
    end
    takeUpRailway(s)
    local unzone = native('ClearBlockGravityZone')
    if unzone then pcall(unzone, 'studio') end
    if s.weather then
        local clear = native('ClearBiomeWeather')
        if clear then pcall(clear) end
        if s.d8weather then pcall(function() exports['d8-weather']:ResetWeather('all') end) end
    end
    if s.time then
        local set = native('SetWorldTimeOfDay')
        if set then
            -- back to the time of day the run started at (the same day)
            local day, hour, minute = s.time.day, s.time.hour, s.time.minute
            pcall(set, hour, minute, day)
        end
    end
    if s.safe then pcall(SetPlayerSafe, source, false) end
    if s.startPos and GetPlayer(source) then
        pcall(SetPlayerPosition, source, { x = s.startPos.x, y = s.startPos.y + 0.5, z = s.startPos.z })
    end
    log(('run of %s ended (%s)'):format(GetPlayerName(source) or tostring(source), why or 'done'))
end

-- ---------------------------------------------------------------------------------------------------------------
-- Steps a scene asks for
-- ---------------------------------------------------------------------------------------------------------------
local ops = {}

-- The showcase's weather names and d8-weather's presets (d8-weather 0.1.3 exports ApplyPreset / ResetWeather).
local D8_WEATHER_PRESETS = { clear = 'clear', soft = 'clear', storm = 'storm', blizzard = 'blizzard', fog = 'fog', night = 'aurora' }
d8WeatherPreset = function(name)
    local state = native('GetResourceState')
    if not (state and state('d8-weather') == 'started') then return nil end
    local ok, has = pcall(function() return exports['d8-weather'].ApplyPreset ~= nil end)
    if not ok or not has then return nil end
    return (cfg('WeatherD8Presets', nil) or D8_WEATHER_PRESETS)[name]
end

function ops.prepare(source, s, d)
    if type(d.pos) == 'table' then
        local ok, done, why = pcall(SetPlayerPosition, source, { x = d.pos.x, y = d.pos.y, z = d.pos.z }, tonumber(d.heading))
        if not ok or done == false then return false, 'teleport: ' .. tostring(why or done) end
        tidy(d.pos.x, d.pos.y, d.pos.z)
    end
    if type(d.time) == 'table' then
        local set = native('SetWorldTimeOfDay')
        if not set then return false, 'this Day8Core has no SetWorldTimeOfDay' end
        if not s.time then
            local day, hour, minute = GetWorldTime()
            s.time = { day = day, hour = hour, minute = minute }
        end
        local ok, done, why = pcall(set, tonumber(d.time[1]) or 12, tonumber(d.time[2]) or 0)
        if not ok or done == false then return false, 'time: ' .. tostring(why or done) end
    end
    if type(d.weather) == 'string' then
        local preset = (cfg('Weather', {}) or {})[d.weather]
        local set = native('SetBiomeWeather')
        if preset and set then
            -- a high priority holds it while a weather resource on the server keeps setting its own (Day8Core 0.7.175)
            -- clear or soft weather: weather events of a weather resource (a storm rolling in) would darken the shot;
            -- they are stopped, and the resource starts new ones later as it always does
            if d.weather == 'clear' or d.weather == 'soft' then
                local state = native('GetResourceState')
                if state and state('d8-weather') == 'started' then
                    pcall(function()
                        local w = exports['d8-weather']
                        for _, ev in ipairs(w:GetActiveEvents() or {}) do w:StopWeatherEvent(ev.id) end
                    end)
                end
            end
            -- With d8-weather on the server its own preset sets the sky: biome weather, atmosphere (clouds, fog, view
            -- distance) and phenomena such as the aurora together. Only its values make a real blizzard; the showcase
            -- then holds just the temperature, so a storm does not frost the screen of a player in light clothes.
            local d8preset = d8WeatherPreset(d.weather)
            local held = {}
            if d8preset then
                held.temp = preset.temp
                if d.weather == 'clear' or d.weather == 'soft' then for k, v in pairs(preset) do held[k] = v end end
            else
                for k, v in pairs(preset) do held[k] = v end
            end
            held.priority = preset.priority or 1000
            for _, biome in ipairs(cfg('Biomes', { 'pine_forest' })) do
                if d8preset then pcall(function() exports['d8-weather']:ApplyPreset(biome, d8preset) end) end
                local clear = native('ClearBiomeWeather')
                if clear then pcall(clear, biome) end
                if next(held) ~= nil then pcall(set, biome, held) end
            end
            s.weather = true
            s.d8weather = s.d8weather or d8preset ~= nil
            local get = native('GetBiomeWeather')
            if get then
                local ok, w = pcall(get, (cfg('Biomes', { 'pine_forest' }))[1])
                if ok and type(w) == 'table' then
                    log(('weather %s%s: rain %.2f snow %.2f cloud %.0f fog %.2f temp %.0f'):format(d.weather,
                        d8preset and (' (d8-weather ' .. d8preset .. ')') or '', w.rain or 0, w.snow or 0, w.cloud or 0, w.fog or 0, w.temp or 0))
                end
            end
        end
    end
    return true
end

-- Zombies, animals, dropped items, backpacks and loot bags around the scene go, so nothing walks into a shot.
-- Players, traders and vehicles are never touched (RemoveEntity refuses them anyway).
local TIDY_KINDS = { 'zombie', 'animal', 'item', 'backpack', 'lootbag' }
tidy = function(x, y, z, radius)
    local list, remove = native('GetEntitiesInArea'), native('RemoveEntity')
    if not (list and remove) then return 0 end
    local ok, found = pcall(list, { x = x, y = y, z = z }, radius or cfg('TidyRadius', 45), TIDY_KINDS)
    if not ok or type(found) ~= 'table' then return 0 end
    local n = 0
    for _, e in ipairs(found) do
        local done = pcall(remove, e.id)
        if done then n = n + 1 end
    end
    return n
end

function ops.tidy(source, s, d)
    local p = d.pos or playerPos(source)
    if type(p) ~= 'table' then return true, nil, { removed = 0 } end
    return true, nil, { removed = tidy(tonumber(p.x) or 0, tonumber(p.y) or 0, tonumber(p.z) or 0, tonumber(d.radius)) }
end

-- The studio: a raised concrete floor with three backdrop walls, built once per run (a loop of SetBlock) and taken
-- down again when the run ends. Zombies cannot reach it and the walls give every product the same background.
local function studioOrigin(dx, dz)
    local st = cfg('Studio', {})
    local place = cfg('Places', {})[st.place or 'stage'] or {}
    -- dx, dz: a studio beside the usual one (d8-tour gives every visitor a studio of their own)
    local x = math.floor((tonumber(st.x or place.x) or 0) + (tonumber(dx) or 0))
    local z = math.floor((tonumber(st.z or place.z) or 0) + (tonumber(dz) or 0))
    local g = groundAt(x, z)
    if not g then return nil, 'the ground under the studio is not loaded yet' end
    return { x = x, y = g + (tonumber(st.lift) or 40), z = z }
end

function ops.near(source, s, d)
    local st = cfg('Studio', {})
    local place = cfg('Places', {})[st.place or 'stage'] or {}
    local x, z = tonumber(st.x or place.x) or 0, tonumber(st.z or place.z) or 0
    local y = groundAt(x, z)
    if not y then
        local tf = native('GetTerrainHeight')
        local ok, h = pcall(tf or function() return nil end, x + 0.5, z + 0.5)
        y = (ok and type(h) == 'number' and h > 2) and math.floor(h + 1) or 80
    end
    local ok, done, why = pcall(SetPlayerPosition, source, { x = x + 0.5, y = y + 0.5, z = z + 0.5 })
    if not ok or done == false then return false, 'teleport: ' .. tostring(why or done) end
    return true
end

-- Builds the studio at o for session s; zoneName is its no-gravity zone ('studio' for a run, one per key for d8-tour).
local function buildStudio(s, o, zoneName)
    local setBlock, getBlock = native('SetBlock'), native('GetBlock')
    if not setBlock then return false, 'this Day8Core has no SetBlock' end
    local st = cfg('Studio', {})
    local W, D, H = tonumber(st.width) or 17, tonumber(st.depth) or 13, tonumber(st.height) or 8
    local floor, wall = st.floor or 'concreteShapes:cube', st.wall or 'concreteShapes:cube'
    local x0, x1 = o.x - math.floor(W / 2), o.x + math.floor(W / 2)
    local z0, z1 = o.z - math.floor(D / 2), o.z + math.floor(D / 2)
    -- First clean the studio's air: what earlier runs could not put back, and anything else left floating there (a
    -- run cut short by a crash). Terrain and trees are left alone. Also the heights older versions used (SweepLifts).
    applyPendingRestores()
    if getBlock then
        local removed = 0
        local lifts = { tonumber(st.lift) or 40 }
        for _, l in ipairs(st.SweepLifts or st.sweepLifts or { 40 }) do if tonumber(l) and tonumber(l) ~= lifts[1] then lifts[#lifts + 1] = tonumber(l) end end
        for _, lift in ipairs(lifts) do
            local by = o.y - (tonumber(st.lift) or 40) + lift
            for x = x0 - 2, x1 + 2 do for z = z0 - 2, z1 + 2 do for y = by - 3, by + H + 3 do
                local ok, b = pcall(getBlock, x, y, z)
                local n = ok and b and b.name
                if n and not isAir(n) then
                    local low = n:lower()
                    if not (low:find('^terr') or low:find('tree') or low:find('^plant') or low:find('grass') or low:find('bush')) then
                        if pcall(setBlock, x, y, z, 'air', { force = true }) then removed = removed + 1 end
                    end
                end
            end end end
        end
        if removed > 0 then log(('studio: %d leftover block(s) from earlier runs removed'):format(removed)) end
    end
    -- a floating studio needs no support: no block gravity in its box (and a little around it)
    local zone = native('SetBlockGravityZone')
    if zone then pcall(zone, zoneName, { min = { x = x0 - 2, y = o.y - 3, z = z0 - 2 }, max = { x = x1 + 2, y = o.y + H + 3, z = z1 + 2 } }) end
    s.zone = zoneName
    s.studioBlocks = {}
    local wanted, firstWhy = 0, nil
    local function put(x, y, z, name)
        wanted = wanted + 1
        local old = 'air'
        if getBlock then local ok, b = pcall(getBlock, x, y, z); if ok and b and not isAir(b.name) then old = b.name end end
        local ok, done, why = pcall(setBlock, x, y, z, name, { force = true })
        if ok and done ~= false then s.studioBlocks[#s.studioBlocks + 1] = { x = x, y = y, z = z, old = old }
        elseif not firstWhy then firstWhy = tostring(ok and (why or done) or done) end
    end
    if (st.style or 'sky') == 'box' then
        for x = x0, x1 do for z = z0, z1 do put(x, o.y - 1, z, floor) end end            -- the floor
        for x = x0, x1 do for y = o.y, o.y + H - 1 do put(x, y, z1, wall) end end        -- the back wall (north)
        for z = z0, z1 - 1 do for y = o.y, o.y + H - 1 do put(x0, y, z, wall) end end    -- the side wall (west)
        for z = z0, z1 - 1 do for y = o.y, o.y + H - 1 do put(x1, y, z, wall) end end    -- the side wall (east)
    else
        -- the sky studio: nothing but the view; products float in the zone without gravity, and the player stands
        -- on one block far behind the cameras
        local sp = st.spot or { 0, 0, -18 }
        put(o.x + sp[1], o.y + sp[2] - 1, o.z + sp[3], floor)
        o.spot = sp
    end
    log(('studio built at %d %d %d (%d of %d blocks)'):format(o.x, o.y, o.z, #s.studioBlocks, wanted))
    if #s.studioBlocks < wanted then
        -- a half studio is no studio: take down what stands and say why
        local placed = #s.studioBlocks
        for i = placed, 1, -1 do local b = s.studioBlocks[i]; pcall(setBlock, b.x, b.y, b.z, b.old or 'air', { force = true }) end
        s.studioBlocks = nil
        return false, ('only %d of %d studio blocks could be placed (%s)'):format(placed, wanted, tostring(firstWhy))
    end
    s.studio = o
    return true, nil, o
end

function ops.studio(source, s, d)
    if s.studio then return true, nil, s.studio end
    local o, why = studioOrigin()
    if not o then return false, why end
    return buildStudio(s, o, 'studio')
end

function ops.ground(source, s, d)
    local y = groundAt(tonumber(d.x) or 0, tonumber(d.z) or 0)
    if not y then return false, 'the ground there is not loaded yet' end
    return true, nil, { y = y }
end

function ops.place(source, s, d)
    local placed, failed = 0, {}
    local setBlock = native('SetBlock')
    for _, b in ipairs(d.blocks or {}) do
        if not setBlock then failed[#failed + 1] = (b.name or '?') .. ' (no SetBlock in this Day8Core)' break end
        local x, y, z = math.floor(b.x), math.floor(b.y), math.floor(b.z)
        local old = nil
        local gb = native('GetBlock')
        if gb then
            local ok, cur = pcall(gb, x, y, z)
            if ok and cur then old = cur.name end
        end
        local opts = { rotation = tonumber(b.rotation) or 0, force = true }
        if b.asPlayer then opts.by = source end
        local ok, done, why = pcall(setBlock, x, y, z, b.name, opts)
        if ok and done ~= false then
            local entry = { x = x, y = y, z = z, old = (old and not isAir(old)) and old or 'air' }
            -- a paint of the game on the new block (SetBlockPaint, Day8Core 0.7.180): taken off again when it goes
            -- paint may be a list: the first that exists (a resource's texture, then a game paint)
            if b.paint then
                local paint = native('SetBlockPaint')
                local tries = type(b.paint) == 'table' and b.paint or { b.paint }
                local why = {}
                for _, p in ipairs(tries) do
                    local okp, done, err = false, false, nil
                    if paint then okp, done, err = pcall(paint, x, y, z, p) end
                    if okp and done then
                        entry.painted = true
                        if #why > 0 then log(('paint %s at %d %d %d: used %s (%s)'):format(tostring(tries[1]), x, y, z, tostring(p), table.concat(why, '; '))) end
                        break
                    end
                    why[#why + 1] = tostring(p) .. ': ' .. tostring(okp and err or done)
                end
                if not entry.painted then log(('paint at %d %d %d failed: %s'):format(x, y, z, table.concat(why, '; '))) end
            end
            s.blocks[#s.blocks + 1] = entry
            placed = placed + 1
        else
            failed[#failed + 1] = tostring(b.name) .. ': ' .. tostring(why or done)
        end
    end
    for _, v in ipairs(d.vehicles or {}) do
        local spawn = native('SpawnVehicle')
        if spawn then
            local ok, id, why = pcall(spawn, v.item, { x = v.x, y = v.y, z = v.z }, tonumber(v.heading) or 0)
            if ok and id then s.vehicles[#s.vehicles + 1] = id; placed = placed + 1
            else failed[#failed + 1] = tostring(v.item) .. ': ' .. tostring(why or id) end
        end
    end
    if #failed > 0 then log('could not place: ' .. table.concat(failed, '; ')) end
    return true, nil, { placed = placed, failed = failed }
end

-- A short railway for the d8-rails scenes, laid once per run with d8-rails' own exports and taken up when the run ends:
-- a straight line of 2 m pieces centred on (x, z) along heading, a train on it, and optionally a locomotive wreck.
-- d = { x, z, heading, pieces, consist = { 'shunter', 'minecart', ... }, lights, wreck = { fwd, right } }
local RAIL_BED = 'terrGravel'

-- Gravel one block deep under the line (a second one where the ground falls away) and air above it, three blocks wide.
-- Returns the y the track rests on and the changed blocks (to put back), or nil when the blocks cannot be read.
layRailBed = function(x, z, fx, fz, half)
    local getBlock, setBlock = native('GetBlock'), native('SetBlock')
    if not (getBlock and setBlock) then return nil end
    local top
    for i = -half, half do
        local g = groundAt(x + fx * i, z + fz * i)
        if g and (not top or g > top) then top = g end
    end
    if not top then return nil end
    local bed, seen = {}, {}
    local function put(bx, by, bz, name, onlyIntoAir)
        local key = bx .. ',' .. by .. ',' .. bz
        if seen[key] then return end
        seen[key] = true
        local old = 'air'
        local ok, b = pcall(getBlock, bx, by, bz)
        if ok and b and not isAir(b.name) then old = b.name end
        if old == name or (onlyIntoAir and old ~= 'air') then return end
        local ok2, done = pcall(setBlock, bx, by, bz, name, { force = true })
        if ok2 and done ~= false then bed[#bed + 1] = { x = bx, y = by, z = bz, old = old } end
    end
    for i = -half, half do
        for side = -1, 1 do
            -- right of the heading is (fz, -fx)
            local bx = math.floor(x + fx * i + fz * side + 0.5)
            local bz = math.floor(z + fz * i - fx * side + 0.5)
            put(bx, top - 1, bz, RAIL_BED)
            put(bx, top - 2, bz, RAIL_BED, true)
            for yy = top, top + 3 do put(bx, yy, bz, 'air') end
        end
    end
    return top, bed
end

function ops.railway(source, s, d)
    if s.railway then return true, nil, { y = s.railway.y } end
    local state = native('GetResourceState')
    if state and state('d8-rails') ~= 'started' then return false, 'd8-rails does not run on this server' end
    local rails = exports['d8-rails']
    local x, z, h = tonumber(d.x), tonumber(d.z), tonumber(d.heading) or 0
    if not x or not z then return false, 'no railway position' end
    local pieces = math.max(6, math.min(60, tonumber(d.pieces) or 24))
    local half = pieces   -- 2 m a piece: half the length in metres
    local fx, fz = math.sin(math.rad(h)), math.cos(math.rad(h))
    local height = native('GetTerrainHeight')
    -- A bed for the line: road, grass and plants lie on top of the terrain, so track laid at the terrain height ends
    -- up under the asphalt. Three blocks wide: gravel at the highest ground along the line, air above it; every
    -- block is put back when the railway is taken up.
    local y
    local bedTop, bed = layRailBed(x, z, fx, fz, half + 3)
    if bedTop then
        y = bedTop + 0.02
    else
        for i = -half, half, 4 do
            local gy = height and tonumber(height(x + fx * i, z + fz * i))
            if gy and (not y or gy > y) then y = gy end
        end
        y = (y or 62) + 0.05
    end
    local ids = {}
    local first, why = rails:PlaceManagedTrack('Track_Straight_2m', vector3(x - fx * half, y, z - fz * half), h, { snap = true, checkGround = false })
    if not first then return false, 'railway: ' .. tostring(why or 'the first piece could not be laid') end
    ids[1] = first
    local getPiece = native('GetTrackPiece')
    for _ = 2, pieces do
        local lp = getPiece and getPiece(ids[#ids])
        if not lp or not lp.connectors or not lp.connectors[2] then break end
        local nextId = rails:PlaceManagedTrack('Track_Straight_2m', lp.connectors[2].position, h, { attach = true, checkGround = false })
        if not nextId then break end
        ids[#ids + 1] = nextId
    end
    local o = { pieces = ids, y = y, bed = bed }
    s.railway = o
    local find = native('FindTrack')
    local tp = find and find(vector3(x, y, z), 4.0)
    if tp and type(d.consist) == 'table' and #d.consist > 0 then
        local train, terr = rails:SpawnManagedTrain(d.consist, tp, { lights = d.lights ~= false, fuel = 600 })
        if train then o.train = train else log('railway: no train: ' .. tostring(terr)) end
    end
    if type(d.wreck) == 'table' then
        local wf, wr = tonumber(d.wreck.fwd) or 0, tonumber(d.wreck.right) or -12
        local wx, wz = x + fx * wf + fz * wr, z + fz * wf - fx * wr
        local wy = height and tonumber(height(wx, wz)) or y
        local ok = rails:SpawnWreck({ id = 'showcase-wreck', pos = { x = wx, y = wy, z = wz }, yaw = h })
        if ok then o.wreck = 'showcase-wreck' end
    end
    log(('railway: %d pieces, train %s'):format(#ids, tostring(o.train)))
    return true, nil, { y = y, pieces = #ids, train = o.train }
end

takeUpRailway = function(s)
    local o = s.railway
    if not o then return end
    s.railway = nil
    local rails = exports['d8-rails']
    pcall(function()
        if o.train then rails:DeleteManagedTrain(o.train) end
        if o.wreck then rails:RemoveWreck(o.wreck) end
        for i = #o.pieces, 1, -1 do rails:RemoveManagedTrack(o.pieces[i]) end
    end)
    -- the bed after the track: the ground the railway was laid on comes back as it was
    for i = #(o.bed or {}), 1, -1 do
        local b = o.bed[i]
        putBack(b.x, b.y, b.z, b.old)
    end
end

function ops.clear(source, s, d)
    clearScene(s)
    return true
end

-- ---------------------------------------------------------------------------------------------------------------
-- For d8-tour: the same building blocks for visitors who watch a guided tour instead of an admin who takes pictures.
-- Everything is keyed by a name the caller picks (a studio of one visitor, a scene several visitors share), never by
-- a player, and nothing here touches a player, the clock or the weather: the caller decides what happens where.
-- ---------------------------------------------------------------------------------------------------------------
local keyed = {}

local function keyedSession(key)
    key = tostring(key)
    local s = keyed[key]
    if not s then
        s = { blocks = {}, vehicles = {}, key = key }
        keyed[key] = s
    end
    return s
end

local function endKeyed(key)
    key = tostring(key)
    local s = keyed[key]
    if not s then return false end
    keyed[key] = nil
    clearScene(s)
    if s.studioBlocks then
        for i = #s.studioBlocks, 1, -1 do
            local b = s.studioBlocks[i]
            putBack(b.x, b.y, b.z, b.old or 'air')
        end
        s.studioBlocks = nil
    end
    takeUpRailway(s)
    if s.zone then
        local unzone = native('ClearBlockGravityZone')
        if unzone then pcall(unzone, s.zone) end
    end
    return true
end

-- The scene definitions and places, as plain data.
exports('GetScene', function(id) return cfg('Scenes', {})[tostring(id)] end)
exports('GetPlaces', function() return cfg('Places', {}) end)
exports('GetStudio', function() return cfg('Studio', {}) end)
-- The y a player's feet stand on at (x, z), or nil while that ground is not loaded.
exports('GroundAt', function(x, z) return groundAt(tonumber(x) or 0, tonumber(z) or 0) end)
-- Where a studio dx, dz from the usual one would float (nil while the ground under it is not loaded).
exports('StudioOrigin', function(dx, dz) return studioOrigin(dx, dz) end)
-- Builds the studio for key (once): returns its origin { x, y, z, spot }, or nil and why.
exports('BuildStudio', function(key, dx, dz)
    local s = keyedSession(key)
    if s.studio then return s.studio end
    local o, why = studioOrigin(dx, dz)
    if not o then return nil, why end
    local ok, err = buildStudio(s, o, 'studio:' .. s.key)
    if not ok then return nil, err end
    return s.studio
end)
-- Blocks { name, x, y, z, rotation, paint } and vehicles { item, x, y, z, heading } in world positions, kept under key
-- until ClearProps or EndKey puts the world back. Returns { placed, failed }.
exports('PlaceProps', function(key, blocks, vehicles)
    local _, why, res = ops.place(nil, keyedSession(key), { blocks = type(blocks) == 'table' and blocks or {},
        vehicles = type(vehicles) == 'table' and vehicles or {} })
    return res, why
end)
-- The showcase railway (see ops.railway) under key: returns { y, pieces, train } or nil and why.
exports('LayRailway', function(key, d)
    local ok, why, res = ops.railway(nil, keyedSession(key), type(d) == 'table' and d or {})
    if not ok then return nil, why end
    return res
end)
-- Takes the blocks and vehicles of key away (its studio and railway stay).
exports('ClearProps', function(key)
    local s = keyed[tostring(key)]
    if s then clearScene(s) end
    return true
end)
-- Everything of key goes: blocks, vehicles, studio, railway and the studio's no-gravity zone.
exports('EndKey', function(key) return endKeyed(key) end)

-- ---------------------------------------------------------------------------------------------------------------
-- Starting, stopping, requests from the runner
-- ---------------------------------------------------------------------------------------------------------------
local nextRunId = 0

local function startFor(source, what, by)
    local scenes = cfg('Scenes', {})
    local list = {}
    local rotTarget = type(what) == 'string' and what:match('^rotations%s+(.+)$')
    if rotTarget then
        -- every block of those scenes four times, at rotation 0, 1, 2 and 3 from left to right, one shot each
        local seen = {}
        for _, id in ipairs(cfg('Order', {})) do
            local sc = scenes[id]
            if sc and (id == rotTarget or sc.family == rotTarget) and (sc.place == 'studio') then
                for _, b in ipairs(sc.blocks or {}) do
                    if b.name and not seen[b.name] then seen[b.name] = true; list[#list + 1] = 'rot:' .. b.name end
                end
            end
        end
        if #list == 0 then return false, 'no studio scene or family "' .. tostring(rotTarget) .. '" with blocks' end
    elseif what == nil or what == '' or what == 'all' then
        for _, id in ipairs(cfg('Order', {})) do if scenes[id] then list[#list + 1] = id end end
    elseif scenes[what] then
        list[1] = what
    elseif what:find('%s') then
        -- several scenes and/or families at once ('/showcase d8-concrete d8-weather-fog'), in the run order,
        -- plus any manual scenes not in Order in the order typed
        local want, extra, seenExtra, unknown = {}, {}, {}, {}
        for word in what:gmatch('%S+') do
            local found = false
            for _, id in ipairs(cfg('Order', {})) do
                local sc = scenes[id]
                if sc and (id == word or sc.family == word) then want[id] = true; found = true end
            end
            if not found and scenes[word] then
                if not seenExtra[word] then seenExtra[word] = true; extra[#extra + 1] = word end
                found = true
            end
            if not found then unknown[#unknown + 1] = word end
        end
        if #unknown > 0 then return false, 'no scene or family "' .. table.concat(unknown, '", "') .. '" (see /showcase list)' end
        for _, id in ipairs(cfg('Order', {})) do if want[id] then list[#list + 1] = id end end
        for _, id in ipairs(extra) do if not want[id] then list[#list + 1] = id end end
    else
        -- a family (d8, orp, feel) runs all its scenes
        for _, id in ipairs(cfg('Order', {})) do if scenes[id] and scenes[id].family == what then list[#list + 1] = id end end
        if #list == 0 then return false, 'no scene or family "' .. tostring(what) .. '" (see /showcase list)' end
    end
    local have, skipped = {}, {}
    local run = {}
    for _, id in ipairs(list) do
        local ok = true
        for _, r in ipairs((scenes[id] or {}).requires or {}) do
            if have[r] == nil then have[r] = present(r) end
            if not have[r] then ok = false end
        end
        if ok then run[#run + 1] = id else skipped[#skipped + 1] = id end
    end
    if #run == 0 then return false, 'none of these scenes has its resource on this server' end
    if sessions[source] then
        -- a run is going on: these scenes come after it, in the same run
        log(('%s adds %d scene(s) to the run'):format(by or GetPlayerName(source) or tostring(source), #run))
        TriggerClientEvent('d8-showcase:more', source, run, skipped)
        return true
    end
    nextRunId = nextRunId + 1
    local s = { blocks = {}, vehicles = {}, startedMs = GetGameTimer(), startPos = playerPos(source), runId = nextRunId }
    sessions[source] = s
    local safe = native('SetPlayerSafe')
    if safe then
        local ok, done = pcall(safe, source, true)
        s.safe = ok and done ~= false
    end
    log(('%s starts a run of %d scene(s)%s'):format(by or GetPlayerName(source) or tostring(source), #run,
        #skipped > 0 and (' (skipped, resource not here: ' .. table.concat(skipped, ', ') .. ')') or ''))
    TriggerClientEvent('d8-showcase:begin', source, run, skipped, s.runId)
    return true
end

RegisterNetEvent('d8-showcase:request', function(what)
    local source = source
    if not allowed(source) then
        SendChatMessage(source, '[d8-showcase] you may not run the showcase')
        return
    end
    if what == 'stop' then
        finish(source, 'stopped')
        TriggerClientEvent('d8-showcase:halt', source)
        return
    end
    local ok, why = startFor(source, type(what) == 'string' and what or 'all')
    if not ok then TriggerClientEvent('d8-showcase:refused', source, why) end
end)

RegisterNetEvent('d8-showcase:op', function(id, op, data)
    local source = source
    local s = sessions[source]
    if not s then
        TriggerClientEvent('d8-showcase:opDone', source, id, false, 'no run is going on')
        return
    end
    local fn = ops[op]
    local ok, done, why, result
    if fn then
        ok, done, why, result = pcall(fn, source, s, type(data) == 'table' and data or {})
        if not ok then done, why = false, tostring(done) end
    else
        done, why = false, 'unknown step ' .. tostring(op)
    end
    TriggerClientEvent('d8-showcase:opDone', source, id, done == true, why, result)
end)

RegisterNetEvent('d8-showcase:finish', function(why, runId)
    -- a finish from an older run (a game that ends a run late) never ends the current one
    local s = sessions[source]
    if s and runId ~= nil and s.runId ~= runId then return end
    finish(source, type(why) == 'string' and why:sub(1, 80) or 'done')
end)

-- Console: showcase <player> [scene|all|stop]   (from chat, the client's own /showcase runs instead)
RegisterCommand('showcase', function(source, args)
    if source ~= 0 then
        -- only reached when the client side is not running
        if not allowed(source) then return end
        local ok, why = startFor(source, args[1] or 'all')
        if not ok then SendChatMessage(source, '[d8-showcase] ' .. why) end
        return
    end
    local who, what = args[1], args[2]
    if not who then
        print('usage: showcase <player id or name> [scene id | all | stop]')
        local ids = {}
        for _, id in ipairs(cfg('Order', {})) do ids[#ids + 1] = id end
        print('scenes: ' .. table.concat(ids, ', '))
        return
    end
    local target = tonumber(who)
    if not target or not GetPlayer(target) then
        target = nil
        for _, src in ipairs(GetPlayers()) do
            local n = GetPlayerName(src)
            if n and n:lower() == who:lower() then target = src end
        end
    end
    if not target then print('no player ' .. who) return end
    if what == 'stop' then
        finish(target, 'stopped from the console')
        TriggerClientEvent('d8-showcase:halt', target)
        return
    end
    local ok, why = startFor(target, what or 'all', 'the console')
    if not ok then print(why) end
end, { help = 'Runs the screenshot showcase in a player\'s game: showcase <player> [scene|all|stop]' })

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if sessions[src] then
        local s = sessions[src]
        s.startPos = nil
        s.safe = false
        finish(src, 'the player left')
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES then return end
    for src in pairs(sessions) do finish(src, 'the resource stopped') end
    for key in pairs(keyed) do endKeyed(key) end
end)
