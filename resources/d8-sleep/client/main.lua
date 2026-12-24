-- d8-sleep client: at night a key of its own (or /sleep) lies you down on the bed or bedroll you look at, and gets you
-- up again. Not the use key: on a bed the game's own prompt (spawn point, pick up) has the use key, and Day8 gives the
-- game's prompt priority over a script's. By day nothing runs. At night one look (GetAimTarget) every 400 ms while
-- awake, only for the hint; the page changes only when the hint does.

local T = Config.Texts or {}
local night, sleeping = false, false
local looking = false    -- the look loop runs
local hint = nil         -- the hint on the page now

local function prefixes() return Config.BedPrefixes or { 'bedroll', 'bed02', 'bunkBed' } end
local function keyName() return Config.Key or 'Z' end

local function setHint(text)
    if text == hint then return end
    hint = text
    SendNUIMessage({ type = 'hint', show = text ~= nil, text = text })
end

-- The bed under the crosshair: its base cell (a large bed's own position), or nil.
local function aimedBed()
    local hit = GetAimTarget(Config.MaxDistance or 3)
    if not (hit and hit.kind == 'block' and D8Sleep.IsBed(hit.block or hit.name, prefixes(), Config.ExtraBeds)) then return nil end
    local p = hit.blockPos or hit.pos
    return math.floor(p.x or p[1]), math.floor(p.y or p[2]), math.floor(p.z or p[3])
end

local function look()
    if looking then return end
    looking = true
    CreateThread(function()
        while night and not sleeping do
            if aimedBed() then setHint(D8Sleep.Fill(T.Prompt or '{key}: sleep', { key = keyName() })) else setHint(nil) end
            Wait(400)
        end
        looking = false
    end)
end

-- The key and /sleep: lie down on the bed you look at, or get up.
local function sleepKey()
    if sleeping then return TriggerServerEvent('d8-sleep:getUp') end
    if not night then return Notify(T.NotNight or 'You can only sleep at night.', { type = 'error', seconds = 3 }) end
    local x, y, z = aimedBed()
    if not x then return Notify(T.LookAtBed or 'Look at a bed or bedroll.', { type = 'info', seconds = 3 }) end
    TriggerServerEvent('d8-sleep:lie', x, y, z)
end

RegisterCommand('+d8_sleep', sleepKey, false)
RegisterCommand('-d8_sleep', function() end, false)
if Config.Key then RegisterKeyMapping('+d8_sleep', T.KeyLabel or 'Sleep in the bed you look at / get up', 'keyboard', Config.Key) end
if Config.Command then RegisterCommand(Config.Command, sleepKey, false) end

RegisterNetEvent('d8-sleep:night', function(on)
    night = on == true
    if night then look() else setHint(nil); SendNUIMessage({ type = 'counter', show = false }) end
end)

RegisterNetEvent('d8-sleep:sleeping', function(on)
    sleeping = on == true
    if sleeping then
        setHint(D8Sleep.Fill(T.GetUp or '{key}: get up', { key = keyName() }))
    else
        setHint(nil)
        if night then look() end
    end
    SendNUIMessage({ type = 'sleeping', on = sleeping })
end)

RegisterNetEvent('d8-sleep:counter', function(n, needed, players)
    local show = night and n > 0
    local line
    if players <= 1 then line = T.Alone or 'Sleeping...'
    else line = D8Sleep.Fill(T.Counter or '{sleeping} of {needed} asleep', { sleeping = n, needed = needed, players = players }) end
    SendNUIMessage({ type = 'counter', show = show, text = line })
end)

RegisterNetEvent('d8-sleep:fade', function(outMs, inMs)
    SendNUIMessage({ type = 'fade', outMs = outMs, inMs = inMs })
end)

RegisterNetEvent('d8-sleep:morning', function()
    SendNUIMessage({ type = 'counter', show = false })
end)

TriggerServerEvent('d8-sleep:hello')
