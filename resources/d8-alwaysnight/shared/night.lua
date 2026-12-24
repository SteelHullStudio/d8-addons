-- d8-alwaysnight shared helpers: plain functions without natives, so the tests can run them.
D8Night = {}

function D8Night.Fill(text, values)
    return (tostring(text or ''):gsub('{(%w+)}', function(k)
        local v = values and values[k]
        if v == nil then return '{' .. k .. '}' end
        return tostring(v)
    end))
end

-- The table for SetAtmosphereOverrides: the night held (when asked) and the darkness of a level.
function D8Night.Atmosphere(level, holdNight)
    local o = {}
    if holdNight then o.allTime = 'night' end
    if type(level) == 'table' then
        if type(level.fogDensity) == 'number' then o.fogDensity = level.fogDensity end
        if type(level.fogHeight) == 'number' then o.fogHeight = level.fogHeight end
        if type(level.fogColor) == 'table' then
            local c = level.fogColor
            o.fogColor = { c[1] or c.r or 0, c[2] or c.g or 0, c[3] or c.b or 0 }
        end
        if type(level.cloudCoverage) == 'number' then o.cloudCoverage = level.cloudCoverage end
    end
    return o
end

function D8Night.Levels(darkness)
    local names = {}
    local name = nil
    for name in pairs(darkness or {}) do names[#names + 1] = name end
    table.sort(names)
    return names
end
