-- d8-tv client controller: turns server TV state into local world screens
-- (plus optional channel audio) and drives the remote panel.

local screens = {}        -- key -> { state, receivedAt, page, face, width, height, id, audioId, audioUrl, gen }
local remote = nil        -- { key } while the remote is open
local info = nil          -- last server info snapshot
local hidden = false      -- local /tvscreens toggle
local screenWarned, audioWarned = false, false

local function localNotify(text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(text, { type = kind or 'info', seconds = 3 })
    end
end

-- Feature checks for the Day8Core 0.7.159 natives.
local function screensAvailable()
    if rawget(_G, 'CreateWorldScreen') then return true end
    if not screenWarned then
        screenWarned = true
        print('[d8-tv] TV screens need Day8Core 0.7.159 or newer (CreateWorldScreen is missing). Screens are disabled on this client.')
    end
    return false
end

local function audioAvailable()
    if rawget(_G, 'CreateAudioStream') then return true end
    if not audioWarned then
        audioWarned = true
        print('[d8-tv] Channel audio needs Day8Core 0.7.159 or newer (CreateAudioStream is missing). TV sound is disabled on this client.')
    end
    return false
end

local function safeId(prefix, key)
    return prefix .. tostring(key):gsub('[^%w_%-]', '_')
end

local function blockCenter(b)
    return { x = b.x + 0.5, y = b.y + 0.5, z = b.z + 0.5 }
end

-- =============================================================================
-- Channel audio
-- =============================================================================
local function stopAudio(s)
    if s and s.audioId and rawget(_G, 'DestroyAudioStream') then
        pcall(DestroyAudioStream, s.audioId)
    end
    if s then
        s.audioId = nil
        s.audioUrl = nil
    end
end

local function syncAudio(key, s, channel)
    local audio = channel and channel.audio
    if type(audio) ~= 'table' or type(audio.url) ~= 'string' then
        stopAudio(s)
        return
    end
    if not audioAvailable() then return end

    local volume = D8Tv.Clamp((tonumber(audio.volume) or 1) * (tonumber(s.state.volume) or 0.6), 0, 1)
    if s.audioId and s.audioUrl == audio.url then
        pcall(SetAudioStreamVolume, s.audioId, volume)
        return
    end

    stopAudio(s)
    local id = safeId('d8tvaudio_', key)
    local opts = {
        url = audio.url,
        pos = blockCenter(s.state.block),
        volume = volume,
        range = tonumber(audio.range) or 12,
        loop = audio.loop == true,
    }
    if audio.live == false then
        opts.startAt = math.max(0, tonumber(s.state.elapsed) or 0)
    end
    local ok, created, reason = pcall(CreateAudioStream, id, opts)
    if ok and created ~= false then
        s.audioId = id
        s.audioUrl = audio.url
        if hidden then pcall(SetAudioStreamPaused, id, true) end
    else
        print(('[d8-tv] Could not start channel audio: %s'):format(tostring(ok and reason or created)))
    end
end

-- =============================================================================
-- World screens
-- =============================================================================
local function destroyScreen(key)
    local s = screens[key]
    if not s then return end
    if s.id and rawget(_G, 'DestroyWorldScreen') then
        pcall(DestroyWorldScreen, s.id)
    end
    stopAudio(s)
    screens[key] = nil
end

-- Payload for the channel page; the page derives clock, ticker and slide from it.
local function pageMessage(s)
    local channel = D8Tv.FindChannel(s.state.channel)
    if not channel then return nil end
    local elapsed = (tonumber(s.state.elapsed) or 0) + (GetGameTimer() - s.receivedAt) / 1000
    return {
        type = 'd8tv:state',
        channel = {
            id = channel.id,
            name = channel.name or channel.id,
            type = channel.type or 'custom',
            data = channel.data or {},
        },
        elapsed = elapsed,
        slideOffset = tonumber(s.state.slideOffset) or 0,
        info = info,
    }
end

local function sendToScreen(key)
    local s = screens[key]
    if not s or not s.id then return end
    local msg = pageMessage(s)
    if msg then pcall(SendWorldScreenMessage, s.id, msg) end
end

-- The page may still be loading right after creation, so the state is sent a
-- few times; the page treats every copy the same way.
local function sendWithRetries(key)
    local s = screens[key]
    if not s then return end
    s.gen = (s.gen or 0) + 1
    local gen = s.gen
    sendToScreen(key)
    for _, delay in ipairs({ 600, 1800, 4500 }) do
        SetTimeout(delay, function()
            local cur = screens[key]
            if cur and cur.gen == gen then sendToScreen(key) end
        end)
    end
end

-- The screen goes on the TV's glass. The game draws TV models bigger or smaller than their block, so the screen is
-- sized from the model itself: the glass is most of the model's width (Config.Screen.GlassWidth) at 16:9, with a thin
-- top bezel (Config.Screen.GlassTop, a fraction of the width), on the side the screen faces, just in front of it.
-- The model can arrive a moment after the state, so this tries again for a while. Without the natives (an older
-- Day8Core) the plain block mount stays.
local FACE = { north = { 0, 1, 0 }, east = { 1, 0, 90 }, south = { 0, -1, 180 }, west = { -1, 0, 270 } }
local function mountOnModel(key, s)
    local bounds, move = rawget(_G, 'GetBlockModelBounds'), rawget(_G, 'SetWorldScreenTransform')
    if not (bounds and move) then return end
    s.mountGen = (s.mountGen or 0) + 1
    local gen = s.mountGen
    local sc = (Config and Config.Screen) or {}
    CreateThread(function()
        for _ = 1, 40 do
            if screens[key] ~= s or s.mountGen ~= gen or not s.id then return end
            local st = s.state or {}
            local blk = st.block or {}
            local bx, by, bz = blk.x or blk[1] or 0, blk.y or blk[2] or 0, blk.z or blk[3] or 0
            local ok, b = pcall(bounds, bx, by, bz, 0)
            if ok and b then
                local f = FACE[st.face or 'north'] or FACE.north
                local depth = f[1] ~= 0 and b.size.x / 2 or b.size.z / 2
                local modelW = f[1] ~= 0 and b.size.z or b.size.x
                local gw = modelW * (tonumber(sc.GlassWidth) or 0.955)
                local gh = gw * 9 / 16
                local top = b.max.y - modelW * (tonumber(sc.GlassTop) or 0.036)
                -- a different size than the screen has: make it again at the glass size (the page reloads once)
                if math.abs(gw - (tonumber(s.fitWidth) or tonumber(s.width) or 0)) > 0.02 and s.page then
                    pcall(DestroyWorldScreen, s.id)
                    local made = pcall(CreateWorldScreen, s.id, {
                        page = s.page, block = st.block, face = st.face or 'north', width = gw, height = gh,
                        resolution = sc.Resolution or { w = 1280, h = 720 }, maxDistance = tonumber(sc.MaxDistance) or 32,
                    })
                    if made then
                        s.fitWidth = gw
                        if hidden then pcall(SetWorldScreenVisible, s.id, false) end
                        sendWithRetries(key)
                    end
                end
                local out = depth + (tonumber(sc.Offset) or 0.004)
                pcall(move, s.id, { x = b.center.x + f[1] * out, y = top - gh / 2, z = b.center.z + f[2] * out }, { 0, f[3], 0 })
                return
            end
            Wait(500)
        end
    end)
end

local function applyState(key, state)
    if type(state) ~= 'table' then
        destroyScreen(key)
        return
    end
    local channel = D8Tv.FindChannel(state.channel)
    if not channel or type(state.block) ~= 'table' then
        destroyScreen(key)
        return
    end

    local s = screens[key]
    local needsNew = not s or s.page ~= channel.page or s.face ~= state.face
        or s.width ~= state.width or s.height ~= state.height

    if not s then
        s = {}
        screens[key] = s
    end
    s.state = state
    s.receivedAt = GetGameTimer()

    if screensAvailable() then
        if needsNew then
            if s.id then pcall(DestroyWorldScreen, s.id) end
            s.id = nil
            local id = safeId('d8tv_', key)
            local screenCfg = (Config and Config.Screen) or {}
            local ok, created, reason = pcall(CreateWorldScreen, id, {
                page = channel.page,
                block = state.block,
                face = state.face or 'north',
                width = tonumber(state.width) or 1.4,
                height = tonumber(state.height) or 0.8,
                resolution = screenCfg.Resolution or { w = 1280, h = 720 },
                maxDistance = tonumber(screenCfg.MaxDistance) or 32,
            })
            if ok and created ~= false then
                s.id = id
                s.page = channel.page
                s.face = state.face
                s.width = state.width
                s.height = state.height
                if hidden then pcall(SetWorldScreenVisible, id, false) end
                mountOnModel(key, s)
            else
                s.page = nil
                print(('[d8-tv] Could not create screen: %s'):format(tostring(ok and reason or created)))
            end
        end
        sendWithRetries(key)
    end

    syncAudio(key, s, channel)
end

RegisterNetEvent('d8-tv:state', function(key, state)
    if type(key) ~= 'string' then return end
    applyState(key, state)
end)

RegisterNetEvent('d8-tv:info', function(data)
    if type(data) ~= 'table' then return end
    info = data
    for key, s in pairs(screens) do
        if s.id then
            pcall(SendWorldScreenMessage, s.id, { type = 'd8tv:info', info = info })
        end
    end
end)

-- =============================================================================
-- Remote panel
-- =============================================================================
local function closeRemote(notifyServer)
    if not remote then return end
    remote = nil
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
    if notifyServer then TriggerServerEvent('d8-tv:closed') end
end

-- A restart while the remote is open must not leave the cursor stuck on screen.
AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() and remote then
        remote = nil
        SetNuiFocus(false, false)
    end
end)

RegisterNetEvent('d8-tv:openRemote', function(data)
    if type(data) ~= 'table' or type(data.key) ~= 'string' then return end
    remote = { key = data.key }
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'open',
        key = data.key,
        title = data.title,
        state = data.state,
        channels = data.channels,
        maxVolume = data.maxVolume or 1.0,
        screensSupported = screensAvailable(),
        audioSupported = audioAvailable(),
    })
end)

RegisterNetEvent('d8-tv:remoteState', function(key, state)
    if remote and remote.key == key then
        SendNUIMessage({ type = 'state', key = key, state = state })
    end
end)

RegisterNetEvent('d8-tv:closeRemote', function()
    closeRemote(false)
end)

RegisterNUICallback('control', function(data, cb)
    cb({ ok = true })
    if not remote or type(data) ~= 'table' then return end
    local action = {}
    if data.power ~= nil then action.power = data.power == true end
    if type(data.channel) == 'string' then action.channel = data.channel end
    if data.volume ~= nil then action.volume = D8Tv.Clamp(data.volume, 0, 1) end
    if data.slide == 1 or data.slide == -1 then action.slide = data.slide end
    if data.rotate == true then action.rotate = true end
    TriggerServerEvent('d8-tv:control', remote.key, action)
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    closeRemote(true)
end)

-- =============================================================================
-- Commands and key mapping
-- =============================================================================
local function useTv()
    if remote then return end
    if not screensAvailable() then
        localNotify('TV screens need Day8Core 0.7.159 or newer.', 'error')
    end
    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) ~= 'function' then return end
    local hit = aimFn((Config and Config.AimDistance) or 5.0)
    if hit and hit.kind == 'block' and D8Tv.IsTvBlock(hit.name or hit.block) then
        local bp = hit.blockPos or hit.pos
        if bp then
            TriggerServerEvent('d8-tv:requestOpen', bp.x, bp.y, bp.z)
            return
        end
    end
    localNotify('Look at a TV to use the remote.', 'info')
end

RegisterCommand('tv', function()
    useTv()
end, false)

RegisterCommand('+d8_tv', function()
    useTv()
end, false)

RegisterKeyMapping('+d8_tv', 'Open TV remote (aimed TV)', 'keyboard', (Config and Config.DefaultKey) or 'J')

-- Hide or show every TV screen (and its sound) for yourself only.
RegisterCommand('tvscreens', function()
    hidden = not hidden
    for _, s in pairs(screens) do
        if s.id and rawget(_G, 'SetWorldScreenVisible') then
            pcall(SetWorldScreenVisible, s.id, not hidden)
        end
        if s.audioId and rawget(_G, 'SetAudioStreamPaused') then
            pcall(SetAudioStreamPaused, s.audioId, hidden)
        end
    end
    localNotify(hidden and 'TV screens hidden.' or 'TV screens shown.', 'info')
end, false)

-- Shows the name of the aimed block so owners can extend TvBlockKeywords,
-- and lists the screens this client has open.
RegisterCommand('tvblock', function()
    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) == 'function' then
        local hit = aimFn(8.0)
        if hit and hit.kind == 'block' then
            local name = hit.name or hit.block or '?'
            localNotify(('%s (%s)'):format(name, D8Tv.IsTvBlock(name) and 'TV' or 'not a TV'), 'info')
            print('[d8-tv] Aimed block: ' .. tostring(name))
        end
    end
    local list = rawget(_G, 'GetWorldScreens')
    if type(list) == 'function' then
        local ok, all = pcall(list)
        if ok and type(all) == 'table' then
            print(('[d8-tv] World screens open on this client: %d'):format(#all))
        end
    end
end, false)

-- Ask the server for the TVs around us (also after a resource restart).
CreateThread(function()
    Wait(1500)
    screensAvailable()
    TriggerServerEvent('d8-tv:hello')
end)
