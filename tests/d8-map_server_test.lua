-- d8-map: the server's waypoints and the game's own map on M (stub natives).
-- Run from the repository root: luajit tests/d8-map_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-map/'
print = function() end

-- ---- the server: world systems in layers, as Day8Core keeps them (Lua over day8.cfg over the game mode) ----
local env
local function fresh(opts)
    opts = opts or {}
    local handlers, blips = {}, {}
    local lua, cfgSys, modeSys = {}, opts.cfgSys or {}, opts.modeSys or { map = true }
    env = { handlers = handlers, blips = blips, lua = lua }
    function AddEventHandler(name, fn)
        handlers[name] = handlers[name] or {}
        table.insert(handlers[name], fn)
    end
    function RegisterNetEvent(name, opts2, fn) AddEventHandler(name, fn or opts2) end
    env.sent = {}
    function TriggerClientEvent(name, _, data) env.sent[#env.sent + 1] = { name, data } end
    function GetCurrentResourceName() return 'd8-map' end
    function exports() end
    function GetPlayers() return {} end
    function GetPlayerSteamId() return 'Steam_1' end
    function GetPlayerName() return 'Ann' end
    function GetMapInfo() return { minX = -1000, maxX = 1000, minZ = -1000, maxZ = 1000 } end
    function GetTerrainHeight() return 40 end
    function AddBlip(id, o) blips[id] = o end
    function RemoveBlip(id) blips[id] = nil end
    function SetResourceKvp() end
    function GetResourceKvp() return nil end
    function DeleteResourceKvp() end
    function GetResourceKvpKeys() return {} end
    function GetConvar(key, fallback) if key == 'day8_map' and opts.day8_map then return opts.day8_map end return fallback end
    function GetWorldSystem(s)
        if lua[s] ~= nil then return lua[s] end
        if cfgSys[s] ~= nil then return cfgSys[s] end
        return modeSys[s] ~= false
    end
    function SetWorldSystem(s, on) lua[s] = on end
    function ResetWorldSystem(s) lua[s] = nil end
    for _, f in ipairs({ 'config.default.lua' }) do assert(loadfile(R .. f))() end
    if opts.config then opts.config(Config) end
    assert(loadfile(R .. 'server/main.lua'))()
end
local function fire(name, ...)
    for _, fn in ipairs(env.handlers[name] or {}) do fn(...) end
end

-- ==== out of the box: the game's map window is off while d8-map runs, and back when it stops ====
fresh()
fire('onResourceStart', 'd8-map', false)
check(GetWorldSystem('map') == false, 'd8-map on M: the game\'s own map window is switched off, so one press opens one map')
fire('onResourceStart', 'd8-weather', false)
fire('onResourceStop', 'd8-weather')
check(GetWorldSystem('map') == false, 'another resource starting or stopping changes nothing')
fire('onResourceStop', 'd8-map')
check(GetWorldSystem('map') == true and env.lua.map == nil, 'd8-map stops: the switch is handed back (ResetWorldSystem), the game\'s map is there again')

-- a new game mode resets every Lua switch: it is switched off again
fresh()
fire('onResourceStart', 'd8-map', false)
env.lua.map = nil
fire('gameModeChanged', 'survival', 'blank')
check(GetWorldSystem('map') == false, 'after a game mode change the game\'s map is switched off again')

-- ==== left alone ====
fresh({ day8_map = 'true' })
fire('onResourceStart', 'd8-map', false)
check(env.lua.map == nil, 'day8_map set in day8.cfg: the owner decides, d8-map does not touch it')

fresh({ modeSys = { map = false } })
fire('onResourceStart', 'd8-map', false)
fire('onResourceStop', 'd8-map')
check(env.lua.map == nil, 'the game\'s map already off (game mode): not touched, and not switched on when d8-map stops')

fresh({ config = function(c) c.ReplaceGameMap = false end })
fire('onResourceStart', 'd8-map', false)
check(env.lua.map == nil, 'ReplaceGameMap = false: the game\'s map stays')

fresh({ config = function(c) c.Key = false end })
fire('onResourceStart', 'd8-map', false)
check(env.lua.map == nil, 'Key = false (another map has M): the game\'s map stays')

-- ==== waypoints still work with the game's map off ====
fresh()
fire('onResourceStart', 'd8-map', false)
source = 3
fire('d8-map:setWaypoint', 100, -250, 'Camp')
check(env.blips['d8map_wp_3'] and env.blips['d8map_wp_3'].label == 'Camp', 'a waypoint is still a blip for the player (map and compass)')

-- ==== back on the server: the waypoint the player left with (their own game kept it) ====
local function word() local e = env.sent[#env.sent] return e and e[1] == 'd8-map:waypoint' and type(e[2]) == 'table' and ('%g %g %s'):format(e[2].x, e[2].z, e[2].label) or 'nothing' end
fresh() fire('onResourceStart', 'd8-map', false) source = 3
fire('d8-map:resync', 100, -250, 'Camp')
check(env.blips['d8map_wp_3'] and env.blips['d8map_wp_3'].label == 'Camp' and env.blips['d8map_wp_3'].pos.x == 100, 'given back: a blip for the player again')
check(word() == '100 -250 Camp', 'and their map hears it (' .. word() .. ')')
fire('d8-map:resync', 5, 5, 'Old')
check(env.blips['d8map_wp_3'].label == 'Camp' and word() == '100 -250 Camp', 'the server has one already: that one counts')
fresh() fire('onResourceStart', 'd8-map', false) source = 4
fire('d8-map:resync')
check(next(env.blips) == nil and #env.sent == 0, 'no waypoint: nothing happens')
fire('d8-map:resync', 99999, 0, 'Far')
check(next(env.blips) == nil, 'one outside this world (the server has another map now) is refused')

io.write(('d8-map_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
