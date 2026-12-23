-- d8-showcase client: the scene runner. The server says which scenes to run (after checking the ace); the runner
-- then, scene by scene, asks the server to teleport, set the clock and weather and place props, opens screens of
-- other resources with demo data, flies the cinematic camera and saves screenshots. Every step has a timeout; a
-- scene that fails is skipped with a log line. /showcase stop (or the stop key, or this resource stopping) puts
-- camera, HUD, input, time and weather back at once.

local unpack = table.unpack or unpack
local RES = GetCurrentResourceName()

local run = nil          -- the run going on, or nil
local pending = {}       -- server step id -> { done, ok, why, result }
local nextOp = 0

local function cfg(name, default)
    local v = Config and Config[name]
    if v == nil then return default end
    return v
end

local function log(msg) print('[d8-showcase] ' .. msg) end

-- A short message on the admin's screen (Day8's Notify), next to the console line.
local function notify(msg, kind, seconds)
    local toast = rawget(_G, 'Notify')
    if toast then pcall(toast, 'Showcase: ' .. msg, { type = kind or 'info', seconds = seconds or 5 }) end
end
local shotBook = {}   -- file -> manifest entry, for every picture of this game session

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end

local function nowS() return GetGameTimer() / 1000 end

-- ---------------------------------------------------------------------------------------------------------------
-- Waiting: every wait gives up when the run is stopped or the scene ran past its time
-- ---------------------------------------------------------------------------------------------------------------
local function cancelled(r)
    if r ~= run or r.stopping then return 'stopped' end
    if not r.cleaning and r.deadline and nowS() > r.deadline then return 'the scene took longer than ' .. (r.sceneTimeout or cfg('SceneTimeout', 120)) .. ' s' end
    return nil
end

local function sleep(r, seconds)
    local untilT = nowS() + (seconds or 0)
    repeat
        local why = cancelled(r)
        if why then return false, why end
        r.beat = nowS()
        Wait(50)
    until nowS() >= untilT
    local why = cancelled(r)
    if why then return false, why end
    return true
end

local function serverOp(r, op, data, timeout)
    nextOp = nextOp + 1
    local id = nextOp
    pending[id] = { done = false }
    TriggerServerEvent('d8-showcase:op', id, op, data or {})
    local untilT = nowS() + (timeout or cfg('StepTimeout', 12))
    while not pending[id].done do
        local why = cancelled(r)
        if why then pending[id] = nil return false, why end
        if nowS() > untilT then pending[id] = nil return false, op .. ': no answer from the server in time' end
        r.beat = nowS()
        Wait(50)
    end
    local p = pending[id]
    pending[id] = nil
    return p.ok, p.why, p.result
end

RegisterNetEvent('d8-showcase:opDone', function(id, ok, why, result)
    local p = pending[id]
    if not p then return end
    p.done, p.ok, p.why, p.result = true, ok == true, why, result
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Positions: offsets from the scene's origin (y = metres above the ground there). A scene that faces the way the admin
-- looked (facing = true in /showcase here) has sc.yaw: then z is straight ahead and x to the right.
-- ---------------------------------------------------------------------------------------------------------------
local function abs(sc, o)
    if type(o) ~= 'table' then return nil end
    local ox, oy, oz = sc.ox or 0, sc.oy or 0, sc.oz or 0
    local x, y, z = tonumber(o[1] or o.x) or 0, tonumber(o[2] or o.y) or 0, tonumber(o[3] or o.z) or 0
    if sc.yaw then
        local r = math.rad(sc.yaw)
        local c, s = math.cos(r), math.sin(r)
        x, z = x * c + z * s, z * c - x * s
    end
    return { x = ox + x, y = oy + y, z = oz + z }
end

-- A heading of the scene (0 = north, 90 = east) turned with the scene; nil stays nil, except in a facing scene, where
-- no heading means straight ahead.
local function turned(sc, h)
    if not sc.yaw then return h end
    return ((tonumber(h) or 0) + sc.yaw) % 360
end

-- A camera rotation { pitch, yaw, roll } turned with the scene.
local function turnRot(sc, rot)
    if type(rot) ~= 'table' or not sc.yaw then return rot end
    local out = {}
    for k, v in pairs(rot) do out[k] = v end
    local key = (out.yaw ~= nil and 'yaw') or (out.heading ~= nil and 'heading') or (out.y ~= nil and 'y') or 'yaw'
    out[key] = turned(sc, out[key])
    return out
end

-- Demo payloads: { at = { dx, dy, dz } } becomes a world position; a field xAgo = seconds becomes x = now - seconds.
local function resolve(sc, v, depth)
    if type(v) ~= 'table' or (depth or 0) > 10 then return v end
    local n = 0
    for _ in pairs(v) do n = n + 1 end
    if n == 1 and type(v.at) == 'table' then
        local p = abs(sc, v.at)
        return { x = math.floor(p.x), y = math.floor(p.y), z = math.floor(p.z) }
    end
    local out = {}
    for k, val in pairs(v) do
        if type(k) == 'string' and k:sub(-3) == 'Ago' and type(val) == 'number' and os and os.time then
            out[k:sub(1, -4)] = os.time() - val
        else
            out[k] = resolve(sc, val, (depth or 0) + 1)
        end
    end
    return out
end

local function copy(v, depth)
    if type(v) ~= 'table' or (depth or 0) > 12 then return v end
    local out = {}
    for k, val in pairs(v) do out[k] = copy(val, (depth or 0) + 1) end
    return out
end

-- ---------------------------------------------------------------------------------------------------------------
-- Actions (setup, before a shot, cleanup)
-- ---------------------------------------------------------------------------------------------------------------
local function doAction(r, sc, a)
    if type(a) ~= 'table' then return true end
    if a.wait then return sleep(r, tonumber(a.wait) or 0) end
    if a.manualClose then
        local f = native('IsNuiFocused')
        if f and f() then
            log('press Escape to close the screen (the run goes on in ' .. cfg('ManualCloseWait', 10) .. ' s)')
            local untilT = nowS() + cfg('ManualCloseWait', 10)
            while f() and nowS() < untilT and not (r ~= run or r.stopping) do r.beat = nowS() Wait(100) end
            if f() then pcall(SetNuiFocus, false, false) end
        end
        return true
    end
    local ok, err = pcall(function()
        if a.event then
            TriggerEvent(a.event, unpack(resolve(sc, a.args or {})))
        elseif a.export then
            local proxy = exports[a.export]
            proxy[a.fn](proxy, unpack(resolve(sc, a.args or {})))
        elseif a.command then
            ExecuteCommand(a.command)
        elseif a.casino then
            local payload = copy(cfg('Casino', {}))
            payload.tab = a.casino
            TriggerEvent('orp-casino:open', payload)
        elseif a.notify then
            -- a notification as a resource shows it (Day8's own toast, top left)
            local toast = native('Notify')
            if toast then pcall(toast, tostring(a.notify), { type = a.type or 'info', seconds = tonumber(a.seconds) or 12 }) end
        elseif a.point then
            -- an interaction point only this player sees (a client script's own), with its prompt; gone after the scene
            local o, add = a.point, native('AddInteraction')
            if not add then error('this Day8Core has no AddInteraction for client scripts') end
            local id = 'photo-' .. tostring(o.id or (#sc.points + 1))
            local ok, err = pcall(add, id, { pos = abs(sc, o.at or { 0, 0, 0 }), radius = tonumber(o.radius) or 2, text = o.text })
            if not ok then error('interaction: ' .. tostring(err)) end
            sc.points[#sc.points + 1] = id
        elseif a.marker then
            local o, add = a.marker, native('AddMarker')
            if not add then error('this Day8Core has no AddMarker for client scripts') end
            local id = 'photo-' .. tostring(o.id or (#sc.markers + 1))
            local ok, err = pcall(add, id, { pos = abs(sc, o.at or { 0, 0, 0 }), type = o.type or 'cylinder', color = o.color, size = o.size,
                drawDistance = tonumber(o.drawDistance) or 25 })
            if not ok then error('marker: ' .. tostring(err)) end
            sc.markers[#sc.markers + 1] = id
        elseif a.give then
            local count = tonumber(a.count) or 1
            local add = native('AddLocalItem')
            if not add then error('this Day8Core has no AddLocalItem') end
            -- one item that cannot be given (unknown on this server) does not stop the scene
            local fine, done, why = pcall(add, a.give, count)
            if not fine or done == false then
                log(('[%s] give %s: %s'):format(sc.id, a.give, tostring(fine and why or done)))
            else
                sc.given[#sc.given + 1] = { a.give, count }
            end
        end
    end)
    if not ok then log(('[%s] %s'):format(sc.id, tostring(err))) end
    return true   -- a failed action does not stop the scene: the shot shows what is there
end

local function doActions(r, sc, list)
    for _, a in ipairs(list or {}) do
        local ok, why = doAction(r, sc, a)
        if not ok then return false, why end
    end
    return true
end

-- ---------------------------------------------------------------------------------------------------------------
-- Camera
-- ---------------------------------------------------------------------------------------------------------------
-- A camera by the scene's railway (a d8-rails scene that lays a loop: the server says where its gap and middle are).
-- gap = { out, along, up, lookUp }: from the middle of the gap, out metres away from the loop, along the track and up;
-- loop = { ... }: the same from the middle of the loop. It looks at that middle. nil without such a railway.
local function railPose(sc, spec)
    local g = sc.rail
    if type(g) ~= 'table' or type(spec) ~= 'table' or type(g.u) ~= 'table' or type(g.v) ~= 'table' then return nil end
    local c, base = spec.gap, g.gap
    if type(c) ~= 'table' then c, base = spec.loop, g.middle end
    if type(c) ~= 'table' or type(base) ~= 'table' then return nil end
    local out, along, up = tonumber(c.out) or 8, tonumber(c.along) or 0, tonumber(c.up) or 4
    return { x = base.x + g.v.x * out + g.u.x * along, y = base.y + up, z = base.z + g.v.z * out + g.u.z * along },
        { x = base.x, y = base.y + (tonumber(c.lookUp) or 0), z = base.z }
end

local function cameraOpts(sc, cam)
    if type(cam) ~= 'table' then return nil end
    if cam.gap or cam.loop then
        local pos, look = railPose(sc, cam)
        if not pos then return nil end
        local o = { pos = pos, lookAt = look, fov = cam.fov, duration = cam.duration, ease = cam.ease, focus = cam.focus,
            showPlayer = cam.showPlayer, showHands = cam.showHands, freeze = cam.freeze }
        local fp, fl = railPose(sc, cam.from)
        if fp then o.from = { pos = fp, lookAt = fl, fov = cam.from.fov } end
        return o
    end
    if type(cam.orbit) == 'table' then
        local o = cam.orbit
        local t = abs(sc, o.target or { 0, 1, 0 })
        local radius, height = tonumber(o.radius) or 6, tonumber(o.height) or 2
        local function at(deg)
            local rad = math.rad(deg)
            return { x = t.x + math.sin(rad) * radius, y = (sc.oy or 0) + height, z = t.z + math.cos(rad) * radius }
        end
        local a0, a1 = turned(sc, tonumber(o.from) or 200), turned(sc, tonumber(o.to) or 160)
        return {
            from = { pos = at(a0), lookAt = t },
            pos = at(a1), lookAt = t, fov = o.fov, duration = tonumber(o.duration) or 5, focus = cam.focus or o.focus,
            showPlayer = cam.showPlayer, showHands = cam.showHands, freeze = cam.freeze,
        }
    end
    -- showPlayer draws the player's own body (the game's third-person view), e.g. when they sit or lie down
    local opts = { pos = abs(sc, cam.pos), fov = cam.fov, duration = cam.duration, ease = cam.ease, focus = cam.focus,
        showPlayer = cam.showPlayer, showHands = cam.showHands, freeze = cam.freeze }
    if cam.lookAt then opts.lookAt = abs(sc, cam.lookAt) else opts.rot = turnRot(sc, cam.rot) end
    if type(cam.from) == 'table' then
        opts.from = { pos = abs(sc, cam.from.pos), fov = cam.from.fov }
        if cam.from.lookAt then opts.from.lookAt = abs(sc, cam.from.lookAt) else opts.from.rot = turnRot(sc, cam.from.rot) end
    end
    return opts
end

-- ---------------------------------------------------------------------------------------------------------------
-- Shots
-- ---------------------------------------------------------------------------------------------------------------
local function shortName(sc)
    local res = sc.resource or sc.id
    local fam = sc.family or 'd8'
    if res:sub(1, #fam + 1) == fam .. '-' then res = res:sub(#fam + 2) end
    return fam .. '-' .. res
end

local function shotOpts(sc, shot)
    local o = { superSize = cfg('SuperSize', 'auto'), aspect = cfg('Aspect', '16:9') or nil, hidePlayerHands = true }   -- Aspect = false: the screen's own shape
    local mode = shot.mode or 'clean'
    if mode == 'ui' then
        o.keepPage = shot.page or sc.resource
    elseif mode == 'full' then
        o.hideCrosshair = true
    else
        o.hideHud = true
    end
    return o
end

-- Saves one picture and waits until it is written: its path, or false and why.
local function capture(r, name, opts)
    local path, err = TakeScreenshot(name, opts)
    if not path then return false, 'screenshot ' .. name .. ': ' .. tostring(err) end
    local untilT = nowS() + cfg('ShotTimeout', 15)
    while true do
        local state, fail = GetScreenshotStatus(path)
        if state == 'saved' then return path end
        if state == 'failed' then return false, 'screenshot ' .. name .. ': ' .. tostring(fail) end
        if nowS() > untilT then return false, 'screenshot ' .. name .. ': not saved in time' end
        local slept, swhy = sleep(r, 0.1)
        if not slept then return false, swhy end
    end
end

-- Another resource's capture may be running: wait for it (true), or give up after ShotTimeout.
local function waitForCapture(r)
    local untilT = nowS() + cfg('ShotTimeout', 15)
    while IsScreenshotPending() do
        if nowS() > untilT then return false, 'another screenshot did not finish' end
        local ok, why = sleep(r, 0.1)
        if not ok then return false, why end
    end
    return true
end

local function takeShot(r, sc, shot)
    -- a shot may have a camera of its own (a close-up after the scene's wide view); the next shots keep it
    -- (a camera by a railway that was not laid gives nothing: the view stays where it is)
    local cam = type(shot.camera) == 'table' and cameraOpts(sc, shot.camera) or nil
    if cam then
        local set, err = SetCinematicCamera(cam)
        if not set then return false, 'camera: ' .. tostring(err) end
        local moved, mwhy = sleep(r, (tonumber(cam.duration) or 0) + 0.4)
        if not moved then return false, mwhy end
    end
    local ok, why = doActions(r, sc, shot.before)
    if not ok then return false, why end
    ok, why = sleep(r, tonumber(shot.delay) or cfg('ShotDelay', 0.8))
    if not ok then return false, why end
    -- wait for a capture another resource may have running
    ok, why = waitForCapture(r)
    if not ok then return false, why end
    local name = shortName(sc) .. '-' .. (shot.name or 'shot')
    local path, err = capture(r, name, shotOpts(sc, shot))
    if not path then return false, err end
    -- the same view without any page right after a 'ui' shot: the difference between the two is exactly where the
    -- screen is, so the card maker can enlarge it without anyone measuring
    local bg
    if (shot.mode or 'clean') == 'ui' and cfg('UiBackground', true) ~= false then
        local bgPath = capture(r, name .. '-bg', shotOpts(sc, { mode = 'clean' }))
        if bgPath then bg = name .. '-bg.png' end
    end
    local entry = {
        family = sc.family or 'd8', resource = sc.resource or sc.id, scene = sc.id, shot = shot.name or 'shot',
        mode = shot.mode or 'clean', title = sc.title or sc.id, caption = sc.caption or '',
        file = name .. '.png', path = path, bg = bg, zoom = shot.zoom, kicker = sc.kicker, main = shot.main,
        here = sc.here or nil,
    }
    r.manifest[#r.manifest + 1] = entry
    shotBook[entry.file] = entry
    log('shot ' .. ((json and json.encode) and json.encode(entry) or name))
    return true
end

-- ---------------------------------------------------------------------------------------------------------------
-- One scene
-- ---------------------------------------------------------------------------------------------------------------
local function sceneBody(r, sc, def)
    -- where: a scene of /showcase here (or one with here = true) runs where the admin stood when the run started: the
    -- sky studio above that spot, every other scene on that spot
    local here = sc.here
    if here and not r.anchor then return false, 'where you stand is not known (no GetEntityCoords)' end
    local place
    if def.place == 'studio' then
        -- the studio, built once per run (again when a scene wants it somewhere else): first stand on the ground there
        -- so its chunks are loaded
        local at = here and { x = r.anchor.x, z = r.anchor.z } or nil
        local key = at and (math.floor(at.x) .. ' ' .. math.floor(at.z)) or 'its place'
        local ok, why, res
        if not r.studio or r.studioKey ~= key then
            ok, why = serverOp(r, 'near', { at = at })
            if not ok then return false, 'studio: ' .. tostring(why) end
            local slept, swhy = sleep(r, cfg('ChunkWait', 6) + 2)
            if not slept then return false, swhy end
        end
        ok, why, res = serverOp(r, 'studio', { at = at, room = tonumber(def.room) }, cfg('StepTimeout', 12) + 10)
        if not ok then return false, 'studio: ' .. tostring(why) end
        r.studio, r.studioKey = res, key
        place = { x = res.x + 0.5, y = res.y, z = res.z + 0.5 }
    elseif here then
        place = { x = r.anchor.x, y = r.anchor.y, z = r.anchor.z }
        -- facing: the scene looks the way the admin looked (z ahead, x to the right)
        if def.facing then sc.yaw = tonumber(r.anchor.heading) or 0 end
    else
        place = def.origin or (def.place and cfg('Places', {})[def.place])
        if def.place and not place then return false, 'unknown place ' .. tostring(def.place) end
    end
    place = place or {}
    sc.ox, sc.oz = tonumber(place.x), tonumber(place.z)
    sc.oy = tonumber(place.y)
    local p = def.player or {}
    -- with a camera of its own the player stands out of view; a scene that needs the player's aim keeps its spot
    -- keepPlayer: the player is part of the shot (sitting on the sofa) and keeps the scene's own spot
    if def.place == 'studio' and def.camera and not def.keepPlayer and r.studio and r.studio.spot then p = { at = r.studio.spot, heading = 0 } end
    local heading = turned(sc, p.heading)
    local tp = nil
    if sc.ox and sc.oz then
        local at = p.at or { 0, 0, 0 }
        local w = abs(sc, { at[1] or 0, 0, at[3] or 0 })
        tp = { x = w.x, y = (sc.oy or 62) + (at[2] or 0) + 0.5, z = w.z }
    end
    -- props (where the admin stands they only go into air: nothing of the world is replaced)
    local function placeProps()
        if not (def.blocks or def.vehicles) then return true end
        local blocks, vehicles = {}, {}
        for _, b in ipairs(def.blocks or {}) do
            local w = abs(sc, b.at)
            blocks[#blocks + 1] = { name = b.name, x = w.x, y = w.y, z = w.z, rotation = b.rotation, asPlayer = b.asPlayer, paint = b.paint }
        end
        for _, v in ipairs(def.vehicles or {}) do
            local w = abs(sc, v.at)
            vehicles[#vehicles + 1] = { item = v.item, x = w.x, y = w.y, z = w.z, heading = turned(sc, v.heading) }
        end
        local ok2, why2, res = serverOp(r, 'place', { blocks = blocks, vehicles = vehicles, intoAir = here or nil })
        if not ok2 then return false, why2 end
        if res and res.failed and #res.failed > 0 then log(('[%s] not placed: %s'):format(sc.id, table.concat(res.failed, '; '))) end
        return sleep(r, 1.5)
    end
    -- in the sky studio the floor must be there before the player arrives, or they fall to the ground below
    local propsFirst = def.place == 'studio' and sc.oy ~= nil
    if propsFirst then
        local placed, pwhy = placeProps()
        if not placed then return false, pwhy end
    end
    local ok, why = serverOp(r, 'prepare', { pos = tp, heading = heading, time = def.time, weather = def.weather })
    if not ok then return false, why end
    ok, why = sleep(r, tonumber(def.wait) or cfg('ChunkWait', 6))
    if not ok then return false, why end
    if sc.ox and not sc.oy then
        local res
        ok, why, res = serverOp(r, 'ground', { x = sc.ox, z = sc.oz })
        if not ok then return false, why end
        sc.oy = res and tonumber(res.y) or 62
        -- the player's own view needs the right eye height: stand exactly on the ground
        if not def.camera and tp then
            tp.y = sc.oy + ((p.at or {})[2] or 0) + 0.05
            serverOp(r, 'prepare', { pos = tp, heading = heading })
            sleep(r, 1)
        end
    end
    -- the d8-rails scenes: a railway with a train, laid once per run where the scene is (the area is loaded now); it
    -- digs a bed for the track, so never where an admin stands (the server does not start such a scene there)
    -- an open loop (shape = 'loop', d8-rails 0.1.15) digs nothing, so it may also be laid where the admin stands
    if type(def.railway) == 'table' and sc.ox and sc.oz and (not here or def.railway.shape == 'loop') then
        local rw = def.railway
        local res
        if rw.shape == 'loop' then
            -- its start piece at rw.at; the server says where its gap and middle are and where to stand by its open end
            local at = abs(sc, rw.at or { 0, 0, 0 })
            ok, why, res = serverOp(r, 'railway', { shape = 'loop', x = at.x, y = sc.oy and at.y or nil, z = at.z,
                heading = turned(sc, rw.heading or 90), long = rw.long, short = rw.short }, cfg('StepTimeout', 12) + 10)
        else
            ok, why, res = serverOp(r, 'railway', { x = sc.ox, z = sc.oz, heading = rw.heading, pieces = rw.pieces,
                consist = rw.consist, lights = rw.lights, wreck = rw.wreck }, cfg('StepTimeout', 12) + 10)
        end
        if not ok then return false, why end
        sc.rail = type(res) == 'table' and res.geo or nil
        -- player = { atRail = true }: beside the open end the loop finishes in, facing it, on a block of its own
        if (def.player or {}).atRail and sc.rail and sc.rail.spot then
            local sp = sc.rail.spot
            serverOp(r, 'place', { blocks = { { name = cfg('Studio', {}).floor or 'concreteShapes:cube', x = sp.x, y = sp.y - 1, z = sp.z } } })
            serverOp(r, 'prepare', { pos = { x = sp.x, y = sp.y + 0.05, z = sp.z }, heading = sp.heading })
        end
        ok, why = sleep(r, 2)
        if not ok then return false, why end
    end
    if not propsFirst then
        ok, why = placeProps()
        if not ok then return false, why end
    end
    -- camera
    local cam = cameraOpts(sc, def.camera)
    if cam then
        local set, err = SetCinematicCamera(cam)
        if not set then return false, 'camera: ' .. tostring(err) end
        ok, why = sleep(r, (tonumber(cam.duration) or 0) + 0.4)
        if not ok then return false, why end
    else
        ClearCinematicCamera()
    end
    -- screens and demo data
    ok, why = doActions(r, sc, def.setup)
    if not ok then return false, why end
    -- pictures
    local taken = 0
    for _, shot in ipairs(def.shots or {}) do
        ok, why = takeShot(r, sc, shot)
        if ok then taken = taken + 1
        else
            log(('[%s] %s'):format(sc.id, tostring(why)))
            if cancelled(r) then return false, why end
        end
    end
    return true, nil, taken
end

local function sceneCleanup(r, sc, def)
    r.cleaning = true
    doActions(r, sc, def.cleanup)
    for _, id in ipairs(sc.points or {}) do pcall(RemoveInteraction, id) end
    for _, id in ipairs(sc.markers or {}) do pcall(RemoveMarker, id) end
    local take = native('TakeLocalItem')
    for _, g in ipairs(sc.given) do
        if take then pcall(take, g[1], g[2]) end
    end
    -- a screen that kept the cursor must never outlive its scene
    local focused = native('IsNuiFocused')
    if focused and focused() then pcall(SetNuiFocus, false, false) end
    if not r.stopping then
        serverOp(r, 'clear', {}, cfg('StepTimeout', 12))
        -- a loop is the scene's own: the next scene in the studio does not show it
        if type(def.railway) == 'table' and def.railway.shape == 'loop' then serverOp(r, 'takeup', {}, cfg('StepTimeout', 12)) end
    end
    r.cleaning = false
end

-- Metres between the four copies of a block in a rotation run: RotationGap, or for a model as long as that or longer
-- (BlockSizes) its own length plus RotationAir, so even turned sideways it keeps air to its neighbour. A scene's rotationGap (the
-- older way) still counts where it gives more.
local function rotationGap(name)
    local gap = tonumber(cfg('RotationGap', 3)) or 3
    local size = (cfg('BlockSizes', {}) or {})[name]
    local long = type(size) == 'table' and math.max(tonumber(size.l) or 0, tonumber(size.w) or 0) or tonumber(size)
    -- a model shorter than the gap fits as it is (the short ones stay where they are)
    if long and long >= gap then gap = long + (tonumber(cfg('RotationAir', 3)) or 3) end
    for _, sc in pairs(cfg('Scenes', {})) do
        local g = type(sc) == 'table' and tonumber(sc.rotationGap)
        if g and g > gap then
            for _, b in ipairs(sc.blocks or {}) do
                if b.name == name then gap = g break end
            end
        end
    end
    return gap
end

-- /showcase rotations <family|scene>: one block four times in the studio, rotation 0 1 2 3 from left to right
local function rotationScene(id)
    local name = id:match('^rot:(.+)$')
    if not name then return nil end
    local gap = rotationGap(name)
    local blocks = {}
    for rot = 0, 3 do blocks[#blocks + 1] = { name = name, at = { (rot - 2) * gap, 0, 3 }, rotation = rot } end
    return {
        family = 'calibrate', resource = 'rotations', title = name .. ' at rotation 0 1 2 3 (left to right)', caption = '',
        place = 'studio', time = { 12, 30 }, weather = 'clear', wait = 1,
        -- the row reaches from -2 gaps to one gap plus the model's own length: keep all of it free of block gravity
        room = 3 * gap,
        blocks = blocks,
        -- level with the blocks, close enough that each copy fills about a quarter of the picture
        camera = { pos = { -0.5 * gap + 0.5, 1.1, 3 - 2.6 * gap }, lookAt = { -0.5 * gap + 0.5, 0.7, 3 }, fov = 55, focus = { aperture = 4 } },
        shots = { { name = 'rot-' .. name:gsub('[^%w_%-]', '_'), mode = 'clean' } },
    }
end

-- ---------------------------------------------------------------------------------------------------------------
-- The photo round (/showcase photos): every picture of Config.Photos is built like a scene, then the run waits for the
-- admin. The next key takes it under the photo's own file name, the skip key leaves it out. A photo marked manual is
-- one the game itself has to show (a menu, the console): the admin takes it with their own screenshot key.
-- ---------------------------------------------------------------------------------------------------------------
local function photoFile(ph)
    local f = tostring(ph.file or 'photo'):gsub('%.png$', ''):gsub('[^%w_%-%.]', '_')
    return f
end

-- 'photo:<n>' as the scene to build, the photo, and the shot of its scene whose camera and steps it uses
local function photoScene(id)
    local n = tonumber(type(id) == 'string' and id:match('^photo:(%d+)$'))
    local ph = n and cfg('Photos', {})[n]
    if type(ph) ~= 'table' then return nil end
    local base = ph.scene and cfg('Scenes', {})[ph.scene]
    local def = copy(type(base) == 'table' and base or {})
    for k, v in pairs(type(ph.def) == 'table' and ph.def or {}) do def[k] = copy(v) end
    local shot = {}
    for _, sh in ipairs(type(base) == 'table' and base.shots or {}) do
        if sh.name == ph.shot then shot = sh end
    end
    def.shots = nil   -- the round takes no picture by itself
    if ph.manual and def.wait == nil and not def.place and not def.origin then def.wait = 0.5 end
    return def, ph, shot, n
end

local function photoAnswer(answer)
    local r = run
    if r and r.holding then r.answer = answer return true end
    return false
end

local function holdPhoto(r, sc, ph, shot, n)
    -- the scene's shot may have a camera of its own (a close-up after the wide view)
    local cam = type(shot.camera) == 'table' and cameraOpts(sc, shot.camera) or nil
    if cam then
        local set, err = SetCinematicCamera(cam)
        if not set then return false, 'camera: ' .. tostring(err) end
        local moved, mwhy = sleep(r, (tonumber(cam.duration) or 0) + 0.4)
        if not moved then return false, mwhy end
    end
    -- a page with the cursor would put the cursor in the picture and keep the keys from the round: the page stays, the
    -- cursor goes
    local focused = native('IsNuiFocused')
    if focused and focused() then pcall(SetNuiFocus, false, false) end
    local file = photoFile(ph)
    local total = #(r.ids or {})
    local nextKey, skipKey = tostring(cfg('PhotoNextKey', 'PAGEDOWN')), tostring(cfg('PhotoSkipKey', 'PAGEUP'))
    local hintS = tonumber(cfg('PhotoHintSeconds', 6)) or 6
    local msg
    if ph.manual then
        msg = ('photo %d/%d, yours to take: %s (for %s). %s Take it with your own screenshot key and save it as %s.png, then %s; %s skips it')
            :format(r.photoIndex, total, ph.what or file, ph.page or '?', ph.hint or '', file, nextKey, skipKey)
    else
        msg = ('photo %d/%d: %s.png (for %s): %s.%s %s takes it, %s skips it')
            :format(r.photoIndex, total, file, ph.page or '?', ph.what or '', ph.hint and (' ' .. ph.hint .. '.') or '', nextKey, skipKey)
    end
    log(msg)
    notify(msg, 'info', hintS)
    local shownAt = nowS()
    r.deadline, r.answer, r.holding = nil, nil, true
    local untilT = nowS() + (tonumber(cfg('PhotoWait', 900)) or 900)
    local why
    while not r.answer do
        why = cancelled(r)
        if why then break end
        if nowS() > untilT then why = 'no answer within ' .. cfg('PhotoWait', 900) .. ' s' break end
        r.beat = nowS()
        Wait(50)
    end
    r.holding = false
    local answer = r.answer
    r.answer = nil
    local entry = { n = n, file = file .. '.png', page = ph.page, what = ph.what }
    r.photos[#r.photos + 1] = entry
    if why then entry.result = 'not taken: ' .. why return false, why end
    if answer == 'skip' then
        entry.result = 'skipped'
        log(('photo %s skipped'):format(entry.file))
        return true
    end
    if ph.manual then
        entry.result = 'yours'
        log(('photo %s: your own screenshot, to be saved as %s'):format(entry.file, entry.file))
        return true
    end
    -- the round's own message must not be in a picture that keeps the HUD
    local mode = ph.mode or shot.mode or 'clean'
    if mode == 'full' then
        local rest = shownAt + hintS + 0.5 - nowS()
        if rest > 0 then
            local ok, swhy = sleep(r, rest)
            if not ok then entry.result = 'not taken: ' .. swhy return false, swhy end
        end
    end
    local ok, swhy = doActions(r, sc, shot.before)
    if ok then ok, swhy = doActions(r, sc, ph.before) end
    if ok then ok, swhy = sleep(r, tonumber(ph.delay) or cfg('ShotDelay', 0.8)) end
    if ok then ok, swhy = waitForCapture(r) end
    if not ok then entry.result = 'not taken: ' .. tostring(swhy) return false, swhy end
    local opts = shotOpts(sc, { mode = mode, page = ph.keepPage or shot.page })
    if ph.hands then opts.hidePlayerHands = false end
    local path, err = capture(r, file, opts)
    if not path then entry.result = 'not taken: ' .. tostring(err) return false, err end
    entry.result, entry.path = 'taken', path
    shotBook[entry.file] = { family = 'photos', resource = sc.resource or 'photos', scene = sc.id, shot = file, mode = mode,
        title = ph.what or file, caption = ph.page or '', file = entry.file, path = path, page = ph.page }
    log(('photo %s saved: %s'):format(entry.file, path))
    return true
end

local function runPhoto(r, id)
    local def, ph, shot, n = photoScene(id)
    if not def then log('no photo ' .. tostring(id)) return end
    r.photoIndex = (r.photoIndex or 0) + 1
    local sc = { id = ph.scene or ('photo-' .. n), family = def.family or 'photos', resource = def.resource, title = ph.what,
        caption = ph.page, given = {}, points = {}, markers = {}, here = ph.here == true or def.here == true }
    r.sceneTimeout = tonumber(def.timeout) or cfg('SceneTimeout', 120)
    r.deadline = nowS() + r.sceneTimeout
    log(('photo %d/%d: %s'):format(r.photoIndex, #r.ids, photoFile(ph)))
    local ok, why = sceneBody(r, sc, def)
    if ok then ok, why = holdPhoto(r, sc, ph, shot, n)
    else
        r.photos[#r.photos + 1] = { n = n, file = photoFile(ph) .. '.png', page = ph.page, what = ph.what, result = 'not built: ' .. tostring(why) }
    end
    r.deadline = nil
    if not ok then log(('photo %s: %s'):format(photoFile(ph), tostring(why))) end
    sceneCleanup(r, sc, def)
end

-- id: a scene id, 'here:<scene id>' (that scene where the admin stands) or 'rot:<block>' (a rotation check)
local function runScene(r, id)
    if type(id) == 'string' and id:match('^photo:') then return runPhoto(r, id) end
    local real = type(id) == 'string' and id:match('^here:(.+)$') or nil
    local sid = real or id
    local def = cfg('Scenes', {})[sid] or rotationScene(sid)
    if type(def) ~= 'table' then log('no scene ' .. tostring(id)) return end
    local sc = { id = sid, family = def.family, resource = def.resource, title = def.title, caption = def.caption, given = {},
        points = {}, markers = {}, here = real ~= nil or def.here == true }
    -- a scene with many shots may take longer than the usual limit (timeout = seconds)
    r.sceneTimeout = tonumber(def.timeout) or cfg('SceneTimeout', 120)
    r.deadline = nowS() + r.sceneTimeout
    log(('scene %s: %s%s'):format(sid, def.title or '', sc.here and ' (where you stand)' or ''))
    local ok, why, taken = sceneBody(r, sc, def)
    r.deadline = nil
    if ok then log(('scene %s done (%d shot(s))'):format(sid, taken or 0))
    else log(('scene %s skipped: %s'):format(sid, tostring(why))) end
    sceneCleanup(r, sc, def)
end

-- ---------------------------------------------------------------------------------------------------------------
-- The run
-- ---------------------------------------------------------------------------------------------------------------
local function saveManifest(r)
    if #r.manifest == 0 and #r.photos == 0 then return end
    -- every picture of this game session, not only this run: a later /showcase orp keeps the d8 entries
    local all = {}
    for _, e in pairs(shotBook) do all[#all + 1] = e end
    table.sort(all, function(a, b) return a.file < b.file end)
    local data = { generator = RES, shots = all, photos = #r.photos > 0 and r.photos or nil }
    local save = native('SaveScreenshotManifest')
    local path, why
    if save then path, why = save(data) end
    if path then log('manifest saved: ' .. path)
    else log('manifest (not saved: ' .. tostring(why or 'no SaveScreenshotManifest') .. '): ' .. ((json and json.encode) and json.encode(data) or '')) end
end

local function endRun(r, why)
    if r.ended then return end
    r.ended = true
    if run == r then run = nil end
    local clear = native('ClearCinematicCamera')
    if clear then pcall(clear) end
    local hc = native('SetHudComponentVisible')
    if hc then pcall(hc, 'questTracker', true) end
    saveManifest(r)
    if #r.photos > 0 then
        local counts = { taken = 0, yours = 0, skipped = 0, other = 0 }
        log('photo round: which picture is which file')
        for _, e in ipairs(r.photos) do
            local k = counts[e.result] and e.result or 'other'
            counts[k] = counts[k] + 1
            log(('  %-34s %-10s %s (%s)'):format(e.file, e.result or '?', e.page or '?', e.what or ''))
        end
        notify(('photo round: %d taken, %d yours to rename, %d skipped, %d not made (list in the F1 console)')
            :format(counts.taken, counts.yours, counts.skipped, counts.other), 'success', 10)
    end
    TriggerServerEvent('d8-showcase:finish', why or 'done', r.runId)
    local pics = #r.manifest
    for _, e in ipairs(r.photos) do if e.result == 'taken' then pics = pics + 1 end end
    log(('run ended (%s): %d picture(s)'):format(why or 'done', pics))
    if #r.photos == 0 then notify(('%d picture(s) in Day8/screenshots/%s (%s)'):format(pics, RES, why or 'done'), 'success') end
end

local function startRun(ids, runId)
    if run then endRun(run, 'restarted') end
    for _, n in ipairs({ 'TakeScreenshot', 'GetScreenshotStatus', 'IsScreenshotPending', 'SetCinematicCamera', 'ClearCinematicCamera' }) do
        if not native(n) then
            log('this Day8Core has no ' .. n .. ' (the showcase natives): nothing is run')
            TriggerServerEvent('d8-showcase:finish', 'no showcase natives')
            return
        end
    end
    -- a screen with the cursor (a character screen, a menu) would end up in every picture and get clicks meant for
    -- nothing: close it first
    local focused = native('IsNuiFocused')
    if focused and focused() then
        local msg = 'close the open screen first (it has the cursor), then start the showcase again'
        log(msg)
        notify(msg, 'error')
        TriggerServerEvent('d8-showcase:finish', 'a screen was open', runId)
        return
    end
    -- where the admin stands and looks before anything moves them: /showcase here builds its scenes there
    local anchor
    pcall(function()
        local ped = PlayerPedId()
        local c = GetEntityCoords(ped)
        if type(c) == 'table' or type(c) == 'userdata' then
            local x, y, z = tonumber(c.x), tonumber(c.y), tonumber(c.z)
            if x and z then anchor = { x = x, y = y or 0, z = z, heading = tonumber(GetEntityHeading(ped)) or 0 } end
        end
    end)
    local r = { ids = ids, manifest = {}, photos = {}, beat = nowS(), runId = runId, anchor = anchor }
    run = r
    notify(('%d scene(s); %s stops the run'):format(#ids, cfg('StopKey', 'END')))
    -- the game's quest tracker (a new character's tutorial list) is not part of what a resource shows
    local hc = native('SetHudComponentVisible')
    if hc then pcall(hc, 'questTracker', false) end
    CreateThread(function()
        log(('run of %d scene(s): %s'):format(#ids, table.concat(ids, ', ')))
        local i = 1
        while i <= #r.ids do   -- scenes can be added while the run goes (another /showcase)
            if r ~= run or r.stopping then break end
            runScene(r, r.ids[i])
            i = i + 1
        end
        endRun(r, r.stopping and 'stopped' or 'done')
    end)
end

local function stopRun(why)
    local r = run
    if not r then return false end
    r.stopping = true
    -- camera and input back at once; the runner's own thread ends at its next wait
    endRun(r, why or 'stopped')
    return true
end

-- A runner thread that died (a script error) must not leave the camera on.
CreateThread(function()
    while true do
        Wait(1000)
        local r = run
        if r and not r.stopping and nowS() - (r.beat or 0) > cfg('SceneTimeout', 120) + 30 then
            log('the runner stopped answering; putting everything back')
            stopRun('runner stuck')
        end
    end
end)

-- skipped: scenes whose resource is not on the server; notes: other scenes left out, with why
-- 'photo:3' in a list as its file name, so the admin knows which picture is not made here
local function named(text)
    return (tostring(text):gsub('photo:(%d+)', function(n)
        local ph = cfg('Photos', {})[tonumber(n)]
        return type(ph) == 'table' and (photoFile(ph) .. '.png') or ('photo ' .. n)
    end))
end

local function logSkipped(skipped, notes)
    if type(skipped) == 'table' and #skipped > 0 then log('skipped (resource not on this server): ' .. named(table.concat(skipped, ', '))) end
    if type(notes) == 'table' then for _, n in ipairs(notes) do log('skipped ' .. named(n)) end end
end

RegisterNetEvent('d8-showcase:begin', function(ids, skipped, runId, notes)
    if type(ids) ~= 'table' then return end
    logSkipped(skipped, notes)
    startRun(ids, runId)
end)

RegisterNetEvent('d8-showcase:more', function(ids, skipped, notes)
    if type(ids) ~= 'table' then return end
    logSkipped(skipped, notes)
    if not run then startRun(ids) return end
    for _, id in ipairs(ids) do run.ids[#run.ids + 1] = id end
    log(('%d scene(s) added: %s'):format(#ids, table.concat(ids, ', ')))
end)

RegisterNetEvent('d8-showcase:halt', function() stopRun('stopped') end)

RegisterNetEvent('d8-showcase:refused', function(why)
    log(tostring(why))
    notify(tostring(why), 'error')
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------------------------------
local HELP = {
    '/showcase here                 the "here" scenes where you stand: look the way the pictures should look first',
    '/showcase here <scenes>        any scenes or families where you stand (the sky studio above you)',
    '/showcase <scene|family> ...   scenes at their own places; several at once in one run',
    '/showcase all                  every scene of the run order that fits this server',
    '/showcase list                 the families and their scenes',
    '/showcase rotations <scene|family>   each block of studio scenes at rotation 0 1 2 3 (left to right)',
    '/showcase pos                  where you stand and look, for writing a scene',
    '/showcase photos [word]        the photo round: the pictures the site still needs, one by one (word: only those whose file or page has it)',
    '/showcase next | skip          in the photo round: take this picture / leave it out (or ' .. tostring(cfg('PhotoNextKey', 'PAGEDOWN')) .. ' / ' .. tostring(cfg('PhotoSkipKey', 'PAGEUP')) .. ')',
    '/showcase stop                 stops the run and puts everything back (or the ' .. tostring(cfg('StopKey', 'END')) .. ' key)',
}

-- The families in run order, each with its scenes; scenes outside the run order are run by hand only.
local function listScenes()
    local scenes, fams, byFam, inOrder = cfg('Scenes', {}), {}, {}, {}
    local function add(id, sc)
        local f = sc.family or '?'
        if not byFam[f] then byFam[f] = {}; fams[#fams + 1] = f end
        local list = byFam[f]
        list[#list + 1] = id
    end
    for _, id in ipairs(cfg('Order', {})) do
        if type(scenes[id]) == 'table' and not scenes[id].manual then inOrder[id] = true; add(id, scenes[id]) end
    end
    local manual = {}
    for id, sc in pairs(scenes) do if type(sc) == 'table' and not inOrder[id] then manual[#manual + 1] = id end end
    table.sort(manual)
    for _, f in ipairs(fams) do log(('%s (%d): %s'):format(f, #byFam[f], table.concat(byFam[f], ', '))) end
    if #manual > 0 then log('by hand only: ' .. table.concat(manual, ', ')) end
end

RegisterCommand('showcase', function(_, args)
    local what = (args and #args > 0) and table.concat(args, ' ') or 'help'
    if what == 'help' then
        for _, line in ipairs(HELP) do log(line) end
    elseif what == 'stop' then
        if not stopRun('stopped') then log('no run is going on') end
        TriggerServerEvent('d8-showcase:request', 'stop')
    elseif what == 'list' then
        listScenes()
    elseif what == 'next' or what == 'skip' then
        if not photoAnswer(what) then log('no photo is waiting') end
    elseif what == 'pos' then
        local ped = PlayerPedId()
        local c = GetEntityCoords(ped)
        local h = GetEntityHeading(ped) or 0
        if c then log(('origin = { x = %.1f, y = %.1f, z = %.1f }, heading = %d'):format(c.x, c.y, c.z, math.floor(h + 0.5))) end
    else
        TriggerServerEvent('d8-showcase:request', what)
    end
end, false)

RegisterCommand('+showcase_stop', function()
    if stopRun('stopped') then TriggerServerEvent('d8-showcase:request', 'stop') end
end, false)
RegisterCommand('-showcase_stop', function() end, false)
RegisterKeyMapping('+showcase_stop', 'Stop the screenshot showcase', 'keyboard', cfg('StopKey', 'END'))
RegisterCommand('+showcase_next', function() photoAnswer('next') end, false)
RegisterCommand('-showcase_next', function() end, false)
RegisterKeyMapping('+showcase_next', 'Photo round: take this picture', 'keyboard', cfg('PhotoNextKey', 'PAGEDOWN'))
RegisterCommand('+showcase_skip', function() photoAnswer('skip') end, false)
RegisterCommand('-showcase_skip', function() end, false)
RegisterKeyMapping('+showcase_skip', 'Photo round: leave this picture out', 'keyboard', cfg('PhotoSkipKey', 'PAGEUP'))

-- For d8-tour: a scene's definition as JSON text. A whole scene (shots, demo data with positions) is nested deeper than
-- the plain data that may cross between resources, so it travels as text and the tour decodes it again.
exports('GetSceneJson', function(id)
    local def = cfg('Scenes', {})[tostring(id)]
    if type(def) ~= 'table' or not (json and json.encode) then return nil end
    local ok, text = pcall(json.encode, def)
    return ok and text or nil
end)

-- for the tests: the pieces that are plain functions
D8Showcase = { abs = abs, resolve = resolve, cameraOpts = cameraOpts, railPose = railPose, shotOpts = shotOpts, shortName = shortName,
    rotationScene = rotationScene, rotationGap = rotationGap, photoScene = photoScene, photoFile = photoFile,
    isRunning = function() return run ~= nil end, photoWaiting = function() return run ~= nil and run.holding == true end }
