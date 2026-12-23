-- d8-crops server controller: answers what a player looks at with GetCropGrowthInfo. Only the server's game knows how
-- far a crop's stage has grown (the game's own block ticker); a player's game on a dedicated server counts every stage
-- from its start, so growing crops are always asked here.

local warnedMissingApi = false

local function safeGetCropInfo(x, y, z)
    local fn = rawget(_G, 'GetCropGrowthInfo')
    if type(fn) ~= 'function' then
        if not warnedMissingApi then
            warnedMissingApi = true
            print('[d8-crops] Warning: GetCropGrowthInfo native not found. Requires Day8Core 0.7.156+.')
        end
        return nil
    end
    local ok, info = pcall(fn, math.floor(x), math.floor(y), math.floor(z))
    if not ok or type(info) ~= 'table' or not info.isCrop then
        return nil
    end
    return info
end

-- Only about the block a player can look at: a game asking about crops far away learns nothing (where other players
-- farm). The player's feet may be a little further from the block than the eyes that aimed at it.
local function nearEnough(source, bx, by, bz)
    local p = GetPlayer(source)
    local pos = p and p.position
    if type(pos) ~= 'table' or (pos.x == 0 and pos.y == 0 and pos.z == 0) then return false end
    local reach = ((Config and Config.MaxDistance) or 4.5) + 3
    local dx, dy, dz = pos.x - (bx + 0.5), pos.y - (by + 0.5), pos.z - (bz + 0.5)
    return dx * dx + dy * dy + dz * dz <= reach * reach
end

RegisterNetEvent('d8-crops:queryCrop', {
    rate = 6,
    burst = 12,
    maxBytes = 128,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    local source = source
    local bx, by, bz = math.floor(x), math.floor(y), math.floor(z)
    local info = nearEnough(source, bx, by, bz) and safeGetCropInfo(bx, by, bz) or nil
    if not info then
        TriggerClientEvent('d8-crops:cropInfo', source, { isCrop = false, x = bx, y = by, z = bz })
        return
    end

    -- the whole crop, not only the stage it is in now
    local pct, toHarvest = D8Crops.Progress(info)
    TriggerClientEvent('d8-crops:cropInfo', source, {
        isCrop = true,
        x = bx,
        y = by,
        z = bz,
        blockName = info.blockName,
        label = D8Crops.FormatLabel(info),
        stage = info.stage,
        stageLabel = D8Crops.FormatStage(info.stage, pct),
        nextBlock = info.nextBlock,
        remainingSeconds = toHarvest,
        stageSeconds = math.max(0, tonumber(info.remainingSeconds) or 0),
        totalSeconds = tonumber(info.totalSeconds) or 0,
        percent = pct,
        timeLabel = D8Crops.HarvestLabel(toHarvest),
    })
end)

exports('GetCropInfo', function(x, y, z)
    return safeGetCropInfo(x, y, z)
end)
