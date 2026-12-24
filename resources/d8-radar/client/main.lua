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
    position = (Config and Config.DefaultPosition) or 'top-left',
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

-- ---------------------------------------------------------------------------------------------------------------
-- Memory: what this player chose, kept on their own PC with Day8Core's client storage (SetResourceKvp in client
-- scripts, Day8Core 0.7.217 and newer). On an older Day8Core nothing is kept and the defaults apply, as before. A kept
-- value that is broken or from an older version never breaks anything: check() cleans it, or the default is used.
-- save() writes only when the value differs from what was kept, so it can be called on every change.
-- The same block is in d8-map, d8-minimap, d8-radar and d8-radio.
-- ---------------------------------------------------------------------------------------------------------------
local Memory = {}
do
    local set, get = rawget(_G, 'SetResourceKvp'), rawget(_G, 'GetResourceKvp')
    Memory.available = type(set) == 'function' and type(get) == 'function'
    local kept = {}
    local function encode(v, depth)
        depth = depth or 0
        if type(v) == 'table' and depth < 8 then
            local keys = {}
            for k in pairs(v) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            local parts = {}
            for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. '=' .. encode(v[k], depth + 1) end
            return '{' .. table.concat(parts, ',') .. '}'
        end
        return type(v) .. ':' .. tostring(v)
    end
    -- The kept value of key, cleaned by check(value) (returns the value to use, or nil), else fallback.
    -- place: nil for every server, 'server' for the server the player is on now.
    function Memory.load(key, check, fallback, place)
        local value = fallback
        if Memory.available then
            local ok, v = pcall(get, key, place)
            if ok and v ~= nil then
                local fine, clean = pcall(check, v)
                if fine and clean ~= nil then value = clean end
            end
        end
        kept[(place or '') .. '|' .. key] = encode(value)
        return value
    end
    -- Keeps value under key when it changed. True when it was written.
    function Memory.save(key, value, place)
        if not Memory.available then return false end
        local id, enc = (place or '') .. '|' .. key, encode(value)
        if kept[id] == enc then return false end
        kept[id] = enc
        return (pcall(set, key, value, place))
    end
end

-- A prefs table from the page or from memory: only known fields with sensible values change target.
local function applyPrefs(target, data)
    if type(data) ~= 'table' then return target end
    if data.visible ~= nil then target.visible = data.visible == true end
    if VALID_THEMES[data.theme] then target.theme = data.theme end
    if data.position == 'top-left' or data.position == 'top-right' or data.position == 'bottom-left' or data.position == 'bottom-right' then
        target.position = data.position
    end
    if tonumber(data.size) then target.size = math.max(180, math.min(320, math.floor(tonumber(data.size)))) end
    if data.rotate ~= nil then target.rotate = data.rotate == true end
    if data.sweep ~= nil then target.sweep = data.sweep == true end
    if data.showBelow ~= nil then target.showBelow = data.showBelow == true end
    if data.showAbove ~= nil then target.showAbove = data.showAbove == true end
    if data.showZombies ~= nil then target.showZombies = data.showZombies == true end
    if data.showAnimals ~= nil then target.showAnimals = data.showAnimals == true end
    if data.showPlayers ~= nil then target.showPlayers = data.showPlayers == true end
    if data.showVehicles ~= nil then target.showVehicles = data.showVehicles == true end
    return target
end

-- The player's own radar (theme, size, place, what is shown, on or off), the same on every server.
local function copyPrefs(src) local t = {} for k, v in pairs(src) do t[k] = v end return t end
prefs = Memory.load('prefs', function(v) if type(v) == 'table' then return applyPrefs(copyPrefs(prefs), v) end end, prefs)
-- What the player chose themselves. Only this is kept: what another resource does through an export (hide the radar
-- for a cutscene) counts for this session only and never overwrites the player's own choice.
local own = copyPrefs(prefs)

-- The player changed something (keys, the settings page, /radar): what now differs from what is shown is their choice.
local function playerChanged(data)
    local wanted = applyPrefs(copyPrefs(prefs), data)
    for k, v in pairs(wanted) do
        if v ~= prefs[k] then prefs[k] = v; own[k] = v end
    end
end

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

-- What changed around the player since the last look (Day8Core 0.7.232): the table for the page, or nil when there is
-- nothing new. whole: everything, for a page that has nothing yet. Without this native the whole area is read and
-- compared on every look (GetRadarVoxels), as before.
local radarChanges = rawget(_G, 'GetRadarChanges')
if type(radarChanges) ~= 'function' then radarChanges = nil end
local wantWhole, changesSent = true, 0   -- changesSent goes along with every tick: the page sees that it missed one

local function lookAround(radius, levels, whole)
    whole = whole or wantWhole
    local ok, d = pcall(radarChanges, radius, levels, whole)
    if not ok or type(d) ~= 'table' then
        if whole then wantWhole = true end
        return nil
    end
    if d.full then wantWhole = false end
    return d
end

local function pushPrefs()
    Memory.save('prefs', own)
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
    playerChanged(data)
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
        playerChanged({ theme = args[2]:lower(), visible = true })
        pushPrefs()
        return
    end
    playerChanged({ visible = not prefs.visible })
    pushPrefs()
end, false)

RegisterCommand('+d8_radar_toggle', function()
    if IsNuiFocused() then return end
    playerChanged({ visible = not prefs.visible })
    pushPrefs()
end, false)

RegisterKeyMapping('+d8_radar_toggle', 'Toggle Lidar voxel radar', 'keyboard', (Config and Config.ToggleKey) or 'N')

-- Same scan as the last one sent: the same blocks, and every entity within half a block and 5 degrees of where it was.
local function sameEntities(ea, eb)
    if #ea ~= #eb then return false end
    for i = 1, #ea do
        local x, y = ea[i], eb[i]
        if type(x) ~= 'table' or type(y) ~= 'table' or x.id ~= y.id or x.type ~= y.type or x.hostile ~= y.hostile
            or math.floor((x.x or 0) * 2) ~= math.floor((y.x or 0) * 2) or math.floor((x.z or 0) * 2) ~= math.floor((y.z or 0) * 2)
            or math.floor((x.y or 0) * 2) ~= math.floor((y.y or 0) * 2) or math.floor((x.yaw or 0) / 5) ~= math.floor((y.yaw or 0) / 5) then return false end
    end
    return true
end

local function sameVoxels(a, b)
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end
    if a.cx ~= b.cx or a.cy ~= b.cy or a.cz ~= b.cz or a.size ~= b.size then return false end
    local la, lb = a.levels or {}, b.levels or {}
    if #la ~= #lb then return false end
    for l = 1, #la do
        local ga, gb = la[l], lb[l]
        if type(ga) ~= 'table' or type(gb) ~= 'table' or #ga ~= #gb then return false end
        for i = 1, #ga do if ga[i] ~= gb[i] then return false end end
    end
    return sameEntities(a.entities or {}, b.entities or {})
end

-- What of the changes the page has to know: nil when only entities moved, and none of them far enough to see.
local shown = { entities = {} }
local function news(d)
    if not d then return nil end
    if not d.full and not d.changes and d.cx == shown.cx and d.cy == shown.cy and d.cz == shown.cz
        and (not d.entities or sameEntities(d.entities, shown.entities)) then return nil end
    shown.cx, shown.cy, shown.cz = d.cx, d.cy, d.cz
    if d.entities then shown.entities = d.entities end
    changesSent = changesSent + 1
    return d
end

-- Main voxel scan loop. The page keeps what it was sent last, so a tick goes out only when something changed: the
-- player moved or turned, or the scan differs (a block, a zombie that moved). Every 10 s it is sent again anyway.
local KEYFRAME_MS = 10000
local last = nil

-- The page is there (it may open later than this script starts): the settings now, everything else with the next tick.
RegisterNUICallback('ready', function(_, cb)
    cb({ ok = true })
    pushPrefs()
    last = nil
end)

-- The page missed a message.
RegisterNUICallback('blocks', function(_, cb)
    cb({ ok = true })
    wantWhole = true
end)

CreateThread(function()
    Wait(800)
    pushPrefs()

    while true do
        local interval = math.max(120, (Config and Config.RefreshIntervalMs) or 250)
        Wait(interval)

        if not prefs.visible then
            last = nil   -- shown again: send everything
        else
            local ped = PlayerPedId()
            local pos = ped and GetEntityCoords(ped)
            local heading = (ped and GetEntityHeading(ped)) or 0

            if pos then
                local now = GetGameTimer()
                local msg = { type = 'radarTick', x = pos.x or 0, y = pos.y or 0, z = pos.z or 0, heading = heading }
                local full = last == nil or now - last.at >= KEYFRAME_MS
                local changed = full
                    or math.abs(msg.x - last.x) >= 0.05 or math.abs(msg.z - last.z) >= 0.05 or math.abs(msg.y - last.y) >= 0.2
                    or math.abs(((msg.heading - last.heading + 540) % 360) - 180) >= 0.5
                if radarChanges then
                    msg.blocks = news(lookAround((Config and Config.Radius) or 18, (Config and Config.HeightLevels) or 3, full))
                    changed = changed or msg.blocks ~= nil
                else
                    local voxels = safeGetVoxels()
                    if voxels and (full or not sameVoxels(voxels, last.voxels)) then
                        msg.voxels = voxels
                        changed = true
                    end
                end
                if changed then
                    if radarChanges then msg.number = changesSent end
                    SendNUIMessage(msg)
                    last = { at = full and now or last.at, x = msg.x, y = msg.y, z = msg.z, heading = msg.heading,
                        voxels = msg.voxels or (last and last.voxels) }
                end
            end
        end
    end
end)

-- Exports change the radar for this session only; the player's own choice stays kept (see own above).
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

-- For films and showcases (d8-tour): SetSpotlight({ place = 'center' | 'lift' | 'frame', scale = 2,
-- safe = { top = 0.12, bottom = 0.12, side = 0.04 }, by = 'd8-tour' }) shows this screen in the middle of the picture
-- and larger (center), above the bottom of the safe frame (lift), or a full-screen page inside it (frame); the parts are
-- of the screen. SetSpotlight(nil) puts it back. Nothing is saved, and it ends by itself when the resource `by` stops.
local spotlightBy = nil
exports('SetSpotlight', function(opts)
    if type(opts) ~= 'table' then opts = nil end
    spotlightBy = opts and opts.by or nil
    SendNUIMessage({ type = 'spotlight', opts = opts or false })
end)
AddEventHandler('onClientResourceStop', function(name)
    if spotlightBy ~= nil and name == spotlightBy then
        spotlightBy = nil
        SendNUIMessage({ type = 'spotlight', opts = false })
    end
end)
