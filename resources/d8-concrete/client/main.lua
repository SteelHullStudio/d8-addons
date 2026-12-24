-- d8-concrete client: the curing tooltip when looking at concrete, the
-- finishing tool command and the /concrete helper.

local C = D8Concrete
local showing = false
local lastKey = nil
local lastAsk = 0
local notCuring = {}   -- key -> GetGameTimer() until which we do not ask again

local function localNotify(text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then fn(text, { type = kind or 'info', seconds = 3 }) end
end

local function hide()
    if showing then
        showing = false
        SendNUIMessage({ type = 'hideCure' })
    end
end

-- The block looked at: x, y, z, name. A Day8 with GetAimBlock gives just that; an older one a table of everything about it.
local aimBlock = rawget(_G, 'GetAimBlock')
local function aimedBlock(distance)
    if aimBlock then
        local x, y, z, name = aimBlock(distance)
        if x then return x, y, z, name end
        return nil
    end
    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) ~= 'function' then return nil end
    local ok, hit = pcall(aimFn, distance)
    if not ok or type(hit) ~= 'table' or hit.kind ~= 'block' then return nil end
    local bp = hit.blockPos or hit.pos
    if not bp then return nil end
    return math.floor(bp.x), math.floor(bp.y), math.floor(bp.z), hit.name or hit.block
end

RegisterNetEvent('d8-concrete:info', function(data)
    if type(data) ~= 'table' then return end
    local key = C.Key(data.x or 0, data.y or 0, data.z or 0)
    if not data.curing then
        notCuring[key] = GetGameTimer() + 15000
        if key == lastKey then hide() end
        return
    end
    notCuring[key] = nil
    if key ~= lastKey then return end
    showing = true
    SendNUIMessage({
        type = 'showCure',
        label = data.label,
        stage = data.stage,
        percent = data.percent,
        remaining = data.remaining,
        raining = data.raining == true,
        finished = data.finished == true,
        canFinish = data.canFinish == true,
        finishCommand = C.Sub('Finishing', 'Command', 'finish'),
    })
end)

-- Shows a tooltip without aiming at real concrete, for a showcase or a tutorial: TriggerEvent('d8-concrete:preview',
-- { label, stage, percent, remaining, raining, finished, canFinish, seconds }). The aim check pauses meanwhile.
local previewUntil = 0
AddEventHandler('d8-concrete:preview', function(data)
    if type(data) ~= 'table' then
        previewUntil = 0
        hide()
        return
    end
    previewUntil = GetGameTimer() + math.floor((tonumber(data.seconds) or 8) * 1000)
    showing = true
    SendNUIMessage({
        type = 'showCure', label = data.label or 'Concrete', stage = data.stage or 'Setting',
        percent = tonumber(data.percent) or 40, remaining = data.remaining, raining = data.raining == true,
        finished = data.finished == true, canFinish = data.canFinish == true,
        finishCommand = C.Sub('Finishing', 'Command', 'finish'),
    })
end)

CreateThread(function()
    local interval = math.max(200, tonumber(C.Sub('Tooltip', 'PollIntervalMs', 400)) or 400)
    local enabled, reach = C.Sub('Tooltip', 'Enabled', true) ~= false, tonumber(C.Sub('Tooltip', 'MaxDistance', 5.0)) or 5.0
    while true do
        Wait(interval)
        if previewUntil > 0 and GetGameTimer() < previewUntil then
            -- a preview is showing: leave it alone
        elseif not enabled or IsNuiFocused() then
            hide()
            lastKey = nil
        else
            local x, y, z, name = aimedBlock(reach)
            if not x or not (C.IsConcrete(name) or C.IsWetStandIn(name)) then
                lastKey = nil
                hide()
            else
                local key = C.Key(x, y, z)
                local t = GetGameTimer()
                if key ~= lastKey then
                    lastKey = key
                    hide()
                    lastAsk = 0
                end
                if (notCuring[key] or 0) <= t and t - lastAsk >= 1000 then
                    lastAsk = t
                    TriggerServerEvent('d8-concrete:query', x, y, z)
                end
            end
        end
    end
end)

-- Forget old "not curing" answers now and then.
CreateThread(function()
    while true do
        Wait(60000)
        local t = GetGameTimer()
        for k, v in pairs(notCuring) do
            if v < t then notCuring[k] = nil end
        end
    end
end)

-- =============================================================================
-- Finishing tool
-- =============================================================================
local function finish()
    local x, y, z, name = aimedBlock((tonumber(C.Sub('Finishing', 'MaxDistance', 4.0)) or 4.0) + 0.5)
    if not x or not (C.IsConcrete(name) or C.IsWetStandIn(name)) then
        localNotify('Look at curing concrete.', 'info')
        return
    end
    TriggerServerEvent('d8-concrete:finish', x, y, z)
end

if C.Sub('Finishing', 'Enabled', true) ~= false then
    local cmd = C.Sub('Finishing', 'Command', 'finish')
    RegisterCommand(cmd, function() finish() end, false)
    RegisterCommand('+d8_concrete_finish', function() finish() end, false)
    local key = C.Sub('Finishing', 'Key', '')
    if type(key) == 'string' and key ~= '' then
        RegisterKeyMapping('+d8_concrete_finish', 'Finish curing concrete (finishing tool)', 'keyboard', key)
    end
end

-- =============================================================================
-- /concrete block | stats | cure | cureall
-- =============================================================================
RegisterCommand('concrete', function(_, args)
    local sub = (args and args[1] or ''):lower()
    if sub == 'block' or sub == '' then
        local x, y, z, name = aimedBlock(8.0)
        if not x then
            localNotify('Look at a block.', 'info')
            return
        end
        local fam = C.FamilyOf(name)
        local what = C.IsConcrete(name) and 'cures' or (C.IsWetStandIn(name) and 'wet stand-in' or 'not concrete')
        localNotify(('%s%s: %s'):format(tostring(name), fam and (' (family ' .. fam .. ')') or '', what), 'info')
        print(('[d8-concrete] %s at %d,%d,%d: %s'):format(tostring(name), x, y, z, what))
        if sub == '' then localNotify('Admins: /concrete stats, /concrete cure, /concrete cureall', 'info') end
    elseif sub == 'cure' then
        local x, y, z = aimedBlock(8.0)
        if not x then
            localNotify('Look at curing concrete.', 'info')
            return
        end
        TriggerServerEvent('d8-concrete:admin', 'cure', { x = x, y = y, z = z })
    else
        TriggerServerEvent('d8-concrete:admin', sub)
    end
end, false)
