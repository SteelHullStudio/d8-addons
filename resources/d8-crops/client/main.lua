-- d8-crops client controller: raycasts aimed block and feeds Minimal Dark crop tooltip.

local hudEnabled = not (Config and Config.EnableHudTooltip == false)
local lastInfo = nil
local lastTargetKey = nil
local isShowing = false

-- While our tooltip shows a growing crop, the game's own text for the aimed block ("Potato (Growing)") is hidden
-- (Day8Core 0.7.187+, HUD part 'gamePrompt'); for a ripe crop it stays, it carries the game's harvest hint.
local gamePromptHidden = false
local function setGamePromptHidden(hidden)
    if hidden == gamePromptHidden then return end
    gamePromptHidden = hidden
    local fn = rawget(_G, 'SetHudComponentVisible')
    if type(fn) == 'function' then pcall(fn, 'gamePrompt', not hidden) end
end

-- "Potato (Growing)" becomes "Potato": the stage has its own line.
local function cleanLabel(label)
    local s = tostring(label or 'Crop'):gsub('%s*%b()%s*$', '')
    return s ~= '' and s or 'Crop'
end

local function hideTooltip()
    setGamePromptHidden(false)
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
    setGamePromptHidden((payload.percent or 0) < 100)
    SendNUIMessage({
        type = 'showCrop',
        label = cleanLabel(payload.label),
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
        print('[d8-crops] preview cleared (' .. type(data) .. ')')
        previewUntil = 0
        hideTooltip()
        return
    end
    previewUntil = GetGameTimer() + math.floor((tonumber(data.seconds) or 8) * 1000)
    local pct = math.max(0, math.min(100, math.floor(tonumber(data.percent) or 50)))
    isShowing = true
    setGamePromptHidden(pct < 100)
    print(('[d8-crops] preview shown: %s, %d%% (%s s)'):format(tostring(data.label), pct, tostring(data.seconds or 8)))
    SendNUIMessage({
        type = 'showCrop',
        label = cleanLabel(data.label),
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
