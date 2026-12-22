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

-- How far the whole crop has grown and how long until it can be harvested. GetCropGrowthInfo counts only the stage
-- the crop is in now (its percent and remainingSeconds start again at every stage). The game's crops grow in stages,
-- every stage as long as the first (cropsGrowingMaster): plantedCorn1 -> plantedCorn2 -> plantedCorn3HarvestPlayer.
-- So while the next block is not the harvest stage, one more whole stage follows. Returns percent (0-100; 100 only
-- when ripe) and the seconds until harvest.
function D8Crops.Progress(info)
    if type(info) ~= 'table' then return 0, 0 end
    local nextBlock = info.nextBlock
    if type(nextBlock) ~= 'string' or nextBlock == '' then return 100, 0 end   -- ripe: no stage follows
    local total = tonumber(info.totalSeconds) or 0
    local remaining = math.max(0, tonumber(info.remainingSeconds) or 0)
    if total <= 0 then
        return math.max(0, math.min(99, math.floor((tonumber(info.percent) or 0) + 0.5))), remaining
    end
    remaining = math.min(remaining, total)
    local after = nextBlock:lower():find('harvest', 1, true) and 0 or 1
    local stage = math.max(1, math.floor(tonumber(info.stage) or 1))
    local stages = stage + after
    local grown = (stage - 1) * total + (total - remaining)
    local percent = math.floor(grown / (stages * total) * 100 + 0.5)
    return math.max(0, math.min(99, percent)), remaining + after * total
end

-- The time line under the bar: until harvest.
function D8Crops.HarvestLabel(seconds)
    local s = tonumber(seconds) or 0
    if s <= 0 then return 'Any moment now' end
    return 'Ready in ' .. D8Crops.FormatDuration(s)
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
