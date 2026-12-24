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
    if type(data) ~= 'table' then return end
    -- only the answer for the block looked at now: the player may have looked away while it was on its way
    if data.x and lastTargetKey ~= (math.floor(data.x) .. ':' .. math.floor(data.y) .. ':' .. math.floor(data.z)) then return end
    if not data.isCrop then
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

-- With GetAimBlock a player who keeps looking at the same block that is no crop (or at nothing) costs one answer a look.
local aimBlock = rawget(_G, 'GetAimBlock')

CreateThread(function()
    local interval, reach = math.max(200, (Config and Config.PollIntervalMs) or 450), (Config and Config.MaxDistance) or 4.5
    local seenX, seenY, seenZ, seenName = nil, nil, nil, nil   -- the last block that was no crop
    while true do
        Wait(interval)

        if previewUntil > 0 and GetGameTimer() < previewUntil then
            -- a preview is showing: leave it alone
        elseif not hudEnabled or IsNuiFocused() then
            hideTooltip()
        else
            local hit, name = nil, nil
            if aimBlock then
                local x, y, z, block = aimBlock(reach)
                if x and x == seenX and y == seenY and z == seenZ and block == seenName then
                    hit = false   -- still no crop
                elseif x then
                    hit, name = { kind = 'block', blockPos = { x = x, y = y, z = z } }, block
                end
            else
                local aimFn = rawget(_G, 'GetAimTarget')
                hit = type(aimFn) == 'function' and aimFn(reach) or nil
            end

            if hit == false then
                if isShowing then hideTooltip() end   -- what a preview left
            elseif not hit or hit.kind ~= 'block' then
                lastTargetKey = nil
                hideTooltip()
            else
                local bp = hit.blockPos or hit.pos
                if bp then
                    local bx, by, bz = math.floor(bp.x), math.floor(bp.y), math.floor(bp.z)
                    local key = bx .. ':' .. by .. ':' .. bz
                    lastTargetKey = key
                    -- This game says whether it is a crop and whether it is ripe. How far a growing crop is, only the
                    -- server's game knows: here every stage counts from its start (0 % on a dedicated server).
                    local localCropFn = rawget(_G, 'GetCropGrowthInfo')
                    local ok, info = false, nil
                    if type(localCropFn) == 'function' then ok, info = pcall(localCropFn, bx, by, bz) end
                    if ok and (type(info) ~= 'table' or not info.isCrop) then
                        hideTooltip()                       -- no crop: nothing to ask the server
                        seenX, seenY, seenZ, seenName = bx, by, bz, name
                    elseif ok and (type(info.nextBlock) ~= 'string' or info.nextBlock == '') then
                        showTooltip({                       -- ripe: complete as it is
                            isCrop = true, x = bx, y = by, z = bz,
                            blockName = info.blockName,
                            label = D8Crops.FormatLabel(info),
                            stage = info.stage,
                            stageLabel = D8Crops.FormatStage(info.stage, 100),
                            remainingSeconds = 0,
                            percent = 100,
                            timeLabel = 'Ready to harvest',
                        })
                    else
                        -- growing, or no local reading: the server answers (also the live countdown while aiming)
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

-- For films and showcases (d8-tour): SetSpotlight({ place = 'center' | 'lift' | 'frame', scale = 2,
-- safe = { top = 0.12, bottom = 0.12, side = 0.04 }, by = 'd8-tour' }) shows this screen in the middle of the picture
-- and larger (center), above the bottom of the safe frame (lift), or a full-screen page inside it (frame); the parts are
-- of the screen. SetSpotlight(nil) puts it back. Nothing is saved, and it ends by itself when the resource `by` stops.
local spotlightBy = nil
exports('SetSpotlight', function(opts)
    if type(opts) ~= 'table' then opts = nil end
    spotlightBy = opts and opts.by or nil
    SendNUIMessage({ type = 'spotlight', opts = opts or false })
end)
AddEventHandler('onClientResourceStop', function(name)
    if spotlightBy ~= nil and name == spotlightBy then
        spotlightBy = nil
        SendNUIMessage({ type = 'spotlight', opts = false })
    end
end)
