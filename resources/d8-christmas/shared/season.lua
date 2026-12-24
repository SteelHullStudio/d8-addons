-- d8-christmas: the calendar. Everything here only looks at the month and the day, so the season comes round by itself
-- every year. No natives in this file: content scripts, the server and the tests use it too.
D8Xmas = D8Xmas or {}

-- '12-01' becomes 1201. nil when it is not a date.
function D8Xmas.Date(text)
    local m, d = tostring(text or ''):match('^(%d%d?)%-(%d%d?)$')
    m, d = tonumber(m), tonumber(d)
    if not m or m < 1 or m > 12 or d < 1 or d > 31 then return nil end
    return m * 100 + d
end

-- Is this day between from and to (both count)? The season may run past New Year.
function D8Xmas.Between(date, from, to)
    if not date or not from or not to then return false end
    if from <= to then return date >= from and date <= to end
    return date >= from or date <= to
end

-- What kind of day it is: advent, eve, christmas, holidays, lastday, newyear, after.
function D8Xmas.Phase(date)
    if date == 1224 then return 'eve' end
    if date == 1225 or date == 1226 then return 'christmas' end
    if date == 1231 then return 'lastday' end
    if date == 101 then return 'newyear' end
    if date > 1226 then return 'holidays' end
    if date < 700 then return 'after' end
    return 'advent'
end

local LENGTH = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

-- Nights to sleep until 25 December (0 on the day itself, counted into next year after it).
function D8Xmas.DaysToGo(month, day)
    local function ofYear(m, d)
        for i = 1, m - 1 do d = d + LENGTH[i] end
        return d
    end
    local left = ofYear(12, 25) - ofYear(month, day)
    return left >= 0 and left or left + 365
end

-- The day by the server's clock, moved by Season.Hours for a server that stands in another time zone.
function D8Xmas.Now(season)
    local t = os.time() + math.floor((tonumber(season and season.Hours) or 0) * 3600)
    local d = os.date('*t', t)
    return { month = d.month, day = d.day, hour = d.hour, min = d.min, date = d.month * 100 + d.day }
end

-- Is it Christmas here? force is 'auto' (by date), 'on' or 'off'.
function D8Xmas.Active(season, now, force)
    if force == 'on' then return true end
    if force == 'off' then return false end
    season = season or {}
    return D8Xmas.Between(now.date, D8Xmas.Date(season.From) or 1201, D8Xmas.Date(season.To) or 106)
end

-- Puts words into a text: Fill('Hi {name}', { name = 'Ann' }).
function D8Xmas.Fill(text, words)
    return (tostring(text or ''):gsub('{(%w+)}', function(k)
        local v = words[k]
        if v == nil then return '' end
        return tostring(v)
    end))
end
