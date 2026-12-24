-- d8-radio client: plays the server's shows from the speaker blocks near this player. Every game works out the same
-- track and second from the shared start time, so all players hear the same thing at the same moment, louder close
-- by. Only the nearest few speakers play (Config.Speakers.MaxPlaying). /speakers turns them off for this player only,
-- and that stays so (kept on their own PC where Day8Core can keep it).

local shows = {}         -- received show states, with receivedAt
local known = {}         -- "x y z" -> { x, y, z, name } from the server
local found = {}         -- "x y z" -> speaker this game found itself (GetBlocksNamed)
local playing = {}       -- "x y z" -> { id, url, entry, show, target, vol }
local muted = false
local silent = {}         -- station address -> time until it is tried again (it did not answer)
local nextStream = 0
local lastStation = nil  -- the station last named to this player

local function spk()
    return (Config and Config.Speakers) or {}
end

-- what this player turned off stays off: kept per server where client storage exists
do
    local get = rawget(_G, 'GetResourceKvp')
    if type(get) == 'function' then
        local ok, v = pcall(get, 'speakersOff', 'server')
        if ok and v == true then muted = true end
    end
end

local function keepMuted()
    local set = rawget(_G, 'SetResourceKvp')
    if type(set) == 'function' then pcall(set, 'speakersOff', muted, 'server') end
end

local function notify(text)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then fn(text, { type = 'info', seconds = 3 }) end
end

local function myPos()
    local fn = rawget(_G, 'GetEntityCoords')
    local ped = rawget(_G, 'PlayerPedId')
    if type(fn) ~= 'function' or type(ped) ~= 'function' then return nil end
    local ok, p = pcall(fn, ped())
    if ok and type(p) == 'table' then return { x = p.x or p[1], y = p.y or p[2], z = p.z or p[3] } end
    return nil
end

local function dist(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- the middle of the speaker's model where the game can say, else the middle of its block
local function soundPos(p)
    local fn = rawget(_G, 'GetBlockModelBounds')
    if type(fn) == 'function' then
        local ok, b = pcall(fn, p.x, p.y, p.z, 0)
        if ok and type(b) == 'table' and type(b.center) == 'table' then return b.center end
    end
    return { x = p.x + 0.5, y = p.y + 0.5, z = p.z + 0.5 }
end

local function elapsedOf(s)
    return (tonumber(s.elapsed) or 0) + (GetGameTimer() - (s.receivedAt or GetGameTimer())) / 1000
end

-- the show a speaker plays: the newest that is live and reaches it, and has a sound for now
local function showFor(p)
    local best
    for _, s in ipairs(shows) do
        if s.live ~= false and (not s.near or dist({ x = p.x + 0.5, y = p.y + 0.5, z = p.z + 0.5 }, s.near) <= (s.near.radius or 50)) then
            best = s
        end
    end
    return best
end

local function fadeTo(e, vol, seconds)
    e.target, e.fadeFrom, e.fadeStart, e.fadeFor = vol, e.vol or 0, GetGameTimer(), math.max(0.05, seconds or 2) * 1000
end

local function stopOne(key, quick)
    local e = playing[key]
    if not e or (e.stopping and not quick) then return end
    if quick or not rawget(_G, 'SetAudioStreamVolume') then
        if rawget(_G, 'DestroyAudioStream') then pcall(DestroyAudioStream, e.id) end
        playing[key] = nil
        return
    end
    e.stopping = true
    fadeTo(e, 0, tonumber(spk().FadeSeconds) or 2)
end

local function startOne(key, p, s, entry, offset)
    if not rawget(_G, 'CreateAudioStream') then return end
    nextStream = nextStream + 1
    local id = 'd8spk_' .. nextStream
    local opts = {
        url = entry.url,
        pos = soundPos(p),
        volume = 0,
        range = D8Radio.SpeakerRange(p.name),
        loop = false,
    }
    if entry.kind == 'file' then opts.startAt = math.max(0, offset) end
    local ok, made = pcall(CreateAudioStream, id, opts)
    if not ok or made == false then return end
    -- the station gets the credit: one short line when it begins here
    if entry.kind == 'stream' and entry.title and lastStation ~= entry.url then
        lastStation = entry.url
        notify('On the speakers: ' .. entry.title)
    end
    local e = { id = id, url = entry.url, show = s.id, vol = 0, started = GetGameTimer() }
    playing[key] = e
    -- a quiet fade in; a file that starts at its beginning fades in itself
    fadeTo(e, (s.volume or 0.6), offset > 1 and (tonumber(spk().FadeSeconds) or 2) or 0.3)
end

local function update()
    if muted or spk().Enabled == false then
        for key in pairs(playing) do stopOne(key, false) end
        return
    end
    local me = myPos()
    if not me then return end
    -- the nearest speakers that a show reaches
    local near = {}
    local seen = {}
    for _, set in ipairs({ known, found }) do
        for key, p in pairs(set) do
            if not seen[key] then
                seen[key] = true
                local d = dist(me, { x = p.x + 0.5, y = p.y + 0.5, z = p.z + 0.5 })
                if d <= D8Radio.SpeakerRange(p.name) + 8 then near[#near + 1] = { key = key, p = p, d = d } end
            end
        end
    end
    table.sort(near, function(a, b) return a.d < b.d end)
    local want = {}
    for i = 1, math.min(#near, tonumber(spk().MaxPlaying) or 4) do
        local n = near[i]
        local s = showFor(n.p)
        if s then
            local entry, offset, left
            -- a radio show: the first station that answers, else our own carols
            for _, st in ipairs(s.stations or {}) do
                if (silent[st.url] or 0) < GetGameTimer() then entry, offset, left = st, 0, math.huge break end
            end
            if not entry then entry, offset, left = D8Radio.SpeakerAt(s.list or {}, elapsedOf(s), s.shuffle, s.seed) end
            if entry then
                want[n.key] = true
                local e = playing[n.key]
                if not e or e.stopping or e.url ~= entry.url or e.show ~= s.id then
                    if e then stopOne(n.key, true) end
                    if left > 1.5 then startOne(n.key, n.p, s, entry, offset) end
                elseif e.target ~= s.volume and not e.fadeStart then
                    fadeTo(e, s.volume or 0.6, 1)
                end
                -- the end of a track: fade out over its last seconds
                if playing[n.key] and left < (tonumber(spk().FadeSeconds) or 2) and not playing[n.key].ending then
                    playing[n.key].ending = true
                    fadeTo(playing[n.key], 0, left)
                end
            end
        end
    end
    for key, e in pairs(playing) do
        if not want[key] and not e.stopping then stopOne(key, false) end
    end
    -- a station that does not answer (an error, or still loading after 20 s) is left for 10 minutes
    local state = rawget(_G, 'GetAudioStreamState')
    if type(state) == 'function' then
        for key, e in pairs(playing) do
            if e.url:find('^https?://') and not e.stopping then
                local ok, st = pcall(state, e.id)
                local bad = ok and type(st) == 'table' and (st.state == 'error' or (st.state == 'loading' and GetGameTimer() - e.started > 20000))
                if bad then
                    silent[e.url] = GetGameTimer() + 600000
                    print(('[d8-radio] %s does not answer (%s); the next one plays'):format(e.url, tostring(st.error or st.state)))
                    stopOne(key, true)
                end
            end
        end
    end
end

-- fades, ten steps a second
CreateThread(function()
    while true do
        Wait(100)
        local now = GetGameTimer()
        for key, e in pairs(playing) do
            if e.fadeStart then
                local t = math.min(1, (now - e.fadeStart) / e.fadeFor)
                e.vol = e.fadeFrom + (e.target - e.fadeFrom) * t
                pcall(SetAudioStreamVolume, e.id, D8Radio.Clamp(e.vol, 0, 1))
                if t >= 1 then
                    e.fadeStart = nil
                    if e.stopping or (e.ending and e.target == 0) then
                        pcall(DestroyAudioStream, e.id)
                        playing[key] = nil
                    end
                end
            end
        end
    end
end)

CreateThread(function()
    Wait(2500)
    TriggerServerEvent('d8-radio:speakersHello')
    while true do
        update()
        Wait(1000)
    end
end)

-- this game finds the speakers near it itself, where Day8Core can list blocks by name (else the server's list only)
CreateThread(function()
    while true do
        Wait(10000)
        local fn = rawget(_G, 'GetBlocksNamed')
        if type(fn) == 'function' and spk().Enabled ~= false then
            local ok, list = pcall(fn, spk().Blocks or { 'speaker', 'loudspeaker' }, tonumber(spk().FindRadius) or 64)
            if ok and type(list) == 'table' then
                local now = {}
                for _, b in ipairs(list) do
                    local x, y, z = tonumber(b.x or b[1]), tonumber(b.y or b[2]), tonumber(b.z or b[3])
                    if x and y and z then
                        local key = math.floor(x) .. ' ' .. math.floor(y) .. ' ' .. math.floor(z)
                        now[key] = { x = math.floor(x), y = math.floor(y), z = math.floor(z), name = b.name or 'speaker' }
                    end
                end
                found = now
            end
        end
    end
end)

-- looking at a speaker tells the server where it is (once per speaker)
local told = {}
CreateThread(function()
    while true do
        Wait(1500)
        local aim = rawget(_G, 'GetAimTarget')
        if type(aim) == 'function' and spk().Enabled ~= false then
            local ok, hit = pcall(aim, 8.0)
            if ok and hit and hit.kind == 'block' and D8Radio.IsSpeakerBlock(hit.name or hit.block) then
                local bp = hit.blockPos or hit.pos
                if bp then
                    local key = math.floor(bp.x) .. ' ' .. math.floor(bp.y) .. ' ' .. math.floor(bp.z)
                    if not known[key] and not told[key] then
                        told[key] = true
                        TriggerServerEvent('d8-radio:sawSpeaker', math.floor(bp.x), math.floor(bp.y), math.floor(bp.z))
                    end
                end
            end
        end
    end
end)

RegisterNetEvent('d8-radio:shows', function(list)
    if type(list) ~= 'table' then return end
    local now = GetGameTimer()
    for _, s in ipairs(list) do s.receivedAt = now end
    shows = list
    update()
end)

RegisterNetEvent('d8-radio:speakers', function(list)
    if type(list) ~= 'table' then return end
    local now = {}
    for _, p in ipairs(list) do
        if type(p) == 'table' and p.x then now[p.x .. ' ' .. p.y .. ' ' .. p.z] = p end
    end
    known = now
end)

-- a jingle in this player's own game
local jingleN = 0
RegisterNetEvent('d8-radio:jingle', function(file, volume)
    if muted or type(file) ~= 'string' or not rawget(_G, 'CreateAudioStream') then return end
    jingleN = jingleN % 4 + 1
    local ped = rawget(_G, 'PlayerPedId')
    pcall(CreateAudioStream, 'd8jingle_' .. jingleN, {
        url = file,
        entity = type(ped) == 'function' and ped() or nil,
        volume = D8Radio.Clamp(volume or 0.8, 0, 1),
        range = 6,
    })
end)

RegisterCommand(spk().Command or 'speakers', function()
    muted = not muted
    keepMuted()
    update()
    notify(muted and 'Speakers off for you (type /speakers to hear them again).' or 'Speakers on.')
end, false)

AddEventHandler('onClientResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for key in pairs(playing) do stopOne(key, true) end
end)
