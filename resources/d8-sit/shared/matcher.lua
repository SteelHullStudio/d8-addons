-- Shared furniture block matching helpers for d8-sit.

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

function D8Sit.IsExcluded(blockName)
    if type(blockName) ~= 'string' or blockName == '' then return true end
    local lower = blockName:lower()
    local excludes = (Config and Config.ExcludeKeywords) or DEFAULT_EXCLUDE
    for _, ex in ipairs(excludes) do
        if type(ex) == 'string' and ex ~= '' and lower:find(ex:lower(), 1, true) then
            return true
        end
    end
    return false
end

--- Match a block name to a pose ('sit' or 'lie') and vertical offset.
--- preferredMode: optional 'sit' | 'lie' | nil (auto).
function D8Sit.MatchBlock(blockName, preferredMode)
    if D8Sit.IsExcluded(blockName) then return nil end
    local lower = blockName:lower()

    local lieList = (Config and Config.LieKeywords) or DEFAULT_LIE
    local sitList = (Config and Config.SitKeywords) or DEFAULT_SIT

    if preferredMode == 'lie' then
        for _, entry in ipairs(lieList) do
            if lower:find(entry.keyword:lower(), 1, true) then
                return 'lie', entry.offsetY or 0.50
            end
        end
        -- Allow lying on sofas/benches if explicitly requested with /lie
        for _, entry in ipairs(sitList) do
            if entry.keyword == 'sofa' or entry.keyword == 'couch' or entry.keyword == 'bench' then
                if lower:find(entry.keyword:lower(), 1, true) then
                    return 'lie', entry.offsetY or 0.45
                end
            end
        end
        return nil
    end

    if preferredMode == 'sit' then
        for _, entry in ipairs(sitList) do
            if lower:find(entry.keyword:lower(), 1, true) then
                return 'sit', entry.offsetY or 0.45
            end
        end
        -- Allow sitting on beds if explicitly requested with /sit
        for _, entry in ipairs(lieList) do
            if lower:find(entry.keyword:lower(), 1, true) then
                return 'sit', entry.offsetY or 0.50
            end
        end
        return nil
    end

    -- Auto mode: check lie keywords first for beds, then sit keywords
    for _, entry in ipairs(lieList) do
        if lower:find(entry.keyword:lower(), 1, true) then
            return 'lie', entry.offsetY or 0.50
        end
    end
    for _, entry in ipairs(sitList) do
        if lower:find(entry.keyword:lower(), 1, true) then
            return 'sit', entry.offsetY or 0.45
        end
    end
    return nil
end

function D8Sit.SeatKey(x, y, z)
    return string.format('%d:%d:%d', math.floor(x), math.floor(y), math.floor(z))
end
