-- d8-radio shared helpers: block matching, station lookup and small math.

D8Radio = D8Radio or {}

local function lowerList(list)
    local out = {}
    if type(list) ~= 'table' then return out end
    for _, v in ipairs(list) do
        if type(v) == 'string' and v ~= '' then
            out[#out + 1] = v:lower()
        end
    end
    return out
end

-- True when a block name counts as a radio according to Config.
function D8Radio.IsRadioBlock(name)
    if type(name) ~= 'string' or name == '' then return false end
    local lower = name:lower()
    local cfg = Config or {}

    for _, ex in ipairs(lowerList(cfg.ExcludeBlockKeywords)) do
        if lower:find(ex, 1, true) then return false end
    end
    for _, exact in ipairs(lowerList(cfg.RadioBlockNames)) do
        if lower == exact then return true end
    end
    for _, kw in ipairs(lowerList(cfg.RadioBlockKeywords)) do
        if lower:find(kw, 1, true) then return true end
    end
    return false
end

function D8Radio.BlockKey(x, y, z)
    return string.format('block:%d:%d:%d', math.floor(x), math.floor(y), math.floor(z))
end

function D8Radio.VehicleKey(entityId)
    return string.format('vehicle:%d', math.floor(entityId))
end

function D8Radio.Clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function D8Radio.GetStations()
    local out = {}
    local list = (Config and Config.Stations) or {}
    for _, st in ipairs(list) do
        if type(st) == 'table' and type(st.id) == 'string' and type(st.url) == 'string' then
            out[#out + 1] = st
        end
    end
    return out
end

function D8Radio.FindStation(id)
    if type(id) ~= 'string' then return nil end
    for _, st in ipairs(D8Radio.GetStations()) do
        if st.id == id then return st end
    end
    return nil
end

function D8Radio.FirstStationId()
    local list = D8Radio.GetStations()
    return list[1] and list[1].id or nil
end

-- Station list as sent to the tuner page (no URLs needed there).
function D8Radio.StationMenu()
    local out = {}
    for _, st in ipairs(D8Radio.GetStations()) do
        out[#out + 1] = { id = st.id, name = st.name or st.id }
    end
    return out
end

function D8Radio.Dist3(a, b)
    local dx = (a.x or 0) - (b.x or 0)
    local dy = (a.y or 0) - (b.y or 0)
    local dz = (a.z or 0) - (b.z or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
