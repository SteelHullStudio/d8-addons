-- d8-sleep: the rules, without natives (the server uses them; tests run them on their own).
D8Sleep = {}

-- Is this hour a sleeping hour? The night wraps past midnight: 21 to 4 means 21:00 - 03:59.
function D8Sleep.IsNight(hour, from, untilHour)
    if from == untilHour then return false end
    if from < untilHour then return hour >= from and hour < untilHour end
    return hour >= from or hour < untilHour
end

-- How many must sleep: the share of the counted players, rounded up, at least 1.
function D8Sleep.Needed(players, share)
    if players <= 0 then return 1 end
    share = math.max(0, math.min(1, share or 0.5))
    local n = math.ceil(players * share - 1e-9)
    if n < 1 then n = 1 end
    if n > players then n = players end
    return n
end

-- The day and hour to wake up at: the next morning (a night that began in the evening ends on the next day).
function D8Sleep.WakeTime(day, hour, wakeHour)
    if hour >= 12 or hour >= wakeHour then return day + 1, wakeHour end
    return day, wakeHour
end

-- Does the blood moon block sleeping now? It runs (blood moon started), or tonight is a blood moon night.
function D8Sleep.BloodMoonNight(day, hour, running, bloodMoonDay)
    if running then return true end
    if bloodMoonDay == nil or bloodMoonDay <= 0 then return false end
    if hour >= 12 and day == bloodMoonDay then return true end
    if hour < 12 and day == bloodMoonDay + 1 then return true end
    return false
end

-- Is this block a bed? The game's names start with a prefix; helper blocks (creative menu variants) are not.
function D8Sleep.IsBed(name, prefixes, extra)
    if type(name) ~= 'string' then return false end
    for _, n in ipairs(extra or {}) do if n == name then return true end end
    if name:find('Helper', 1, true) then return false end
    for _, p in ipairs(prefixes or {}) do
        if name:sub(1, #p) == p then return true end
    end
    return false
end

-- Where the body goes on a bed: above the block, by kind (the mattress height in the game's models).
function D8Sleep.LieHeight(name)
    if name:sub(1, 7) == 'bedroll' then return 0.12 end
    return 0.65
end

-- Fills {placeholders} in a text.
function D8Sleep.Fill(text, values)
    return (tostring(text or ''):gsub('{(%w+)}', function(k)
        local v = values and values[k]
        if v == nil then return '{' .. k .. '}' end
        return tostring(v)
    end))
end
