-- Shared formatting helpers for d8-crops.

D8Crops = D8Crops or {}

function D8Crops.FormatDuration(seconds)
    local s = tonumber(seconds) or 0
    if s <= 0 then return 'Ready' end
    s = math.floor(s + 0.5)
    local hours = math.floor(s / 3600)
    local mins = math.floor((s % 3600) / 60)
    local secs = s % 60
    if hours > 0 then
        return string.format('%dh %02dm', hours, mins)
    elseif mins > 0 then
        return string.format('%dm %02ds', mins, secs)
    else
        return string.format('%ds', secs)
    end
end

function D8Crops.FormatLabel(info)
    if type(info) ~= 'table' then return 'Crop' end
    if type(info.label) == 'string' and info.label ~= '' then
        return info.label
    end
    local raw = tostring(info.blockName or 'Crop')
    -- Strip common 7DTD prefixes like planted / crop and insert spaces before capitals.
    raw = raw:gsub('^planted', ''):gsub('1$', ''):gsub('2$', ''):gsub('3$', '')
    raw = raw:gsub('(%l)(%u)', '%1 %2'):gsub('_', ' ')
    raw = raw:match('^%s*(.-)%s*$') or raw
    if raw == '' then return 'Crop' end
    return raw:sub(1, 1):upper() .. raw:sub(2)
end

function D8Crops.FormatStage(stage, percent)
    local p = tonumber(percent) or 0
    if p >= 100 then
        return 'Mature'
    end
    if type(stage) == 'number' then
        if stage <= 1 then return 'Seedling' end
        if stage == 2 then return 'Growing' end
        return 'Stage ' .. tostring(stage)
    end
    if type(stage) == 'string' and stage ~= '' then
        return stage:sub(1, 1):upper() .. stage:sub(2)
    end
    return 'Growing'
end
