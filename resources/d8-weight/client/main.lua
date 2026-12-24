-- d8-weight client: tells the server when the inventory changed (with what is worn,
-- which the server cannot read itself) and draws the kg / capacity readout.

local pending = false
local hiddenBy = {}       -- reason -> true; the readout shows when this is empty
local last = nil          -- last { kg, cap, tier } from the server

local function hudCfg()
    return (Config and Config.Hud) or {}
end

local function wornItems()
    local ok, inv = pcall(GetLocalInventory)
    if not ok or type(inv) ~= 'table' or type(inv.equipment) ~= 'table' then return {} end
    local out = {}
    for part, slot in pairs(inv.equipment) do
        if type(slot) == 'table' and type(slot.name) == 'string' and slot.name ~= '' then
            out[part] = slot.name
        end
    end
    return out
end

-- The game's own carry capacity in bag slots (Day8Core Wave 3A GetLocalPlayerCVar).
local function carrySlots()
    local slots = Config and Config.GameCarrySlots
    if type(slots) ~= 'table' or slots.Enabled == false then return nil end
    local fn = rawget(_G, 'GetLocalPlayerCVar')
    if type(fn) ~= 'function' then return nil end
    local ok, v = pcall(fn, '_carrycapacity')
    if ok and type(v) == 'number' and v > 0 then return math.floor(v) end
    return nil
end

local function report()
    pending = false
    TriggerServerEvent('d8-weight:report', {
        equipment = wornItems(),
        carrySlots = carrySlots(),
    })
end

local function markDirty()
    if pending then return end
    pending = true
    SetTimeout(600, report)
end

AddEventHandler('inventoryChanged', markDirty)

-- =============================================================================
-- Readout
-- =============================================================================
local function visible()
    if hudCfg().Enabled == false then return false end
    return next(hiddenBy) == nil
end

local function render()
    if not last then return end
    local show = visible() and (hudCfg().ShowWhenLight ~= false or last.tier ~= 'light')
    SendNUIMessage({
        type = 'weight',
        show = show,
        kg = last.kg,
        cap = last.cap,
        tier = last.tier,
        position = hudCfg().Position or 'bottom-right',
    })
end

RegisterNetEvent('d8-weight:update', function(data)
    if type(data) ~= 'table' then return end
    last = { kg = tonumber(data.kg) or 0, cap = tonumber(data.cap) or 1, tier = tostring(data.tier or 'light') }
    render()
end)

local function setHidden(reason, hidden)
    reason = tostring(reason or 'unknown')
    hiddenBy[reason] = hidden and true or nil
    render()
end

RegisterNetEvent('d8-weight:hud', function(show, by)
    setHidden(by or 'server', show == false)
end)

-- A resource that hid the readout and then stopped (or restarted) cannot show it again: its request goes with it.
AddEventHandler('onClientResourceStop', function(name)
    if name ~= GetCurrentResourceName() and hiddenBy[name] then setHidden(name, false) end
end)

RegisterCommand('weighthud', function()
    setHidden('player', not hiddenBy.player)
end, false)

-- =============================================================================
-- Client exports
-- =============================================================================
-- exports['d8-weight']:SetHudVisible(false, 'my-resource')
exports('SetHudVisible', function(show, by)
    setHidden(by or 'client', show == false)
end)

exports('GetCarriedWeight', function()
    return last and last.kg or 0
end)

exports('GetCapacity', function()
    return last and last.cap or ((Config and Config.BaseCapacity) or 40)
end)

exports('GetWeightTier', function()
    return last and last.tier or 'light'
end)

CreateThread(function()
    Wait(2500)
    report()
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
