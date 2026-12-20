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

-- Where the screen goes.
-- A TV of the model table (shared/models.lua: every vanilla TV) gets its screen exactly on its glass: the size of
-- the glass, a page with the glass's aspect, turned the way the block is turned (D8Tv.FitGlass), and lifted or
-- lowered with the model when the game sets the TV on soil (D8Tv.ModelShift). That needs GetBlockBounds and
-- SetWorldScreenTransform (Day8Core 0.7.167).
-- Another TV keeps the older guess from its model: the glass is most of the model's width (Config.Screen.GlassWidth)
-- at 16:9 under a thin top bezel (Config.Screen.GlassTop), on the face the server chose, just in front of the model.
-- The block and its model can reach this game a while after the state, so both try again for a while. Without the
-- natives (an older Day8Core) the plain block mount stays.
local FACE = { north = { 0, 1, 0 }, east = { 1, 0, 90 }, south = { 0, -1, 180 }, west = { -1, 0, 270 } }
local shiftWarned = {}

local function screenCfg()
    return (Config and Config.Screen) or {}
end

local function blockPos(state)
    local blk = type(state) == 'table' and state.block or nil
    if type(blk) ~= 'table' then return nil end
    local x, y, z = tonumber(blk.x or blk[1]), tonumber(blk.y or blk[2]), tonumber(blk.z or blk[3])
    if not (x and y and z) then return nil end
    return math.floor(x), math.floor(y), math.floor(z)
end

-- The TV block as this game has it: { name, parent, rotation, ... } (nil while its chunk is not here).
local function liveBlock(state)
    local f = rawget(_G, 'GetBlockBounds')
    local x, y, z = blockPos(state)
    if not f or not x then return nil end
    local ok, b = pcall(f, x, y, z)
    if ok and type(b) == 'table' and type(b.name) == 'string' and b.name ~= '' and type(b.parent) == 'table' then
        return b
    end
    return nil
end

-- How the screen is made: on the measured glass of a known model, or at the configured size on another TV.
local function screenPlan(state)
    local live = liveBlock(state)
    local name = (live and live.name) or state.blockName
    if rawget(_G, 'GetBlockBounds') and rawget(_G, 'SetWorldScreenTransform') then
        local gw, gh = D8Tv.GlassSize(name)
        if gw then
            return { fitted = true, name = name, live = live, w = gw, h = gh, res = D8Tv.Resolution(gw, gh) }
        end
    end
    return {
        fitted = false, name = name, live = live,
        w = tonumber(state.width) or 1.4, h = tonumber(state.height) or 0.8,
        res = screenCfg().Resolution or { w = 1280, h = 720 },
    }
end

local mountScreen

-- (Re)makes the screen for a plan. size = { w, h } makes it at another size than the plan's (the guess on an
-- unknown TV). The page loads again.
local function makeScreen(key, s, plan, size)
    local st = s.state or {}
    local channel = D8Tv.FindChannel(st.channel)
    if not channel then return false end
    if s.id then pcall(DestroyWorldScreen, s.id) end
    s.id = nil
    local sc = screenCfg()
    local id = safeId('d8tv_', key)
    local w, h = (size and size.w) or plan.w, (size and size.h) or plan.h
    local opts = {
        page = channel.page,
        width = w,
        height = h,
        resolution = plan.res,
        maxDistance = tonumber(sc.MaxDistance) or 32,
    }
    local fit = plan.fitted and plan.live and D8Tv.FitGlass(plan.name, plan.live.parent, plan.live.rotation, sc.Offset)
    if fit then
        opts.pos, opts.rot = fit.pos, fit.rot
    else
        opts.block, opts.face = st.block, st.face or 'north'
    end
    local ok, created, reason = pcall(CreateWorldScreen, id, opts)
    if not ok or created == false then
        s.page = nil
        print(('[d8-tv] Could not create screen: %s'):format(tostring(ok and reason or created)))
        return false
    end
    s.id, s.page, s.face = id, channel.page, st.face
    s.fitted, s.planW, s.planH, s.w, s.h = plan.fitted, plan.w, plan.h, w, h
    if hidden then pcall(SetWorldScreenVisible, id, false) end
    mountScreen(key, s)
    return true
end

-- Model bounds as the game draws the model (the whole model when top is 0).
local function modelBounds(state, top)
    local f = rawget(_G, 'GetBlockModelBounds')
    local x, y, z = blockPos(state)
    if not f or not x then return nil end
    local ok, b = pcall(f, x, y, z, top or 0)
    if ok and type(b) == 'table' and type(b.min) == 'table' and type(b.max) == 'table' then return b end
    return nil
end

-- A known TV: the screen on the glass. Done (true) once the model is there to check the ground offset against.
local function mountFitted(s, plan)
    local live = plan.live
    if not live then return false end
    local fit = D8Tv.FitGlass(plan.name, live.parent, live.rotation, screenCfg().Offset)
    if not fit then return false end
    local mb = modelBounds(s.state, 0)
    if mb then
        local dy, why = D8Tv.ModelShift(plan.name, live.parent, live.rotation, mb)
        if dy then
            fit.pos.y = fit.pos.y + dy
        elseif not shiftWarned[plan.name] then
            shiftWarned[plan.name] = true
            print(('[d8-tv] The model of %s is not the one d8-tv measured (%s); its screen stays where the table puts it.')
                :format(tostring(plan.name), tostring(why)))
        end
    end
    pcall(SetWorldScreenTransform, s.id, fit.pos, fit.rot)
    return mb ~= nil
end

-- Another TV: the guess from its model. Done (true) once placed.
local function mountGuessed(key, s, plan)
    local sc = screenCfg()
    -- only the upper part of the model, so a stand or feet do not count
    local b = modelBounds(s.state, tonumber(sc.Height) or 0.8)
    if not b then return false end
    local st = s.state or {}
    local f = FACE[st.face or 'north'] or FACE.north
    local depth = f[1] ~= 0 and b.size.x / 2 or b.size.z / 2
    local modelW = f[1] ~= 0 and b.size.z or b.size.x
    local gw = modelW * (tonumber(sc.GlassWidth) or 0.955)
    local gh = gw * 9 / 16
    local top = b.max.y - modelW * (tonumber(sc.GlassTop) or 0.036)
    if math.abs(gw - (s.w or 0)) > 0.02 then
        -- another size than the screen has: make it again at the guessed glass size; its own mount places it
        if makeScreen(key, s, plan, { w = gw, h = gh }) then sendWithRetries(key) end
        return true
    end
    local out = depth + (tonumber(sc.Offset) or 0.003)
    pcall(SetWorldScreenTransform, s.id, { x = b.center.x + f[1] * out, y = top - gh / 2, z = b.center.z + f[2] * out },
        { x = 0, y = f[3], z = 0 })
    return true
end

mountScreen = function(key, s)
    if not rawget(_G, 'SetWorldScreenTransform') then return end
    s.mountGen = (s.mountGen or 0) + 1
    local gen = s.mountGen
    CreateThread(function()
        for _ = 1, 60 do
            if screens[key] ~= s or s.mountGen ~= gen or not s.id then return end
            local plan = screenPlan(s.state)
            if plan.fitted ~= s.fitted or (plan.fitted and (math.abs(plan.w - (s.w or 0)) > 0.005
                or math.abs(plan.h - (s.h or 0)) > 0.005)) then
                -- the block is known now (or another model): make the screen again at its glass (the page reloads once)
                if makeScreen(key, s, plan) then sendWithRetries(key) end
                return
            end
            if plan.fitted then
                if mountFitted(s, plan) then return end
            elseif mountGuessed(key, s, plan) then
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
    if not s then
        s = {}
        screens[key] = s
    end
    s.state = state
    s.receivedAt = GetGameTimer()

    if screensAvailable() then
        local plan = screenPlan(state)
        local needsNew = not s.id or s.page ~= channel.page or s.fitted ~= plan.fitted
            or math.abs((s.planW or 0) - plan.w) > 0.005 or math.abs((s.planH or 0) - plan.h) > 0.005
            or (not plan.fitted and s.face ~= state.face)
        if needsNew then
            makeScreen(key, s, plan)
        else
            -- the same screen: only check where it sits (the block may have loaded or changed meanwhile)
            mountScreen(key, s)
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
        -- the screen sits on the TV's measured glass: the remote hides TURN SCREEN
        fitted = data.fitted == true,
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
            local fitted = D8Tv.IsFitted(name)
            localNotify(('%s (%s%s)'):format(name, D8Tv.IsTvBlock(name) and 'TV' or 'not a TV',
                fitted and ', glass measured' or ''), 'info')
            print('[d8-tv] Aimed block: ' .. tostring(name))
            -- where the screen of a measured TV goes, for checking a model in the game
            local bp = hit.blockPos or hit.pos
            local live = bp and liveBlock({ block = bp })
            if fitted and live then
                local fit = D8Tv.FitGlass(live.name, live.parent, live.rotation, screenCfg().Offset)
                local mb = modelBounds({ block = bp }, 0)
                local dy, why = nil, 'no model yet'
                if mb then dy, why = D8Tv.ModelShift(live.name, live.parent, live.rotation, mb) end
                if fit then
                    print(('[d8-tv]   parent %d %d %d, rotation %d: glass %.3f x %.3f m at %.3f %.3f %.3f, turned %.1f %.1f %.1f; ground offset %s')
                        :format(math.floor(live.parent.x), math.floor(live.parent.y), math.floor(live.parent.z),
                            math.floor(tonumber(live.rotation) or 0), fit.width, fit.height,
                            fit.pos.x, fit.pos.y, fit.pos.z, fit.rot.x, fit.rot.y, fit.rot.z,
                            dy and ('%.3f m'):format(dy) or tostring(why)))
                end
            end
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
