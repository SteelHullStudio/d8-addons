-- d8-christmas server: what other resources do better. Snow is asked from d8-weather and carols from d8-radio, through
-- their exports. Each is looked up first: without them, or with an older version, the part stays off and says why.

local function started(name)
    local f = Xmas.native('GetResourceState')
    if not f then return false end
    local ok, st = pcall(f, name)
    return ok and st == 'started'
end

-- The export fn of another resource as a function that can be called, or nil.
local function export(name, fn)
    if not started(name) then return nil end
    local ok, found = pcall(function()
        local e = exports[name]
        return e and e[fn] ~= nil
    end)
    if not ok or not found then return nil end
    return function(...)
        local args = { ... }
        return pcall(function()
            local e = exports[name]
            return e[fn](e, table.unpack(args))
        end)
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Snow: d8-weather
-- ---------------------------------------------------------------------------------------------------------------
-- WhiteChristmas lets it snow and lays the snow; SetWhiteChristmas only lays it.
local function snow()
    local falls, lies = export('d8-weather', 'WhiteChristmas'), export('d8-weather', 'SetWhiteChristmas')
    if Config.Snow and Config.Snow.Falling == false then return lies end
    return falls or lies
end

local function lights(on)
    local f = export('d8-weather', 'Aurora')
    if f then f(on, { owner = GetCurrentResourceName() }) end
end

-- northern lights on Christmas Eve and New Year's Eve
local function sky()
    lights((Config.Snow or {}).NorthernLights ~= false and (Xmas.phase == 'eve' or Xmas.phase == 'lastday'))
end

-- Calls f and says in the log when it goes wrong, instead of a part that is silently off.
local function ask(what, f, ...)
    local ok, result = f(...)
    if not ok then Xmas.once('ask ' .. what, ('%s: %s'):format(what, tostring(result))) end
    return ok, result
end

Xmas.part('snow', {
    with = 'd8-weather',
    missing = function()
        if not started('d8-weather') then return 'needs d8-weather' end
        if not snow() then return 'needs a newer d8-weather' end
    end,
    start = function()
        local f, c = snow(), Config.Snow or {}
        if f then
            ask('snow, d8-weather', f, true, { amount = tonumber(c.Amount) or 1, melt = tonumber(c.Melt) or 120, heavy = tonumber(c.Heavy) or 0.6, owner = GetCurrentResourceName() })
        end
        sky()
    end,
    phase = sky,
    stop = function()
        local f = snow()
        if f then f(false, { owner = GetCurrentResourceName() }) end
        lights(false)
    end,
})

-- ---------------------------------------------------------------------------------------------------------------
-- Carols: d8-radio
-- ---------------------------------------------------------------------------------------------------------------
local playing = nil

local function play()
    local f = export('d8-radio', 'PlayOnSpeakers')
    local m = Config.Music or {}
    if not f then return end
    local newYear = (Xmas.phase == 'newyear') and (m.NewYear or 'newyear')
    local ok, id = ask('music, d8-radio', f, {
        list = newYear or m.List or 'christmas', volume = tonumber(m.Volume) or 0.5, shuffle = m.Shuffle ~= false,
        from = m.From, to = m.To, resource = GetCurrentResourceName(), id = 'd8-christmas',
    })
    if ok then playing = id end
end

Xmas.part('music', {
    with = 'd8-radio',
    missing = function()
        if not started('d8-radio') then return 'needs d8-radio' end
        if not export('d8-radio', 'PlayOnSpeakers') then return 'needs d8-radio 0.2.0' end
    end,
    start = play,
    phase = play,          -- the song of New Year's Eve takes over at midnight
    stop = function()
        local f = export('d8-radio', 'StopOnSpeakers')
        if f and playing ~= nil then f(playing) end
        playing = nil
    end,
})
