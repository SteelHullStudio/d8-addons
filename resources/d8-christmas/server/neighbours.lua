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
Xmas.part('snow', {
    missing = function()
        if not started('d8-weather') then return 'needs d8-weather' end
        if not export('d8-weather', 'WhiteChristmas') then return 'needs a newer d8-weather' end
    end,
    start = function()
        local f = export('d8-weather', 'WhiteChristmas')
        if f then f(true) end
    end,
    stop = function()
        local f = export('d8-weather', 'WhiteChristmas')
        if f then f(false) end
    end,
})

-- ---------------------------------------------------------------------------------------------------------------
-- Carols: d8-radio
-- ---------------------------------------------------------------------------------------------------------------
local playing = nil

Xmas.part('music', {
    missing = function()
        if not started('d8-radio') then return 'needs d8-radio' end
        if not export('d8-radio', 'PlayOnSpeakers') then return 'needs d8-radio 0.2.0' end
    end,
    start = function()
        local f = export('d8-radio', 'PlayOnSpeakers')
        local m = Config.Music or {}
        if f then
            local ok, id = f({ list = m.List or 'carols', volume = tonumber(m.Volume) or 0.5, shuffle = m.Shuffle ~= false })
            if ok then playing = id end
        end
    end,
    stop = function()
        local f = export('d8-radio', 'StopOnSpeakers')
        if f and playing ~= nil then f(playing) end
        playing = nil
    end,
})
