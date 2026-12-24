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
        env.print = function() end; env.exported = {}; env.exports = function(n, f) env.exported[n] = f end; env.Notify = function() end
        env.pcall, env.rawget = pcall, rawget
        env.threads = {}; env.Wait = coroutine.yield
        env.CreateThread = function(f) env.threads[#env.threads + 1] = coroutine.create(f) end; env.SetTimeout = function() end; env.RegisterKeyMapping = function() end; env.RegisterCommand = function() end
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
local function frames(env, n) for _ = 1, n do clock = clock + 100; for _, t in ipairs(env.threads) do if coroutine.status(t) ~= 'dead' then assert(coroutine.resume(t)) end end end end

-- ---- d8-sit ----
do
    up, down = {}, {}
    local R = 'resources/d8-sit/'
    local pose, predictions, notes = nil, 0, {}               -- the server's pose
    local stoodAt = { x = 0.5, y = 1, z = -0.6 }
    local me, known = stoodAt, stoodAt                        -- where the player is in their own game, and on the server
    local function goTo(p) me = p; up[#up + 1] = function() known = p end end
    local bounds = { name = 'couchUglyLargeBrown', multi = true, rotation = 2, min = { x = -1, y = 1, z = 1 }, size = { x = 3, y = 1, z = 1 } }
    local s, c
    -- Day8Core's rules for the own player's pose (Client/PosePrediction.cs): what the game shows, and where that puts them
    local shown, truth, pending, stood, serial = nil, nil, false, nil, 0
    local function same(a, b) if not a or not b then return a == b end for i = 1, 7 do if a[i] ~= b[i] and math.abs((a[i] or 99) - (b[i] or 99)) > 0.001 then return false end end return true end
    local function show(p, back) shown = p; if p then goTo({ x = p[2], y = p[3], z = p[4] }) elseif back then goTo(back) end end
    local function fromServer(p) truth = p; if not pending then stood = nil; show(p) end end
    local function predict(kind, pos, yaw, o)
        predictions = predictions + 1; serial = serial + 1
        local mine, expected, p = serial, pending, kind ~= 'none' and { kind, pos.x, pos.y, pos.z, yaw, o.floor, o.lean } or nil
        if not shown then stood = p and me or nil elseif not pending then stood = nil end
        pending = true
        c.AfterServer(function()
            if mine ~= serial or not pending then return end
            pending = false
            local back = stood; stood = nil
            if not same(truth, shown) then show(truth, not truth and back or nil) end
        end)
        if not same(shown, p) then show(p, not p and expected and stood or nil) end
        return true
    end
    s, c = world({ server = { R .. 'config.default.lua', R .. 'shared/matcher.lua', R .. 'shared/furniture.lua', R .. 'server/main.lua' },
                   client = { R .. 'config.default.lua', R .. 'shared/matcher.lua', R .. 'shared/furniture.lua', R .. 'client/main.lua' } }, {
        GetCurrentResourceName = function() return 'd8-sit' end,
        GetPlayer = function() return { position = known } end, Notify = function(_, text) notes[#notes + 1] = text end,
        GetBlock = function() return { name = 'couchUglyLargeBrown' } end,
        SetPlayerPose = function(_, p, pos, yaw, o) pose = { p, pos.x, pos.y, pos.z, yaw, o.floor, o.lean }; local q = pose; down[#down + 1] = function() fromServer(q) end return true end,
        ClearPlayerPose = function() pose = nil; down[#down + 1] = function() fromServer(nil) end return true end,
        GetPlayerPose = function() return nil end, SendChatMessage = function() end,
    }, {
        GetCurrentResourceName = function() return 'd8-sit' end,
        PlayerPedId = function() return 171 end, GetEntityHeading = function() return 0 end, IsControlPressed = function() return false end,
        GetEntityCoords = function() return me end,
        GetAimTarget = function() return { kind = 'block', block = 'couchUglyLargeBrown', blockPos = { x = 0, y = 1, z = 1 } } end,
        GetBlockBounds = function() return bounds end, PredictPlayerPose = predict,
    })
    local function beside() return shown == nil and same({ 0, me.x, me.y, me.z, 0, 0, 0 }, { 0, stoodAt.x, stoodAt.y, stoodAt.z, 0, 0, 0 }) end
    c.commands['+d8_sit']()
    check(shown and shown[1] == 'sit', 'd8-sit: seated in the frame of the key')
    local seat = shown
    trip()
    check(pose ~= nil and same(seat, pose) and same(shown, pose), 'd8-sit: exactly where and how the server seats them')
    trip()
    c.commands['+d8_sit']()
    check(shown == nil and pose ~= nil, 'd8-sit: up in the frame of the key')
    check(beside(), 'd8-sit: beside the sofa, where they stood, not on it')
    trip(); check(pose == nil, 'd8-sit: and the server follows')
    trip(); check(beside(), 'd8-sit: which leaves them there')
    -- down and up again before the server answered
    local n = predictions
    c.commands['+d8_sit'](); c.commands['+d8_sit']()
    check(beside() and predictions == n + 2, 'd8-sit: the key stands the player up before the server answered'); trip(); trip()
    check(pose == nil and beside(), 'd8-sit: and both sides agree in the end')
    -- refused: the next press asks for a seat again
    s.GetBlock = function() return nil end
    c.commands['+d8_sit'](); trip(); trip()
    check(pose == nil and beside(), 'd8-sit: refused: they stand where they stood'); n = predictions
    s.GetBlock = function() return { name = 'couchUglyLargeBrown' } end
    c.commands['+d8_sit']()
    check(predictions == n + 1 and shown ~= nil, 'd8-sit: after a refusal the key sits down again, it does not stand up'); trip(); trip()
    -- W, held since before the key, does not count until it was let go; also not on a second seat
    local held = false
    c.IsControlPressed = function(_, k) return held and k == 32 end
    frames(c, 3); held = true; frames(c, 2); check(shown == nil, 'd8-sit: walking stands them up'); trip(); trip()
    c.commands['+d8_sit'](); frames(c, 3); check(shown ~= nil, 'd8-sit: a W still held from walking to the sofa does not')
    trip(); trip(); frames(c, 3); check(shown ~= nil, 'd8-sit: also not when the server has answered'); held = false
    -- staff teleport somebody who sits: they stay where they were put, the seat does not pull them back
    frames(c, 3); goTo({ x = 900, y = 40, z = 900 }); frames(c, 4); trip(); trip()
    check(pose == nil and shown == nil and me.x == 900, 'd8-sit: teleported while seated: not back to the seat')
    goTo(stoodAt); trip()
    -- StandBack = false: up on the seat, on both sides
    s.Config.StandBack = false
    c.commands['+d8_sit'](); trip(); trip(); c.commands['+d8_sit'](); check(shown == nil and not beside(), 'd8-sit: StandBack = false: they stay at the seat'); trip(); trip()
    check(pose == nil and not beside(), 'd8-sit: and the server leaves them there'); s.Config.StandBack = true; goTo(stoodAt); trip()
    -- an older core
    c.PredictPlayerPose = nil
    c.commands['+d8_sit'](); check(#up == 1 and shown == nil, 'd8-sit: an older core: only the request'); trip()
    check(pose ~= nil and same(shown, pose), 'd8-sit: and the seat comes with the answer')
    c.commands['+d8_sit'](); check(shown ~= nil, 'd8-sit: standing up waits for the server too'); trip()
    check(pose == nil and beside(), 'd8-sit: and is beside the sofa as well'); trip()
    c.commands['+d8_sit'](); trip(); trip(); frames(c, 3); goTo({ x = 900, y = 40, z = 900 }); frames(c, 4); trip(); trip()
    check(pose == nil and shown == nil and me.x == 900, 'd8-sit: and a teleport does not end at the sofa')
end

-- ---- d8-emotes ----
do
    up, down = {}, {}
    local R = 'resources/d8-emotes/'
    local entry = { name = 'wave', label = 'Wave', category = 'x', anim = 'anims/emotes.json#wave', length = 2, loop = false, upperBody = true }
    local dance = { name = 'dance', label = 'Dance', category = 'x', anim = 'anims/emotes.json#dance', length = 0, loop = true }
    local arms = { name = 'arms', label = 'Cross Arms', category = 'x', anim = 'anims/emotes.json#arms', length = 0, loop = true, upperBody = true }
    local hug = { name = 'hug2', label = 'Hug', category = 'x', anim = 'anims/two.json#hug', length = 5, partner = { anim = 'anims/two.json#hug_other', distance = 1 } }
    local ARMS, DANCE, OTHER = 'd8-emotes:' .. arms.anim, 'd8-emotes:' .. dance.anim, 'd8-emotes:' .. hug.partner.anim
    local WAVE = 'd8-emotes:' .. entry.anim
    local loaded, mine, server, starts, requested = { [WAVE] = true }, nil, nil, 0, {}
    local isDown, at = false, { x = 0, y = 0, z = 0 }
    -- an emote ends with standing up straight for 0.4 s (anims/stand.json), which runs out by itself
    local function over(id) return id == nil or id:find('#stand$') ~= nil end
    local s, c = world({ server = { R .. 'config.default.lua', R .. 'shared/util.lua', R .. 'server/main.lua' },
                         client = { R .. 'config.default.lua', R .. 'shared/util.lua', R .. 'client/main.lua' } }, {
        GetCurrentResourceName = function() return 'd8-emotes' end,
        LoadResourceFile = function() return 'x' end, json = { decode = function() return { emotes = { entry, dance, arms, hug } } end },
        GetPlayer = function() return { entityId = 171, position = { x = 0, y = 0, z = 0 } } end,
        GetPlayerData = function() return { slots = { 'wave' } } end,
        PlayAnimation = function(_, id) if not over(id) then starts = starts + 1 end server = id; down[#down + 1] = function() mine = id end return true end,
        StopAnimation = function(_, id) if server == id then server = nil; down[#down + 1] = function() if mine == id then mine = nil end end end return true end,
        GetPlayingAnimation = function() return server end, IsPlayerDowned = function() return isDown end,
    }, {
        GetCurrentResourceName = function() return 'd8-emotes' end, SendNUIMessage = function() end, SetNuiFocus = function() end,
        RegisterNUICallback = function() end, PlayerPedId = function() return 171 end,
        GetEntityCoords = function() return at end, IsControlPressed = function() return false end,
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
    c.StopEmote(); trip(); trip()
    -- in a vehicle and while crawling the server refuses every emote: nothing flashes up first
    c.GetPlayerVehicle = function() return {} end
    c.PlayEmote('wave'); check(over(mine), 'd8-emotes: in a vehicle nothing shows'); trip(); trip(); c.StopEmote(); trip(); trip()
    c.GetPlayerVehicle = function() return nil end; c.IsProne = function() return true end
    c.PlayEmote('wave'); check(over(mine), 'd8-emotes: nor while crawling'); trip(); trip(); c.StopEmote(); trip(); trip(); c.IsProne = nil
    -- a dance refused on a seat, with folded arms before it: the arms are folded again, and the key still ends them
    loaded[ARMS], loaded[DANCE] = true, true
    s.GetPlayerPose = function() return { pose = 'sit' } end
    c.PlayEmote('arms'); trip(); trip(); check(mine == ARMS, 'd8-emotes: folded arms on a seat')
    c.PlayEmote('dance'); check(mine == DANCE, 'd8-emotes: the dance shows'); trip(); trip()
    check(mine == ARMS and server == ARMS and c.exported.GetActiveEmote().name == 'arms', 'd8-emotes: refused: back to the folded arms, here and for everyone')
    c.StopEmote(); check(mine == nil, 'd8-emotes: which stop in the frame of the key'); trip(); trip(); check(over(server) and over(mine), 'd8-emotes: for everyone')
    s.GetPlayerPose = nil
    -- the other player of an emote for two: their own clip stops at once
    c.PlayEmote('hug2'); check(over(mine) and c.exported.GetActiveEmote() == nil, 'd8-emotes: an emote for two waits for the other player'); trip(); trip()
    mine, server = OTHER, OTHER
    c.handlers['d8-emotes:state']('hug2', false, hug.partner.anim)
    c.StopEmote(); check(mine == nil, 'd8-emotes: and stops in the frame of the key for the other player too'); trip(); trip()
    -- walking ends a dance: looked at while one plays; for a player who just walks nothing runs
    check(c.handlers.playerLocationChanged == nil, 'd8-emotes: nothing listens to a player who just walks')
    c.PlayEmote('dance'); trip(); trip(); frames(c, 5); check(mine == DANCE, 'd8-emotes: a dance goes on while they stand')
    at = { x = 1, y = 0, z = 0 }; frames(c, 3); check(mine == nil, 'd8-emotes: and ends when they walk'); trip(); trip()
    s.handlers.playerDropped({ source = 1 })
end

print(('%d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
