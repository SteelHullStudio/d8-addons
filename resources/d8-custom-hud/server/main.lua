-- d8-custom-hud server controller: checks for conflicting HUD resources and shares status with clients.

local resolved = D8CustomHud.ResolveConfig(Config, false)
local conflictResource = nil

local function detectConflict()
    if not resolved.skipWhenOtherHudRuns then return nil end
    local stateFn = rawget(_G, 'GetResourceState')
    if type(stateFn) ~= 'function' then return nil end
    for i = 1, #resolved.otherHudResources do
        local other = resolved.otherHudResources[i]
        local ok, state = pcall(stateFn, other)
        if ok and (state == 'started' or state == 'starting') then
            return other
        end
    end
    return nil
end

local function refreshConflict()
    local prev = conflictResource
    conflictResource = detectConflict()
    if conflictResource and conflictResource ~= prev then
        print('[d8-custom-hud] ' .. conflictResource .. ' is already running on this server: custom HUD overlay paused. Set SkipWhenOtherHudRuns = false in config.lua to override.')
    end
    return conflictResource
end

refreshConflict()

RegisterNetEvent('d8-custom-hud:hello', function()
    local src = source
    if not src then return end
    local conflict = refreshConflict()
    TriggerClientEvent('d8-custom-hud:init', src, {
        active = (resolved.mode == 'hud') and (conflict == nil),
        conflict = conflict,
        mode = resolved.mode,
    })
end)

AddEventHandler('onResourceStart', function(name)
    if name == GetCurrentResourceName() then return end
    local prev = conflictResource
    local now = refreshConflict()
    if now ~= prev then
        TriggerClientEvent('d8-custom-hud:init', -1, {
            active = (resolved.mode == 'hud') and (now == nil),
            conflict = now,
            mode = resolved.mode,
        })
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then return end
    if conflictResource and name == conflictResource then
        conflictResource = nil
        TriggerClientEvent('d8-custom-hud:init', -1, {
            active = (resolved.mode == 'hud'),
            conflict = nil,
            mode = resolved.mode,
        })
    end
end)

exports('GetTheme', function()
    return resolved.palette
end)

exports('IsActive', function()
    return (resolved.mode == 'hud') and (conflictResource == nil)
end)
