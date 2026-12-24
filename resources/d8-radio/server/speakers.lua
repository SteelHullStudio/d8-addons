-- d8-radio server: shows on the game's speaker blocks. The server says what plays since when; every game near a
-- speaker plays it itself from that moment, so everybody hears the same. Speakers are known when they are placed,
-- used or looked at (and kept), and on a Day8Core that can list blocks near a player, each game finds its own too.

local shows = {}       -- id -> { id, list, volume, shuffle, seed, startedAt, from, to, near, by }
local speakers = {}    -- "x y z" -> { x, y, z, name }
local nextShow = 0
local KVP_SPEAKERS = 'speakers'

local function spk()
    return (Config and Config.Speakers) or {}
end

local function enabled()
    return spk().Enabled ~= false
end

local function hourNow()
    local fn = rawget(_G, 'GetWorldTime')
    if type(fn) ~= 'function' then return nil end
    local ok, _, h, m = pcall(fn)
    if not ok or not h then return nil end
    return h + (tonumber(m) or 0) / 60
end

local function showState(s)
    return {
        id = s.id,
        n = s.n,
        list = s.list,
        stations = s.stations,
        volume = s.volume,
        shuffle = s.shuffle,
        seed = s.seed,
        near = s.near,
        elapsed = math.max(0, (GetGameTimer() - s.startedAt) / 1000),
        live = D8Radio.SpeakerHour(s.from, s.to, hourNow()),
    }
end

local function allShows()
    local out = {}
    for _, s in pairs(shows) do out[#out + 1] = showState(s) end
    table.sort(out, function(a, b) return a.n < b.n end)   -- oldest first: the last one is the newest
    return out
end

local function speakerList()
    local out = {}
    for _, p in pairs(speakers) do out[#out + 1] = p end
    return out
end

local function sendShows(target)
    TriggerClientEvent('d8-radio:shows', target or -1, allShows())
end

local function sendSpeakers(target)
    TriggerClientEvent('d8-radio:speakers', target or -1, speakerList())
end

local function saveSpeakers()
    pcall(SetResourceKvp, KVP_SPEAKERS, speakerList())
end

-- Remember a speaker block at a position (when it really is one there, or when the name is already known).
local function addSpeaker(x, y, z, name)
    x, y, z = math.floor(x), math.floor(y), math.floor(z)
    local key = x .. ' ' .. y .. ' ' .. z
    if speakers[key] then return false end
    local count = 0
    for _ in pairs(speakers) do count = count + 1 end
    if count >= (tonumber(spk().MaxKnown) or 500) then return false end
    if not name then
        local fn = rawget(_G, 'GetBlock')
        local ok, b = false, nil
        if type(fn) == 'function' then ok, b = pcall(fn, x, y, z) end
        if not ok or not b or not D8Radio.IsSpeakerBlock(b.name) then return false end
        name = b.name
    end
    speakers[key] = { x = x, y = y, z = z, name = name }
    saveSpeakers()
    sendSpeakers()
    return true
end

local function removeSpeaker(x, y, z)
    local key = math.floor(x) .. ' ' .. math.floor(y) .. ' ' .. math.floor(z)
    if not speakers[key] then return end
    speakers[key] = nil
    saveSpeakers()
    sendSpeakers()
end

-- =============================================================================
-- Exports
-- =============================================================================

-- PlayOnSpeakers({ list, volume, shuffle, from, to, near }): plays a list on the speakers and returns its id.
--   list    a name from Config.Speakers.Playlists, 'carols', or entries: a file of d8-radio ('silent-night' or
--           'audio/carol-silent-night.ogg') or an internet radio address; 'radio' = the stations of
--           Config.Speakers.Radio, the first one that answers, then our own carols (never silent). A video link is
--           left out with one line in the log: it cannot play as sound only.
--   volume  0..1 (default Config.Speakers.Volume)
--   shuffle true for a mixed order (the same for everybody)
--   from/to hours of the game's day it plays (from 18, to 2 = evening and night); leave out for always
--   near    { x, y, z, radius }: only the speakers in that sphere; leave out for all
--   resource GetCurrentResourceName() of the caller: its shows stop when it stops (a show from the config or an
--           admin has none and stays); id: a fixed id replaces that show instead of adding one
-- A newer show plays over an older one where both reach; stopping it lets the older one play on.
local function playOnSpeakers(opts)
    if type(opts) ~= 'table' then opts = { list = opts } end
    local notes = {}
    local stations
    local list
    if opts.list == 'radio' or type(opts.stations) == 'table' then
        -- stations: the first that answers plays; when none does, the carols (or opts.list)
        stations = opts.list == 'radio' and D8Radio.RadioStations() or D8Radio.SpeakerList(opts.stations, notes)
        list = D8Radio.SpeakerList(opts.list ~= 'radio' and opts.list or 'carols', notes)
    else
        list = D8Radio.SpeakerList(opts.list or 'carols', notes)
    end
    for _, n in ipairs(notes) do print('[d8-radio] PlayOnSpeakers: ' .. n) end
    if #list == 0 and not (stations and #stations > 0) then return nil, notes[1] or 'the list has nothing that can play' end
    local near
    if type(opts.near) == 'table' then
        local x, y, z = tonumber(opts.near.x or opts.near[1]), tonumber(opts.near.y or opts.near[2]), tonumber(opts.near.z or opts.near[3])
        if x and y and z then near = { x = x, y = y, z = z, radius = tonumber(opts.near.radius or opts.near[4]) or 50 } end
    end
    nextShow = nextShow + 1
    local id = type(opts.id) == 'string' and opts.id or ('show' .. nextShow)
    shows[id] = {
        id = id,
        list = list,
        stations = stations,
        volume = D8Radio.Clamp(opts.volume or spk().Volume or 0.6, 0, 1),
        shuffle = opts.shuffle == true,
        seed = math.random(1, 2147483646),
        startedAt = GetGameTimer(),
        from = tonumber(opts.from),
        to = tonumber(opts.to),
        near = near,
        n = nextShow,
        -- the resource that started it: its shows stop with it (pass resource = GetCurrentResourceName())
        by = (type(opts.resource) == 'string' and opts.resource)
            or (type(rawget(_G, 'GetInvokingResource')) == 'function' and GetInvokingResource()) or nil,
    }
    sendShows()
    return id
end

local function stopOnSpeakers(id)
    if id == nil then
        shows = {}
    elseif shows[id] then
        shows[id] = nil
    else
        return false
    end
    sendShows()
    return true
end

exports('PlayOnSpeakers', function(opts)
    if not enabled() then return nil, 'speakers are switched off in d8-radio' end
    return playOnSpeakers(opts)
end)
exports('StopOnSpeakers', stopOnSpeakers)
exports('GetSpeakerShows', allShows)
exports('GetKnownSpeakers', speakerList)
exports('AddSpeaker', function(x, y, z) return addSpeaker(x, y, z) end)

-- PlayJingle(name, { source = player (default everybody), volume }): one of our jingles ('welcome', 'present', ...),
-- or a file of d8-radio, played once in the players' own games.
exports('PlayJingle', function(name, opts)
    opts = type(opts) == 'table' and opts or {}
    local file
    for _, j in ipairs((D8Radio.Music or {}).jingles or {}) do
        if j.id == name or j.file == name then file = j.file end
    end
    if not file and type(name) == 'string' and name:find('%.ogg$') then file = name end
    if not file then return false, 'no jingle ' .. tostring(name) end
    TriggerClientEvent('d8-radio:jingle', tonumber(opts.source) or -1, file, D8Radio.Clamp(opts.volume or 0.8, 0, 1))
    return true
end)

exports('GetMusic', function()
    return D8Radio.Music or { carols = {}, jingles = {} }
end)

-- =============================================================================
-- Learning where the speakers are
-- =============================================================================
AddEventHandler('blockPlaced', function(_, block)
    if type(block) ~= 'table' then return end
    if D8Radio.IsSpeakerBlock(block.name) then
        addSpeaker(block.x, block.y, block.z, block.name)
    elseif D8Radio.IsSpeakerBlock(block.previous) then
        removeSpeaker(block.x, block.y, block.z)
    end
end)

AddEventHandler('blockDestroyed', function(_, block)
    if type(block) == 'table' and D8Radio.IsSpeakerBlock(block.name) then removeSpeaker(block.x, block.y, block.z) end
end)

AddEventHandler('blockActivated', function(_, block)
    if type(block) == 'table' and D8Radio.IsSpeakerBlock(block.name) then addSpeaker(block.x, block.y, block.z, block.name) end
end)

-- A player's game saw a speaker (looked at it, or found it near them): the server checks it is one.
RegisterNetEvent('d8-radio:sawSpeaker', {
    rate = 4,
    burst = 20,
    maxBytes = 128,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    if enabled() then addSpeaker(x, y, z) end
end)

RegisterNetEvent('d8-radio:speakersHello', {
    rate = 1,
    burst = 3,
    maxBytes = 32,
    args = {},
}, function()
    local src = source
    sendSpeakers(src)
    sendShows(src)
end)

-- =============================================================================
-- Config shows, hours, checks, lifecycle
-- =============================================================================
AddEventHandler('onResourceStart', function(name)
    if name ~= GetCurrentResourceName() then return end
    local ok, list = pcall(GetResourceKvp, KVP_SPEAKERS)
    if ok and type(list) == 'table' then
        for _, p in ipairs(list) do
            if type(p) == 'table' and tonumber(p.x) and tonumber(p.y) and tonumber(p.z) then
                speakers[math.floor(p.x) .. ' ' .. math.floor(p.y) .. ' ' .. math.floor(p.z)] =
                    { x = math.floor(p.x), y = math.floor(p.y), z = math.floor(p.z), name = p.name or 'speaker' }
            end
        end
    end
    if enabled() then
        for _, s in ipairs(spk().Autoplay or {}) do
            if type(s) == 'table' then playOnSpeakers(s) end
        end
    end
end)

-- a resource that stops takes its shows with it (sent once)
AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then return end
    local gone = false
    for id, s in pairs(shows) do
        if s.by == name then shows[id] = nil; gone = true end
    end
    if gone then sendShows() end
end)

CreateThread(function()
    local lastLive = {}
    local lastCheck = 0
    while true do
        Wait(5000)
        -- a show that starts or stops with the hour of the day
        local changed = false
        local h = hourNow()
        for id, s in pairs(shows) do
            local live = D8Radio.SpeakerHour(s.from, s.to, h)
            if lastLive[id] ~= live then lastLive[id] = live; changed = true end
        end
        if changed then sendShows() end
        -- speakers that are no longer there (chunks that are loaded only)
        if GetGameTimer() - lastCheck > 60000 then
            lastCheck = GetGameTimer()
            local fn = rawget(_G, 'GetBlock')
            if type(fn) == 'function' then
                for key, p in pairs(speakers) do
                    local ok, b = pcall(fn, p.x, p.y, p.z)
                    if ok and b and b.name and not D8Radio.IsSpeakerBlock(b.name) then
                        speakers[key] = nil
                        changed = true
                    end
                end
                if changed then saveSpeakers(); sendSpeakers() end
            end
        end
    end
end)

-- Admins: /speakers list | stop | play <playlist>
RegisterCommand('speakershow', function(source, args)
    if source ~= 0 then
        local p = GetPlayer(source)
        local ace = Config and Config.AdminAce or 'd8radio.admin'
        local okAce, allowed = pcall(IsPlayerAceAllowed, source, ace)
        if not ((okAce and allowed) or (p and p.isAdmin)) then return end
    end
    local what = args[1]
    local function say(text)
        if source == 0 then print('[d8-radio] ' .. text) else SendChatMessage(source, '[d8-radio] ' .. text) end
    end
    if what == 'stop' then
        stopOnSpeakers(args[2])
        say('stopped ' .. (args[2] or 'all shows'))
    elseif what == 'play' then
        local id, why = playOnSpeakers({ list = args[2] or 'carols', shuffle = args[3] == 'shuffle' })
        say(id and ('playing ' .. tostring(args[2] or 'carols') .. ' as ' .. id) or ('not playing: ' .. tostring(why)))
    else
        local n = 0
        for _ in pairs(speakers) do n = n + 1 end
        local ids = {}
        for id in pairs(shows) do ids[#ids + 1] = id end
        say(('%d known speaker(s); shows: %s'):format(n, #ids > 0 and table.concat(ids, ', ') or 'none'))
    end
end, false)
