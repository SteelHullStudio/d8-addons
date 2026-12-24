-- d8-christmas client: the bells of a present that lies near, and the bells of the sleigh. A stream stands where the
-- present stands and gets softer with the distance by itself, so nothing has to be looked up while playing.
local create, destroy = rawget(_G, 'CreateAudioStream'), rawget(_G, 'DestroyAudioStream')
local bells = {}
local MOST = 6

local function stop(id)
    if not bells[id] then return end
    bells[id] = nil
    if destroy then pcall(destroy, 'd8xmas_present' .. id) end
end

RegisterNetEvent('d8-christmas:present', function(id, x, y, z, range)
    id = tonumber(id)
    if not create or not id or bells[id] then return end
    local n = 0
    for _ in pairs(bells) do n = n + 1 end
    if n >= MOST then return end
    local ok, made = pcall(create, 'd8xmas_present' .. id, { url = 'audio/present_bells.ogg', pos = { x = x, y = y + 0.4, z = z }, volume = 0.5, range = range, loop = true, channel = 'ambient' })
    if ok and made ~= false then bells[id] = true end
end)

RegisterNetEvent('d8-christmas:presentGone', function(id) stop(tonumber(id)) end)

RegisterNetEvent('d8-christmas:sleigh', function(handle)
    if not create then return end
    pcall(create, 'd8xmas_sleigh', { url = 'audio/sleigh_loop.ogg', object = handle, volume = 1, range = 170, loop = true, channel = 'ambient' })
    SetTimeout(40000, function() if destroy then pcall(destroy, 'd8xmas_sleigh') end end)
end)

CreateThread(function()
    Wait(3000)
    TriggerServerEvent('d8-christmas:hello')
end)
