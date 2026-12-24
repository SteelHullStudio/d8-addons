-- d8-tour client: the visitor's side of the tour. The server holds the visitor, builds each stop and says where it
-- stands; this game flies the camera, opens the demo screens of the stop's d8-showcase scene, tells its story on the
-- tour page and goes on to the next stop. Everything here is undone when the tour ends or the resource stops.

local RES = GetCurrentResourceName()
local SHOW = 'd8-showcase'

local tour = nil   -- { stops, i, token, paused, auto, opts, waiting, sc, def, exiting, inPause }

local function log(msg) print('[d8-tour] ' .. msg) end

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end

local function call(name, ...)
    local f = native(name)
    if not f then return nil end
    local ok, a, b = pcall(f, ...)
    if not ok then return nil, a end
    return a, b
end

local function nowS() return GetGameTimer() / 1000 end

-- ---------------------------------------------------------------------------------------------------------------
-- The scene helpers of d8-showcase's runner, the same here, so a scene looks the same in the tour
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
        local a0, a1 = tonumber(o.from) or 200, tonumber(o.to) or 160
        return {
            from = { pos = at(a0), lookAt = t },
            pos = at(a1), lookAt = t, fov = o.fov, duration = tonumber(o.duration) or 5, focus = cam.focus or o.focus,
            showPlayer = cam.showPlayer, showHands = cam.showHands, freeze = cam.freeze,
        }
    end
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
-- Waiting: every wait belongs to one stop (its token); a newer stop or the end of the tour stops it
-- ---------------------------------------------------------------------------------------------------------------
local function alive(tk) return tour ~= nil and tk ~= nil and tour.token == tk end

local function sleep(tk, seconds)
    local untilT = nowS() + (tonumber(seconds) or 0)
    while nowS() < untilT do
        if tk and not alive(tk) then return false end
        Wait(math.max(10, math.min(250, math.floor((untilT - nowS()) * 1000))))
    end
    return tk == nil or alive(tk)
end

-- Like sleep, but the time stands still while the visitor pauses the tour.
local function linger(tk, seconds)
    local left, last = tonumber(seconds) or 0, nowS()
    while left > 0 do
        if not alive(tk) then return false end
        Wait(math.max(10, math.min(100, math.floor(left * 1000))))
        local n = nowS()
        if not tour.paused then left = left - (n - last) end
        last = n
    end
    return alive(tk)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Actions of a scene (setup, before a view, cleanup): events, exports and commands of other resources with demo data
-- ---------------------------------------------------------------------------------------------------------------
local function doAction(tk, sc, a)
    if type(a) ~= 'table' then return true end
    if a.wait then return sleep(tk, math.min(tonumber(a.wait) or 0, tk and 15 or 2)) end
    if a.manualClose then return true end   -- the tour takes the cursor back after the stop
    local ok, err = pcall(function()
        if a.event then
            TriggerEvent(a.event, unpack(resolve(sc, a.args or {})))
        elseif a.export then
            local proxy = exports[a.export]
            proxy[a.fn](proxy, unpack(resolve(sc, a.args or {})))
        elseif a.command then
            ExecuteCommand(a.command)
        elseif a.give then
            local count = tonumber(a.count) or 1
            local fine, done = pcall(AddLocalItem, a.give, count)
            if fine and done ~= false then sc.given[#sc.given + 1] = { a.give, count } end
        end
    end)
    if not ok then log(('[%s] %s'):format(tostring(sc.id), tostring(err))) end
    return true   -- a failed action does not stop the stop: the view shows what is there
end

local function doActions(tk, sc, list)
    for _, a in ipairs(list or {}) do
        if not doAction(tk, sc, a) then return false end
    end
    return true
end

-- ---------------------------------------------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------------------------------------------
local function page(action, data)
    data = data or {}
    data.action = action
    SendNUIMessage(data)
end

local function focus()
    if tour and not tour.exiting then SetNuiFocus(true, true) end
end

-- A scene as its d8-showcase definition, read in this game (d8-showcase gives it as JSON text: a whole scene is nested
-- deeper than plain data may cross between resources).
local scenes = {}
local function sceneDef(id)
    if scenes[id] ~= nil then return scenes[id] or nil end
    local ok, text = pcall(function() return exports[SHOW]:GetSceneJson(id) end)
    local def = nil
    if ok and type(text) == 'string' and json and json.decode then def = json.decode(text) end
    scenes[id] = type(def) == 'table' and def or false
    return scenes[id] or nil
end

-- A stop without a camera of its own: a slow push-in at the visitor's eye, along the way the scene turns them.
local function eyeCamera(sc, def)
    if not (sc.ox and sc.oy and sc.oz) then return nil end
    local p = def.player or {}
    local at = p.at or {}
    local yaw = tonumber(p.heading) or 0
    local h = math.rad(yaw)
    local fx, fz = math.sin(h), math.cos(h)
    local eye = { x = sc.ox + (tonumber(at[1]) or 0), y = sc.oy + (tonumber(at[2]) or 0) + (tour.opts.eyeHeight or 1.62),
        z = sc.oz + (tonumber(at[3]) or 0) }
    return {
        from = { pos = { x = eye.x - fx * 0.9, y = eye.y + 0.3, z = eye.z - fz * 0.9 }, rot = { pitch = -7, yaw = yaw - 5, roll = 0 } },
        pos = eye, rot = { pitch = -3, yaw = yaw, roll = 0 }, fov = 62,
        duration = (tour.opts.flightSeconds or 4) + 2, ease = 'smooth',
    }
end

-- ---------------------------------------------------------------------------------------------------------------
-- Stops
-- ---------------------------------------------------------------------------------------------------------------
local play, outro

-- ---------------------------------------------------------------------------------------------------------------
-- Light: a look per shot (a vignette on the subject, warmth) and a key light, a warm lamp just above the camera that
-- lights what it looks at. One call per shot, nothing per frame; both go when the stop ends.
-- ---------------------------------------------------------------------------------------------------------------
local SHOT_LOOK, KEY_ID = 'd8-tour-shot', 'd8-tour-key'

local function merged(a, b)
    if type(a) ~= 'table' then return b end
    if type(b) ~= 'table' then return a end
    local out = {}
    for k, v in pairs(a) do out[k] = v end
    for k, v in pairs(b) do
        if type(v) == 'table' and type(out[k]) == 'table' then out[k] = merged(out[k], v) else out[k] = v end
    end
    return out
end

local function shotLook(stop, shot)
    local base = tour.opts.shotLook
    if stop and stop.spotlight and stop.spotlight.place == 'frame' then base = nil end   -- a full page: no vignette over it
    local look = merged(merged(base, stop and stop.look), shot and shot.look)
    if type(look) ~= 'table' or (stop and stop.look == false) then
        call('ClearPostProcess', SHOT_LOOK)
        return
    end
    look = merged(look, { id = SHOT_LOOK, priority = 10 })
    call('SetPostProcess', look)
end

local function keyLight(sc, stop, cam)
    local k = tour.opts.keyLight
    if type(k) ~= 'table' or k.enabled == false or (stop and stop.key == false)
        or (stop and stop.spotlight and stop.spotlight.place == 'frame') then
        call('RemoveLights', KEY_ID)
        return
    end
    local own = stop and type(stop.key) == 'table' and stop.key or {}
    local pos = nil
    if own.at and sc then pos = abs(sc, own.at)
    elseif cam and type(cam.pos) == 'table' then
        pos = { x = cam.pos.x, y = cam.pos.y + (tonumber(own.above or k.above) or 1.2), z = cam.pos.z }
    end
    if not pos then return end
    call('AddLightFigure', KEY_ID, {
        figure = { strokes = { { kind = 'bulbs', color = own.color or k.color or '#ffd7a8', width = 0.01,
            points = { { 0, 0, 0 } } } } },
        pos = pos, brightness = tonumber(own.brightness or k.brightness) or 1.6,
    })
end

local function lightOff()
    call('ClearPostProcess', SHOT_LOOK)
    call('RemoveLights', KEY_ID)
end

-- The stop's subject when it is a screen: that resource shows it in the middle of the picture (its SetSpotlight
-- export), the page dims the rest. Undone when the stop ends; the resource also undoes it when this one stops.
local function spotlightOn(stop)
    local s = stop and stop.spotlight
    if type(s) ~= 'table' or type(s.resource) ~= 'string' then return nil end
    local ok, err = pcall(function()
        local e = exports[s.resource]
        e.SetSpotlight(e, { place = s.place, scale = s.scale or tour.opts.spotlightScale, safe = tour.opts.safe,
            by = GetCurrentResourceName() })
    end)
    if not ok then log(('[%s] spotlight: %s'):format(s.resource, tostring(err))) return nil end
    page('spot', { on = true, dim = tour.opts.dim, safe = tour.opts.safe, place = s.place or 'center', hole = s.hole })
    return s.resource
end

local function spotlightOff(res)
    if not res then return end
    pcall(function() local e = exports[res]; e.SetSpotlight(e, nil) end)
    page('spot', { on = false })
end

-- A menu style's demo (its ShowcaseDemo export): step 1, 2, ... with fixed demo data; nil ends it.
local function demoStep(res, step)
    local ok, n = pcall(function() local e = exports[res]; return e.ShowcaseDemo(e, step) end)
    if not ok then log(('[%s] ShowcaseDemo: %s'):format(res, tostring(n))) return nil end
    return tonumber(n)
end

local function demoOff(res)
    if res then demoStep(res, nil) end
end

-- The views of a stop with beats (the opening): one caption after another, each with its own camera move.
local function runBeats(tk, sc, beats)
    for n, b in ipairs(beats) do
        local seconds = tonumber(b.seconds) or tour.opts.beatSeconds
        if type(b.camera) == 'table' then
            local c = cameraOpts(sc, b.camera)
            if c then
                c.duration = tonumber(c.duration) or seconds
                SetCinematicCamera(c)
                keyLight(sc, nil, c)
            end
        end
        page('beat', { n = n, total = #beats, kicker = b.kicker, title = b.title, text = b.text, seconds = seconds })
        if not linger(tk, seconds) then return false end
    end
    return true
end

-- The views of a menu style's stop: every demo step it has.
local function runDemo(tk, sc, res)
    sc.demo = res
    local total = demoStep(res, 1) or 1
    for n = 1, math.max(1, math.min(total, 12)) do
        if n > 1 then demoStep(res, n) end
        page('view', { n = n, total = total, seconds = tour.opts.styleSeconds })
        if not linger(tk, tour.opts.styleSeconds) then return false end
    end
    return true
end

-- The stop that ends: its scene's cleanup, the items it gave back, the cursor back on the tour page.
local function finishCurrent()
    if not tour or not tour.sc then return end
    local sc, def = tour.sc, tour.def
    tour.sc, tour.def = nil, nil
    lightOff()
    demoOff(sc.demo)
    spotlightOff(sc.spot)
    CreateThread(function()
        doActions(nil, sc, def and def.cleanup)
        for _, g in ipairs(sc.given or {}) do call('TakeLocalItem', g[1], g[2]) end
        focus()
    end)
end

local function runStop(tk, i, info)
    local stop = tour.stops[i]
    local def = sceneDef(stop.scene)
    if not def then
        log('no scene ' .. tostring(stop.scene) .. ' in d8-showcase here: stop skipped')
        page('skipped', { i = i })
        if tour.auto then if i < #tour.stops then play(i + 1) else outro() end end
        return
    end
    local sc = { id = stop.scene, ox = tonumber(info.ox), oy = tonumber(info.oy), oz = tonumber(info.oz), given = {},
        rail = type(info.rail) == 'table' and info.rail or nil }
    tour.sc, tour.def = sc, def
    page('stop', { i = i, total = #tour.stops, title = stop.title, text = stop.text, tag = stop.tag, bars = stop.bars ~= false })
    -- the first view: the scene's own camera, or the visitor's eye
    local cam = cameraOpts(sc, def.camera) or eyeCamera(sc, def)
    if cam then
        cam.duration = tonumber(cam.duration) or tour.opts.flightSeconds
        local set, why = SetCinematicCamera(cam)
        if not set then log(('[%s] camera: %s'):format(stop.scene, tostring(why))) end
    end
    shotLook(stop, nil)
    keyLight(sc, stop, cam)
    page('reveal')
    if not sleep(tk, (cam and cam.duration or 0) + 0.3) then return end
    if not doActions(tk, sc, def.setup) then return end
    sc.spot = spotlightOn(stop)
    focus()
    -- the opening's beats, or a menu style's demo, instead of the scene's shots
    local special = false
    if type(stop.beats) == 'table' and #stop.beats > 0 then
        if not runBeats(tk, sc, stop.beats) then return end
        special = true
    end
    if type(stop.demo) == 'string' then
        if not runDemo(tk, sc, stop.demo) then return end
        special = true
    end
    -- the views: every shot of the scene, except the 'full' ones (the same view with the HUD, for pictures)
    local views, shots = 0, (special or stop.noShots) and {} or (def.shots or {})
    local count = 0
    for _, shot in ipairs(shots) do if (shot.mode or 'clean') ~= 'full' then count = count + 1 end end
    for _, shot in ipairs(shots) do
        if type(shot.camera) == 'table' then
            local c = cameraOpts(sc, shot.camera)
            if c then
                c.duration = tonumber(c.duration) or tour.opts.flightSeconds
                SetCinematicCamera(c)
                keyLight(sc, stop, c)
                if not sleep(tk, c.duration + 0.2) then return end
            end
        end
        if (shot.mode or 'clean') ~= 'full' then
            if shot.look then shotLook(stop, shot) end
            if not doActions(tk, sc, shot.before) then return end
            focus()
            views = views + 1
            page('view', { n = views, total = count, seconds = tour.opts.shotSeconds })
            if not linger(tk, tour.opts.shotSeconds) then return end
        end
    end
    if views == 0 and not special then
        page('view', { n = 1, total = 1, seconds = tour.opts.shotSeconds })
        if not linger(tk, tour.opts.shotSeconds) then return end
    end
    if not alive(tk) then return end
    if tour.auto then
        if i < #tour.stops then play(i + 1) else outro() end
    else
        page('stopDone', { i = i })
    end
end

-- Stop i: the screen goes black, the server builds the stop and puts the visitor there, then runStop.
play = function(i)
    if not tour then return end
    i = tonumber(i)
    if not i or i < 1 or i > #tour.stops then return end
    tour.token = tour.token + 1
    local tk = tour.token
    finishCurrent()
    tour.i = i
    local stop = tour.stops[i]
    -- the first stop of a chapter: the chapter's card stays on the black screen a little longer
    local chapter = type(stop.chapter) == 'string' and stop.chapter ~= '' and stop.chapter or nil
    page('leave', { i = i, total = #tour.stops, title = stop.title, tag = stop.tag, chapter = chapter,
        chapterText = chapter and stop.chapterText or nil, fade = tour.opts.fadeSeconds })
    CreateThread(function()
        if not sleep(tk, tour.opts.fadeSeconds + (chapter and tour.opts.chapterSeconds or 0)) then return end   -- the dip to black
        tour.waiting = { tk = tk, i = i }
        TriggerServerEvent('d8-tour:play', i)
        local untilT = nowS() + 60
        while tour and tour.waiting and tour.waiting.tk == tk and nowS() < untilT do Wait(100) end
        if tour and tour.waiting and tour.waiting.tk == tk then
            tour.waiting = nil
            log('stop ' .. i .. ': no answer from the server, skipped')
            page('skipped', { i = i })
            if tour.auto then if i < #tour.stops then play(i + 1) else outro() end end
        end
    end)
end

-- The cold open: before the first stop, a crane down from high above the town while the DAY8 title builds out of the
-- light. Next, a stop pick or the end cuts it short (the token).
local function coldOpen()
    local c = tour.opts.coldOpen
    if type(c) ~= 'table' or c.enabled == false then play(1) return end
    tour.token = tour.token + 1
    local tk = tour.token
    local here = call('GetEntityCoords', call('PlayerPedId'))
    local x, y, z = nil, nil, nil
    if type(here) == 'table' or type(here) == 'userdata' then x, y, z = tonumber(here.x), tonumber(here.y), tonumber(here.z) end
    local seconds = tonumber(c.seconds) or 6
    if x and y and z and type(c.camera) == 'table' then
        local function at(p) p = p or {} return { x = x + (tonumber(p[1]) or 0), y = y + (tonumber(p[2]) or 0), z = z + (tonumber(p[3]) or 0) } end
        local cam = c.camera
        SetCinematicCamera({
            from = cam.from and { pos = at(cam.from.pos), rot = cam.from.rot } or nil,
            pos = at(cam.pos), rot = cam.rot, fov = cam.fov or 55, duration = seconds + 1, ease = cam.ease or 'smooth',
        })
    end
    page('coldOpen', { kicker = c.kicker, title = c.title, text = c.text, seconds = seconds })
    CreateThread(function()
        if not sleep(tk, seconds) then return end
        play(1)
    end)
end

-- The last screen: the camera rises over the last stop, the page tells how to make your own server.
outro = function()
    if not tour then return end
    tour.token = tour.token + 1
    local sc = tour.sc
    finishCurrent()
    tour.i = #tour.stops + 1
    -- the crane: from where the camera is, up and back over the last stop (or over the visitor), looking down at it
    local o = tour.opts.outroCrane or {}
    local tx, ty, tz = sc and sc.ox, sc and sc.oy, sc and sc.oz
    if not (tx and ty and tz) then
        local here = call('GetEntityCoords', call('PlayerPedId'))
        if type(here) == 'table' or type(here) == 'userdata' then tx, ty, tz = tonumber(here.x), tonumber(here.y), tonumber(here.z) end
    end
    if tx and ty and tz then
        local state = call('GetCinematicCameraState')
        local pose = type(state) == 'table' and state.pose or nil
        local target = { x = tx, y = ty + 2, z = tz }
        local yaw = math.rad(tonumber(o.yaw) or 225)
        local back, rise = tonumber(o.back) or 26, tonumber(o.rise) or 34
        SetCinematicCamera({
            from = pose and { pos = { x = pose.x, y = pose.y, z = pose.z }, lookAt = target } or nil,
            pos = { x = tx + math.sin(yaw) * back, y = ty + rise, z = tz + math.cos(yaw) * back }, lookAt = target,
            fov = tonumber(o.fov) or 50, duration = tonumber(o.seconds) or 12, ease = 'smooth',
        })
    end
    if type(tour.opts.outroLook) == 'table' then call('SetPostProcess', merged(tour.opts.outroLook, { id = SHOT_LOOK, priority = 10 })) end
    page('outro')
    focus()
end

-- ---------------------------------------------------------------------------------------------------------------
-- From the server
-- ---------------------------------------------------------------------------------------------------------------
RegisterNetEvent('d8-tour:welcome', function(data)
    data = type(data) == 'table' and data or {}
    local opts = data.options or {}
    local token = tour and (tour.token + 1) or 1
    tour = { stops = data.stops or {}, i = 0, token = token, paused = false, auto = opts.autoAdvance ~= false,
        opts = { shotSeconds = tonumber(opts.shotSeconds) or 6, flightSeconds = tonumber(opts.flightSeconds) or 4,
            eyeHeight = tonumber(opts.eyeHeight) or 1.62, fadeSeconds = tonumber(opts.fadeSeconds) or 0.35,
            chapterSeconds = tonumber(opts.chapterSeconds) or 2, spotlightScale = tonumber(opts.spotlightScale) or 2,
            safe = type(opts.safe) == 'table' and opts.safe or { top = 0.12, bottom = 0.12, side = 0.04 },
            dim = tonumber(opts.dim) or 0.55, beatSeconds = tonumber(opts.beatSeconds) or 5,
            styleSeconds = tonumber(opts.styleSeconds) or 2.5, coldOpen = opts.coldOpen, outroCrane = opts.outroCrane,
            outroLook = opts.outroLook, shotLook = opts.shotLook, keyLight = opts.keyLight } }
    call('SetHudHidden', true)
    if opts.hideChat then call('SetHudComponentVisible', 'chat', false) end
    if type(opts.look) == 'table' then call('SetPostProcess', opts.look) end
    -- while the welcome is up: a slow pan over the town below the waiting spot
    local ped = call('PlayerPedId')
    local here = ped and call('GetEntityCoords', ped)
    if type(here) == 'table' or type(here) == 'userdata' then
        local x, y, z = tonumber(here.x), tonumber(here.y), tonumber(here.z)
        if x and y and z then
            SetCinematicCamera({ from = { pos = { x = x, y = y, z = z }, rot = { pitch = -32, yaw = 200, roll = 0 } },
                pos = { x = x, y = y - 4, z = z }, rot = { pitch = -26, yaw = 250, roll = 0 }, fov = 60, duration = 60, ease = 'linear' })
        end
    end
    page('welcome', { stops = tour.stops, intro = data.intro or {}, outro = data.outro or {}, auto = tour.auto, sound = opts.sound })
    SetNuiFocus(true, true)
end)

RegisterNetEvent('d8-tour:ready', function(i, info)
    if not tour or not tour.waiting or tour.waiting.i ~= tonumber(i) then return end
    local tk = tour.waiting.tk
    tour.waiting = nil
    CreateThread(function() runStop(tk, tonumber(i), type(info) == 'table' and info or {}) end)
end)

RegisterNetEvent('d8-tour:failed', function(i, why)
    i = tonumber(i)
    if not tour or not tour.waiting or tour.waiting.i ~= i then return end
    tour.waiting = nil
    log(('stop %s skipped: %s'):format(tostring(i), tostring(why)))
    page('skipped', { i = i, why = why })
    if tour.auto then
        if i < #tour.stops then play(i + 1) else outro() end
    else
        page('menu')
    end
end)

local function endTour()
    if not tour then return end
    local sc, def = tour.sc, tour.def
    tour = nil
    lightOff()
    if sc then
        demoOff(sc.demo)
        spotlightOff(sc.spot)
        doActions(nil, sc, def and def.cleanup)
        for _, g in ipairs(sc.given or {}) do call('TakeLocalItem', g[1], g[2]) end
    end
    call('ClearCinematicCamera')
    call('ClearPostProcess')
    call('SetHudHidden', false)
    call('SetHudComponentVisible', 'chat', true)
    page('end')
    SetNuiFocus(false, false)
end

RegisterNetEvent('d8-tour:end', function() endTour() end)

-- ---------------------------------------------------------------------------------------------------------------
-- From the page
-- ---------------------------------------------------------------------------------------------------------------
local function cb(name, fn)
    RegisterNUICallback(name, function(data, reply)
        reply({ ok = true })
        if tour then fn(type(data) == 'table' and data or {}) end
    end)
end

cb('start', function() coldOpen() end)
cb('pick', function(d) local i = tonumber(d.i) if i then play(math.floor(i)) end end)
cb('next', function() if tour.i >= #tour.stops then outro() else play(tour.i + 1) end end)
cb('prev', function() play(math.max(1, math.min(tour.i - 1, #tour.stops))) end)
cb('pause', function(d) tour.paused = d.on == true end)
cb('auto', function(d) tour.auto = d.on ~= false end)
cb('outro', function() outro() end)
-- Leaving the server: the cursor goes back to the game, so Esc opens the game menu (Quit is there). The tour page takes
-- the cursor again when that menu closes, or after 10 seconds.
cb('exit', function()
    tour.exiting = true
    SetNuiFocus(false, false)
    page('exitHint')
    local mine = tour
    CreateThread(function()
        local t0 = nowS()
        while tour == mine and tour.exiting and (tour.inPause or nowS() - t0 < 10) do Wait(200) end
        if tour == mine and tour.exiting then
            tour.exiting = false
            page('exitHintDone')
            focus()
        end
    end)
end)

AddEventHandler('pauseMenuOpened', function() if tour then tour.inPause = true end end)
AddEventHandler('pauseMenuClosed', function()
    if not tour then return end
    tour.inPause = false
    if tour.exiting then
        tour.exiting = false
        page('exitHintDone')
        focus()
    end
end)

AddEventHandler('onClientResourceStop', function(name)
    if name == RES and tour then endTour() end
end)

-- for the tests
D8TourClient = { abs = abs, resolve = resolve, cameraOpts = cameraOpts, railPose = railPose, eyeCamera = function(sc, def) return eyeCamera(sc, def) end,
    state = function() return tour end }
