-- d8-christmas: Christmas cars, the player's side. The server asks which vehicle the player sits in or looks at when they
-- say /christmas car: one look along the camera, only then (nothing runs while nobody asks).
RegisterNetEvent('d8-christmas:carAim', function()
    local id = 0
    local ok, v = pcall(GetPlayerVehicle)
    if ok and type(v) == 'table' and v.entityId then
        id = v.entityId
    elseif type(rawget(_G, 'GetAimTarget')) == 'function' then
        local okh, hit = pcall(GetAimTarget, 8)
        if okh and type(hit) == 'table' and hit.kind == 'entity' and hit.entityId then id = hit.entityId end
    end
    TriggerServerEvent('d8-christmas:carAim', id)
end)
