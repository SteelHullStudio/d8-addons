-- Shared furniture block matching helpers for d8-sit.
--
-- Keywords match whole words of a block name: its camelCase parts, split at digits, '_', '-', '.' and ':'. So
-- 'bunkBedMade' has the words bunk, bed, made, while 'banditWallRibbed', 'barbedFence', 'semiFlatbedBack',
-- 'decoTableRound' and 'workbench' have no 'bed', 'cot' or 'bench' in them. A keyword also matches its plural and a few
-- usual compounds (armchair, loveseat, daybed). The game's own furniture is measured in shared/furniture.lua.

D8Sit = D8Sit or {}

local DEFAULT_SIT = {
    { keyword = 'chair', offsetY = 0.45 },
    { keyword = 'sofa', offsetY = 0.45 },
    { keyword = 'couch', offsetY = 0.45 },
    { keyword = 'bench', offsetY = 0.45 },
    { keyword = 'stool', offsetY = 0.55 },
    { keyword = 'recliner', offsetY = 0.45 },
    { keyword = 'seat', offsetY = 0.45 },
}

local DEFAULT_LIE = {
    { keyword = 'bed', offsetY = 0.58 },
    { keyword = 'mattress', offsetY = 0.35 },
    { keyword = 'cot', offsetY = 0.48 },
    { keyword = 'bunk', offsetY = 0.55 },
}

local DEFAULT_EXCLUDE = {
    'broken', 'destroyed', 'debris', 'rubble', 'flowerbed', 'bedrock',
}

-- Words that make a block no seat whatever else it says: folded or fallen chairs, piles, a sofa's arm piece,
-- a bench press, a flipped car seat.
local NEVER = { folded = true, fallen = true, leaning = true, pile = true, arm = true, press = true, flipped = true, curled = true }

-- Compound words that still are the keyword's thing.
local COMPOUNDS = {
    armchair = 'chair', deckchair = 'chair', highchair = 'chair', wheelchair = 'chair', rockingchair = 'chair',
    loveseat = 'seat', sofabed = 'bed', daybed = 'bed', sunbed = 'bed', waterbed = 'bed', footstool = 'stool',
    sunlounger = 'lounger',
}

--- The words of a block name, lower case: 'bunkBedMade2x1' -> { 'bunk', 'bed', 'made', '2', 'x', '1' }.
function D8Sit.Words(name)
    local out = {}
    if type(name) ~= 'string' then return out end
    local s = name:gsub('(%l)(%u)', '%1 %2'):gsub('(%u)(%u%l)', '%1 %2'):gsub('(%a)(%d)', '%1 %2'):gsub('(%d)(%a)', '%1 %2')
    s = s:gsub('[_%-%.:%s]+', ' '):lower()
    for w in s:gmatch('%S+') do out[#out + 1] = w end
    return out
end

local function hasWord(words, keyword)
    keyword = keyword:lower()
    for _, w in ipairs(words) do
        if w == keyword or w == keyword .. 's' or w == keyword .. 'es' or COMPOUNDS[w] == keyword then
            return true
        end
    end
    return false
end

function D8Sit.IsExcluded(blockName)
    if type(blockName) ~= 'string' or blockName == '' then return true end
    local words = D8Sit.Words(blockName)
    for _, w in ipairs(words) do
        if NEVER[w] then return true end
    end
    local excludes = (Config and Config.ExcludeKeywords) or DEFAULT_EXCLUDE
    for _, ex in ipairs(excludes) do
        if type(ex) == 'string' and ex ~= '' and hasWord(words, ex) then
            return true
        end
    end
    return false
end

local function findIn(list, words)
    for _, entry in ipairs(list) do
        if type(entry) == 'table' and type(entry.keyword) == 'string' and hasWord(words, entry.keyword) then
            return entry
        end
    end
    return nil
end

--- Match a block name to a pose ('sit' or 'lie') and vertical offset (used for blocks the furniture table does not know).
--- preferredMode: optional 'sit' | 'lie' | nil (auto).
function D8Sit.MatchBlock(blockName, preferredMode)
    if D8Sit.IsExcluded(blockName) then return nil end
    local measured = D8Sit.FindFurniture and D8Sit.FindFurniture(blockName)
    if measured and measured.none then return nil end
    local words = D8Sit.Words(blockName)

    local lieList = (Config and Config.LieKeywords) or DEFAULT_LIE
    local sitList = (Config and Config.SitKeywords) or DEFAULT_SIT

    if preferredMode == 'lie' then
        local e = findIn(lieList, words)
        if e then return 'lie', e.offsetY or 0.50 end
        -- lying on sofas, couches and benches when asked for with /lie
        for _, entry in ipairs(sitList) do
            if entry.keyword == 'sofa' or entry.keyword == 'couch' or entry.keyword == 'bench' then
                if hasWord(words, entry.keyword) then return 'lie', entry.offsetY or 0.45 end
            end
        end
        return nil
    end

    if preferredMode == 'sit' then
        local e = findIn(sitList, words)
        if e then return 'sit', e.offsetY or 0.45 end
        -- sitting on beds when asked for with /sit
        e = findIn(lieList, words)
        if e then return 'sit', e.offsetY or 0.50 end
        return nil
    end

    -- Auto mode: beds first, then seats
    local e = findIn(lieList, words)
    if e then return 'lie', e.offsetY or 0.50 end
    e = findIn(sitList, words)
    if e then return 'sit', e.offsetY or 0.45 end
    return nil
end

function D8Sit.SeatKey(x, y, z)
    return string.format('%d:%d:%d', math.floor(x), math.floor(y), math.floor(z))
end
