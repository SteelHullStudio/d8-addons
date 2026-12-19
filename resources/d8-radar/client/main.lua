-- d8-radar client controller: samples GetRadarVoxels(18, 3) and drives the
-- procedural holographic Lidar Canvas NUI and settings drawer.

local warnedMissingRadar = false
local settingsOpen = false

local VALID_THEMES = {
    dark = true,
    amber = true,
    emerald = true,
    ice = true,
}

local prefs = {
    visible = Config and Config.VisibleByDefault == true or false,
    theme = (Config and VALID_THEMES[Config.DefaultTheme] and Config.DefaultTheme) or 'dark',
    position = (Config and Config.DefaultPosition) or 'top-right',
    size = (Config and Config.DefaultSize) or 236,
    rotate = not (Config and Config.DefaultRotate == false),
    sweep = not (Config and Config.SweepAnimation == false),
    showBelow = true,
    showAbove = true,
    showZombies = true,
    showAnimals = true,
    showPlayers = true,
    showVehicles = true,
}

local function safeGetVoxels()
    local fn = rawget(_G, 'GetRadarVoxels')
    if type(fn) ~= 'function' then
        if not warnedMissingRadar then
            warnedMissingRadar = true
            print('[d8-radar] Warning: GetRadarVoxels native not found. Requires Day8Core 0.7.156+.')
        end
        return nil
    end
    local radius = (Config and Config.Radius) or 18
    local levels = (Config and Config.HeightLevels) or 3
    local ok, data = pcall(fn, radius, levels)
    if ok and type(data) == 'table' then
        return data
    end
    return nil
end

local function pushPrefs()
    SendNUIMessage({
        type = 'radarPrefs',
        prefs = prefs,
    })
end

local function setDrawer(open)
    settingsOpen = open == true
    SetNuiFocus(settingsOpen, settingsOpen)
    SendNUIMessage({
        type = 'setDrawerOpen',
        open = settingsOpen,
        prefs = prefs,
    })
end

-- A restart while the settings drawer is open must not leave the cursor stuck on screen.
AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() and settingsOpen then
        settingsOpen = false
        SetNuiFocus(false, false)
    end
end)

RegisterNUICallback('closeDrawer', function(_, cb)
    setDrawer(false)
    cb({ ok = true })
end)

RegisterNUICallback('updatePrefs', function(data, cb)
    if type(data) == 'table' then
        if data.visible ~= nil then prefs.visible = data.visible == true end
        if VALID_THEMES[data.theme] then prefs.theme = data.theme end
        if data.position == 'top-left' or data.position == 'top-right' or data.position == 'bottom-left' or data.position == 'bottom-right' then
            prefs.position = data.position
        end
        if data.size ~= nil then prefs.size = math.max(180, math.min(320, math.floor(tonumber(data.size) or 236))) end
        if data.rotate ~= nil then prefs.rotate = data.rotate == true end
        if data.sweep ~= nil then prefs.sweep = data.sweep == true end
        if data.showBelow ~= nil then prefs.showBelow = data.showBelow == true end
        if data.showAbove ~= nil then prefs.showAbove = data.showAbove == true end
        if data.showZombies ~= nil then prefs.showZombies = data.showZombies == true end
        if data.showAnimals ~= nil then prefs.showAnimals = data.showAnimals == true end
        if data.showPlayers ~= nil then prefs.showPlayers = data.showPlayers == true end
        if data.showVehicles ~= nil then prefs.showVehicles = data.showVehicles == true end
    end
    pushPrefs()
    cb({ ok = true })
end)

RegisterCommand('radar', function(_, args)
    local sub = args and args[1] and args[1]:lower()
    if sub == 'settings' or sub == 'ui' then
        setDrawer(not settingsOpen)
        return
    end
    if sub == 'theme' and args[2] and VALID_THEMES[args[2]:lower()] then
        prefs.theme = args[2]:lower()
        prefs.visible = true
        pushPrefs()
        return
    end
    prefs.visible = not prefs.visible
    pushPrefs()
end, false)

RegisterCommand('+d8_radar_toggle', function()
    if IsNuiFocused() then return end
    prefs.visible = not prefs.visible
    pushPrefs()
end, false)

RegisterKeyMapping('+d8_radar_toggle', 'Toggle Lidar voxel radar', 'keyboard', (Config and Config.ToggleKey) or 'N')

-- Main voxel scan loop
CreateThread(function()
    Wait(800)
    pushPrefs()

    while true do
        local interval = math.max(120, (Config and Config.RefreshIntervalMs) or 250)
        Wait(interval)

        if prefs.visible then
            local ped = PlayerPedId()
            local pos = ped and GetEntityCoords(ped)
            local heading = (ped and GetEntityHeading(ped)) or 0
            local voxels = safeGetVoxels()

            if pos then
                SendNUIMessage({
                    type = 'radarTick',
                    x = pos.x or 0,
                    y = pos.y or 0,
                    z = pos.z or 0,
                    heading = heading,
                    voxels = voxels,
                })
            end
        end
    end
end)

exports('SetRadarVisible', function(visible)
    prefs.visible = visible == true
    pushPrefs()
end)

exports('SetRadarTheme', function(theme)
    if VALID_THEMES[theme] then
        prefs.theme = theme
        pushPrefs()
    end
end)

exports('OpenRadarSettings', function()
    setDrawer(true)
end)
