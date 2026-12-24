-- d8-radio: the game's own speaker blocks playing a shared playlist. Plain logic, no natives: what a source is, how
-- long it plays, and which track and second a playlist is at after so many seconds, the same in every game.

D8Radio = D8Radio or {}

local function spk()
    return (Config and Config.Speakers) or {}
end

-- True for the blocks that play along (Config.Speakers.Blocks, exact names, any case).
function D8Radio.IsSpeakerBlock(name)
    if type(name) ~= 'string' or name == '' then return false end
    local lower = name:lower()
    for _, n in ipairs(spk().Blocks or { 'speaker', 'loudspeaker' }) do
        if type(n) == 'string' and n:lower() == lower then return true end
    end
    return false
end

-- Hearing distance of one speaker block.
function D8Radio.SpeakerRange(name)
    local ranges = spk().Ranges or {}
    local r = type(name) == 'string' and (ranges[name] or ranges[name:lower()]) or nil
    return tonumber(r) or tonumber(spk().Range) or 30
end

-- A video link: cannot play here (a video's sound may only be played with its own visible player).
function D8Radio.IsVideoLink(url)
    if type(url) ~= 'string' then return false end
    local u = url:lower()
    return u:find('^https?://[%w%.]*youtube%.com/') ~= nil or u:find('^https?://youtu%.be/') ~= nil
        or u:find('^https?://[%w%.]*youtube%-nocookie%.com/') ~= nil
end

D8Radio.VideoLinkNote = 'a video link cannot play on the speakers: use an internet radio address or a sound file of d8-radio'

local function musicFile(file)
    local m = D8Radio.Music or {}
    for _, group in ipairs({ m.carols or {}, m.jingles or {} }) do
        for _, t in ipairs(group) do
            if t.file == file or t.id == file or t.file == 'audio/carol-' .. file .. '.ogg'
                or t.file == 'audio/' .. file .. '.ogg' or t.file == 'audio/' .. file then
                return t
            end
        end
    end
    return nil
end

-- One playlist entry as a table: { url, kind = 'file' | 'stream', seconds, title }, or nil and why.
-- A string is a file of this resource ('audio/carol-silent-night.ogg' or just 'silent-night') or an internet radio
-- address. seconds: files from the music list or the entry, streams from the entry (a stream alone in its list plays
-- on and on). A video link is refused with D8Radio.VideoLinkNote.
function D8Radio.SpeakerEntry(e)
    if type(e) == 'string' then e = { url = e } end
    if type(e) ~= 'table' or type(e.url) ~= 'string' or e.url == '' then return nil end
    local out = { url = e.url, title = type(e.title) == 'string' and e.title or (type(e.name) == 'string' and e.name or nil),
        seconds = tonumber(e.seconds) }
    if D8Radio.IsVideoLink(e.url) then
        return nil, D8Radio.VideoLinkNote
    elseif e.url:find('^https?://') then
        out.kind = 'stream'
        out.seconds = out.seconds or tonumber(spk().StreamSeconds) or 900
    else
        out.kind = 'file'
        local m = musicFile(e.url)
        if m then
            out.url = m.file
            out.title = out.title or m.title or m.id
            out.seconds = out.seconds or tonumber(m.seconds)
        end
        out.seconds = out.seconds or 180
    end
    if out.seconds <= 0 then return nil end
    return out
end

-- A list: a name from Config.Speakers.Playlists, 'carols' (all of our own carols), or a table of entries.
-- The stations of Config.Speakers.Radio as entries ({ name, url } each).
function D8Radio.RadioStations()
    local out = {}
    for _, st in ipairs(spk().Radio or {}) do
        local e = D8Radio.SpeakerEntry(type(st) == 'table' and { url = st.url, name = st.name } or st)
        if e and e.kind == 'stream' then out[#out + 1] = e end
    end
    return out
end

-- notes: a table that gets one line per entry that was left out (video links)
function D8Radio.SpeakerList(list, notes)
    if type(list) == 'string' then
        local named = (spk().Playlists or {})[list]
        if named then
            list = named
        elseif list == 'carols' then
            list = {}
            for _, t in ipairs((D8Radio.Music or {}).carols or {}) do list[#list + 1] = t.file end
        else
            list = { list }
        end
    end
    local out = {}
    for _, e in ipairs(type(list) == 'table' and list or {}) do
        local entry, why = D8Radio.SpeakerEntry(e)
        if entry then out[#out + 1] = entry elseif why and notes then notes[#notes + 1] = why end
    end
    return out
end

-- The play order: 1..n, or shuffled the same way in every game from the seed.
function D8Radio.SpeakerOrder(n, shuffle, seed)
    local order = {}
    for i = 1, n do order[i] = i end
    if shuffle and n > 1 then
        local s = math.floor(tonumber(seed) or 1) % 2147483647
        if s <= 0 then s = 1 end
        for i = n, 2, -1 do
            s = (s * 16807) % 2147483647
            local j = (s % i) + 1
            order[i], order[j] = order[j], order[i]
        end
    end
    return order
end

-- Where a playlist is after elapsed seconds: the entry, the second within it, and the seconds left of it.
-- One endless stream alone in a list stays at second 0 (it is live anyway).
function D8Radio.SpeakerAt(list, elapsed, shuffle, seed)
    local n = #list
    if n == 0 then return nil end
    if n == 1 and list[1].kind == 'stream' then return list[1], 0, math.huge, 1 end
    local order = D8Radio.SpeakerOrder(n, shuffle, seed)
    local total = 0
    for i = 1, n do total = total + list[i].seconds end
    local t = math.max(0, tonumber(elapsed) or 0) % total
    for k = 1, n do
        local e = list[order[k]]
        if t < e.seconds then return e, t, e.seconds - t, k end
        t = t - e.seconds
    end
    local e = list[order[n]]
    return e, e.seconds, 0, n
end

-- Whether a show plays at this hour of the game's day (from / to in hours, 0..24; to below from wraps past midnight).
function D8Radio.SpeakerHour(from, to, hour)
    from, to, hour = tonumber(from), tonumber(to), tonumber(hour)
    if not from or not to or not hour then return true end
    if from == to then return true end
    if from < to then return hour >= from and hour < to end
    return hour >= from or hour < to
end
