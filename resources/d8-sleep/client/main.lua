-- d8-sleep client: at night, a hold prompt on the bed or bedroll you look at; the counter and the fade in the page.
-- By day nothing runs. At night one look (GetAimTarget) every 400 ms while not asleep.

local T = Config.Texts or {}
local night, sleeping = false, false
local bed = nil          -- { x, y, z } of the bed the prompt is on
local looking = false    -- the look loop runs

local function prefixes() return Config.BedPrefixes or { 'bedroll', 'bed02', 'bunkBed' } end

local function clearBed()
    if bed then RemoveInteraction('bed'); bed = nil end
end

local function showBed(x, y, z)
    if bed and bed.x == x and bed.y == y and bed.z == z then return end
    bed = { x = x, y = y, z = z }
    AddInteraction('bed', { pos = { x + 0.5, y + 0.5, z + 0.5 }, radius = Config.MaxDistance or 3,
        text = T.Prompt or 'Hold {key} to sleep', holdMs = Config.HoldMs or 1200, marker = false })
end

local function look()
    if looking then return end
    looking = true
    CreateThread(function()
        while night and not sleeping do
            local hit = GetAimTarget(Config.MaxDistance or 3)
            if hit and hit.kind == 'block' and D8Sleep.IsBed(hit.block or hit.name, prefixes(), Config.ExtraBeds) then
                local p = hit.blockPos or hit.pos
                showBed(math.floor(p.x or p[1]), math.floor(p.y or p[2]), math.floor(p.z or p[3]))
            end
            Wait(400)
        end
        looking = false
    end)
end

AddEventHandler('interactionPressed', function(id)
    if id == 'bed' and bed and not sleeping then
        TriggerServerEvent('d8-sleep:lie', bed.x, bed.y, bed.z)
    elseif id == 'up' and sleeping then
        TriggerServerEvent('d8-sleep:getUp')
    end
end)

RegisterNetEvent('d8-sleep:night', function(on)
    night = on == true
    if night then look() else clearBed(); SendNUIMessage({ type = 'counter', show = false }) end
end)

RegisterNetEvent('d8-sleep:sleeping', function(on)
    sleeping = on == true
    if sleeping and bed then
        RemoveInteraction('bed')
        AddInteraction('up', { pos = { bed.x + 0.5, bed.y + 0.5, bed.z + 0.5 }, radius = 3,
            text = T.GetUp or 'Hold {key} to get up', holdMs = 600, marker = false })
    else
        RemoveInteraction('up')
        local b = bed
        bed = nil
        if night and b then showBed(b.x, b.y, b.z) end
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
