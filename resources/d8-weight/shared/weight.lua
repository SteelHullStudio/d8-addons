-- d8-weight shared helpers: item weights, totals, capacity and tiers.
-- Pure functions over plain tables, so the server can use them and they can be
-- checked outside the game.

D8Weight = D8Weight or {}

D8Weight.BUFFS = {
    heavy = 'buffD8WeightHeavy',
    overloaded = 'buffD8WeightOverloaded',
}

local function lower(s)
    return type(s) == 'string' and s:lower() or ''
end

local function num(v, default)
    v = tonumber(v)
    if v == nil or v ~= v or v == math.huge or v == -math.huge then return default end
    return v
end

function D8Weight.Round(v, places)
    local m = 10 ^ (places or 1)
    return math.floor((tonumber(v) or 0) * m + 0.5) / m
end

-- Lower-cased lookups built once per config table (cfg tables do not change while running).
local prepared = setmetatable({}, { __mode = 'k' })

local function prepare(cfg)
    local p = prepared[cfg]
    if p then return p end
    p = { items = {}, groups = {}, classes = {} }
    for name, kg in pairs(cfg.ItemWeights or {}) do
        if type(name) == 'string' and tonumber(kg) then p.items[name:lower()] = tonumber(kg) end
    end
    for _, g in ipairs(cfg.GroupWeights or {}) do
        if type(g) == 'table' and type(g.match) == 'string' and g.match ~= '' and tonumber(g.kg) then
            p.groups[#p.groups + 1] = { match = g.match:lower(), kg = tonumber(g.kg) }
        end
    end
    for prefix, kg in pairs(cfg.ClassWeights or {}) do
        if type(prefix) == 'string' and prefix ~= '' and tonumber(kg) then
            p.classes[#p.classes + 1] = { prefix = prefix:lower(), kg = tonumber(kg) }
        end
    end
    -- Longest prefix first, so 'drug' never loses to a shorter 'dr'.
    table.sort(p.classes, function(a, b)
        if #a.prefix ~= #b.prefix then return #a.prefix > #b.prefix end
        return a.prefix < b.prefix
    end)
    prepared[cfg] = p
    return p
end

-- The class prefix an item name falls in, or nil.
function D8Weight.ClassOf(name, cfg)
    local low = lower(name)
    for _, c in ipairs(prepare(cfg or {}).classes) do
        if low:sub(1, #c.prefix) == c.prefix then return c.prefix end
    end
    return nil
end

-- Weight of one unit of an item in kg, and where it came from.
-- gameWeight(name) may return the game's own Weight property (or nil).
-- orp = { weights = {}, default = n } replaces the whole lookup (orp-inventory's numbers).
function D8Weight.ItemKg(name, cfg, gameWeight, orp)
    cfg = cfg or {}
    if type(name) ~= 'string' or name == '' then return 0, 'none' end
    if orp then
        local w = orp.weights and orp.weights[name]
        if tonumber(w) then return math.max(0, tonumber(w)), 'orp' end
        return math.max(0, num(orp.default, 0.25)), 'orp-default'
    end
    local p = prepare(cfg)
    local low = name:lower()
    local exact = p.items[low]
    if exact then return math.max(0, exact), 'item' end
    for _, g in ipairs(p.groups) do
        if low:find(g.match, 1, true) then return math.max(0, g.kg), 'group' end
    end
    if cfg.UseGameWeight ~= false and type(gameWeight) == 'function' then
        local gw = num(gameWeight(name), 0)
        if gw > 0 then
            local kg = gw * num(cfg.GameWeightScale, 0.1)
            return math.min(kg, num(cfg.GameWeightMaxKg, 20)), 'game'
        end
    end
    for _, c in ipairs(p.classes) do
        if low:sub(1, #c.prefix) == c.prefix then return math.max(0, c.kg), 'class' end
    end
    return math.max(0, num(cfg.DefaultItemKg, 0.5)), 'default'
end

-- Total of a list of stacks { name, count } plus worn items { part = name }.
-- Returns kg and a list of { name, count, kg, where } (heaviest first) for /weight.
function D8Weight.Total(items, equipment, cfg, gameWeight, orp)
    cfg = cfg or {}
    local total, rows = 0, {}
    for _, it in ipairs(type(items) == 'table' and items or {}) do
        if type(it) == 'table' and type(it.name) == 'string' then
            local count = math.max(0, math.floor(num(it.count, 1)))
            if count > 0 then
                local unit = D8Weight.ItemKg(it.name, cfg, gameWeight, orp)
                local kg = unit * count
                total = total + kg
                rows[#rows + 1] = { name = it.name, count = count, kg = kg, where = it.where or 'bag' }
            end
        end
    end
    if cfg.IncludeEquipment ~= false and type(equipment) == 'table' then
        local factor = orp and 1 or math.max(0, num(cfg.EquipmentFactor, 0.5))
        for part, name in pairs(equipment) do
            if type(name) == 'string' and name ~= '' then
                local kg = D8Weight.ItemKg(name, cfg, gameWeight, orp) * factor
                total = total + kg
                rows[#rows + 1] = { name = name, count = 1, kg = kg, where = 'worn:' .. tostring(part) }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.kg ~= b.kg then return a.kg > b.kg end
        return a.name < b.name
    end)
    return total, rows
end

-- Capacity in kg. ctx = { equipment = { part = name }, buffs = { name = true }, carrySlots = n|nil, orpMax = n|nil }
function D8Weight.Capacity(ctx, cfg)
    cfg = cfg or {}
    ctx = ctx or {}
    local cap = num(ctx.orpMax, nil) or num(cfg.BaseCapacity, 40)
    local parts = cfg.CapacityByPart or {}
    local items = cfg.CapacityItems or {}
    for part, name in pairs(type(ctx.equipment) == 'table' and ctx.equipment or {}) do
        if type(name) == 'string' and name ~= '' then
            cap = cap + num(parts[part], 0) + num(items[name], 0)
        end
    end
    for buff, kg in pairs(cfg.CapacityBuffs or {}) do
        if ctx.buffs and ctx.buffs[buff] then cap = cap + num(kg, 0) end
    end
    local slots = cfg.GameCarrySlots
    local carry = num(ctx.carrySlots, nil)
    if type(slots) == 'table' and slots.Enabled ~= false and carry then
        local bonus = (carry - num(slots.BaseSlots, 32)) * num(slots.KgPerSlot, 0.75)
        local maxBonus = num(slots.MaxBonus, 40)
        if bonus > maxBonus then bonus = maxBonus end
        if bonus < -maxBonus then bonus = -maxBonus end
        cap = cap + bonus
    end
    return math.max(1, math.min(cap, num(cfg.MaxCapacity, 200)))
end

-- 'light' | 'heavy' | 'overloaded'
function D8Weight.Tier(kg, cap, cfg)
    local tiers = (cfg and cfg.Tiers) or {}
    local ratio = num(kg, 0) / math.max(1, num(cap, 1))
    local over = tiers.Overloaded and num(tiers.Overloaded.At, 1.0) or 1.0
    local heavy = tiers.Heavy and num(tiers.Heavy.At, 0.8) or 0.8
    if tiers.Overloaded ~= false and ratio > over then return 'overloaded' end
    if tiers.Heavy ~= false and ratio > heavy then return 'heavy' end
    return 'light'
end

-- The tier's settings table (Config.Tiers.Heavy / .Overloaded), or nil for light.
function D8Weight.TierSettings(tier, cfg)
    local tiers = (cfg and cfg.Tiers) or {}
    if tier == 'heavy' then return tiers.Heavy end
    if tier == 'overloaded' then return tiers.Overloaded end
    return nil
end

-- Reads the numbers orp-inventory's config file sets: Weights, DefaultItemWeight, MaxWeight.
-- Lua cannot run another resource's file here, so this reads the plain assignments
-- (`name = 1.5` inside `Weights = { ... }` and `Config.Weights.name = 1.5`).
-- Returns { weights = {}, default = n|nil, max = n|nil }.
function D8Weight.ParseOrpConfig(text, into)
    local out = into or { weights = {} }
    out.weights = out.weights or {}
    if type(text) ~= 'string' then return out end
    -- strip comments
    text = text:gsub('%-%-%[%[.-%]%]', ''):gsub('%-%-[^\n]*', '')

    local d = text:match('DefaultItemWeight%s*=%s*([%d%.]+)')
    if d then out.default = tonumber(d) end
    local m = text:match('[^%w_]MaxWeight%s*=%s*([%d%.]+)') or text:match('^MaxWeight%s*=%s*([%d%.]+)')
    if m then out.max = tonumber(m) end

    local s, e = text:find('Weights%s*=%s*{')
    if s then
        local depth, i, body_start = 1, e + 1, e + 1
        while i <= #text and depth > 0 do
            local c = text:sub(i, i)
            if c == '{' then depth = depth + 1 elseif c == '}' then depth = depth - 1 end
            i = i + 1
        end
        local body = text:sub(body_start, i - 2)
        for name, v in body:gmatch('([%a_][%w_]*)%s*=%s*([%d%.]+)') do
            out.weights[name] = tonumber(v)
        end
        for name, v in body:gmatch('%[%s*[\'"]([^\'"]+)[\'"]%s*%]%s*=%s*([%d%.]+)') do
            out.weights[name] = tonumber(v)
        end
    end
    for name, v in text:gmatch('Config%.Weights%.([%a_][%w_]*)%s*=%s*([%d%.]+)') do
        out.weights[name] = tonumber(v)
    end
    for name, v in text:gmatch('Config%.Weights%[%s*[\'"]([^\'"]+)[\'"]%s*%]%s*=%s*([%d%.]+)') do
        out.weights[name] = tonumber(v)
    end
    local cd = text:match('Config%.DefaultItemWeight%s*=%s*([%d%.]+)')
    if cd then out.default = tonumber(cd) end
    local cm = text:match('Config%.MaxWeight%s*=%s*([%d%.]+)')
    if cm then out.max = tonumber(cm) end
    return out
end
