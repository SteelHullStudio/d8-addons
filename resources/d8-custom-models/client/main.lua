local myHandles = {}
local lastHandle = nil

RegisterNetEvent('d8-custom-models:equipped')
AddEventHandler('d8-custom-models:equipped', function(slots)
    myHandles = slots or {}
end)

RegisterNetEvent('d8-custom-models:lastSpawned')
AddEventHandler('d8-custom-models:lastSpawned', function(handle)
    lastHandle = handle
end)

RegisterCommand('modelinfo', function(_, args)
    local target = tonumber(args[1]) or lastHandle
    if not target then
        for _, h in pairs(myHandles) do target = h; break end
    end
    if not target then
        print('[d8-custom-models] No model handle yet. Use /equipmodel helm or /spawnmodel models/knight_helm.fbx first.')
        return
    end
    local info = GetModelInfo(target)
    if not info then
        print('[d8-custom-models] Object ' .. tostring(target) .. ' is not loaded on this client yet.')
        return
    end
    print('[d8-custom-models] Handle ' .. tostring(target) .. ' model=' .. tostring(info.model) .. ' loaded=' .. tostring(info.loaded))
    if info.children then
        print('  children: ' .. table.concat(info.children, ', '))
    end
    if info.materials then
        print('  materials: ' .. table.concat(info.materials, ', '))
    end
end)
