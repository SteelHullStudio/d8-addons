-- d8-weight server: the one place where carried weight is worked out. The player's game
-- only says "my inventory changed" (plus what it wears); the server then reads the
-- inventory itself with GetInventory, adds it up and applies the tier.

local NAME = GetCurrentResourceName()
local players = {}       -- source -> state
local gameWeights = {}   -- item -> game Weight property (false = none)
local orp = nil          -- { weights, default, max } while orp-inventory is used
local buffsMissing = false

local function cfg(name, default)
    local v = Config and Config[name]
    if v == nil then return default end
    return v
end

local function native(name) return rawget(_G, name) end

local function call(name, ...)
    local fn = native(name)
    if type(fn) ~= 'function' then return false, 'missing native ' .. name end
    local ok, a, b = pcall(fn, ...)
    if not ok then return false, tostring(a) end
    return a, b
end

local function notifyPlayer(source, text, kind)
    local fn = native('Notify')
    if type(fn) == 'function' then
        pcall(fn, source, text, { type = kind or 'info', seconds = 4 })
    else
        SendChatMessage(source, '[d8-weight] ' .. text)
    end
end

local function state(src)
    local st = players[src]
    if not st then
        st = { kg = 0, cap = cfg('BaseCapacity', 40), tier = 'light', last = -1e9, equipment = {}, rows = {}, hud = true }
        players[src] = st
    end
    return st
end

-- =============================================================================
-- Item weights
-- =============================================================================
local function gameWeight(item)
    if cfg('UseGameWeight', true) == false then return nil end
    local cached = gameWeights[item]
    if cached ~= nil then return cached or nil end
    local props = call('GetItemProperties', item)
    local w = type(props) == 'table' and tonumber(props.Weight) or nil
    gameWeights[item] = (w and w > 0) and w or false
    return gameWeights[item] or nil
end

local function itemKg(item)
    return (D8Weight.ItemKg(item, Config or {}, gameWeight, orp))
end

-- =============================================================================
-- orp-inventory (Outpost Roleplay) weights
-- =============================================================================
local function loadOrp()
    orp = nil
    if cfg('RespectOrpInventory', true) == false then return end
    local data, found = { weights = {} }, false
    for _, file in ipairs({ 'config.default.lua', 'config.lua' }) do
        local ok, text = pcall(LoadResourceFile, 'orp-inventory', file)
        if ok and type(text) == 'string' and text ~= '' then
            D8Weight.ParseOrpConfig(text, data)
            found = true
        end
    end
    if found then
        orp = data
        local n = 0
        for _ in pairs(data.weights) do n = n + 1 end
        print(('[d8-weight] using orp-inventory weights (%d items, default %s kg, max %s kg)')
            :format(n, tostring(data.default or 0.25), tostring(data.max or cfg('BaseCapacity', 40))))
    end
end

local function orpPresent()
    local ok, v = pcall(GetResourceMetadata, 'orp-inventory', 'version')
    return ok and v ~= nil and v ~= ''
end

-- =============================================================================
-- Tier effects
-- =============================================================================
local MOD_PREFIX = 'd8weight:'

local function clearEffects(src, st)
    if st.appliedMode == 'buff' and st.applied and D8Weight.BUFFS[st.applied] then
        call('RemovePlayerBuff', src, D8Weight.BUFFS[st.applied])
    elseif st.appliedMode == 'modifier' then
        call('ClearPlayerStatModifier', src, nil)
    end
    st.applied, st.appliedMode = nil, nil
end

local function mult(v)
    v = 1 + (tonumber(v) or 0)
    if v < 0 then v = 0 end
    if v > 10 then v = 10 end
    return v
end

local function applyModifiers(src, t)
    local map = {
        { 'walk', 'WalkSpeed', t.Walk },
        { 'crouch', 'CrouchSpeed', t.Walk },
        { 'run', 'RunSpeed', t.Run },
        { 'jump', 'JumpStrength', t.Jump },
        { 'staminause', 'StaminaLoss', t.StaminaUse },
        { 'staminaregen', 'StaminaChangeOT', t.StaminaRegen },
    }
    for _, m in ipairs(map) do
        if tonumber(m[3]) and tonumber(m[3]) ~= 0 then
            call('SetPlayerStatModifier', src, MOD_PREFIX .. m[1], m[2], mult(m[3]))
        end
    end
end

local function applyTier(src, st, tier)
    if st.applied == tier and st.appliedMode then return end
    clearEffects(src, st)
    local t = D8Weight.TierSettings(tier, Config)
    if not t then
        st.applied, st.appliedMode = tier, 'none'
        return
    end
    if cfg('Effect', 'buff') == 'buff' and not buffsMissing then
        local ok, why = call('AddPlayerBuff', src, D8Weight.BUFFS[tier])
        if ok then
            st.applied, st.appliedMode = tier, 'buff'
            return
        end
        if type(why) == 'string' and why:lower():find('unknown', 1, true) then
            buffsMissing = true
            print('[d8-weight] the weight buffs are not loaded (content); using stat modifiers instead: ' .. why)
        else
            -- Not in the world yet: try again on the next recalculation.
            return
        end
    end
    applyModifiers(src, t)
    st.applied, st.appliedMode = tier, 'modifier'
end

-- =============================================================================
-- Calculation
-- =============================================================================
local function buffSet(src)
    local wanted = cfg('CapacityBuffs', {})
    if type(wanted) ~= 'table' or next(wanted) == nil then return nil end
    local list = call('GetPlayerBuffs', src)
    if type(list) ~= 'table' then return nil end
    local set = {}
    for _, b in ipairs(list) do
        if type(b) == 'table' and b.name then set[b.name] = true end
    end
    return set
end

local function publish(src, st)
    local kg, cap = D8Weight.Round(st.kg, 1), D8Weight.Round(st.cap, 1)
    if st.sentKg == kg and st.sentCap == cap and st.sentTier == st.tier then return end
    st.sentKg, st.sentCap, st.sentTier = kg, cap, st.tier
    TriggerClientEvent('d8-weight:update', src, { kg = kg, cap = cap, tier = st.tier })
    TriggerEvent('d8-weight:changed', src, kg, cap, st.tier)
end

local function compute(src, st, items)
    local equipment = cfg('IncludeEquipment', true) ~= false and st.equipment or nil
    local kg, rows = D8Weight.Total(items, equipment, Config or {}, gameWeight, orp)
    local cap = D8Weight.Capacity({
        equipment = st.equipment,
        buffs = buffSet(src),
        carrySlots = st.carrySlots,
        orpMax = orp and orp.max or nil,
    }, Config or {})
    local tier = D8Weight.Tier(kg, cap, Config)
    local old = st.tier
    st.kg, st.cap, st.tier, st.rows = kg, cap, tier, rows
    applyTier(src, st, tier)
    if old ~= tier and cfg('NotifyOnTierChange', true) ~= false and st.computed then
        if tier == 'overloaded' then
            notifyPlayer(src, ('Overloaded: %.1f / %.0f kg'):format(kg, cap), 'error')
        elseif tier == 'heavy' then
            notifyPlayer(src, ('Heavy load: %.1f / %.0f kg'):format(kg, cap), 'info')
        else
            notifyPlayer(src, 'Your load is light again.', 'success')
        end
    end
    st.computed = true
    publish(src, st)
end

local schedule

local function run(src)
    local st = players[src]
    if not st then return end
    st.busy, st.busySince, st.last = true, GetGameTimer(), GetGameTimer()
    local ok, err = pcall(GetInventory, src, function(items, from)
        local cur = players[src]
        if cur ~= st then return end
        st.busy = false
        if type(items) == 'table' then
            local okc, e = pcall(compute, src, st, items)
            if not okc then print('[d8-weight] ' .. tostring(e)) end
        end
        if st.again then
            st.again = false
            schedule(src)
        end
    end)
    if not ok then
        st.busy = false
        print('[d8-weight] GetInventory: ' .. tostring(err))
    end
end

schedule = function(src)
    local st = players[src]
    if not st then return end
    local now = GetGameTimer()
    if st.busy and now - (st.busySince or now) < 10000 then
        st.again = true
        return
    end
    local wait = st.last + math.max(100, tonumber(cfg('RecalcMinMs', 750)) or 750) - now
    if wait > 0 then
        if not st.timer then
            st.timer = true
            SetTimeout(math.floor(wait), function()
                st.timer = false
                if players[src] == st then run(src) end
            end)
        end
        return
    end
    run(src)
end

local function recalcAll()
    for _, src in ipairs(GetPlayers()) do
        state(src)
        schedule(src)
    end
end

-- =============================================================================
-- Reports from the player's game
-- =============================================================================
local function cleanEquipment(eq)
    local out, n = {}, 0
    if type(eq) ~= 'table' then return out end
    for part, name in pairs(eq) do
        if type(part) == 'string' and #part <= 32 and type(name) == 'string' and #name <= 96
            and name:match('^[%w_%-%.:]+$') then
            out[part] = name
            n = n + 1
            if n >= 12 then break end
        end
    end
    return out
end

RegisterNetEvent('d8-weight:report', {
    rate = 4,
    burst = 8,
    maxBytes = 1536,
    args = { 'table' },
}, function(report)
    local source = source
    local st = state(source)
    st.equipment = cleanEquipment(report.equipment)
    local slots = tonumber(report.carrySlots)
    st.carrySlots = (slots and slots >= 0 and slots <= 500) and math.floor(slots) or nil
    schedule(source)
end)

-- =============================================================================
-- Lifecycle
-- =============================================================================
local function removeOurBuffs(src)
    for _, b in pairs(D8Weight.BUFFS) do call('RemovePlayerBuff', src, b) end
end

AddEventHandler('playerSpawned', function(player)
    local src = type(player) == 'table' and player.source or player
    if not src then return end
    local st = state(src)
    -- A buff from before (a restart, a crash) may still sit in the player's save.
    removeOurBuffs(src)
    st.applied, st.appliedMode, st.sentKg = nil, nil, nil
    schedule(src)
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then players[src] = nil end
end)

AddEventHandler('onResourceStart', function(name)
    if name == 'orp-inventory' then
        loadOrp()
        recalcAll()
        return
    end
    if name ~= NAME then return end
    if orpPresent() then loadOrp() end
    recalcAll()
end)

AddEventHandler('onResourceStop', function(name)
    if name == 'orp-inventory' and orp then
        orp = nil
        recalcAll()
        return
    end
    if name ~= NAME then return end
    -- Stat modifiers go by themselves; buffs live in the players' saves, so take them off.
    for src, st in pairs(players) do
        if st.appliedMode == 'buff' then removeOurBuffs(src) end
    end
end)

CreateThread(function()
    while true do
        local every = tonumber(cfg('FallbackSeconds', 60)) or 60
        if every <= 0 then
            Wait(60000)
        else
            Wait(math.max(10, every) * 1000)
            recalcAll()
        end
    end
end)

-- =============================================================================
-- Command
-- =============================================================================
RegisterCommand(cfg('Command', 'weight'), function(source)
    if not source or source <= 0 then return end
    local st = players[source]
    if not st or not st.computed then
        SendChatMessage(source, '[d8-weight] Not worked out yet; try again in a moment.')
        schedule(source)
        return
    end
    SendChatMessage(source, ('[d8-weight] %.1f / %.0f kg (%s)%s'):format(st.kg, st.cap, st.tier,
        orp and ', orp-inventory weights' or ''))
    if st.carrySlots then
        SendChatMessage(source, ('[d8-weight] Game carry slots: %d'):format(st.carrySlots))
    end
    for i = 1, math.min(5, #st.rows) do
        local r = st.rows[i]
        SendChatMessage(source, ('  %s x%d  %.1f kg  (%s)'):format(r.name, r.count, r.kg, r.where))
    end
end, { help = 'Your carried weight and the heaviest things you carry' })

-- =============================================================================
-- Exports
-- =============================================================================
exports('GetCarriedWeight', function(src)
    local st = players[tonumber(src) or -1]
    return st and D8Weight.Round(st.kg, 2) or 0
end)

exports('GetCapacity', function(src)
    local st = players[tonumber(src) or -1]
    return st and D8Weight.Round(st.cap, 2) or cfg('BaseCapacity', 40)
end)

exports('GetWeightTier', function(src)
    local st = players[tonumber(src) or -1]
    return st and st.tier or 'light'
end)

exports('GetItemWeight', function(item)
    if type(item) ~= 'string' then return 0 end
    return itemKg(item)
end)

exports('Refresh', function(src)
    src = tonumber(src)
    if src and players[src] then schedule(src) end
end)

-- Hide or show the readout for one player (-1 = everyone). by: your resource name, so
-- several resources can hide it at once; it shows again when every one of them shows it.
exports('SetHudVisible', function(src, visible, by)
    if type(by) ~= 'string' or by == '' then
        local fn = native('GetInvokingResource')
        local ok, name = false, nil
        if type(fn) == 'function' then ok, name = pcall(fn) end
        by = (ok and type(name) == 'string' and name ~= '') and name or 'server'
    end
    TriggerClientEvent('d8-weight:hud', tonumber(src) or -1, visible ~= false, by)
end)
