-- d8-christmas client: the greeting, the tunes and the admin page. Nothing runs by itself here: everything waits for the
-- server or for a click.
local RES = GetCurrentResourceName()
local open = false
local tune = nil

local JINGLES = { welcome = true, present_open = true, door_open = true, hour = 'midnight' }

-- One tune at a time, close to the ear, on the game's own volume for the surroundings.
local function play(name, volume)
    local create, destroy = rawget(_G, 'CreateAudioStream'), rawget(_G, 'DestroyAudioStream')
    local file = JINGLES[name]
    if not create or not file then return end
    if file == true then file = name end
    if tune and destroy then pcall(destroy, tune) end
    tune = 'd8xmas_tune'
    pcall(create, tune, { url = 'audio/' .. file .. '.ogg', entity = PlayerPedId(), volume = math.max(0, math.min(1, tonumber(volume) or 0.5)), range = 12, channel = 'ambient' })
end

RegisterNetEvent('d8-christmas:jingle', play)

RegisterNetEvent('d8-christmas:welcome', function(data)
    if type(data) ~= 'table' then return end
    SendNUIMessage({ type = 'welcome', title = data.title, text = data.text, seconds = data.seconds, top = data.top })
end)

RegisterNetEvent('d8-christmas:page', function(state)
    if type(state) ~= 'table' then return end
    if not open then
        open = true
        SetNuiFocus(true, true)
    end
    SendNUIMessage({ type = 'page', state = state })
end)

local function close()
    if not open then return end
    open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
end

RegisterNUICallback('close', function(_, cb)
    close()
    cb({ ok = true })
end)

RegisterNUICallback('set', function(data, cb)
    if type(data) == 'table' then TriggerServerEvent('d8-christmas:set', tostring(data.what), tostring(data.value)) end
    cb({ ok = true })
end)

RegisterNUICallback('try', function(data, cb)
    -- the page makes way, so that you see what happens
    if type(data) == 'table' then
        close()
        TriggerServerEvent('d8-christmas:try', tostring(data.id))
    end
    cb({ ok = true })
end)

AddEventHandler('onClientResourceStop', function(name)
    if name ~= RES then return end
    if open then SetNuiFocus(false, false) end
end)
