-- d8-farming rules for the server and the client: reading the config, block keys, and which blocks are trays,
-- plants (a crop and its stage) and dead plants. Pure Lua.

D8Farming = D8Farming or {}
local F = D8Farming

function F.Cfg(key, default)
    local v = Config and Config[key]
    if v == nil then return default end
    return v
end

-- A value from a section of the config, such as F.Sub('Grow', 'StepMinutes', 30)
function F.Sub(section, key, default)
    local t = F.Cfg(section)
    if type(t) == 'table' and t[key] ~= nil then return t[key] end
    return default
end

function F.Key(x, y, z) return ('%d_%d_%d'):format(math.floor(x), math.floor(y), math.floor(z)) end

function F.Pos(key)
    local x, y, z = tostring(key):match('^(%-?%d+)_(%-?%d+)_(%-?%d+)$')
    if not x then return nil end
    return { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
end

function F.Region(x, z)
    local size = math.max(16, tonumber(F.Sub('Server', 'RegionSize', 128)) or 128)
    return ('r:%d_%d'):format(math.floor(x / size), math.floor(z / size))
end

-- The index is made again when the config table changes (a config.lua loaded later, a test)
local index, trays, madeFor = nil, nil, nil
local function make()
    local crops, list = F.Cfg('Crops', {}), F.Cfg('Trays', {})
    if index and madeFor == crops and trays.list == list then return end
    index, trays, madeFor = {}, { list = list }, crops
    for id, c in pairs(crops) do
        for i, name in ipairs(c.stages or {}) do index[name] = { crop = id, stage = i, ripe = i == #c.stages } end
        if c.dead and not index[c.dead] then index[c.dead] = { crop = id, dead = true } end
    end
    for _, name in ipairs(list) do trays[name] = true end
end

-- What a block is: { crop, stage, ripe } for a plant, { crop, dead = true } for a dead plant, or nil
function F.Plant(name)
    make()
    return name and index[name] or nil
end

function F.IsTray(name)
    make()
    return name ~= nil and trays[name] == true
end

-- Whether this block belongs to this crop (one of its stages or its dead plant)
function F.IsCropBlock(name, cropId)
    local c = F.Cfg('Crops', {})[cropId]
    if not c or not name then return false end
    if name == c.dead then return true end
    for _, s in ipairs(c.stages or {}) do if s == name then return true end end
    return false
end
