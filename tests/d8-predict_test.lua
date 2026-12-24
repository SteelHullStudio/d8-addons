-- d8-sit and d8-emotes: what the player's own game shows at once, with the real client and server scripts of both on
-- stub natives and a line between them that delivers when told. Run from the repository root: luajit tests/d8-predict_test.lua

local failed, passed = 0, 0
local function check(ok, what) if ok then passed = passed + 1 else failed = failed + 1; print('FAIL ' .. what) end end

local up, down                                    -- messages on their way
local clock = 0
local function world(files, server, client)
    local function side(extra)
        local env = setmetatable({}, { __index = _G }); env._G = env
        env.handlers, env.commands = {}, {}
        env.RegisterNetEvent = function(n, o, f) env.handlers[n] = type(o) == 'function' and o or f end
        env.AddEventHandler = function(n, f) env.handlers[n] = f end
        env.print = function() end; env.exports = function() end; env.Notify = function() end
        env.pcall, env.rawget = pcall, rawget
        env.CreateThread = function() end; env.SetTimeout = function() end; env.RegisterKeyMapping = function() end; env.RegisterCommand = function() end
        env.GetGameTimer = function() return clock end; env.GetPlayers = function() return { 1 } end
        for k, v in pairs(extra) do env[k] = v end
        return env
    end
    local s, c = side(server), side(client)
    s.TriggerClientEvent = function(n, t, ...) local a = { ... }; down[#down + 1] = function() c.handlers[n](unpack(a)) end end
    c.TriggerServerEvent = function(n, ...) local a = { ... }; up[#up + 1] = function() s.source = 1; s.handlers[n](unpack(a, 1, 8)) end end
    c.RegisterCommand = function(n, f) c.commands[n] = f end
    c.AfterServer = function(f) up[#up + 1] = function() down[#down + 1] = function() f(true) end end return true end
    for _, f in ipairs(files.server) do local ch = assert(loadfile(f)); setfenv(ch, s); ch() end
    for _, f in ipairs(files.client) do local ch = assert(loadfile(f)); setfenv(ch, c); ch() end
    return s, c
end
local function run(list) local l = {}; for i, f in ipairs(list) do l[i] = f end; for i = #list, 1, -1 do list[i] = nil end; for _, f in ipairs(l) do f() end end
local function trip() run(up); run(down) end

-- ---- d8-sit ----
do
    up, down = {}, {}
    local R = 'resources/d8-sit/'
    local pose, shown, predictions = nil, nil, 0      -- the server's pose, what the game shows
    local bounds = { name = 'couchUglyLargeBrown', multi = true, rotation = 2, min = { x = -1, y = 1, z = 1 }, size = { x = 3, y = 1, z = 1 } }
    local s, c = world({ server = { R .. 'config.default.lua', R .. 'shared/matcher.lua', R .. 'shared/furniture.lua', R .. 'server/main.lua' },
                         client = { R .. 'config.default.lua', R .. 'shared/matcher.lua', R .. 'shared/furniture.lua', R .. 'client/main.lua' } }, {
        GetCurrentResourceName = function() return 'd8-sit' end,
        GetPlayer = function() return { position = { x = 0.5, y = 1, z = -0.6 } } end,
        GetBlock = function() return { name = 'couchUglyLargeBrown' } end,
        SetPlayerPose = function(_, p, pos, yaw, o) pose = { p, pos.x, pos.y, pos.z, yaw, o.floor, o.lean }; return true end,
        ClearPlayerPose = function() pose = nil; return true end,
        GetPlayerPose = function() return nil end, SendChatMessage = function() end,
    }, {
        GetCurrentResourceName = function() return 'd8-sit' end,
        PlayerPedId = function() return 171 end, GetEntityHeading = function() return 0 end,
        GetEntityCoords = function() return { x = 0.5, y = 1, z = -0.6 } end,
        GetAimTarget = function() return { kind = 'block', block = 'couchUglyLargeBrown', blockPos = { x = 0, y = 1, z = 1 } } end,
        GetBlockBounds = function() return bounds end,
        PredictPlayerPose = function(p, pos, yaw, o) predictions = predictions + 1; shown = p ~= 'none' and { p, pos.x, pos.y, pos.z, yaw, o.floor, o.lean } or nil; return true end,
    })
    c.commands['+d8_sit']()
    check(shown and shown[1] == 'sit', 'd8-sit: seated in the frame of the key')
    trip()
    local same = shown and pose ~= nil
    for i = 1, 7 do same = same and (shown[i] == pose[i] or math.abs(shown[i] - pose[i]) < 0.001) end
    check(same, 'd8-sit: exactly where and how the server seats them')
    trip()
    c.commands['+d8_sit']()
    check(shown == nil and pose ~= nil, 'd8-sit: up in the frame of the key')
    trip(); check(pose == nil, 'd8-sit: and the server follows')
    trip()
    -- down and up again before the server answered
    c.commands['+d8_sit'](); c.commands['+d8_sit']()
    check(shown == nil and predictions == 4, 'd8-sit: the key stands the player up before the server answered'); trip(); trip()
    check(pose == nil, 'd8-sit: and both sides agree in the end')
    -- refused: the next press asks for a seat again
    s.GetBlock = function() return nil end
    c.commands['+d8_sit'](); trip(); trip()
    check(pose == nil, 'd8-sit: refused'); local n = predictions
    s.GetBlock = function() return { name = 'couchUglyLargeBrown' } end
    c.commands['+d8_sit']()
    check(predictions == n + 1 and shown ~= nil, 'd8-sit: after a refusal the key sits down again, it does not stand up'); trip(); trip()
    -- an older core
    c.commands['+d8_sit'](); trip(); trip(); c.PredictPlayerPose = nil; shown = nil
    c.commands['+d8_sit'](); check(#up == 1 and shown == nil, 'd8-sit: an older core: only the request'); trip()
    check(pose ~= nil, 'd8-sit: and the seat comes with the answer')
end

-- ---- d8-emotes ----
do
    up, down = {}, {}
    local R = 'resources/d8-emotes/'
    local entry = { name = 'wave', label = 'Wave', category = 'x', anim = 'anims/emotes.json#wave', length = 2, loop = false, upperBody = true }
    local dance = { name = 'dance', label = 'Dance', category = 'x', anim = 'anims/emotes.json#dance', length = 0, loop = true }
    local WAVE = 'd8-emotes:' .. entry.anim
    local loaded, mine, server, starts, requested = { [WAVE] = true }, nil, nil, 0, {}
    local isDown = false
    -- an emote ends with standing up straight for 0.4 s (anims/stand.json), which runs out by itself
    local function over(id) return id == nil or id:find('#stand$') ~= nil end
    local s, c = world({ server = { R .. 'config.default.lua', R .. 'shared/util.lua', R .. 'server/main.lua' },
                         client = { R .. 'config.default.lua', R .. 'shared/util.lua', R .. 'client/main.lua' } }, {
        GetCurrentResourceName = function() return 'd8-emotes' end,
        LoadResourceFile = function() return 'x' end, json = { decode = function() return { emotes = { entry, dance } } end },
        GetPlayer = function() return { entityId = 171, position = { x = 0, y = 0, z = 0 } } end,
        GetPlayerData = function() return { slots = { 'wave' } } end,
        PlayAnimation = function(_, id) if not over(id) then starts = starts + 1 end server = id; down[#down + 1] = function() mine = id end return true end,
        StopAnimation = function(_, id) if server == id then server = nil; down[#down + 1] = function() if mine == id then mine = nil end end end return true end,
        GetPlayingAnimation = function() return server end, IsPlayerDowned = function() return isDown end,
    }, {
        GetCurrentResourceName = function() return 'd8-emotes' end, SendNUIMessage = function() end, SetNuiFocus = function() end,
        RegisterNUICallback = function() end, PlayerPedId = function() return 171 end,
        GetEntityCoords = function() return { x = 0, y = 0, z = 0 } end,
        HasAnimationLoaded = function(id) return loaded[id] == true end, RequestAnimation = function(id) requested[id] = true end,
        -- Day8Core: shows here at once, and the server plays it for everyone
        PlayAnimation = function(_, id) mine = id; up[#up + 1] = function() if not isDown then server = id end end return true end,
        StopAnimation = function(_, id) if mine == id then mine = nil end; up[#up + 1] = function() if server == id then server = nil end end return true end,
    })
    s.handlers.playerSpawned({ source = 1 }); trip()
    check(requested[WAVE], 'd8-emotes: the clips behind the favourite keys are fetched beforehand')
    c.PlayEmote('wave')
    check(mine == WAVE, 'd8-emotes: it starts in the frame of the key')
    trip(); trip()
    check(server == WAVE and starts == 0, 'd8-emotes: the server leaves it running, it does not start twice')
    c.StopEmote(); check(mine == nil, 'd8-emotes: stops in the frame of the key'); trip(); trip(); check(over(server) and over(mine), 'd8-emotes: for everyone')
    c.PlayEmote('dance'); check(over(mine), 'd8-emotes: without the clip it waits for the server, as before'); trip(); trip()
    check(mine and mine:find('dance') and starts == 1, 'd8-emotes: which starts it'); c.StopEmote(); trip(); trip()
    -- refused by the server: it stops, here and for the others
    local get = s.GetPlayer; local nobody = 0
    c.PlayEmote('wave'); isDown = false
    local name = entry.name; s.handlers['d8-emotes:down'] = nil
    s.IsPlayerDowned = function() return true end
    trip(); trip(); check(mine == nil and server == nil, 'd8-emotes: refused: it stops again, for everyone')
    s.IsPlayerDowned = function() return isDown end
    -- lying downed: nothing is shown over the downed pose
    isDown = true; s.handlers.playerDowned({ source = 1 }); trip()
    c.PlayEmote('wave'); check(mine == nil, 'd8-emotes: downed: nothing shows'); trip(); trip()
    isDown = false; s.handlers.playerRevived({ source = 1 }); trip()
    c.PlayEmote('wave'); check(mine == WAVE, 'd8-emotes: and after that it does'); trip(); trip()
    s.handlers.playerDropped({ source = 1 })
end

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
