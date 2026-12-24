-- d8-tour server: the director. Every visitor is held (unseen, frozen and safe) from the moment they join and watches
-- the stops in their own game. The server decides everything that happens in the world: where a visitor stands, which
-- props stand where and when they go again. A game only asks for a stop by its number, so a visitor's game can never
-- place a block or move anyone.
--
-- Studio scenes are built per visitor, in a studio of their own beside d8-showcase's (a slot of Config.Studios).
-- Scenes on the ground are shared: the first visitor who comes puts the props there, the last one who leaves takes them
-- away again. The building itself is d8-showcase's (its exports), which puts every block back as it was.

local RES = GetCurrentResourceName()
local SHOW = 'd8-showcase'

local function cfg(name, default)
    local v = Config and Config[name]
    if v == nil then return default end
    return v
end

local function log(msg) print('[d8-tour] ' .. msg) end

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end

local function started(name)
    local state = native('GetResourceState')
    if not state then return false end
    local ok, st = pcall(state, name)
    return ok and st == 'started'
end

local function showcase()
    if not started(SHOW) then return nil end
    return exports[SHOW]
end

local function nameOf(src) return GetPlayerName(src) or ('player ' .. tostring(src)) end

-- ---------------------------------------------------------------------------------------------------------------
-- The stops: the configured scenes that exist here, with the resources they show
-- ---------------------------------------------------------------------------------------------------------------
local function buildStops()
    local list = {}
    local sc = showcase()
    if not sc then return list end
    -- a stop's spotlight: the screen of that resource in the middle of the picture (see README, SetSpotlight)
    local function spotlightOf(v)
        if type(v) == 'string' then v = { resource = v } end
        if type(v) ~= 'table' or type(v.resource or v[1]) ~= 'string' then return nil end
        local hole = type(v.hole) == 'table' and { w = tonumber(v.hole.w or v.hole[1]), h = tonumber(v.hole.h or v.hole[2]) } or nil
        return { resource = v.resource or v[1], place = v.place, scale = tonumber(v.scale), hole = hole }
    end
    -- beats: a few captions one after another while the camera rests (the opening), each with its own camera move
    local function beatsOf(v)
        if type(v) ~= 'table' then return nil end
        local out = {}
        for _, b in ipairs(v) do
            if type(b) == 'table' then
                out[#out + 1] = { kicker = b.kicker, title = b.title, text = b.text, seconds = tonumber(b.seconds), camera = b.camera }
            end
        end
        return #out > 0 and out or nil
    end
    -- the menu styles (Config.StyleChapter): one stop per style resource that is started, where the Stops list has
    -- { styles = true }; off by default until those resources exist
    local entries = {}
    local styles = cfg('StyleChapter', {})
    if type(styles) ~= 'table' then styles = {} end
    for _, entry in ipairs(cfg('Stops', {})) do
        if type(entry) == 'table' and entry.styles then
            if styles.Enabled == true then
                local first = true
                for _, st in ipairs(styles.Stops or {}) do
                    if type(st) == 'table' and type(st.resource) == 'string' and started(st.resource) then
                        entries[#entries + 1] = { scene = styles.Scene or 'd8-world-town', title = st.title or st.resource,
                            text = st.text or '', tag = st.resource, demo = st.resource, noShots = true,
                            chapter = first and (styles.Chapter or 'Menus in your style') or nil,
                            chapterText = first and (styles.ChapterText or 'One server, any look') or nil,
                            spotlight = { resource = st.resource, place = st.place, scale = st.scale, hole = st.hole } }
                        first = false
                    end
                end
            end
        else
            entries[#entries + 1] = entry
        end
    end
    for _, entry in ipairs(entries) do
        local stop = type(entry) == 'table' and entry or { scene = entry }
        local ok, def = pcall(function() return sc:GetScene(stop.scene) end)
        if ok and type(def) == 'table' then
            local here = true
            for _, r in ipairs(def.requires or {}) do
                if not started(r) then here = false end
            end
            if here then
                list[#list + 1] = {
                    scene = stop.scene,
                    title = stop.title or def.title or stop.scene,
                    text = stop.text or def.caption or '',
                    tag = stop.tag or def.resource or stop.scene,
                    chapter = stop.chapter, chapterText = stop.chapterText,
                    spotlight = spotlightOf(stop.spotlight), bars = stop.bars ~= false,
                    beats = beatsOf(stop.beats), demo = stop.demo, noShots = stop.noShots == true or nil,
                    look = stop.look, key = stop.key,
                }
            end
        end
    end
    return list
end

-- ---------------------------------------------------------------------------------------------------------------
-- The sky: one time of day and clear weather for everyone (it is a showroom)
-- ---------------------------------------------------------------------------------------------------------------
local skyCleared = false

local function keepSky()
    local clock = cfg('Clock', nil)
    if type(clock) == 'table' then
        local get, set = native('GetWorldTime'), native('SetWorldTimeOfDay')
        if get and set then
            local ok, _, hour, minute = pcall(get)
            if ok and tonumber(hour) then
                local wantH, wantM = tonumber(clock[1]) or 17, tonumber(clock[2]) or 0
                local off = math.abs((tonumber(hour) * 60 + (tonumber(minute) or 0)) - (wantH * 60 + wantM))
                off = math.min(off, 1440 - off)
                if off > (tonumber(cfg('ClockSlack', 20)) or 20) then pcall(set, wantH, wantM) end
            end
        end
    end
    if cfg('ClearWeather', true) and started('d8-weather') then
        pcall(function()
            local w = exports['d8-weather']
            for _, ev in ipairs(w:GetActiveEvents() or {}) do
                if ev.id then w:StopWeatherEvent(ev.id) end
            end
            if not skyCleared then
                w:ApplyPreset('all', 'clear')
                skyCleared = true
            end
        end)
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Visitors
-- ---------------------------------------------------------------------------------------------------------------
local tours = {}      -- source -> { stops, slot, studio, studioKey, propsKey, studioRail, shared, stop, busy, queued }
local slots = {}      -- studio slot -> source
local shared = {}     -- scene id -> { key, users = { [source] = true }, n }
local outside = {}    -- admins who stepped out (a restart of this resource does not pull them back in)
-- Counts the starts of d8-rails. d8-showcase forgets the ids of its railways when d8-rails stops (they begin at 1 again
-- after an ensure); a shared railway laid under an older count is laid again, on its own bed, by the next visitor.
local railGen = 0

local function absBlocks(list, o)
    local out = {}
    for _, b in ipairs(list or {}) do
        local at = b.at or {}
        out[#out + 1] = { name = b.name, x = o.x + (tonumber(at[1]) or 0), y = o.y + (tonumber(at[2]) or 0),
            z = o.z + (tonumber(at[3]) or 0), rotation = b.rotation, paint = b.paint }
    end
    return out
end

local function absVehicles(list, o)
    local out = {}
    for _, v in ipairs(list or {}) do
        local at = v.at or {}
        out[#out + 1] = { item = v.item, x = o.x + (tonumber(at[1]) or 0), y = o.y + (tonumber(at[2]) or 0),
            z = o.z + (tonumber(at[3]) or 0), heading = v.heading }
    end
    return out
end

-- The stop a visitor leaves: their studio props go, and a shared scene loses a watcher (the last one clears it).
local function release(src, t)
    local sc = showcase()
    if t.studioRail then
        if sc then pcall(function() sc:TakeUpRailway(t.studioKey) end) end
        t.studioRail = nil
    end
    if t.propsKey then
        if sc then pcall(function() sc:ClearProps(t.propsKey) end) end
        t.propsKey = nil
    end
    if t.shared then
        local id = t.shared
        t.shared = nil
        local sh = shared[id]
        if sh and sh.users[src] then
            sh.users[src] = nil
            sh.n = sh.n - 1
            if sh.n <= 0 then
                shared[id] = nil
                if sc then pcall(function() sc:EndKey(sh.key) end) end
            end
        end
    end
    t.stop = nil
end

local function endTour(src)
    local t = tours[src]
    if not t then return end
    tours[src] = nil
    release(src, t)
    if t.studioKey then
        local sc = showcase()
        if sc then pcall(function() sc:EndKey(t.studioKey) end) end
    end
    if t.slot ~= nil and slots[t.slot] == src then slots[t.slot] = nil end
end

-- The ground at (x, z) once it has loaded. still() says whether to go on waiting (the visitor is still here).
local function waitGround(sc, x, z, still)
    local deadline = GetGameTimer() + (tonumber(cfg('LoadSeconds', 20)) or 20) * 1000
    while true do
        local g = sc:GroundAt(x, z)
        if g then return g end
        if GetGameTimer() > deadline then return nil, 'the ground there did not load' end
        Wait(500)
        if still and not still() then return nil, 'the visitor left' end
    end
end

local function teleport(src, o, p)
    local at = p.at or {}
    local pos = { x = o.x + (tonumber(at[1]) or 0), y = o.y + (tonumber(at[2]) or 0) + 0.05, z = o.z + (tonumber(at[3]) or 0) }
    local ok, done, why = pcall(SetPlayerPosition, src, pos, tonumber(p.heading))
    if not ok or done == false then error('teleport: ' .. tostring(ok and why or done), 0) end
end

-- The visitor's own studio: the lowest free slot, built once (the visitor waits above it while its ground loads).
local function ensureStudio(src, t, sc)
    if t.studio then return t.studio end
    if t.slot == nil then
        for k = 0, (tonumber(cfg('Studios', 16)) or 16) - 1 do
            if slots[k] == nil then
                slots[k] = src
                t.slot = k
                break
            end
        end
        if t.slot == nil then return nil, 'all studios are in use' end
    end
    local dx = t.slot * (tonumber(cfg('StudioSpacing', 80)) or 80)
    local st, places = sc:GetStudio() or {}, sc:GetPlaces() or {}
    local base = places[st.place or 'stage'] or {}
    local x, z = (tonumber(st.x or base.x) or 0) + dx, tonumber(st.z or base.z) or 0
    pcall(SetPlayerPosition, src, { x = x + 0.5, y = tonumber(cfg('LoadHeight', 200)) or 200, z = z + 0.5 })
    local key = 'tour-studio-' .. t.slot
    local deadline = GetGameTimer() + (tonumber(cfg('LoadSeconds', 20)) or 20) * 1000
    local o, why
    while true do
        Wait(500)
        -- a visitor who left meanwhile gets no studio (endTour has freed the slot already)
        if tours[src] ~= t then return nil, 'the visitor left' end
        o, why = sc:BuildStudio(key, dx, 0)
        if o or GetGameTimer() > deadline then break end
    end
    if not o then return nil, why or 'the studio could not be built' end
    t.studio, t.studioKey = o, key
    return o
end

-- Builds stop i for a visitor and puts them there. Returns { ox, oy, oz } for their game, or nil and why.
local function placeProps(sc, key, def, o, sceneId)
    local res = sc:PlaceProps(key, absBlocks(def.blocks, o), absVehicles(def.vehicles, o))
    if type(res) == 'table' and type(res.failed) == 'table' and #res.failed > 0 then
        log(('%s: not placed: %s'):format(sceneId, table.concat(res.failed, '; ')))
    end
end

local function prepare(src, t, i)
    local sc = showcase()
    if not sc then return nil, 'd8-showcase does not run' end
    local still = function() return tours[src] == t end
    local stop = t.stops[i]
    local def = sc:GetScene(stop.scene)
    if type(def) ~= 'table' then return nil, 'the scene ' .. stop.scene .. ' is gone' end
    keepSky()
    release(src, t)
    local p = def.player or {}
    local o, rail
    if def.place == 'studio' then
        local studio, why = ensureStudio(src, t, sc)
        if not studio then return nil, why end
        o = { x = studio.x + 0.5, y = studio.y, z = studio.z + 0.5 }
        -- with a camera of its own the visitor stands far behind it, on the studio's one block
        if def.camera and not def.keepPlayer and studio.spot then p = { at = studio.spot, heading = 0 } end
        -- the props first: a floor must be there before the visitor arrives
        if def.blocks or def.vehicles then
            placeProps(sc, t.studioKey, def, o, stop.scene)
            t.propsKey = t.studioKey
        end
        teleport(src, o, p)
        -- an open loop of the scene's own (d8-rails 0.1.15), laid for this visitor and taken up with the stop
        if type(def.railway) == 'table' and def.railway.shape == 'loop' then
            local rw, at = def.railway, def.railway.at or {}
            local res, why = sc:LayRailway(t.studioKey, { shape = 'loop', x = o.x + (tonumber(at[1]) or 0),
                y = o.y + (tonumber(at[2]) or 0), z = o.z + (tonumber(at[3]) or 0), heading = rw.heading, long = rw.long,
                short = rw.short })
            t.studioRail = true
            rail = type(res) == 'table' and res.geo or nil
            if not res then log(('%s: no loop: %s'):format(stop.scene, tostring(why))) end
            -- player = { atRail = true }: beside the loop's open end, facing it (where build mode and auto-complete
            -- pick that end), on a block of its own
            local sp = rail and rail.spot
            if sp and p.atRail then
                local floor = (sc:GetStudio() or {}).floor or 'concreteShapes:cube'
                sc:PlaceProps(t.studioKey, { { name = floor, x = sp.x, y = sp.y - 1, z = sp.z } }, {})
                t.propsKey = t.studioKey
                teleport(src, { x = sp.x, y = sp.y, z = sp.z }, { heading = sp.heading })
            end
        end
    else
        local places = sc:GetPlaces() or {}
        local base = def.origin or (def.place and places[def.place])
        if type(base) ~= 'table' then return nil, 'unknown place ' .. tostring(def.place) end
        o = { x = tonumber(base.x) or 0, y = tonumber(base.y), z = tonumber(base.z) or 0 }
        if not o.y then
            -- above the place first, so the ground there loads; then exactly on it
            local at = p.at or {}
            pcall(SetPlayerPosition, src, { x = o.x + (tonumber(at[1]) or 0), y = tonumber(cfg('LoadHeight', 200)) or 200,
                z = o.z + (tonumber(at[3]) or 0) }, tonumber(p.heading))
            local why
            o.y, why = waitGround(sc, o.x, o.z, still)
            if not o.y then return nil, why end
        end
        teleport(src, o, p)
        if def.blocks or def.vehicles or def.railway then
            local sh = shared[stop.scene]
            local function layRailway()
                local rw = def.railway
                local res, why = sc:LayRailway(sh.key, { x = o.x, z = o.z, heading = rw.heading, pieces = rw.pieces,
                    consist = rw.consist, lights = rw.lights, wreck = rw.wreck })
                if not res then log(('%s: no railway: %s'):format(stop.scene, tostring(why))) end
                sh.railGen = railGen
            end
            if not sh then
                sh = { key = 'tour-scene-' .. stop.scene, users = {}, n = 0 }
                shared[stop.scene] = sh
                if type(def.railway) == 'table' then layRailway() end
                if def.blocks or def.vehicles then placeProps(sc, sh.key, def, o, stop.scene) end
            elseif type(def.railway) == 'table' and sh.railGen ~= railGen then
                -- d8-rails started again while this railway stood: its track went with it (d8-showcase forgot the ids)
                layRailway()
            end
            if not sh.users[src] then
                sh.users[src] = true
                sh.n = sh.n + 1
            end
            t.shared = stop.scene
        end
    end
    t.stop = i
    return { ox = o.x, oy = o.y, oz = o.z, rail = rail }
end

local play

local function runPlay(src, t, i)
    t.busy = true
    CreateThread(function()
        local ok, res, why = pcall(prepare, src, t, i)
        t.busy = false
        if tours[src] ~= t then return end   -- the visitor left meanwhile (their stop was ended with them)
        if ok and res then
            TriggerClientEvent('d8-tour:ready', src, i, res)
        else
            local msg = tostring(ok and why or res)
            log(('stop %d (%s) for %s skipped: %s'):format(i, t.stops[i] and t.stops[i].scene or '?', nameOf(src), msg))
            TriggerClientEvent('d8-tour:failed', src, i, msg)
        end
        local q = t.queued
        t.queued = nil
        if q then play(src, q) end
    end)
end

play = function(src, i)
    local t = tours[src]
    if not t then return end
    i = tonumber(i)
    if not i or i ~= math.floor(i) or not t.stops[i] then
        TriggerClientEvent('d8-tour:failed', src, i, 'there is no such stop')
        return
    end
    if t.busy then t.queued = i return end   -- the last choice wins
    runPlay(src, t, i)
end

-- A visitor's game gets the stops and the texts; their tour starts there.
local function welcome(src)
    local t = tours[src]
    if not t then
        t = {}
        tours[src] = t
    end
    outside[src] = nil
    pcall(SetPlayerHeld, src, true)
    -- the visitor's own list: a resource that starts later never renumbers the stops of someone watching
    t.stops = buildStops()
    local list = {}
    for i, s in ipairs(t.stops) do
        list[i] = { title = s.title, text = s.text, tag = s.tag, scene = s.scene, chapter = s.chapter, chapterText = s.chapterText,
            spotlight = s.spotlight, bars = s.bars, beats = s.beats, demo = s.demo, noShots = s.noShots, look = s.look, key = s.key }
    end
    TriggerClientEvent('d8-tour:welcome', src, {
        stops = list,
        intro = cfg('Intro', {}),
        outro = cfg('Outro', {}),
        options = {
            shotSeconds = tonumber(cfg('ShotSeconds', 6)) or 6,
            flightSeconds = tonumber(cfg('FlightSeconds', 4)) or 4,
            eyeHeight = tonumber(cfg('EyeHeight', 1.62)) or 1.62,
            autoAdvance = cfg('AutoAdvance', true) ~= false,
            hideChat = cfg('HideChat', true) ~= false,
            look = cfg('Look', nil),
            fadeSeconds = tonumber(cfg('FadeSeconds', 0.35)) or 0.35,
            chapterSeconds = tonumber(cfg('ChapterSeconds', 2)) or 2,
            safe = cfg('SafeFrame', nil),
            spotlightScale = tonumber(cfg('SpotlightScale', 2)) or 2,
            dim = tonumber(cfg('SpotlightDim', 0.55)) or 0.55,
            beatSeconds = tonumber(cfg('BeatSeconds', 5)) or 5,
            coldOpen = cfg('ColdOpen', nil),
            outroCrane = cfg('OutroCrane', nil),
            outroLook = cfg('OutroLook', nil),
            shotLook = cfg('ShotLook', nil),
            keyLight = cfg('KeyLight', nil),
            sound = cfg('Sound', nil),
            styleSeconds = tonumber((type(cfg('StyleChapter', nil)) == 'table' and cfg('StyleChapter', {}).StepSeconds) or 2.5) or 2.5,
        },
    })
    log(('%s starts the tour (%d stops)'):format(nameOf(src), #list))
end

local function allowed(src)
    local p = GetPlayer(src)
    if p and p.isAdmin then return true end
    local ok, res = pcall(IsPlayerAceAllowed, src, cfg('AdminAce', 'd8tour.admin'))
    return ok and res == true
end

-- ---------------------------------------------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------------------------------------------
RegisterNetEvent('d8-tour:play', function(i)
    local src = source
    if not tours[src] then return end
    play(src, i)
end)

AddEventHandler('playerSpawned', function(player, how)
    if not cfg('Enabled', false) == true then return end
    -- the first spawn of a visit only: a teleport to a stop raises playerSpawned too
    if how ~= 'JoinMultiplayer' and how ~= 'EnterMultiplayer' then return end
    local src = type(player) == 'table' and player.source or player
    if src == nil or outside[src] then return end
    welcome(src)
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    endTour(src)
    outside[src] = nil
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES then return end
    for src in pairs(tours) do endTour(src) end
end)

AddEventHandler('onResourceStart', function(name)
    -- d8-weather (re)started: its sky is its own again until the next stop change clears it
    if name == 'd8-weather' then skyCleared = false end
    if name == 'd8-rails' then railGen = railGen + 1 end
end)

-- /tour leave: an admin steps out (free to move, on the ground at ReleaseSpot); /tour join: back into the tour.
RegisterCommand('tour', function(src, args)
    if src == 0 then
        print('[d8-tour] /tour leave and /tour join are for admins in the game')
        return
    end
    if not allowed(src) then
        SendChatMessage(src, '[d8-tour] only admins can step out of the tour')
        return
    end
    local what = (args and args[1] or 'join'):lower()
    if what == 'leave' then
        endTour(src)
        outside[src] = true
        TriggerClientEvent('d8-tour:end', src)
        -- still held while they go down to the ground, so nobody falls out of a studio
        local spot = cfg('ReleaseSpot', { x = 1050, z = 692 })
        CreateThread(function()
            local sc = showcase()
            local x, z = tonumber(spot.x) or 0, tonumber(spot.z) or 0
            pcall(SetPlayerPosition, src, { x = x, y = tonumber(cfg('LoadHeight', 200)) or 200, z = z })
            local g = sc and waitGround(sc, x, z, function() return GetPlayer(src) ~= nil and outside[src] == true end)
            if not outside[src] or not GetPlayer(src) then return end
            if g then pcall(SetPlayerPosition, src, { x = x, y = g + 0.5, z = z }) end
            Wait(1000)
            if outside[src] then pcall(SetPlayerHeld, src, false) end
        end)
        log(nameOf(src) .. ' stepped out of the tour')
        SendChatMessage(src, '[d8-tour] you are out of the tour; /tour join takes you back in')
    elseif what == 'join' then
        welcome(src)
    else
        SendChatMessage(src, '[d8-tour] /tour leave or /tour join')
    end
end, { help = 'Admins: /tour leave steps out of the guided tour, /tour join goes back in' })

-- ---------------------------------------------------------------------------------------------------------------
-- Start: hold everyone who joins from now on, and give the tour to whoever is here already
-- ---------------------------------------------------------------------------------------------------------------
CreateThread(function()
    if not cfg('Enabled', false) == true then
        log('installed but off: it holds every joining player, so a showroom server turns it on with Config.Enabled = true in config.lua')
        return
    end
    local hold = native('SetJoinHold')
    local w = cfg('WaitingSpot', nil)
    if hold then
        local ok, err = pcall(hold, type(w) == 'table' and { position = { x = w.x, y = w.y, z = w.z } } or true)
        if not ok then log('SetJoinHold: ' .. tostring(err)) end
    end
    keepSky()
    local list = buildStops()
    local names = {}
    for _, s in ipairs(list) do names[#names + 1] = s.scene end
    log(('%d stops: %s'):format(#list, table.concat(names, ', ')))
    for _, src in ipairs(GetPlayers() or {}) do
        if not outside[src] then welcome(src) end
    end
end)

-- for the tests
D8Tour = { tours = tours, slots = slots, shared = shared, outside = outside, keepSky = keepSky, buildStops = buildStops,
    railGen = function() return railGen end }
