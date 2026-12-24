-- d8-alwaysnight: the server with stand-in natives, and next to it the real d8-sleep server script.
-- Run from the repository root: luajit tests/d8-alwaysnight_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local function newWorld(o)
    o = o or {}
    return { kvp = o.kvp or {}, atmo = nil, sets = 0, clears = 0, probes = 0, notes = {}, prints = {}, events = {},
        aces = {}, cmds = {}, handlers = {}, exports = {}, states = {}, timers = 0, oldCore = o.oldCore,
        day = 3, hour = 23 }
end

local function callableExports(w)
    return setmetatable({}, {
        __call = function(_, name, fn) w.exports[name] = fn end,
        __index = function(_, res)
            local other = w.others and w.others[res]
            if not other then return nil end
            return setmetatable({}, { __index = function(_, fn)
                return function(_, ...) return other.exports[fn](...) end
            end })
        end,
    })
end

-- d8-alwaysnight on world w.
local function night(w, config)
    local env = setmetatable({}, { __index = _G })
    env.SetAtmosphereOverrides = function(t)
        local only = next(t) == 'allTime' and next(t, 'allTime') == nil
        if only then w.probes = w.probes + 1 end
        if w.oldCore then
            local c = {}
            for k, v in pairs(t) do if k ~= 'allTime' then c[k] = v end end
            if next(c) == nil then return false end
            t = c
        end
        w.atmo = t; w.sets = w.sets + 1
        return true
    end
    env.ClearAtmosphereOverrides = function() w.atmo = nil; w.clears = w.clears + 1; return true end
    env.GetResourceKvp = function(k) return w.kvp[k] end
    env.SetResourceKvp = function(k, v) w.kvp[k] = v end
    env.IsPlayerAceAllowed = function(s, a) return w.aces[s] == a end
    env.Notify = function(s, t) w.notes[#w.notes + 1] = { s, t } end
    env.GetResourceState = function(n) return w.states[n] or 'missing' end
    env.TriggerEvent = function(name, ...) w.events[#w.events + 1] = { name, ... } end
    env.AddEventHandler = function(name, fn) w.handlers[name] = fn end
    env.RegisterCommand = function(name, fn) w.cmds[name] = fn end
    env.exports = callableExports(w)
    env.print = function(s) w.prints[#w.prints + 1] = s end
    env.CreateThread = function() w.timers = w.timers + 1 end
    env.SetTimeout = env.CreateThread
    env.SetInterval = env.CreateThread
    local R = 'resources/d8-alwaysnight/'
    local first = true
    for _, f in ipairs({ 'config.default.lua', 'shared/night.lua', 'server/main.lua' }) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
        if first then for k, v in pairs(config or {}) do env.Config[k] = v end; first = false end
    end
    w.env = env
    function w.cmd(src, ...) w.cmds.alwaysnight(src, { ... }) end
    function w.lastNote() local n = w.notes[#w.notes]; return n and n[2] or '' end
    return w
end

-- The real d8-sleep server on the same world, one player in the world at 23:00.
local function sleep(w)
    local s = { exports = {}, handlers = {} }
    local noop = function() end
    local env = setmetatable({}, { __index = function(_, k) local v = _G[k]; if v ~= nil then return v end; return noop end })
    env.GetWorldTime = function() return w.day, w.hour, 0 end
    env.IsBloodMoon = function() return false end
    env.GetBloodMoonDay = function() return 7 end
    env.GetPlayers = function() return { 1 } end
    env.GetPlayer = function(src) return { source = src, entityId = 101, name = 'P1', steamId = 'S1', position = { x = 0, y = 60, z = 0 } } end
    env.GetGameTimer = function() return 10000000 end
    env.GetEntitiesInArea = function() return {} end
    env.GetResourceKvp = function() return nil end
    env.AddEventHandler = function(name, fn) s.handlers[name] = fn end
    env.exports = function(name, fn) s.exports[name] = fn end
    env.CreateThread = noop
    env.print = noop
    for _, f in ipairs({ 'config.default.lua', 'shared/sleep.lua', 'server/main.lua' }) do
        local chunk = assert(loadfile('resources/d8-sleep/' .. f)); setfenv(chunk, env); chunk()
    end
    w.others = w.others or {}
    w.others['d8-sleep'] = s
    w.states['d8-sleep'] = 'started'
    return s
end

-- 1. A core that knows allTime: the night is held and the darkness drawn.
do
    local w = night(newWorld())
    check(w.atmo and w.atmo.allTime == 'night', 'the night is held')
    check(w.atmo.fogDensity == 0.22 and w.atmo.fogColor[1] == 0.06 and w.atmo.cloudCoverage == nil, 'night darkness, clouds left to the weather')
    check(w.exports.IsActive() == true and w.exports.IsNightHeld() == true, 'exports: on and held')
    check(#w.prints == 0, 'nothing in the log on a new core')
    check(w.timers == 0, 'no thread, timeout or interval: nothing runs on a timer')
    check(w.exports.GetLevel() == 'night' and table.concat(w.exports.GetLevels(), ',') == 'black,dusk,night', 'levels')
end

-- 2. An older core (0.7.214): only the darkness, one line in the log.
do
    local w = night(newWorld({ oldCore = true }))
    check(w.atmo and w.atmo.allTime == nil and w.atmo.fogDensity == 0.22, 'old core: darkness without the held night')
    check(w.exports.IsNightHeld() == false and w.exports.IsActive() == true, 'old core: active, not held')
    check(#w.prints == 1 and w.prints[1]:find('0.7.241', 1, true), 'old core: one line in the log')
    w.cmd(0, 'black'); w.cmd(0, 'dusk')
    check(#w.prints == 3 and w.probes == 1, 'old core: asked once, warned once')
end

-- 3. The command: the ace, off and on, levels, remembered.
do
    local w = night(newWorld())
    w.cmd(5, 'off')
    check(w.atmo ~= nil and w.lastNote() == w.env.Config.Texts.NoAce, 'without the ace nothing changes')
    w.aces[5] = 'd8alwaysnight.admin'
    w.cmd(5, 'off')
    check(w.atmo == nil and w.kvp.on == 'no' and w.lastNote() == 'The sun comes back.', 'off: the sky is given back and that is remembered')
    local e = w.events[#w.events]
    check(e[1] == 'd8-alwaysnight:changed' and e[2] == false, 'event changed(false)')
    w.cmd(5, 'on')
    check(w.atmo and w.atmo.allTime == 'night', 'off and on again: the night is held again')
    w.cmd(5, 'black')
    check(w.atmo.cloudCoverage == 1.0 and w.atmo.fogColor[1] == 0 and w.kvp.level == 'black', 'black: pitch dark, remembered')
    w.cmd(5, 'noon')
    check(w.lastNote():find('noon', 1, true) and w.atmo.cloudCoverage == 1.0, 'an unknown level is refused')
    w.cmd(5)
    check(w.lastNote():find('black | dusk | night', 1, true), 'without a word: how to use it')
    -- a restart keeps what the admin chose
    local w2 = night(newWorld({ kvp = { on = 'no', level = 'black' } }))
    check(w2.atmo == nil and w2.sets == 0 and w2.exports.IsActive() == false, 'after a restart it stays off')
    w2.exports.Enable(true)
    check(w2.atmo and w2.atmo.cloudCoverage == 1.0 and w2.atmo.allTime == 'night', 'Enable: on with the remembered level')
end

-- 4. HoldNight = false: darkness only, the clock rules the zombies.
do
    local w = night(newWorld(), { HoldNight = false })
    check(w.atmo and w.atmo.allTime == nil and w.probes == 0 and #w.prints == 0, 'HoldNight false: darkness only, no warning')
    local w2 = night(newWorld(), { HoldNight = false, Darkness = { none = {} }, Level = 'none' })
    check(w2.atmo == nil and w2.clears == 1, 'nothing to set: the sky is left alone')
end

-- 5. With the real d8-sleep: it says there is nothing to skip.
do
    local w = newWorld()
    local s = sleep(w)
    check(s.exports.CanSleep() == true, 'd8-sleep alone: one may sleep at 23:00')
    night(w)
    local ok, why = s.exports.CanSleep()
    check(ok == false and why:find('nothing to skip', 1, true), 'd8-sleep with always night: nothing to skip (' .. tostring(why) .. ')')
    w.aces[1] = 'd8alwaysnight.admin'
    w.cmd(1, 'off')
    check(s.exports.CanSleep() == true, 'always night off: sleeping works again')
    w.cmd(1, 'on')
    check(s.exports.CanSleep() == false, 'on again: blocked again')
    -- d8-sleep restarted after d8-alwaysnight
    local s2 = sleep(w)
    check(s2.exports.CanSleep() == true, 'a fresh d8-sleep does not know yet')
    w.handlers.onResourceStart('d8-sleep')
    check(s2.exports.CanSleep() == false, 'd8-alwaysnight tells it when it starts')
    local w3 = night(newWorld(), { BlockSleep = false })
    local s3 = sleep(w3)
    w3.handlers.onResourceStart('d8-sleep')
    check(s3.exports.CanSleep() == true, 'BlockSleep false: d8-sleep is left alone')
end

-- 6. Without d8-sleep nothing is called.
do
    local w = night(newWorld())
    check(w.atmo ~= nil, 'runs without d8-sleep')
end

io.write(('d8-alwaysnight server: %d passed, %d failed\n'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
