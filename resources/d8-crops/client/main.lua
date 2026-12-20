-- d8-crops client controller: raycasts aimed block and feeds Minimal Dark crop tooltip.

local hudEnabled = not (Config and Config.EnableHudTooltip == false)
local lastInfo = nil
local lastTargetKey = nil
local isShowing = false

local function hideTooltip()
    if isShowing then
        isShowing = false
        lastInfo = nil
        SendNUIMessage({ type = 'hideCrop' })
        if Config and Config.EnableWorldBlockInfo then
            TriggerServerEvent('d8-crops:clearLabel')
        end
    end
end

local function showTooltip(payload)
    if not hudEnabled then
        hideTooltip()
        return
    end
    if Config and Config.ShowMatureCrops == false and (payload.percent or 0) >= 100 then
        hideTooltip()
        return
    end
    isShowing = true
    lastInfo = payload
    SendNUIMessage({
        type = 'showCrop',
        label = payload.label,
        stageLabel = payload.stageLabel,
        percent = payload.percent,
        timeLabel = payload.timeLabel,
        mature = (payload.percent or 0) >= 100,
    })
end

-- Shows the tooltip without aiming at a real crop, for a showcase or a tutorial: TriggerEvent('d8-crops:preview',
-- { label, stageLabel, percent, timeLabel, seconds }); nil hides it. The aim check pauses meanwhile.
local previewUntil = 0
AddEventHandler('d8-crops:preview', function(data)
    if type(data) ~= 'table' then
        previewUntil = 0
        hideTooltip()
        return
    end
    previewUntil = GetGameTimer() + math.floor((tonumber(data.seconds) or 8) * 1000)
    local pct = math.max(0, math.min(100, math.floor(tonumber(data.percent) or 50)))
    isShowing = true
    SendNUIMessage({
        type = 'showCrop',
        label = data.label or 'Crop',
        stageLabel = data.stageLabel or D8Crops.FormatStage(data.stage, pct),
        percent = pct,
        timeLabel = data.timeLabel or 'Ready',
        mature = pct >= 100,
    })
end)

RegisterNetEvent('d8-crops:cropInfo', function(data)
    if GetGameTimer() < previewUntil then return end   -- an answer to an earlier look must not replace a preview
    if type(data) ~= 'table' or not data.isCrop then
        hideTooltip()
        return
    end
    showTooltip(data)
end)

RegisterCommand('crophud', function()
    hudEnabled = not hudEnabled
    if not hudEnabled then
        hideTooltip()
    end
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(hudEnabled and 'Crop growth HUD enabled.' or 'Crop growth HUD hidden.', { type = 'info', seconds = 3 })
    end
end, false)

CreateThread(function()
    while true do
        local interval = (Config and Config.PollIntervalMs) or 450
        Wait(math.max(200, interval))

        if GetGameTimer() < previewUntil then
            -- a preview is showing: leave it alone
        elseif not hudEnabled or IsNuiFocused() then
            hideTooltip()
        else
            local aimFn = rawget(_G, 'GetAimTarget')
            local hit = type(aimFn) == 'function' and aimFn((Config and Config.MaxDistance) or 4.5) or nil

            if not hit or hit.kind ~= 'block' then
                lastTargetKey = nil
                hideTooltip()
            else
                local bp = hit.blockPos or hit.pos
                if bp then
                    local bx, by, bz = math.floor(bp.x), math.floor(bp.y), math.floor(bp.z)
                    local key = bx .. ':' .. by .. ':' .. bz
                    local localCropFn = rawget(_G, 'GetCropGrowthInfo')

                    if type(localCropFn) == 'function' and not (Config and Config.EnableWorldBlockInfo) then
                        local ok, info = pcall(localCropFn, bx, by, bz)
                        if ok and type(info) == 'table' and info.isCrop then
                            local pct = math.max(0, math.min(100, math.floor((tonumber(info.percent) or 0) + 0.5)))
                            local rem = math.max(0, tonumber(info.remainingSeconds) or 0)
                            showTooltip({
                                isCrop = true,
                                x = bx,
                                y = by,
                                z = bz,
                                blockName = info.blockName,
                                label = D8Crops.FormatLabel(info),
                                stage = info.stage,
                                stageLabel = D8Crops.FormatStage(info.stage, pct),
                                remainingSeconds = rem,
                                totalSeconds = tonumber(info.totalSeconds) or 0,
                                percent = pct,
                                timeLabel = D8Crops.FormatDuration(rem),
                            })
                        else
                            hideTooltip()
                        end
                    else
                        -- Query server (also updates live countdown while aiming at same crop)
                        lastTargetKey = key
                        TriggerServerEvent('d8-crops:queryCrop', bx, by, bz)
                    end
                else
                    lastTargetKey = nil
                    hideTooltip()
                end
            end
        end
    end
end)

exports('IsCropHudEnabled', function()
    return hudEnabled
end)

exports('SetCropHudEnabled', function(state)
    hudEnabled = state == true
    if not hudEnabled then hideTooltip() end
end)

exports('GetLastCropInfo', function()
    return lastInfo
end)
