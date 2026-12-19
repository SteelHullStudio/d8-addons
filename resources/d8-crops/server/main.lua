-- d8-crops server controller: serves GetCropGrowthInfo queries and optional SetBlockInfo labels.

local warnedMissingApi = false
local playerWorldLabels = {} -- source -> { x, y, z }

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

local function clearPlayerLabel(source)
    local prev = playerWorldLabels[source]
    if not prev then return end
    playerWorldLabels[source] = nil
    local clearFn = rawget(_G, 'ClearBlockInfo')
    if type(clearFn) == 'function' then
        pcall(clearFn, prev.x, prev.y, prev.z)
    end
end

RegisterNetEvent('d8-crops:queryCrop', {
    rate = 6,
    burst = 12,
    maxBytes = 128,
    args = { 'number', 'number', 'number' },
}, function(x, y, z)
    local source = source
    local bx, by, bz = math.floor(x), math.floor(y), math.floor(z)
    local info = safeGetCropInfo(bx, by, bz)
    if not info then
        clearPlayerLabel(source)
        TriggerClientEvent('d8-crops:cropInfo', source, { isCrop = false })
        return
    end

    local pct = math.max(0, math.min(100, math.floor((tonumber(info.percent) or 0) + 0.5)))
    local rem = math.max(0, tonumber(info.remainingSeconds) or 0)
    local label = D8Crops.FormatLabel(info)
    local stageLabel = D8Crops.FormatStage(info.stage, pct)
    local timeLabel = D8Crops.FormatDuration(rem)

    if Config and Config.EnableWorldBlockInfo then
        local setFn = rawget(_G, 'SetBlockInfo')
        if type(setFn) == 'function' then
            local prev = playerWorldLabels[source]
            if prev and (prev.x ~= bx or prev.y ~= by or prev.z ~= bz) then
                clearPlayerLabel(source)
            end
            local color = pct >= 100 and '[8fcf3c]' or '[e3561a]'
            local line = string.format('%s%s[-] - %s (%d%%) %s', color, label, stageLabel, pct, timeLabel)
            pcall(setFn, bx, by, bz, line, source)
            playerWorldLabels[source] = { x = bx, y = by, z = bz }
        end
    end

    TriggerClientEvent('d8-crops:cropInfo', source, {
        isCrop = true,
        x = bx,
        y = by,
        z = bz,
        blockName = info.blockName,
        label = label,
        stage = info.stage,
        stageLabel = stageLabel,
        nextBlock = info.nextBlock,
        remainingSeconds = rem,
        totalSeconds = tonumber(info.totalSeconds) or 0,
        percent = pct,
        timeLabel = timeLabel,
    })
end)

RegisterNetEvent('d8-crops:clearLabel', {
    rate = 6,
    burst = 10,
    maxBytes = 32,
    args = {},
}, function()
    local source = source
    clearPlayerLabel(source)
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        clearPlayerLabel(src)
    end
end)

-- Labels are per player and only cleared when the player looks away; after a stop
-- nobody would clear them any more.
AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for src in pairs(playerWorldLabels) do
        clearPlayerLabel(src)
    end
end)

exports('GetCropInfo', function(x, y, z)
    return safeGetCropInfo(x, y, z)
end)
