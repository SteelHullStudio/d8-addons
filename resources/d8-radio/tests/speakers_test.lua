-- d8-radio: the speaker shows: sources, the shared moment, shuffle, hours, and the server and client on stub natives.
-- usage: luajit tests/speakers_test.lua <path to resources/d8-radio>   (LuaJIT or Lua 5.1: uses setfenv)
local dir = arg[1] or '.'
local failures, passes = 0, 0
local function check(ok, what)
    if ok then passes = passes + 1 else failures = failures + 1; print('FAIL ' .. what) end
end

dofile(dir .. '/config.default.lua')
dofile(dir .. '/shared/util.lua')
dofile(dir .. '/shared/music.lua')
dofile(dir .. '/shared/songs.lua')
dofile(dir .. '/shared/speakers.lua')
D8Radio.Music = {
    carols = {
        { id = 'silent-night', title = 'Silent Night', file = 'audio/carol-silent-night.ogg', seconds = 90 },
        { id = 'jingle-bells', title = 'Jingle Bells', file = 'audio/carol-jingle-bells.ogg', seconds = 60 },
    },
    jingles = { { id = 'welcome', file = 'audio/jingle-welcome.ogg', seconds = 3 } },
}

-- sources
check(D8Radio.IsSpeakerBlock('speaker') and D8Radio.IsSpeakerBlock('Loudspeaker') and not D8Radio.IsSpeakerBlock('cntStoreElectronicsBookShelfSpeaker'),
    'speaker blocks: the game\'s speaker and loudspeaker only')
check(D8Radio.SpeakerRange('loudspeaker') == 50 and D8Radio.SpeakerRange('speaker') == 30, 'ranges per block')
local e = D8Radio.SpeakerEntry('silent-night')
check(e and e.kind == 'file' and e.url == 'audio/carol-silent-night.ogg' and e.seconds == 90 and e.title == 'Silent Night', 'a carol by its name')
e = D8Radio.SpeakerEntry('https://example.org/stream.mp3')
check(e and e.kind == 'stream' and e.seconds == 900, 'an internet radio')
e = D8Radio.SpeakerEntry('https://www.youtube.com/watch?v=abcdefghijk&t=3')
check(e == nil, 'a video link is refused')
check(select(2, D8Radio.SpeakerEntry('https://youtu.be/abcdefghijk')) == D8Radio.VideoLinkNote, 'a short video link gets the one clear line')
local list = D8Radio.SpeakerList('carols')
check(#list == 2 and list[1].seconds == 90, '"carols" is all our carols')
check(#D8Radio.SpeakerList('christmas') >= 2, 'the christmas playlist of the config finds the carols by name')

-- the moment
local at, off, left = D8Radio.SpeakerAt(list, 100, false)
check(at.url == 'audio/carol-jingle-bells.ogg' and off == 10 and left == 50, 'second 100: 10 s into the second carol')
at, off = D8Radio.SpeakerAt(list, 150 + 5, false)
check(at.url == 'audio/carol-silent-night.ogg' and off == 5, 'it starts over after the last one')
local o1 = table.concat(D8Radio.SpeakerOrder(6, true, 12345), ',')
check(o1 == table.concat(D8Radio.SpeakerOrder(6, true, 12345), ',') and o1 ~= '1,2,3,4,5,6', 'shuffle: the same order in every game, mixed')
local one = D8Radio.SpeakerList({ 'https://example.org/live' })
at, off, left = D8Radio.SpeakerAt(one, 5000, false)
check(at.kind == 'stream' and off == 0 and left == math.huge, 'a live stream alone plays on')

-- hours
check(D8Radio.SpeakerHour(18, 2, 23) and D8Radio.SpeakerHour(18, 2, 1) and not D8Radio.SpeakerHour(18, 2, 12), 'evening to night wraps past midnight')
check(D8Radio.SpeakerHour(nil, nil, 12) and D8Radio.SpeakerHour(8, 20, 8) and not D8Radio.SpeakerHour(8, 20, 20), 'always, and from-to')

-- =====================================================================================================================
-- server and client on stub natives
-- =====================================================================================================================
local now, threads, sent, streams, handlers, exportsT = 0, {}, {}, {}, {}, {}
local function env()
    local E = setmetatable({}, { __index = _G })
    E._G = E
    E.Config, E.D8Radio = Config, D8Radio
    E.GetGameTimer = function() return now end
    E.CreateThread = function(fn) threads[#threads + 1] = { co = coroutine.create(fn), wake = now } end
    E.Wait = function(ms) coroutine.yield(ms) end
    E.AddEventHandler = function(n, fn) handlers[n] = handlers[n] or {}; table.insert(handlers[n], fn) end
    E.RegisterNetEvent = function(n, a, b) handlers[n] = handlers[n] or {}; table.insert(handlers[n], type(a) == 'function' and a or b) end
    E.RegisterCommand = function(n, fn) handlers['cmd:' .. n] = { fn } end
    E.exports = function(n, fn) exportsT[n] = fn end
    E.TriggerClientEvent = function(n, target, ...) sent[#sent + 1] = { n = n, target = target, args = { ... } } end
    E.TriggerServerEvent = function() end
    E.SetResourceKvp, E.GetResourceKvp = function() end, function() return nil end
    E.GetBlock = function(x, y, z) if x == 10 then return { name = 'speaker' } end return { name = 'air' } end
    E.GetWorldTime = function() return 3, 12, 0 end
    E.GetCurrentResourceName = function() return 'd8-radio' end
    E.print = function() end
    return E
end
local function run(file, E) local c = assert(loadfile(dir .. '/' .. file)); setfenv(c, E); c() end
local function step(ms)
    local untilT = now + ms
    while true do
        local best
        for _, t in ipairs(threads) do if coroutine.status(t.co) ~= 'dead' and (not best or t.wake < best.wake) then best = t end end
        if not best or best.wake > untilT then break end
        now = math.max(now, best.wake)
        local ok, ms2 = coroutine.resume(best.co)
        if not ok then error(ms2) end
        best.wake = now + (ms2 or 0)
    end
    now = untilT
end

local S = env()
run('server/speakers.lua', S)
for _, fn in ipairs(handlers['blockPlaced'] or {}) do fn(1, { x = 10, y = 60, z = 10, name = 'speaker', previous = 'air' }) end
local last
for _, m in ipairs(sent) do if m.n == 'd8-radio:speakers' then last = m.args[1] end end
check(last and #last == 1 and last[1].x == 10, 'server: a placed speaker is known and sent')
local id = exportsT.PlayOnSpeakers({ list = 'carols', volume = 0.5 })
local showsMsg
for _, m in ipairs(sent) do if m.n == 'd8-radio:shows' then showsMsg = m.args[1] end end
check(id and showsMsg and #showsMsg == 1 and showsMsg[1].id == id and #showsMsg[1].list == 2, 'server: PlayOnSpeakers sends the show to everybody')
check(exportsT.StopOnSpeakers(id) == true and exportsT.StopOnSpeakers('nope') == false, 'server: StopOnSpeakers')
-- the newest show comes last, also past nine and with an own id
exportsT.StopOnSpeakers()
local lastId
for i = 1, 12 do lastId = exportsT.PlayOnSpeakers({ list = 'carols' }) end
local function lastShows() local m for _, x in ipairs(sent) do if x.n == 'd8-radio:shows' then m = x.args[1] end end return m end
check(lastShows()[#lastShows()].id == lastId, 'server: of twelve shows the twelfth is the newest (' .. tostring(lastShows()[#lastShows()].id) .. ')')
exportsT.StopOnSpeakers()
exportsT.PlayOnSpeakers({ list = 'carols' })
exportsT.PlayOnSpeakers({ list = 'carols', id = 'christmas', resource = 'd8-christmas' })
check(lastShows()[#lastShows()].id == 'christmas', 'server: a show with its own id started later is the newest')
-- a stopping resource takes its shows along, a config or admin show stays
local before = #sent
for _, fn in ipairs(handlers['onResourceStop']) do fn('d8-christmas') end
check(#lastShows() == 1 and lastShows()[1].id ~= 'christmas' and #sent == before + 1, 'server: the shows of a stopping resource go, sent once')
exportsT.StopOnSpeakers()

-- client
threads = {}
local C = env()
C.GetEntityCoords = function() return { x = 12, y = 60, z = 10 } end
C.PlayerPedId = function() return 7 end
C.CreateAudioStream = function(sid, opts) streams[sid] = { opts = opts, vol = opts.volume } return true end
C.SetAudioStreamVolume = function(sid, v) if streams[sid] then streams[sid].vol = v end return true end
C.DestroyAudioStream = function(sid) streams[sid] = nil return true end
run('client/speakers.lua', C)
step(3000)
for _, fn in ipairs(handlers['d8-radio:speakers']) do fn({ { x = 10, y = 60, z = 10, name = 'speaker' } }) end
for _, fn in ipairs(handlers['d8-radio:shows']) do fn({ { id = 's1', list = D8Radio.SpeakerList('carols'), volume = 0.5, elapsed = 100, live = true } }) end
step(3000)
local sid, st = next(streams)
check(st and st.opts.url == 'audio/carol-jingle-bells.ogg' and math.abs(st.opts.startAt - 10) < 1.5, 'client: the speaker plays the same second as everybody')
check(st and math.abs(st.vol - 0.5) < 0.01, 'client: faded in to the show volume')
-- a radio show: a station that does not answer is skipped, then our carols
for k in pairs(streams) do streams[k] = nil end
local badUrl = 'https://example.org/dead'
C.GetAudioStreamState = function(sid) local x = streams[sid]; if x and x.opts.url == badUrl then return { state = 'error', error = 'no answer' } end return { state = 'playing' } end
for _, fn in ipairs(handlers['d8-radio:shows']) do fn({ { id = 's2', stations = D8Radio.SpeakerList({ badUrl, 'https://example.org/good' }), list = D8Radio.SpeakerList('carols'), volume = 0.5, elapsed = 0, live = true } }) end
step(4000)
local urls = {}
for _, x in pairs(streams) do urls[#urls + 1] = x.opts.url end
check(#urls == 1 and urls[1] == 'https://example.org/good', 'radio: the station that does not answer is skipped, the next plays (' .. table.concat(urls, ',') .. ')')
C.GetAudioStreamState = function() return { state = 'error', error = 'no answer' } end
step(4000)
urls = {}
for _, x in pairs(streams) do urls[#urls + 1] = x.opts.url end
check(#urls == 1 and urls[1]:find('^audio/carol%-'), 'radio: no station answers, our own carols play (' .. table.concat(urls, ',') .. ')')
C.GetAudioStreamState = function() return { state = 'playing' } end
handlers['cmd:speakers'][1]()
step(3000)
check(next(streams) == nil, 'client: /speakers turns them off (with a fade)')

-- every music file named in music.lua and songs.lua is in audio/ and in resource.lua's files
do
    D8Radio.Music = nil
    dofile(dir .. '/shared/music.lua')
    dofile(dir .. '/shared/songs.lua')
    local manifest = io.open(dir .. '/resource.lua'):read('*a')
    local listed = manifest:find("'audio/*.ogg'", 1, true) ~= nil
    local n, missing = 0, {}
    for _, group in ipairs({ D8Radio.Music.carols, D8Radio.Music.jingles }) do
        for _, t in ipairs(group) do
            n = n + 1
            local f = io.open(dir .. '/' .. t.file, 'rb')
            if f then f:close() else missing[#missing + 1] = t.file end
            if not listed and not manifest:find("'" .. t.file .. "'", 1, true) then missing[#missing + 1] = t.file .. ' (not in files)' end
        end
    end
    check(n >= 20 and #missing == 0, ('music: all %d named files are there and listed (%s)'):format(n, table.concat(missing, ', ')))
end

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
