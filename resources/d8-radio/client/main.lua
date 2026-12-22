-- d8-radio client controller: turns server radio state into local 3D audio
-- streams, drives the tuner panel and runs the personal walkman.

local streams = {}        -- key -> { state, receivedAt, url, id }
local panel = nil         -- { key, mode } while the tuner is open
local walkman = { on = false, station = nil, volume = nil }
local audioWarned = false
local WALKMAN_ID = 'd8radio_walkman'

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

-- The walkman is the player's own: its volume, last station and on or off are kept, the same on every server.
-- Block and car radios are shared with everyone and stay on the server, as before.
local function cleanWalkman(v)
    if type(v) ~= 'table' then return nil end
    local out = { on = v.on == true }
    if type(v.station) == 'string' and #v.station > 0 and #v.station <= 64 then out.station = v.station end
    local vol = tonumber(v.volume)
    local most = D8Radio.Clamp((Config and Config.MaxVolume) or 1.0, 0.05, 1.0)
    if vol and vol == vol then out.volume = math.max(0, math.min(most, vol)) end
    return out
end
do
    local kept = Memory.load('walkman', cleanWalkman, nil)
    if kept then walkman.on, walkman.station, walkman.volume = kept.on, kept.station, kept.volume end
end
local function rememberWalkman()
    Memory.save('walkman', { on = walkman.on == true, station = walkman.station, volume = walkman.volume })
end

local function localNotify(text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(text, { type = kind or 'info', seconds = 3 })
    end
end

-- Feature check for the audio stream natives (Day8Core 0.7.159).
local function audioAvailable()
    if rawget(_G, 'CreateAudioStream') then return true end
    if not audioWarned then
        audioWarned = true
        print('[d8-radio] Radio playback needs Day8Core 0.7.159 or newer (CreateAudioStream is missing). Playback is disabled on this client.')
    end
    return false
end

local function streamId(key)
    return 'd8radio_' .. tostring(key):gsub('[^%w_%-]', '_')
end

local function destroyStream(key)
    local s = streams[key]
    if s and s.id and rawget(_G, 'DestroyAudioStream') then
        pcall(DestroyAudioStream, s.id)
    end
    streams[key] = nil
end

local function createStream(id, station, opts)
    local ok, created, reason = pcall(CreateAudioStream, id, opts)
    if not ok then
        print(('[d8-radio] Could not start %s: %s'):format(station.name or station.id, tostring(created)))
        return false
    end
    if created == false then
        print(('[d8-radio] Could not start %s: %s'):format(station.name or station.id, tostring(reason)))
        return false
    end
    return true
end

-- Apply a radio state from the server (nil = stop and forget it).
local function applyState(key, state)
    if type(state) ~= 'table' then
        destroyStream(key)
        return
    end
    if not audioAvailable() then
        streams[key] = { state = state, receivedAt = GetGameTimer() }
        return
    end

    local station = D8Radio.FindStation(state.station)
    if not station then
        destroyStream(key)
        return
    end

    local existing = streams[key]
    local id = streamId(key)
    if existing and existing.id and existing.url == station.url then
        -- Same station: only the volume can have changed.
        existing.state = state
        existing.receivedAt = GetGameTimer()
        pcall(SetAudioStreamVolume, id, D8Radio.Clamp(state.volume, 0, 1))
        return
    end

    destroyStream(key)
    local opts = {
        url = station.url,
        volume = D8Radio.Clamp(state.volume, 0, 1),
        range = tonumber(state.range) or 24,
        loop = station.loop == true,
    }
    if state.kind == 'vehicle' and state.entity then
        opts.entity = state.entity
    else
        opts.pos = state.pos
    end
    -- Live internet streams are already in sync; files start at the shared time.
    if station.live == false then
        opts.startAt = math.max(0, tonumber(state.elapsed) or 0)
    end

    if createStream(id, station, opts) then
        streams[key] = { state = state, receivedAt = GetGameTimer(), url = station.url, id = id }
    else
        streams[key] = { state = state, receivedAt = GetGameTimer() }
    end
end

RegisterNetEvent('d8-radio:state', function(key, state)
    if type(key) ~= 'string' then return end
    applyState(key, state)
end)

-- =============================================================================
-- Walkman (personal, local only)
-- =============================================================================
local function walkmanCfg()
    return (Config and Config.Walkman) or {}
end

local function stopWalkman()
    walkman.on = false
    if rawget(_G, 'DestroyAudioStream') then pcall(DestroyAudioStream, WALKMAN_ID) end
end

local function startWalkman()
    if not audioAvailable() then return false end
    local station = D8Radio.FindStation(walkman.station) or D8Radio.GetStations()[1]
    if not station then return false end
    walkman.station = station.id
    pcall(DestroyAudioStream, WALKMAN_ID)
    local ok = createStream(WALKMAN_ID, station, {
        url = station.url,
        entity = PlayerPedId(),
        volume = D8Radio.Clamp(walkman.volume, 0, 1),
        range = tonumber(walkmanCfg().Range) or 4,
        loop = station.loop == true,
    })
    walkman.on = ok
    return ok
end

local function walkmanPanelState()
    return { on = walkman.on, station = walkman.station, volume = walkman.volume }
end

-- =============================================================================
-- Tuner panel
-- =============================================================================
local function closePanel(notifyServer)
    if not panel then return end
    local wasServer = panel.mode ~= 'walkman'
    panel = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
    if notifyServer and wasServer then
        TriggerServerEvent('d8-radio:closed')
    end
end

-- A restart while the tuner is open must not leave the cursor stuck on screen.
AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() and panel then
        panel = nil
        SetNuiFocus(false, false)
    end
end)

local function openPanel(data)
    panel = { key = data.key, mode = data.mode }
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'open',
        key = data.key,
        mode = data.mode,
        title = data.title,
        state = data.state,
        stations = data.stations,
        maxVolume = data.maxVolume or 1.0,
        audioSupported = audioAvailable(),
    })
end

RegisterNetEvent('d8-radio:openPanel', function(data)
    if type(data) ~= 'table' or type(data.key) ~= 'string' then return end
    openPanel(data)
end)

RegisterNetEvent('d8-radio:panelState', function(key, state)
    if panel and panel.key == key then
        SendNUIMessage({ type = 'state', key = key, state = state })
    end
end)

RegisterNetEvent('d8-radio:closePanel', function()
    closePanel(false)
end)

RegisterNUICallback('control', function(data, cb)
    cb({ ok = true })
    if not panel or type(data) ~= 'table' then return end

    local action = {}
    if data.power ~= nil then action.power = data.power == true end
    if type(data.station) == 'string' then action.station = data.station end
    if data.volume ~= nil then action.volume = D8Radio.Clamp(data.volume, 0, 1) end

    if panel.mode == 'walkman' then
        if action.volume ~= nil then
            walkman.volume = action.volume
            if walkman.on then pcall(SetAudioStreamVolume, WALKMAN_ID, walkman.volume) end
        end
        if action.station then
            walkman.station = action.station
            if walkman.on or action.power ~= false then startWalkman() end
        elseif action.power == true then
            startWalkman()
        elseif action.power == false then
            stopWalkman()
        end
        rememberWalkman()
        SendNUIMessage({ type = 'state', key = panel.key, state = walkmanPanelState() })
        return
    end

    TriggerServerEvent('d8-radio:control', panel.key, action)
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    closePanel(true)
end)

-- Report playback state of the stream behind the open panel (buffering / errors).
CreateThread(function()
    while true do
        Wait(1000)
        if panel and rawget(_G, 'GetAudioStreamState') then
            local id = panel.mode == 'walkman' and WALKMAN_ID or streamId(panel.key)
            local active = panel.mode == 'walkman' and walkman.on or (streams[panel.key] and streams[panel.key].id)
            if active then
                local ok, st = pcall(GetAudioStreamState, id)
                if ok and type(st) == 'table' then
                    SendNUIMessage({
                        type = 'status',
                        playing = st.playing == true,
                        error = st.error,
                        time = st.time,
                    })
                end
            else
                SendNUIMessage({ type = 'status', idle = true })
            end
        end
    end
end)

-- =============================================================================
-- Commands and key mapping
-- =============================================================================
local function useRadio()
    if panel then return end
    if not audioAvailable() then
        localNotify('Radio playback needs Day8Core 0.7.159 or newer.', 'error')
    end
    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) == 'function' then
        local hit = aimFn((Config and Config.AimDistance) or 4.0)
        if hit and hit.kind == 'block' and D8Radio.IsRadioBlock(hit.name or hit.block) then
            local bp = hit.blockPos or hit.pos
            if bp then
                TriggerServerEvent('d8-radio:requestOpen', bp.x, bp.y, bp.z)
                return
            end
        end
    end
    -- Not looking at a radio: try the radio of the vehicle we sit in.
    TriggerServerEvent('d8-radio:requestCarOpen')
end

RegisterCommand('radio', function()
    useRadio()
end, false)

RegisterCommand('carradio', function()
    if panel then return end
    TriggerServerEvent('d8-radio:requestCarOpen')
end, false)

RegisterCommand('+d8_radio', function()
    useRadio()
end, false)

RegisterKeyMapping('+d8_radio', 'Open radio tuner (aimed radio or car radio)', 'keyboard', (Config and Config.DefaultKey) or 'U')

if walkmanCfg().Enabled ~= false then
    RegisterCommand(walkmanCfg().Command or 'walkman', function()
        if panel then
            closePanel(true)
            return
        end
        if not audioAvailable() then
            localNotify('The walkman needs Day8Core 0.7.159 or newer.', 'error')
        end
        walkman.volume = walkman.volume or D8Radio.Clamp((Config and Config.DefaultVolume) or 0.6, 0, 1)
        openPanel({
            key = 'walkman',
            mode = 'walkman',
            title = 'Walkman',
            state = walkmanPanelState(),
            stations = D8Radio.StationMenu(),
            maxVolume = D8Radio.Clamp((Config and Config.MaxVolume) or 1.0, 0.05, 1.0),
        })
    end, false)
end

-- Shows the name of the aimed block so owners can extend RadioBlockKeywords.
RegisterCommand('radioblock', function()
    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) ~= 'function' then return end
    local hit = aimFn(8.0)
    if hit and hit.kind == 'block' then
        local name = hit.name or hit.block or '?'
        local isRadio = D8Radio.IsRadioBlock(name)
        localNotify(('%s (%s)'):format(name, isRadio and 'radio' or 'not a radio'), 'info')
        print('[d8-radio] Aimed block: ' .. tostring(name))
    else
        localNotify('Look at a block.', 'info')
    end
end, false)

-- Ask the server for the radios around us (also after a resource restart).
CreateThread(function()
    Wait(1500)
    audioAvailable()
    TriggerServerEvent('d8-radio:hello')
    -- The walkman was playing when the player left: play it again (when audio works here and the walkman is enabled).
    if walkman.on then
        walkman.on = false
        if walkmanCfg().Enabled ~= false and audioAvailable() then
            walkman.volume = walkman.volume or D8Radio.Clamp((Config and Config.DefaultVolume) or 0.6, 0, 1)
            startWalkman()
        end
    end
end)
