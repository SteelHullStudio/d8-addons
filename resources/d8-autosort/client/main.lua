-- d8-autosort client controller: reads bag inventory, respects protected slots/toolbelt,
-- binds Shift+R / /sort / /sortui, and drives the Minimal Dark filter panel & toast.

local panelOpen = false
local shiftHeld = false

local userPrefs = {
    mode = (Config and Config.DefaultMode) or 'both',
    protectedSlots = (Config and Config.DefaultProtectedSlots) or 0,
    categories = {
        ammo = true,
        medical = true,
        food = true,
        resources = true,
        tools = true,
        mods = true,
    },
    excludes = {},
}

local function collectBagItems()
    local invFn = rawget(_G, 'GetLocalInventory')
    if type(invFn) ~= 'function' then return {} end
    local inv = invFn()
    if type(inv) ~= 'table' or type(inv.bag) ~= 'table' then return {} end

    -- Aggregate bag stacks (never touches inv.belt or inv.equipment).
    local protected = math.max(0, tonumber(userPrefs.protectedSlots) or 0)
    local items = {}
    for k, slot in pairs(inv.bag) do
        local slotNum = tonumber(slot and slot.slot) or tonumber(k) or 999
        if type(slot) == 'table' and type(slot.name) == 'string' and slot.name ~= '' then
            local count = tonumber(slot.count) or 0
            local isLocked = slot.locked == true or slotNum <= protected
            if count > 0 and not isLocked and not D8AutoSort.IsExcluded(slot.name, userPrefs.excludes) then
                items[#items + 1] = {
                    name = slot.name,
                    count = count,
                    quality = tonumber(slot.quality) or 1,
                }
            end
        end
    end
    return items
end

local function executeSort()
    local items = collectBagItems()
    if #items == 0 then
        SendNUIMessage({
            type = 'toast',
            text = 'No eligible bag items to sort.',
            ok = false,
        })
        return false
    end

    TriggerServerEvent('d8-autosort:executeSort', items, {
        mode = userPrefs.mode,
        categories = userPrefs.categories,
        excludes = userPrefs.excludes,
    })
    return true
end

local function setPanelOpen(open)
    panelOpen = open == true
    SetNuiFocus(panelOpen, panelOpen)
    SendNUIMessage({
        type = 'setPanelOpen',
        open = panelOpen,
        prefs = userPrefs,
        categories = D8AutoSort.GetCategories(),
        defaultExcludes = (Config and Config.ExcludeItems) or {},
    })
end

-- A restart while the filter panel is open must not leave the cursor stuck on screen.
AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() and panelOpen then
        panelOpen = false
        SetNuiFocus(false, false)
    end
end)

RegisterNetEvent('d8-autosort:sortSummary', function(data)
    if type(data) ~= 'table' then return end
    SendNUIMessage({
        type = 'toast',
        text = data.message or 'Sort complete.',
        ok = (tonumber(data.totalItems) or 0) > 0,
    })
end)

-- NUI Callbacks
RegisterNUICallback('closePanel', function(_, cb)
    setPanelOpen(false)
    cb({ ok = true })
end)

RegisterNUICallback('savePrefs', function(data, cb)
    if type(data) == 'table' then
        if data.mode == 'existing' or data.mode == 'category' or data.mode == 'both' then
            userPrefs.mode = data.mode
        end
        if data.protectedSlots ~= nil then
            userPrefs.protectedSlots = math.max(0, math.min(45, math.floor(tonumber(data.protectedSlots) or 0)))
        end
        if type(data.categories) == 'table' then
            for k, v in pairs(data.categories) do
                userPrefs.categories[k] = v == true
            end
        end
        if type(data.excludes) == 'table' then
            local clean = {}
            for _, item in ipairs(data.excludes) do
                if type(item) == 'string' and item ~= '' then
                    clean[#clean + 1] = item
                end
            end
            userPrefs.excludes = clean
        end
    end
    cb({ ok = true })
end)

RegisterNUICallback('sortNow', function(_, cb)
    setPanelOpen(false)
    executeSort()
    cb({ ok = true })
end)

-- Commands & Keybinds
RegisterCommand('sort', function()
    executeSort()
end, false)

RegisterCommand('sortui', function()
    setPanelOpen(not panelOpen)
end, false)

RegisterCommand('+d8_autosort_mod', function()
    shiftHeld = true
end, false)

RegisterCommand('-d8_autosort_mod', function()
    shiftHeld = false
end, false)

RegisterCommand('+d8_autosort', function()
    if IsNuiFocused() then return end
    if Config and Config.RequireShift ~= false and not shiftHeld then return end
    executeSort()
end, false)

RegisterKeyMapping('+d8_autosort_mod', 'Auto-sort modifier key (hold with sort key)', 'keyboard', (Config and Config.ModifierKey) or 'LSHIFT')
RegisterKeyMapping('+d8_autosort', 'Quick-sort bag into nearby containers', 'keyboard', (Config and Config.DefaultKey) or 'R')

exports('SortNow', function()
    return executeSort()
end)

exports('OpenFilterPanel', function()
    setPanelOpen(true)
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
