-- d8-concrete shared rules: which blocks are concrete, wet stand-ins, cure stages
-- and formatting. Pure Lua (no natives), used by the server and the client.

D8Concrete = D8Concrete or {}

local DEFAULT_STAGES = {
    { at = 0.0, strength = 0.25, label = 'Wet', paint = 'Concrete_dark_grey' },
    { at = 0.35, strength = 0.5, label = 'Setting', paint = 'Concrete_grey' },
    { at = 0.7, strength = 0.8, label = 'Hardening', paint = 'Concrete_grey' },
    { at = 1.0, strength = 1.0, label = 'Cured' },
}

function D8Concrete.Cfg(key, default)
    local v = Config and Config[key]
    if v == nil then return default end
    return v
end

function D8Concrete.Sub(section, key, default)
    local s = Config and Config[section]
    if type(s) ~= 'table' or s[key] == nil then return default end
    return s[key]
end

function D8Concrete.Clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

--- 'concreteShapes' for 'concreteShapes:cube', nil for a block that is not a shape.
function D8Concrete.FamilyOf(name)
    if type(name) ~= 'string' then return nil end
    return name:match('^([^:]+):')
end

local function lowerSet(list)
    local set = {}
    if type(list) == 'table' then
        for _, v in ipairs(list) do
            if type(v) == 'string' and v ~= '' then set[v:lower()] = true end
        end
    end
    return set
end

local cache = { matches = {}, sig = nil }

local function rulesSig()
    return tostring(Config and Config.Families) .. tostring(Config and Config.Blocks)
        .. tostring(Config and Config.Keywords) .. tostring(Config and Config.Exclude)
        .. tostring(Config and Config.WetStandIns)
end

local function prepared()
    local sig = rulesSig()
    if cache.sig ~= sig then
        cache.sig = sig
        cache.matches = {}
        cache.families = lowerSet(D8Concrete.Cfg('Families', { 'concreteShapes' }))
        cache.blocks = lowerSet(D8Concrete.Cfg('Blocks', {}))
        cache.keywords = {}
        for k in pairs(lowerSet(D8Concrete.Cfg('Keywords', {}))) do cache.keywords[#cache.keywords + 1] = k end
        cache.exclude = {}
        for k in pairs(lowerSet(D8Concrete.Cfg('Exclude', { 'destroyed', 'pallet', 'terr' }))) do cache.exclude[#cache.exclude + 1] = k end
        cache.wet = {}
        cache.wetValues = {}
        local wet = D8Concrete.Cfg('WetStandIns', {})
        if type(wet) == 'table' then
            for from, to in pairs(wet) do
                if type(from) == 'string' and type(to) == 'string' and from ~= '' and to ~= '' then
                    cache.wet[from:lower()] = to
                    cache.wetValues[to:lower()] = true
                end
            end
        end
    end
    return cache
end

--- True when a wet stand-in (block or family) has this name.
function D8Concrete.IsWetStandIn(name)
    if type(name) ~= 'string' or name == '' then return false end
    local c = prepared()
    local lower = name:lower()
    if c.wetValues[lower] then return true end
    local fam = D8Concrete.FamilyOf(lower)
    return fam ~= nil and c.wetValues[fam] == true
end

--- True when a block of this name cures (and is not a wet stand-in itself).
function D8Concrete.IsConcrete(name)
    if type(name) ~= 'string' or name == '' or name == 'air' then return false end
    local c = prepared()
    local hit = c.matches[name]
    if hit ~= nil then return hit end
    local lower = name:lower()
    local result = false
    if not D8Concrete.IsWetStandIn(name) then
        local fam = D8Concrete.FamilyOf(lower)
        if (fam and c.families[fam]) or c.blocks[lower] then
            result = true
        else
            for _, k in ipairs(c.keywords) do
                if lower:find(k, 1, true) then result = true break end
            end
        end
        if result then
            for _, ex in ipairs(c.exclude) do
                if lower:find(ex, 1, true) then result = false break end
            end
        end
    end
    c.matches[name] = result
    return result
end

--- The wet stand-in block name for a concrete block, or nil when none is configured.
--- A family maps to a family (the shape is kept); an exact block maps to a block.
function D8Concrete.WetFor(name)
    if type(name) ~= 'string' then return nil end
    local c = prepared()
    local exact = c.wet[name:lower()]
    if exact then return exact end
    local fam = D8Concrete.FamilyOf(name)
    if fam then
        local to = c.wet[fam:lower()]
        if to then
            if to:find(':', 1, true) then return to end
            return to .. name:sub(#fam + 1)
        end
    end
    return nil
end

--- The configured stages, checked: sorted by 'at', first at 0, last at 1 with strength 1.
function D8Concrete.Stages()
    local raw = D8Concrete.Cfg('Stages', DEFAULT_STAGES)
    if cache.stagesRaw == raw and cache.stages then return cache.stages end
    local list = {}
    if type(raw) == 'table' then
        for _, s in ipairs(raw) do
            if type(s) == 'table' and tonumber(s.at) then
                list[#list + 1] = {
                    at = D8Concrete.Clamp(s.at, 0, 1),
                    strength = D8Concrete.Clamp(s.strength or 1, 0.01, 1),
                    label = type(s.label) == 'string' and s.label or ('Stage ' .. (#list + 1)),
                    paint = (type(s.paint) == 'string' or type(s.paint) == 'number') and s.paint or nil,
                }
            end
        end
    end
    table.sort(list, function(a, b) return a.at < b.at end)
    if #list < 2 or list[1].at ~= 0 or list[#list].at ~= 1 then list = DEFAULT_STAGES end
    list[#list].strength = 1
    cache.stagesRaw = raw
    cache.stages = list
    return list
end

--- Index of the stage a cure progress (0..1) is in.
function D8Concrete.StageIndex(progress)
    local stages = D8Concrete.Stages()
    local p = tonumber(progress) or 0
    local idx = 1
    for i, s in ipairs(stages) do
        if p >= s.at - 1e-9 then idx = i end
    end
    return idx
end

--- The cure progress (0..1) at which the stage after `index` starts, or nil for the last stage.
function D8Concrete.NextStageAt(index)
    local stages = D8Concrete.Stages()
    local nxt = stages[index + 1]
    return nxt and nxt.at or nil
end

--- '5h 20m' for in-game minutes.
function D8Concrete.FormatMinutes(minutes)
    local m = math.max(0, math.floor((tonumber(minutes) or 0) + 0.5))
    if m <= 0 then return 'now' end
    local h = math.floor(m / 60)
    local rest = m % 60
    if h >= 24 then
        local d = math.floor(h / 24)
        return string.format('%dd %dh', d, h % 24)
    elseif h > 0 then
        return string.format('%dh %02dm', h, rest)
    end
    return string.format('%dm', rest)
end

--- 'Concrete - Cube' for 'concreteShapes:cube'.
function D8Concrete.PrettyName(name)
    if type(name) ~= 'string' or name == '' then return 'Concrete' end
    local fam, shape = name:match('^([^:]+):(.+)$')
    local base = fam or name
    base = base:gsub('Shapes$', ''):gsub('Master$', '')
    base = base:gsub('(%l)(%u)', '%1 %2')
    base = base:sub(1, 1):upper() .. base:sub(2)
    if shape then
        shape = shape:gsub('(%l)(%u)', '%1 %2')
        shape = shape:sub(1, 1):upper() .. shape:sub(2)
        return base .. ' - ' .. shape
    end
    return base
end

--- Stable position key.
function D8Concrete.Key(x, y, z)
    return math.floor(x) .. ',' .. math.floor(y) .. ',' .. math.floor(z)
end
