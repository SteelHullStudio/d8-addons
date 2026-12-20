-- d8-tv shared helpers: block matching, channel lookup, screen size and small math.

D8Tv = D8Tv or {}

D8Tv.Faces = { 'north', 'east', 'south', 'west' }

local function lowerList(list)
    local out = {}
    if type(list) ~= 'table' then return out end
    for _, v in ipairs(list) do
        if type(v) == 'string' and v ~= '' then
            out[#out + 1] = v:lower()
        end
    end
    return out
end

-- The words of a block name, lower case: tvSmallStand1x1 -> tv small stand 1 x 1, decoRetroTV -> deco retro tv,
-- cntVendingMachine -> cnt vending machine.
function D8Tv.NameWords(name)
    local words = {}
    if type(name) ~= 'string' then return words end
    local s = name:gsub('(%l)(%u)', '%1 %2'):gsub('(%u)(%u%l)', '%1 %2'):gsub('(%a)(%d)', '%1 %2'):gsub('(%d)(%a)', '%1 %2')
    for w in s:gmatch('%w+') do words[#words + 1] = w:lower() end
    return words
end

-- A keyword of up to three letters ('tv') must be a whole word of the name; a longer one may be any part of it.
local function keywordIn(lower, words, kw)
    if #kw <= 3 then
        for _, w in ipairs(words) do
            if w == kw then return true end
        end
        return false
    end
    return lower:find(kw, 1, true) ~= nil
end

local tvCache = {}

-- For tests and config reloads (D8Tv.ResetIndex clears this too).
function D8Tv.ClearTvCache() tvCache = {} end

-- True when a block name counts as a TV: a name in TvBlockNames; else not when an ExcludeBlockKeywords keyword
-- matches or for the vanilla blocks in D8Tv.NotTvs; else a block of the model table (shared/models.lua) when it is
-- marked as a TV there; else when a TvBlockKeywords keyword matches (modded TVs).
function D8Tv.IsTvBlock(name)
    if type(name) ~= 'string' or name == '' then return false end
    local cached = tvCache[name]
    if cached ~= nil then return cached end
    local lower = name:lower()
    local cfg = Config or {}
    local result = false
    local decided = false

    for _, exact in ipairs(lowerList(cfg.TvBlockNames)) do
        if lower == exact then result, decided = true, true break end
    end
    local words = D8Tv.NameWords(name)
    if not decided then
        for _, ex in ipairs(lowerList(cfg.ExcludeBlockKeywords)) do
            if keywordIn(lower, words, ex) then result, decided = false, true break end
        end
    end
    if not decided and D8Tv.NotTvs then
        for n in pairs(D8Tv.NotTvs) do
            if n:lower() == lower then result, decided = false, true break end
        end
    end
    if not decided and D8Tv.KnownBlock then
        local b = D8Tv.KnownBlock(name)
        if b then result, decided = b.tv ~= false, true end
    end
    if not decided then
        for _, kw in ipairs(lowerList(cfg.TvBlockKeywords)) do
            if keywordIn(lower, words, kw) then result = true break end
        end
    end
    tvCache[name] = result
    return result
end

-- True when the screen of this block goes on a measured glass (a model in the table), so it has no face to turn.
function D8Tv.IsFitted(name)
    return D8Tv.GlassSize ~= nil and D8Tv.GlassSize(name) ~= nil
end

function D8Tv.BlockKey(x, y, z)
    return string.format('tv:%d:%d:%d', math.floor(x), math.floor(y), math.floor(z))
end

function D8Tv.Clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function D8Tv.GetChannels()
    local out = {}
    for _, ch in ipairs((Config and Config.Channels) or {}) do
        if type(ch) == 'table' and type(ch.id) == 'string' and type(ch.page) == 'string' then
            out[#out + 1] = ch
        end
    end
    return out
end

function D8Tv.FindChannel(id)
    if type(id) ~= 'string' then return nil end
    for _, ch in ipairs(D8Tv.GetChannels()) do
        if ch.id == id then return ch end
    end
    return nil
end

function D8Tv.FirstChannelId()
    local list = D8Tv.GetChannels()
    return list[1] and list[1].id or nil
end

-- Channel list as sent to the remote page.
function D8Tv.ChannelMenu()
    local out = {}
    for _, ch in ipairs(D8Tv.GetChannels()) do
        out[#out + 1] = {
            id = ch.id,
            name = ch.name or ch.id,
            type = ch.type or 'custom',
            hasAudio = type(ch.audio) == 'table' and type(ch.audio.url) == 'string',
        }
    end
    return out
end

-- Screen size in metres for a block name: the glass of a model in the table, else the configured size.
function D8Tv.ScreenSize(blockName)
    if D8Tv.GlassSize then
        local gw, gh = D8Tv.GlassSize(blockName)
        if gw then return gw, gh end
    end
    local screen = (Config and Config.Screen) or {}
    local w, h = tonumber(screen.Width) or 1.4, tonumber(screen.Height) or 0.8
    local lower = type(blockName) == 'string' and blockName:lower() or ''
    for _, o in ipairs((Config and Config.ScreenOverrides) or {}) do
        if type(o) == 'table' and type(o.keyword) == 'string' and o.keyword ~= ''
            and lower:find(o.keyword:lower(), 1, true) then
            return tonumber(o.width) or w, tonumber(o.height) or h
        end
    end
    return w, h
end

-- The block face pointing towards a position (7DTD: +z is north, +x is east).
function D8Tv.FaceTowards(block, pos)
    local dx = (pos.x or 0) - (block.x + 0.5)
    local dz = (pos.z or 0) - (block.z + 0.5)
    if math.abs(dx) > math.abs(dz) then
        return dx > 0 and 'east' or 'west'
    end
    return dz > 0 and 'north' or 'south'
end

function D8Tv.NextFace(face)
    for i, f in ipairs(D8Tv.Faces) do
        if f == face then return D8Tv.Faces[(i % #D8Tv.Faces) + 1] end
    end
    return 'north'
end

function D8Tv.Dist3(a, b)
    local dx = (a.x or 0) - (b.x or 0)
    local dy = (a.y or 0) - (b.y or 0)
    local dz = (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
