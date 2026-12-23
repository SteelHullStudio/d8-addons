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
-- Worlds: a place (or a scene's origin) may name the world it was made for ({ x, z, world = 'Navezgane' }). On another
-- world a scene at such a place does not run at the place: /showcase here runs it where the admin stands.
-- ---------------------------------------------------------------------------------------------------------------
local knownWorld = nil   -- the world never changes while the server runs
local function worldName()
    if knownWorld then return knownWorld end
    local f = native('GetMapInfo')
    if not f then return nil end
    local ok, info = pcall(f)
    if ok and type(info) == 'table' and type(info.world) == 'string' and info.world ~= '' then knownWorld = info.world end
    return knownWorld
end

-- True when t (a place, an origin or a scene) belongs to no world in particular or to this one. A Day8Core that cannot
-- say which world it runs counts as the right one.
local function inThisWorld(t)
    if type(t) ~= 'table' or type(t.world) ~= 'string' or t.world == '' then return true end
    local w = worldName()
    return w == nil or w:lower() == t.world:lower()
end

-- The world a scene was made for, or nil: its own world, else the world of its origin or place (the studio floats
-- wherever it is built, so a studio scene belongs to no world unless it says so).
local function sceneWorld(sc)
    if type(sc) ~= 'table' then return nil end
    if type(sc.world) == 'string' and sc.world ~= '' then return sc.world end
    local at = sc.origin
    if type(at) ~= 'table' and sc.place and sc.place ~= 'studio' then at = cfg('Places', {})[sc.place] end
    if type(at) == 'table' and type(at.world) == 'string' and at.world ~= '' then return at.world end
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

-- The studio of a session goes: its blocks back as they were, its no-gravity zone cleared.
local function takeDownStudio(s, zoneName)
    if s.studioBlocks then
        for i = #s.studioBlocks, 1, -1 do
            local b = s.studioBlocks[i]
            putBack(b.x, b.y, b.z, b.old or 'air')
        end
        s.studioBlocks = nil
    end
    local zone = zoneName or s.zone
    if zone then
        local unzone = native('ClearBlockGravityZone')
        if unzone then pcall(unzone, zone) end
    end
    s.studio, s.zone, s.zoneBox = nil, nil, nil
end

local function finish(source, why)
    local s = sessions[source]
    if not s then return end
    sessions[source] = nil
    clearScene(s)
    takeUpRailway(s)
    takeDownStudio(s, 'studio')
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
    -- the clock and the weather are the whole server's: a server owner can keep them as they are (SetTime, SetWeather)
    if type(d.time) == 'table' and cfg('SetTime', true) ~= false then
        local set = native('SetWorldTimeOfDay')
        if not set then return false, 'this Day8Core has no SetWorldTimeOfDay' end
        if not s.time then
            local day, hour, minute = GetWorldTime()
            s.time = { day = day, hour = hour, minute = minute }
        end
        local ok, done, why = pcall(set, tonumber(d.time[1]) or 12, tonumber(d.time[2]) or 0)
        if not ok or done == false then return false, 'time: ' .. tostring(why or done) end
    end
    if type(d.weather) == 'string' and cfg('SetWeather', true) ~= false then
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

-- Zombies and animals around the scene go, so nothing walks into a shot (TidyKinds; a server used only for pictures
-- can add 'item', 'backpack' and 'lootbag': those are gone for good, so they are not tidied by default).
-- Players, traders and vehicles are never touched (RemoveEntity refuses them anyway).
local TIDY_KINDS = { 'zombie', 'animal' }
tidy = function(x, y, z, radius)
    local list, remove = native('GetEntitiesInArea'), native('RemoveEntity')
    if not (list and remove) then return 0 end
    local kinds = cfg('TidyKinds', TIDY_KINDS)
    if type(kinds) ~= 'table' or #kinds == 0 then return 0 end
    local ok, found = pcall(list, { x = x, y = y, z = z }, radius or cfg('TidyRadius', 45), kinds)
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

-- The studio: products float high above the land (style 'sky') or stand on a raised concrete floor with three backdrop
-- walls (style 'box'). Built once per run (a loop of SetBlock) and taken down again when the run ends; zombies cannot
-- reach it. Its middle is at (a /showcase here scene: above the admin), else Studio.x / Studio.z or its place.
local function studioXZ(dx, dz, at)
    local st = cfg('Studio', {})
    local bx, bz
    if type(at) == 'table' and tonumber(at.x) and tonumber(at.z) then
        bx, bz = tonumber(at.x), tonumber(at.z)
    else
        local place = cfg('Places', {})[st.place or 'stage'] or {}
        bx, bz = tonumber(st.x or place.x) or 0, tonumber(st.z or place.z) or 0
    end
    -- dx, dz: a studio beside the usual one (d8-tour gives every visitor a studio of their own)
    return math.floor(bx + (tonumber(dx) or 0)), math.floor(bz + (tonumber(dz) or 0))
end

local function studioOrigin(dx, dz, at)
    local x, z = studioXZ(dx, dz, at)
    local g = groundAt(x, z)
    if not g then return nil, 'the ground under the studio is not loaded yet' end
    return { x = x, y = g + (tonumber(cfg('Studio', {}).lift) or 40), z = z }
end

-- Where a run's studio goes: where the runner asks (a /showcase here scene: above the admin), else at its own place;
-- a place made for another world gives way to where the run started (it could even lie outside a smaller world).
-- The second value is true when the studio is not at its own place: nothing is swept away there.
local function studioAt(s, d)
    if type(d.at) == 'table' and tonumber(d.at.x) and tonumber(d.at.z) then
        return { x = tonumber(d.at.x), z = tonumber(d.at.z) }, true
    end
    local st = cfg('Studio', {})
    if st.x == nil and type(s.startPos) == 'table' and not inThisWorld(cfg('Places', {})[st.place or 'stage']) then
        return { x = s.startPos.x, z = s.startPos.z }, true
    end
    return nil, false
end

-- The studio's zone without block gravity: its box and a little around it, or room blocks around its middle when a
-- scene needs more (a rotation run of long models).
local function studioZone(o, room)
    local st = cfg('Studio', {})
    local W, D, H = tonumber(st.width) or 17, tonumber(st.depth) or 13, tonumber(st.height) or 8
    local r = math.floor(tonumber(room) or 0)
    local hx, hz = math.max(math.floor(W / 2) + 2, r), math.max(math.floor(D / 2) + 2, r)
    return { min = { x = o.x - hx, y = o.y - 3, z = o.z - hz }, max = { x = o.x + hx, y = o.y + H + 3, z = o.z + hz } }
end

function ops.near(source, s, d)
    local x, z = studioXZ(nil, nil, (studioAt(s, d)))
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
-- opts.sweep = false: the studio is not at its own place (/showcase here), so nothing found there is taken away;
-- opts.room: blocks around the middle kept free of gravity (see studioZone).
local function buildStudio(s, o, zoneName, opts)
    opts = opts or {}
    local setBlock, getBlock = native('SetBlock'), native('GetBlock')
    if not setBlock then return false, 'this Day8Core has no SetBlock' end
    local st = cfg('Studio', {})
    local W, D, H = tonumber(st.width) or 17, tonumber(st.depth) or 13, tonumber(st.height) or 8
    local floor, wall = st.floor or 'concreteShapes:cube', st.wall or 'concreteShapes:cube'
    local x0, x1 = o.x - math.floor(W / 2), o.x + math.floor(W / 2)
    local z0, z1 = o.z - math.floor(D / 2), o.z + math.floor(D / 2)
    -- First clean the studio's air: what earlier runs could not put back, and anything else left floating there (a
    -- run cut short by a crash). Terrain and trees are left alone. Also the heights older versions used (SweepLifts).
    -- Only at the studio's own place: above an admin's spot (/showcase here) a tall building could reach into the box.
    applyPendingRestores()
    if getBlock and opts.sweep ~= false then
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
    if zone then pcall(zone, zoneName, studioZone(o, opts.room)) end
    s.zone, s.zoneRoom = zoneName, tonumber(opts.room) or 0
    s.studioBlocks = {}
    local wanted, firstWhy = 0, nil
    local function put(x, y, z, name)
        wanted = wanted + 1
        local old = 'air'
        if getBlock then local ok, b = pcall(getBlock, x, y, z); if ok and b and not isAir(b.name) then old = b.name end end
        -- away from its own place the studio never replaces a block of the world
        if opts.sweep == false and old ~= 'air' then
            if not firstWhy then firstWhy = old .. ' stands at ' .. x .. ' ' .. y .. ' ' .. z end
            return
        end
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
    local at, away = studioAt(s, d)
    local x, z = studioXZ(nil, nil, at)
    local room = tonumber(d.room)
    if s.studio then
        if s.studio.x == x and s.studio.z == z then
            -- a scene that needs more room without gravity (a rotation run of long models) widens the zone
            if room and room > (s.zoneRoom or 0) then
                local zone = native('SetBlockGravityZone')
                if zone then pcall(zone, s.zone or 'studio', studioZone(s.studio, room)) end
                s.zoneRoom = room
            end
            return true, nil, s.studio
        end
        -- this scene wants the studio somewhere else (above the admin, or back at its place): the old one goes first
        takeDownStudio(s, 'studio')
    end
    local o, why = studioOrigin(nil, nil, at)
    if not o then return false, why end
    return buildStudio(s, o, 'studio', { sweep = not away, room = room })
end

function ops.ground(source, s, d)
    local y = groundAt(tonumber(d.x) or 0, tonumber(d.z) or 0)
    if not y then return false, 'the ground there is not loaded yet' end
    return true, nil, { y = y }
end

-- d.intoAir (a /showcase here scene): a block goes only where there is air, so nothing of the world is replaced. Put back
-- by name alone, a replaced block would lose its turn, its contents or its paint.
function ops.place(source, s, d)
    local placed, failed = 0, {}
    local setBlock = native('SetBlock')
    local kept = 0
    for _, b in ipairs(d.blocks or {}) do
        if not setBlock then failed[#failed + 1] = (b.name or '?') .. ' (no SetBlock in this Day8Core)' break end
        local x, y, z = math.floor(b.x), math.floor(b.y), math.floor(b.z)
        local old = nil
        local gb = native('GetBlock')
        if gb then
            local ok, cur = pcall(gb, x, y, z)
            if ok and cur then old = cur.name end
        end
        local blocked = d.intoAir and not isAir(old)
        if blocked then
            kept = kept + 1
            if kept <= 3 then failed[#failed + 1] = tostring(b.name) .. ': ' .. tostring(old) .. ' stands there (kept)' end
        end
        local opts = { rotation = tonumber(b.rotation) or 0, force = true }
        if b.asPlayer then opts.by = source end
        local ok, done, why = false, false, nil
        if not blocked then ok, done, why = pcall(setBlock, x, y, z, b.name, opts) end
        if blocked then
            -- left alone: the world's own block stays
        elseif ok and done ~= false then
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
    if kept > 3 then failed[#failed + 1] = ('%d more where the world has blocks (kept)'):format(kept - 3) end
    if #failed > 0 then log('could not place: ' .. table.concat(failed, '; ')) end
    return true, nil, { placed = placed, failed = failed, kept = kept }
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

-- Takes up the track, the train and the wreck of railway o (not its bed).
local function removeTrack(o)
    local rails = exports['d8-rails']
    pcall(function()
        if o.train then rails:DeleteManagedTrain(o.train) end
        if o.wreck then rails:RemoveWreck(o.wreck) end
        for i = #o.pieces, 1, -1 do rails:RemoveManagedTrack(o.pieces[i]) end
    end)
    o.pieces, o.train, o.wreck, o.laid = {}, nil, nil, false
end

-- The track, the train and the wreck of railway o, on its bed. Everything goes in with persist = false: the showcase
-- railway stays out of d8-rails' save, so a crash during a run never brings it back after a restart (d8-rails 0.1.12;
-- an older d8-rails ignores the option). Ids are kept as they come, so whatever was laid is taken up again.
local function layTrack(o)
    -- what an earlier try left when it stopped halfway goes first
    if #o.pieces > 0 or o.train or o.wreck then removeTrack(o) end
    local rails = exports['d8-rails']
    local fx, fz = math.sin(math.rad(o.heading)), math.cos(math.rad(o.heading))
    local ids = {}
    o.pieces = ids
    local first, why = rails:PlaceManagedTrack('Track_Straight_2m', vector3(o.x - fx * o.half, o.y, o.z - fz * o.half), o.heading,
        { snap = true, checkGround = false, persist = false })
    if not first then return false, 'railway: ' .. tostring(why or 'the first piece could not be laid') end
    ids[1] = first
    local getPiece = native('GetTrackPiece')
    for _ = 2, o.count do
        local lp = getPiece and getPiece(ids[#ids])
        if not lp or not lp.connectors or not lp.connectors[2] then break end
        local nextId = rails:PlaceManagedTrack('Track_Straight_2m', lp.connectors[2].position, o.heading,
            { attach = true, checkGround = false, persist = false })
        if not nextId then break end
        ids[#ids + 1] = nextId
    end
    o.laid = true
    local find = native('FindTrack')
    local tp = find and find(vector3(o.x, o.y, o.z), 4.0)
    if tp and type(o.consist) == 'table' and #o.consist > 0 then
        local train, terr = rails:SpawnManagedTrain(o.consist, tp, { lights = o.lights ~= false, fuel = 600, persist = false })
        if train then o.train = train else log('railway: no train: ' .. tostring(terr)) end
    end
    if type(o.wreckAt) == 'table' then
        local height = native('GetTerrainHeight')
        local wf, wr = tonumber(o.wreckAt.fwd) or 0, tonumber(o.wreckAt.right) or -12
        local wx, wz = o.x + fx * wf + fz * wr, o.z + fz * wf - fx * wr
        local wy = height and tonumber(height(wx, wz)) or o.y
        local ok = rails:SpawnWreck({ id = o.wreckId, pos = { x = wx, y = wy, z = wz }, yaw = o.heading })
        if ok then o.wreck = o.wreckId end
    end
    log(('railway: %d pieces, train %s'):format(#ids, tostring(o.train)))
    return true
end

-- An open loop for the d8-rails 0.1.15 scene (shape = 'loop'): a straight start piece, a side of `long` straights, four
-- 90 degree curves (each attached by its Conn_A, so they all turn the same way) with `short` straights between the first
-- two and one metre less on the opposite side, and a far side long enough to come back 8 m short of the start, one metre
-- beside its line. No piece fits that gap: only an S-bend made to measure closes it (d8-rails 0.1.15, radius 16 m), and
-- auto-complete offers exactly that. Laid in the air (the studio) or on the ground at y, with persist = false.
local LOOP_GAP = 8          -- metres along the track between the two open ends
local function loopVec(h) return math.sin(math.rad(h)), math.cos(math.rad(h)) end

local function freeConnector(piece, name)
    for _, c in ipairs(piece and piece.connectors or {}) do
        if (name and c.name == name) or (not name and c.free) then return c end
    end
    return nil
end

-- Where the open ends of loop o are, the middle of the gap, the way across it, a spot for a player beside the end the
-- loop finishes in (outside the loop, facing that end) and the middle of the loop. Fills o.geo; false when unknown.
local function loopGeometry(o)
    local getPiece = native('GetTrackPiece')
    local first = getPiece and o.pieces[1] and getPiece(o.pieces[1])
    local last = getPiece and o.pieces[#o.pieces] and getPiece(o.pieces[#o.pieces])
    local a = freeConnector(first, 'Conn_A')
    local b = freeConnector(last)
    if not (a and b and a.position and b.position) then return false end
    local ax, az, bx, bz = a.position.x, a.position.z, b.position.x, b.position.z
    local fx, fz = loopVec(o.heading)
    local along = (ax - bx) * fx + (az - bz) * fz
    local side = (ax - bx) * fz - (az - bz) * fx
    -- the middle of the loop, to know which side is outside
    local cx, cz, n = 0, 0, 0
    for _, id in ipairs(o.pieces) do
        local p = getPiece(id)
        if p and p.position then cx, cz, n = cx + p.position.x, cz + p.position.z, n + 1 end
    end
    cx, cz = cx / math.max(n, 1), cz / math.max(n, 1)
    -- across the line (right of the heading is (fz, -fx)): the outside is away from the middle
    local rx, rz = fz, -fx
    local out = ((bx - cx) * rx + (bz - cz) * rz) >= 0 and 1 or -1
    local vx, vz = rx * out, rz * out
    local y = b.position.y
    local spot = { x = bx + vx * 4.5, y = o.y, z = bz + vz * 4.5 }
    spot.heading = (math.deg(math.atan2 and math.atan2(bx - spot.x, bz - spot.z) or math.atan(bx - spot.x, bz - spot.z)) + 360) % 360
    o.geo = {
        a = { x = ax, y = a.position.y, z = az }, b = { x = bx, y = y, z = bz },
        gap = { x = (ax + bx) / 2, y = y, z = (az + bz) / 2 }, along = along, side = side,
        u = { x = fx, z = fz }, v = { x = vx, z = vz }, middle = { x = cx, y = y, z = cz }, spot = spot,
    }
    return true
end

local function layLoop(o)
    if #o.pieces > 0 or o.train or o.wreck then removeTrack(o) end
    local rails = exports['d8-rails']
    local getPiece = native('GetTrackPiece')
    local fx, fz = loopVec(o.heading)
    local ids = {}
    o.pieces = ids
    local first, why = rails:PlaceManagedTrack('Track_Straight_2m', vector3(o.x, o.y, o.z), o.heading,
        { snap = false, checkGround = false, persist = false })
    if not first then return false, 'loop: ' .. tostring(why or 'the first piece could not be laid') end
    ids[1] = first
    local function add(prefab, connector)
        local lp = getPiece and getPiece(ids[#ids])
        local c = lp and (#ids == 1 and freeConnector(lp, 'Conn_B') or freeConnector(lp))
        if not c then return false end
        local id = rails:PlaceManagedTrack(prefab, c.position, o.heading,
            { attach = true, connector = connector, checkGround = false, persist = false })
        if not id then return false end
        ids[#ids + 1] = id
        return true
    end
    local function straights(n) for _ = 1, n do if not add('Track_Straight_2m') then return false end end return true end
    local far = o.long + 1 + LOOP_GAP / 2
    local ok = straights(o.long)
        and add('Track_Curve90_R6', 'Conn_A') and straights(o.short)
        and add('Track_Curve90_R6', 'Conn_A') and straights(far)
        and add('Track_Curve90_R6', 'Conn_A') and straights(o.short - 1) and add('Track_Straight_1m')
        and add('Track_Curve90_R6', 'Conn_A')
    o.laid = true
    if not ok then
        log(('loop: stopped after %d pieces'):format(#ids))
        loopGeometry(o)
        return true
    end
    -- however the pieces came out, the gap ends between 6.4 and 8.4 m: what an S-bend of radius 10 m or more spans
    loopGeometry(o)
    local guard = 0
    while o.geo and o.geo.along > 8.4 and guard < 20 do
        if not add('Track_Straight_2m') then break end
        loopGeometry(o)
        guard = guard + 1
    end
    if o.geo then
        log(('loop: %d pieces, the gap is %.2f m long and %.2f m to the side'):format(#ids, o.geo.along, o.geo.side))
    end
    return true
end

local function lineKey(d)
    return table.concat(type(d.consist) == 'table' and d.consist or {}, ',') .. '/' .. tostring(tonumber(d.pieces) or 24)
end

function ops.railway(source, s, d)
    local o = s.railway
    local shape = d.shape == 'loop' and 'loop' or 'line'
    -- another shape (a run with the line and then the loop): the old one is taken up first
    if o and (o.shape or 'line') ~= shape then
        takeUpRailway(s)
        o = nil
    end
    -- another train or length on the line (a photo with a long train after the scenes' short one): laid anew
    if o and shape == 'line' and o.want and o.want ~= lineKey(d) then
        takeUpRailway(s)
        o = nil
    end
    if o and o.laid then return true, nil, { y = o.y, geo = o.geo } end
    local state = native('GetResourceState')
    if state and state('d8-rails') ~= 'started' then return false, 'd8-rails does not run on this server' end
    if not o and shape == 'loop' then
        local x, y, z = tonumber(d.x), tonumber(d.y), tonumber(d.z)
        if not x or not z then return false, 'no loop position' end
        if not y then
            local g = groundAt(x, z)
            if not g then return false, 'the ground under the loop is not loaded yet' end
            y = g + 0.02
        end
        o = { shape = 'loop', x = x, y = y, z = z, heading = tonumber(d.heading) or 90,
            long = math.max(1, math.min(10, tonumber(d.long) or 2)), short = math.max(1, math.min(6, tonumber(d.short) or 1)),
            pieces = {} }
        s.railway = o
    end
    if o and o.shape == 'loop' then
        local ok, why = layLoop(o)
        if not ok then return false, why end
        return true, nil, { y = o.y, pieces = #o.pieces, geo = o.geo }
    end
    if not o then
        local x, z, h = tonumber(d.x), tonumber(d.z), tonumber(d.heading) or 0
        if not x or not z then return false, 'no railway position' end
        local pieces = math.max(6, math.min(60, tonumber(d.pieces) or 24))
        local half = pieces   -- 2 m a piece: half the length in metres
        local fx, fz = math.sin(math.rad(h)), math.cos(math.rad(h))
        local height = native('GetTerrainHeight')
        -- A bed for the line: road, grass and plants lie on top of the terrain, so track laid at the terrain height
        -- ends up under the asphalt. Three blocks wide: gravel at the highest ground along the line, air above it;
        -- every block is put back when the railway is taken up.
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
        -- kept at once, so the bed goes back even when no track can be laid on it; a wreck of its own per run or key
        o = { shape = 'line', x = x, z = z, heading = h, count = pieces, half = half, y = y, bed = bed, pieces = {},
            consist = d.consist, lights = d.lights, wreckAt = d.wreck, want = lineKey(d),
            wreckId = 'showcase-wreck-' .. tostring(s.key or ('run' .. tostring(s.runId or 0))) }
        s.railway = o
    end
    -- a new railway, or the same one again on its bed after d8-rails restarted (forgetRailway)
    local ok, why = layTrack(o)
    if not ok then return false, why end
    return true, nil, { y = o.y, pieces = #o.pieces, train = o.train }
end

-- d8-rails stopped (ensure d8-rails, a restart): its track, trains and wrecks went with it, and when it starts again
-- its ids begin at 1, so an id kept from before could take up a player's track. The ids are forgotten; the bed is
-- d8-showcase's own and still goes back when the run or key ends, and the next rail scene lays the track again on it.
local function forgetRailway(s)
    local o = s.railway
    if not o then return end
    o.pieces, o.train, o.wreck, o.laid, o.geo = {}, nil, nil, false, nil
end

takeUpRailway = function(s)
    local o = s.railway
    if not o then return end
    s.railway = nil
    removeTrack(o)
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

-- The railway of the run goes (a loop is the scene's own; the line stays for the next rail scene of the run).
function ops.takeup(source, s, d)
    takeUpRailway(s)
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
    takeUpRailway(s)
    takeDownStudio(s)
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
-- Takes up the railway of key (track, train, wreck, bed) and keeps the rest of the key (its studio, its props).
exports('TakeUpRailway', function(key)
    local s = keyed[tostring(key)]
    if s and s.railway then takeUpRailway(s) end
    return true
end)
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

-- The scenes some words name (scene ids, families, 'all'), in the run order; scenes outside Order (run by hand only)
-- follow in the order typed. Returns the list, or nil and why.
local function scenesFor(words)
    local scenes, order = cfg('Scenes', {}), cfg('Order', {})
    local want, extra, seenExtra, unknown = {}, {}, {}, {}
    for _, word in ipairs(words) do
        local found = false
        for _, id in ipairs(order) do
            local sc = scenes[id]
            -- a scene marked manual runs only by its own name
            if sc and (id == word or (not sc.manual and (word == 'all' or sc.family == word))) then want[id] = true; found = true end
        end
        if not found and scenes[word] then
            if not seenExtra[word] then seenExtra[word] = true; extra[#extra + 1] = word end
            found = true
        end
        if not found then unknown[#unknown + 1] = word end
    end
    if #unknown > 0 then return nil, 'no scene or family "' .. table.concat(unknown, '", "') .. '" (see /showcase list)' end
    local list, listed = {}, {}
    for _, id in ipairs(order) do if want[id] and not listed[id] then listed[id] = true; list[#list + 1] = id end end
    for _, id in ipairs(extra) do if not listed[id] then listed[id] = true; list[#list + 1] = id end end
    return list
end

-- A request as the ids of a run:
--   'all', a scene, a family, or several of those   the scenes at their own places
--   'here' / 'here <scenes or families>'             the 'here' family / those scenes where the admin stands: their
--                                                   ids get 'here:' in front (a scene with here = true needs none)
--   'rotations <family|scene>'                       every block of those studio scenes at rotation 0 to 3
--   'photos' / 'photos <word>'                       the photo round: every photo of Config.Photos (word: those whose
--                                                   file or page has it), as 'photo:<n>'
-- Returns the ids, or nil and why.
local function requestList(what)
    local scenes = cfg('Scenes', {})
    what = type(what) == 'string' and what:match('^%s*(.-)%s*$') or ''
    if what == '' then what = 'all' end
    local photoWord = what:match('^photos%s+(.+)$')
    if what == 'photos' or photoWord then
        local list = {}
        for i, ph in ipairs(cfg('Photos', {})) do
            local hay = (tostring(ph.file or '') .. ' ' .. tostring(ph.page or '')):lower()
            if not photoWord or hay:find(photoWord:lower(), 1, true) then list[#list + 1] = 'photo:' .. i end
        end
        if #list == 0 then return nil, photoWord and ('no photo with "' .. photoWord .. '" in its file or page') or 'Config.Photos is empty' end
        return list
    end
    local rotTarget = what:match('^rotations%s+(.+)$')
    if rotTarget then
        -- every block of those scenes four times, at rotation 0, 1, 2 and 3 from left to right, one shot each
        local list, seen = {}, {}
        for _, id in ipairs(cfg('Order', {})) do
            local sc = scenes[id]
            if sc and (id == rotTarget or sc.family == rotTarget) and (sc.place == 'studio') then
                for _, b in ipairs(sc.blocks or {}) do
                    if b.name and not seen[b.name] then seen[b.name] = true; list[#list + 1] = 'rot:' .. b.name end
                end
            end
        end
        if #list == 0 and scenes[rotTarget] and scenes[rotTarget].place == 'studio' then
            for _, b in ipairs(scenes[rotTarget].blocks or {}) do
                if b.name and not seen[b.name] then seen[b.name] = true; list[#list + 1] = 'rot:' .. b.name end
            end
        end
        if #list == 0 then return nil, 'no studio scene or family "' .. tostring(rotTarget) .. '" with blocks' end
        return list
    end
    local words = {}
    for word in what:gmatch('%S+') do words[#words + 1] = word end
    local here = words[1] == 'here'
    if here then
        table.remove(words, 1)
        if #words == 0 then words[1] = 'here' end
    end
    local list, why = scenesFor(words)
    if not list then return nil, why end
    if here then
        for i, id in ipairs(list) do
            if (scenes[id] or {}).here ~= true then list[i] = 'here:' .. id end
        end
    end
    return list
end

-- Why a scene cannot run on this server now (nil: it can). A scene id with 'here:' in front runs where the admin stands.
local function cannotRun(id, have)
    local scenes = cfg('Scenes', {})
    local pn = tonumber(id:match('^photo:(%d+)$'))
    if pn then
        local ph = cfg('Photos', {})[pn]
        if type(ph) ~= 'table' then return 'there is no such photo' end
        local base = ph.scene and scenes[ph.scene]
        if ph.scene and type(base) ~= 'table' then return 'its scene ' .. tostring(ph.scene) .. ' does not exist' end
        local def = type(ph.def) == 'table' and ph.def or {}
        for _, list in ipairs({ ph.requires or {}, (base or {}).requires or {}, def.requires or {} }) do
            for _, r in ipairs(list) do
                if have[r] == nil then have[r] = present(r) end
                if not have[r] then return 'resource' end
            end
        end
        if not ph.here and not def.here then
            local world = sceneWorld(base or def)
            if world and not inThisWorld({ world = world }) then return ('made for the world %s'):format(world) end
        end
        return nil
    end
    local real = id:match('^here:(.+)$')
    local sc = scenes[real or id]
    if type(sc) ~= 'table' then
        if id:match('^rot:') then return nil end
        return 'there is no such scene'
    end
    for _, r in ipairs(sc.requires or {}) do
        if have[r] == nil then have[r] = present(r) end
        if not have[r] then return 'resource' end
    end
    if real or sc.here then
        -- the railway scenes dig a bed for their track: only at their own place, never where an admin stands
        if type(sc.railway) == 'table' then return 'they lay a railway, only at their own place' end
        return nil
    end
    local world = sceneWorld(sc)
    if world and not inThisWorld({ world = world }) then
        return ('made for the world %s; /showcase here <scene> runs one where you stand'):format(world)
    end
    return nil
end

local function startFor(source, what, by)
    local list, lwhy = requestList(what)
    if not list then return false, lwhy end
    local have, skipped, notes = {}, {}, {}
    local run = {}
    local byWhy, whys = {}, {}
    for _, id in ipairs(list) do
        local why = cannotRun(id, have)
        if why == nil then run[#run + 1] = id
        elseif why == 'resource' then skipped[#skipped + 1] = id
        else
            if not byWhy[why] then byWhy[why] = {}; whys[#whys + 1] = why end
            local ids = byWhy[why]
            ids[#ids + 1] = id:match('^here:(.+)$') or id
        end
    end
    -- one line per reason: '(made for the world Navezgane; ...): d8-world-town, d8-weight, ...'
    for _, why in ipairs(whys) do notes[#notes + 1] = '(' .. why .. '): ' .. table.concat(byWhy[why], ', ') end
    if #run == 0 then
        if #notes > 0 then return false, 'none of these scenes can run here: ' .. table.concat(notes, '; ') end
        return false, 'none of these scenes has its resource on this server'
    end
    if sessions[source] then
        -- a run is going on: these scenes come after it, in the same run
        log(('%s adds %d scene(s) to the run'):format(by or GetPlayerName(source) or tostring(source), #run))
        TriggerClientEvent('d8-showcase:more', source, run, skipped, notes)
        return true
    end
    -- blocks an earlier run could not put back (its area had unloaded, a crash) go back first, where loaded now
    applyPendingRestores()
    nextRunId = nextRunId + 1
    local s = { blocks = {}, vehicles = {}, startedMs = GetGameTimer(), startPos = playerPos(source), runId = nextRunId }
    sessions[source] = s
    local safe = native('SetPlayerSafe')
    if safe then
        local ok, done = pcall(safe, source, true)
        s.safe = ok and done ~= false
    end
    log(('%s starts a run of %d scene(s)%s%s'):format(by or GetPlayerName(source) or tostring(source), #run,
        #skipped > 0 and (' (skipped, resource not here: ' .. table.concat(skipped, ', ') .. ')') or '',
        #notes > 0 and (' (skipped: ' .. table.concat(notes, '; ') .. ')') or ''))
    TriggerClientEvent('d8-showcase:begin', source, run, skipped, s.runId, notes)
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

-- Console: showcase <player> [here | scene | family | all | stop] ...   (from chat, the client's own /showcase runs instead)
RegisterCommand('showcase', function(source, args)
    args = args or {}
    if source ~= 0 then
        -- only reached when the client side is not running
        if not allowed(source) then return end
        local ok, why = startFor(source, #args > 0 and table.concat(args, ' ') or 'all')
        if not ok then SendChatMessage(source, '[d8-showcase] ' .. why) end
        return
    end
    local who = args[1]
    local what = #args > 1 and table.concat(args, ' ', 2) or nil
    if not who then
        print('usage: showcase <player id or name> [here [scenes] | scene | family | all | stop]')
        local fams, seen = {}, {}
        for _, id in ipairs(cfg('Order', {})) do
            local f = (cfg('Scenes', {})[id] or {}).family or '?'
            if not seen[f] then seen[f] = 0; fams[#fams + 1] = f end
            seen[f] = seen[f] + 1
        end
        for i, f in ipairs(fams) do fams[i] = ('%s (%d)'):format(f, seen[f]) end
        print('families: ' .. table.concat(fams, ', ') .. '; scene ids: see the config or /showcase list in the game')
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
    if name == 'd8-rails' then
        -- its ids mean nothing any more (they begin at 1 again when it starts): see forgetRailway
        local n = 0
        for _, s in pairs(sessions) do if s.railway then forgetRailway(s); n = n + 1 end end
        for _, s in pairs(keyed) do if s.railway then forgetRailway(s); n = n + 1 end end
        if n > 0 then log(('d8-rails stopped: the ids of %d showcase railway(s) are forgotten; their beds still go back'):format(n)) end
        return
    end
    if name ~= RES then return end
    for src in pairs(sessions) do finish(src, 'the resource stopped') end
    for key in pairs(keyed) do endKeyed(key) end
end)
