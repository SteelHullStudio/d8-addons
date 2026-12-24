-- d8-farming client: a few times a second it looks at the block the player aims at. A grow tray's plant gets a
-- prompt with what it needs most (the server decides), and the use key opens the tray page (harvesting stays the
-- game's: hitting the ripe plant).

local F = D8Farming
local POINT = 'tray'
local aimed, hint, pageKey = nil, nil, nil
local aimBlock, aimTarget = rawget(_G, 'GetAimBlock'), rawget(_G, 'GetAimTarget')

local function clearHint()
    if hint then
        local rm = rawget(_G, 'RemoveInteraction')
        if rm then rm(POINT) end
        hint = nil
    end
end

-- x, y, z and the block's name, or nil (GetAimBlock where the core has it: it makes no tables)
local function aimedBlock(reach)
    if aimBlock then
        local x, y, z, name = aimBlock(reach)
        if x then return x, y, z, name end
        return nil
    end
    if aimTarget then
        local hit = aimTarget(reach)
        if hit and hit.kind == 'block' and hit.blockPos then
            return hit.blockPos.x, hit.blockPos.y, hit.blockPos.z, hit.block or hit.name
        end
    end
    return nil
end

CreateThread(function()
    while true do
        Wait(math.max(150, F.Sub('Client', 'AimMs', 400)))
        if not pageKey then
            local x, y, z, name = aimedBlock(F.Sub('Client', 'Reach', 4))
            local key = nil
            if x and (name == nil or F.Plant(name) or F.IsTray(name)) then key = F.Key(x, y, z) end
            if key ~= aimed then
                aimed = key
                if key then TriggerServerEvent('d8-farming:aim', x, y, z) else clearHint() end
            end
        end
    end
end)

-- What the server says about the plant the player looks at: a prompt there, or nothing
RegisterNetEvent('d8-farming:hint', function(h)
    clearHint()
    local addPoint = rawget(_G, 'AddInteraction')
    if type(h) ~= 'table' or not aimed or not addPoint then return end
    hint = h.key
    addPoint(POINT, { pos = { x = h.x, y = h.y, z = h.z }, radius = F.Sub('Client', 'PromptRadius', 3), text = h.text .. '  {key}', marker = false })
end)

AddEventHandler('interactionPressed', function(id)
    if id == POINT and hint then TriggerServerEvent('d8-farming:open', hint) end
end)

local function closePage()
    if not pageKey then return end
    pageKey, aimed = nil, nil
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'hide' })
end

RegisterNetEvent('d8-farming:page', function(data)
    if type(data) ~= 'table' then return end
    if not pageKey then SetNuiFocus(true, true) end
    pageKey = data.key
    clearHint()
    SendNUIMessage({ type = 'show', data = data })
end)

RegisterNetEvent('d8-farming:close', closePage)

RegisterNUICallback('act', function(d, cb)
    if pageKey and type(d) == 'table' and type(d.action) == 'string' then TriggerServerEvent('d8-farming:act', pageKey, d.action) end
    cb({})
end)

RegisterNUICallback('close', function(_, cb)
    closePage()
    cb({})
end)

-- A restart while the page is open must not leave the cursor on screen
AddEventHandler('onClientResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    if pageKey then SetNuiFocus(false, false) end
    clearHint()
end)
