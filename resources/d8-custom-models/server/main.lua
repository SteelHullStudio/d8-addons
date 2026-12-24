local equipped = {} -- [source] = { [slot] = objectHandle }
local spawned = {}  -- [source] = { objectHandle, ... }

local function clearSlot(src, slot)
    local slots = equipped[src]
    if not slots then return end
    local h = slots[slot]
    if h and DoesObjectExist(h) then
        DeleteObject(h)
    end
    slots[slot] = nil
end

local function clearAllEquipped(src)
    local slots = equipped[src]
    if not slots then return end
    for slot, h in pairs(slots) do
        if h and DoesObjectExist(h) then DeleteObject(h) end
        slots[slot] = nil
    end
    equipped[src] = nil
end

local function clearAllSpawned(src)
    local list = spawned[src]
    if not list then return end
    for i = 1, #list do
        if DoesObjectExist(list[i]) then DeleteObject(list[i]) end
    end
    spawned[src] = nil
end

local function equipPart(src, player, part)
    local slot = part.slot or 'default'
    clearSlot(src, slot)
    local pos = player.position or { x = 0, y = 0, z = 0 }
    local ok, h = pcall(CreateObject, part.model, pos, 0, {
        scale = part.scale or 1.0,
        collision = false,
    })
    if not ok or not h then
        SendChatMessage(src, '[d8-custom-models] Could not create ' .. tostring(part.model) .. ': ' .. tostring(h))
        return false
    end
    local off = part.offset or { x = 0, y = 0, z = 0 }
    local rot = part.rotation or { x = 0, y = 0, z = 0 }
    AttachObjectToEntity(h, player.entityId, part.bone or 'Head', off, rot)
    if part.materials then
        for matName, spec in pairs(part.materials) do
            SetObjectMaterial(h, matName, spec)
        end
    end
    equipped[src] = equipped[src] or {}
    equipped[src][slot] = h
    return true
end

RegisterCommand('equipmodel', function(source, args)
    local src = source
    if src <= 0 then return end
    local name = args[1] and string.lower(args[1]) or ''
    if name == '' then
        local names = {}
        for k in pairs(Config.Presets or {}) do names[#names + 1] = k end
        table.sort(names)
        SendChatMessage(src, 'Usage: /equipmodel <preset|clear>  (presets: ' .. table.concat(names, ', ') .. ')')
        return
    end
    if name == 'clear' or name == 'off' or name == 'none' then
        clearAllEquipped(src)
        SendChatMessage(src, 'Removed all equipped custom models.')
        return
    end
    local preset = Config.Presets and Config.Presets[name]
    if not preset then
        SendChatMessage(src, 'Unknown preset: ' .. name)
        return
    end
    local player = GetPlayer(src)
    if not player or not player.entityId then
        SendChatMessage(src, 'Player entity is not ready yet.')
        return
    end
    local count = 0
    for i = 1, #preset do
        if equipPart(src, player, preset[i]) then count = count + 1 end
    end
    TriggerClientEvent('d8-custom-models:equipped', src, equipped[src] or {})
    SendChatMessage(src, 'Equipped "' .. name .. '" (' .. count .. ' piece' .. (count == 1 and '' or 's') .. ').')
end)

RegisterCommand('modelcolor', function(source, args)
    local src = source
    if src <= 0 then return end
    local slot = args[1]
    local hex = args[2]
    if not slot or not hex then
        SendChatMessage(src, 'Usage: /modelcolor <slot|all> <#rrggbb> [metallic 0..1] [smoothness 0..1]')
        return
    end
    local slots = equipped[src]
    if not slots then
        SendChatMessage(src, 'Nothing equipped. Try /equipmodel helm first.')
        return
    end
    local spec = { color = hex }
    if args[3] and tonumber(args[3]) then spec.metallic = tonumber(args[3]) end
    if args[4] and tonumber(args[4]) then spec.smoothness = tonumber(args[4]) end
    local updated = 0
    for sName, h in pairs(slots) do
        if (slot == 'all' or slot == '*' or sName == slot) and DoesObjectExist(h) then
            local ok, err = pcall(SetObjectMaterial, h, '*', spec)
            if ok then updated = updated + 1 else SendChatMessage(src, 'Material error: ' .. tostring(err)) end
        end
    end
    if updated > 0 then
        SendChatMessage(src, 'Updated material on ' .. updated .. ' equipped slot(s).')
    else
        SendChatMessage(src, 'No equipped slot matched "' .. slot .. '".')
    end
end)

RegisterCommand('modelscale', function(source, args)
    local src = source
    if src <= 0 then return end
    local slot = args[1]
    local sx = tonumber(args[2])
    if not slot or not sx then
        SendChatMessage(src, 'Usage: /modelscale <slot|all> <scale> [sy] [sz]')
        return
    end
    local sy = tonumber(args[3])
    local sz = tonumber(args[4])
    local most = tonumber(Config.MaxScale) or 2
    if math.max(sx, sy or sx, sz or sx) > most then
        SendChatMessage(src, 'The largest scale is ' .. most .. '.')
        return
    end
    local scaleArg = (sy and sz) and { x = sx, y = sy, z = sz } or sx
    local slots = equipped[src]
    if not slots then
        SendChatMessage(src, 'Nothing equipped. Try /equipmodel helm first.')
        return
    end
    local updated = 0
    for sName, h in pairs(slots) do
        if (slot == 'all' or slot == '*' or sName == slot) and DoesObjectExist(h) then
            local ok, err = pcall(SetObjectScale, h, scaleArg)
            if ok then updated = updated + 1 else SendChatMessage(src, 'Scale error: ' .. tostring(err)) end
        end
    end
    if updated > 0 then
        SendChatMessage(src, 'Updated scale on ' .. updated .. ' equipped slot(s).')
    else
        SendChatMessage(src, 'No equipped slot matched "' .. slot .. '".')
    end
end)

RegisterCommand('spawnmodel', function(source, args)
    local src = source
    if src <= 0 then return end
    local modelPath = args[1]
    if not modelPath or modelPath == '' then
        SendChatMessage(src, 'Usage: /spawnmodel <models/file.fbx|glb|obj> [scale]  or  /spawnmodel clear')
        return
    end
    if string.lower(modelPath) == 'clear' then
        clearAllSpawned(src)
        SendChatMessage(src, 'Cleared your spawned models.')
        return
    end
    local player = GetPlayer(src)
    if not player or not player.position then return end
    local scale = tonumber(args[2]) or 1.0
    local pos = { x = player.position.x, y = player.position.y + 1.0, z = player.position.z + 1.5 }
    local ok, h = pcall(CreateObject, modelPath, pos, 0, { scale = scale, collision = true })
    if not ok or not h then
        SendChatMessage(src, 'Could not spawn "' .. modelPath .. '": ' .. tostring(h))
        return
    end
    spawned[src] = spawned[src] or {}
    local limit = tonumber(Config.MaxPropsPerPlayer) or 10
    while #spawned[src] >= limit do
        local old = table.remove(spawned[src], 1)
        if DoesObjectExist(old) then DeleteObject(old) end
    end
    spawned[src][#spawned[src] + 1] = h
    TriggerClientEvent('d8-custom-models:lastSpawned', src, h)
    SendChatMessage(src, 'Spawned ' .. modelPath .. ' (handle ' .. h .. '). Run /modelinfo to inspect nodes and materials.')
end, Config.AdminOnlySpawn == true)

AddEventHandler('playerDropped', function(player)
    if player and player.source then
        clearAllEquipped(player.source)
        clearAllSpawned(player.source)
    end
end)

AddEventHandler('onResourceStop', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    for src in pairs(equipped) do clearAllEquipped(src) end
    for src in pairs(spawned) do clearAllSpawned(src) end
end)
