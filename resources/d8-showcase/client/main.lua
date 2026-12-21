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
-- Positions: offsets from the scene's origin (y = metres above the ground there)
-- ---------------------------------------------------------------------------------------------------------------
local function abs(sc, o)
    if type(o) ~= 'table' then return nil end
    local ox, oy, oz = sc.ox or 0, sc.oy or 0, sc.oz or 0
    return { x = ox + (tonumber(o[1] or o.x) or 0), y = oy + (tonumber(o[2] or o.y) or 0), z = oz + (tonumber(o[3] or o.z) or 0) }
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
local function cameraOpts(sc, cam)
    if type(cam) ~= 'table' then return nil end
    if type(cam.orbit) == 'table' then
        local o = cam.orbit
        local t = abs(sc, o.target or { 0, 1, 0 })
        local radius, height = tonumber(o.radius) or 6, tonumber(o.height) or 2
        local function at(deg)
            local rad = math.rad(deg)
            return { x = t.x + math.sin(rad) * radius, y = (sc.oy or 0) + height, z = t.z + math.cos(rad) * radius }
        end
        local a0, a1 = tonumber(o.from) or 200, tonumber(o.to) or 160
        return {
            from = { pos = at(a0), lookAt = t },
            pos = at(a1), lookAt = t, fov = o.fov, duration = tonumber(o.duration) or 5, focus = cam.focus or o.focus,
            showPlayer = cam.showPlayer, showHands = cam.showHands, freeze = cam.freeze,
        }
    end
    -- showPlayer draws the player's own body (the game's third-person view), e.g. when they sit or lie down
    local opts = { pos = abs(sc, cam.pos), fov = cam.fov, duration = cam.duration, ease = cam.ease, focus = cam.focus,
        showPlayer = cam.showPlayer, showHands = cam.showHands, freeze = cam.freeze }
    if cam.lookAt then opts.lookAt = abs(sc, cam.lookAt) else opts.rot = cam.rot end
    if type(cam.from) == 'table' then
        opts.from = { pos = abs(sc, cam.from.pos), fov = cam.from.fov }
        if cam.from.lookAt then opts.from.lookAt = abs(sc, cam.from.lookAt) else opts.from.rot = cam.from.rot end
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
    local o = { superSize = cfg('SuperSize', 'auto'), aspect = cfg('Aspect', '16:9'), hidePlayerHands = true }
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

local function takeShot(r, sc, shot)
    -- a shot may have a camera of its own (a close-up after the scene's wide view); the next shots keep it
    if type(shot.camera) == 'table' then
        local cam = cameraOpts(sc, shot.camera)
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
    local untilT = nowS() + cfg('ShotTimeout', 15)
    while IsScreenshotPending() do
        if nowS() > untilT then return false, 'another screenshot did not finish' end
        ok, why = sleep(r, 0.1)
        if not ok then return false, why end
    end
    local function capture(name, opts)
        local path, err = TakeScreenshot(name, opts)
        if not path then return false, 'screenshot ' .. name .. ': ' .. tostring(err) end
        local untilT2 = nowS() + cfg('ShotTimeout', 15)
        while true do
            local state, fail = GetScreenshotStatus(path)
            if state == 'saved' then return path end
            if state == 'failed' then return false, 'screenshot ' .. name .. ': ' .. tostring(fail) end
            if nowS() > untilT2 then return false, 'screenshot ' .. name .. ': not saved in time' end
            local slept, swhy = sleep(r, 0.1)
            if not slept then return false, swhy end
        end
    end
    local name = shortName(sc) .. '-' .. (shot.name or 'shot')
    local path, err = capture(name, shotOpts(sc, shot))
    if not path then return false, err end
    -- the same view without any page right after a 'ui' shot: the difference between the two is exactly where the
    -- screen is, so the card maker can enlarge it without anyone measuring
    local bg
    if (shot.mode or 'clean') == 'ui' and cfg('UiBackground', true) ~= false then
        local bgPath = capture(name .. '-bg', shotOpts(sc, { mode = 'clean' }))
        if bgPath then bg = name .. '-bg.png' end
    end
    local entry = {
        family = sc.family or 'd8', resource = sc.resource or sc.id, scene = sc.id, shot = shot.name or 'shot',
        mode = shot.mode or 'clean', title = sc.title or sc.id, caption = sc.caption or '',
        file = name .. '.png', path = path, bg = bg, zoom = shot.zoom, kicker = sc.kicker, main = shot.main,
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
    -- where
    local place = def.origin or (def.place and cfg('Places', {})[def.place])
    if def.place == 'studio' then
        -- the raised studio, built once per run: first stand on the ground there so its chunks are loaded
        local ok, why, res
        if not r.studio then
            ok, why = serverOp(r, 'near', {})
            if not ok then return false, 'studio: ' .. tostring(why) end
            local slept, swhy = sleep(r, cfg('ChunkWait', 6) + 2)
            if not slept then return false, swhy end
        end
        ok, why, res = serverOp(r, 'studio', {}, cfg('StepTimeout', 12) + 10)
        if not ok then return false, 'studio: ' .. tostring(why) end
        r.studio = res
        place = { x = res.x + 0.5, y = res.y, z = res.z + 0.5 }
    end
    if def.place and not place then return false, 'unknown place ' .. tostring(def.place) end
    place = place or {}
    sc.ox, sc.oz = tonumber(place.x), tonumber(place.z)
    sc.oy = tonumber(place.y)
    local p = def.player or {}
    -- with a camera of its own the player stands out of view; a scene that needs the player's aim keeps its spot
    -- keepPlayer: the player is part of the shot (sitting on the sofa) and keeps the scene's own spot
    if def.place == 'studio' and def.camera and not def.keepPlayer and r.studio and r.studio.spot then p = { at = r.studio.spot, heading = 0 } end
    local tp = nil
    if sc.ox and sc.oz then
        local at = p.at or { 0, 0, 0 }
        tp = { x = sc.ox + (at[1] or 0), y = (sc.oy or 62) + (at[2] or 0) + 0.5, z = sc.oz + (at[3] or 0) }
    end
    -- props
    local function placeProps()
        if not (def.blocks or def.vehicles) then return true end
        local blocks, vehicles = {}, {}
        for _, b in ipairs(def.blocks or {}) do
            local w = abs(sc, b.at)
            blocks[#blocks + 1] = { name = b.name, x = w.x, y = w.y, z = w.z, rotation = b.rotation, asPlayer = b.asPlayer, paint = b.paint }
        end
        for _, v in ipairs(def.vehicles or {}) do
            local w = abs(sc, v.at)
            vehicles[#vehicles + 1] = { item = v.item, x = w.x, y = w.y, z = w.z, heading = v.heading }
        end
        local ok2, why2, res = serverOp(r, 'place', { blocks = blocks, vehicles = vehicles })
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
    local ok, why = serverOp(r, 'prepare', { pos = tp, heading = p.heading, time = def.time, weather = def.weather })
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
            serverOp(r, 'prepare', { pos = tp, heading = p.heading })
            sleep(r, 1)
        end
    end
    -- the d8-rails scenes: a railway with a train, laid once per run where the scene is (the area is loaded now)
    if type(def.railway) == 'table' and sc.ox and sc.oz then
        local rw = def.railway
        ok, why = serverOp(r, 'railway', { x = sc.ox, z = sc.oz, heading = rw.heading, pieces = rw.pieces,
            consist = rw.consist, lights = rw.lights, wreck = rw.wreck }, cfg('StepTimeout', 12) + 10)
        if not ok then return false, why end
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
    local take = native('TakeLocalItem')
    for _, g in ipairs(sc.given) do
        if take then pcall(take, g[1], g[2]) end
    end
    -- a screen that kept the cursor must never outlive its scene
    local focused = native('IsNuiFocused')
    if focused and focused() then pcall(SetNuiFocus, false, false) end
    if not r.stopping then serverOp(r, 'clear', {}, cfg('StepTimeout', 12)) end
    r.cleaning = false
end

-- /showcase rotations <family|scene>: one block four times in the studio, rotation 0 1 2 3 from left to right
local function rotationScene(id)
    local name = id:match('^rot:(.+)$')
    if not name then return nil end
    local gap = cfg('RotationGap', 3)
    local blocks = {}
    for rot = 0, 3 do blocks[#blocks + 1] = { name = name, at = { (rot - 2) * gap, 0, 3 }, rotation = rot } end
    return {
        family = 'calibrate', resource = 'rotations', title = name .. ' at rotation 0 1 2 3 (left to right)', caption = '',
        place = 'studio', time = { 12, 30 }, weather = 'clear', wait = 1,
        blocks = blocks,
        -- level with the blocks, close enough that each copy fills about a quarter of the picture
        camera = { pos = { -0.5 * gap + 0.5, 1.1, 3 - 2.6 * gap }, lookAt = { -0.5 * gap + 0.5, 0.7, 3 }, fov = 55, focus = { aperture = 4 } },
        shots = { { name = 'rot-' .. name:gsub('[^%w_%-]', '_'), mode = 'clean' } },
    }
end

local function runScene(r, id)
    local def = cfg('Scenes', {})[id] or rotationScene(id)
    if type(def) ~= 'table' then log('no scene ' .. tostring(id)) return end
    local sc = { id = id, family = def.family, resource = def.resource, title = def.title, caption = def.caption, given = {} }
    -- a scene with many shots may take longer than the usual limit (timeout = seconds)
    r.sceneTimeout = tonumber(def.timeout) or cfg('SceneTimeout', 120)
    r.deadline = nowS() + r.sceneTimeout
    log(('scene %s: %s'):format(id, def.title or ''))
    local ok, why, taken = sceneBody(r, sc, def)
    r.deadline = nil
    if ok then log(('scene %s done (%d shot(s))'):format(id, taken or 0))
    else log(('scene %s skipped: %s'):format(id, tostring(why))) end
    sceneCleanup(r, sc, def)
end

-- ---------------------------------------------------------------------------------------------------------------
-- The run
-- ---------------------------------------------------------------------------------------------------------------
local function saveManifest(r)
    if #r.manifest == 0 then return end
    -- every picture of this game session, not only this run: a later /showcase orp keeps the d8 entries
    local all = {}
    for _, e in pairs(shotBook) do all[#all + 1] = e end
    table.sort(all, function(a, b) return a.file < b.file end)
    local data = { generator = RES, shots = all }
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
    TriggerServerEvent('d8-showcase:finish', why or 'done', r.runId)
    log(('run ended (%s): %d picture(s)'):format(why or 'done', #r.manifest))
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
        local notify = rawget(_G, 'Notify')
        if notify then pcall(notify, 'Showcase: ' .. msg, { type = 'error', seconds = 6 }) end
        TriggerServerEvent('d8-showcase:finish', 'a screen was open', runId)
        return
    end
    local r = { ids = ids, manifest = {}, beat = nowS(), runId = runId }
    run = r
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

RegisterNetEvent('d8-showcase:begin', function(ids, skipped, runId)
    if type(ids) ~= 'table' then return end
    if type(skipped) == 'table' and #skipped > 0 then log('skipped (resource not on this server): ' .. table.concat(skipped, ', ')) end
    startRun(ids, runId)
end)

RegisterNetEvent('d8-showcase:more', function(ids, skipped)
    if type(ids) ~= 'table' then return end
    if type(skipped) == 'table' and #skipped > 0 then log('skipped (resource not on this server): ' .. table.concat(skipped, ', ')) end
    if not run then startRun(ids) return end
    for _, id in ipairs(ids) do run.ids[#run.ids + 1] = id end
    log(('%d scene(s) added: %s'):format(#ids, table.concat(ids, ', ')))
end)

RegisterNetEvent('d8-showcase:halt', function() stopRun('stopped') end)

RegisterNetEvent('d8-showcase:refused', function(why) log(tostring(why)) end)

-- ---------------------------------------------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------------------------------------------
RegisterCommand('showcase', function(_, args)
    local what = (args and #args > 0) and table.concat(args, ' ') or 'all'
    if what == 'stop' then
        if not stopRun('stopped') then log('no run is going on') end
        TriggerServerEvent('d8-showcase:request', 'stop')
    elseif what == 'list' then
        log('scenes: ' .. table.concat(cfg('Order', {}), ', ') .. '  (or a family: d8, orp, feel; /showcase rotations <family|scene> shows every block at rotation 0-3)')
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

-- For d8-tour: a scene's definition as JSON text. A whole scene (shots, demo data with positions) is nested deeper than
-- the plain data that may cross between resources, so it travels as text and the tour decodes it again.
exports('GetSceneJson', function(id)
    local def = cfg('Scenes', {})[tostring(id)]
    if type(def) ~= 'table' or not (json and json.encode) then return nil end
    local ok, text = pcall(json.encode, def)
    return ok and text or nil
end)

-- for the tests: the pieces that are plain functions
D8Showcase = { abs = abs, resolve = resolve, cameraOpts = cameraOpts, shotOpts = shotOpts, shortName = shortName, isRunning = function() return run ~= nil end }
