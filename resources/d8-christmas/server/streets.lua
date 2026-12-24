-- d8-christmas server: the lights in the streets. The players' games work out by themselves what hangs where; the server
-- only says when they go on and off, by the clock of the world.
local told = nil

function Xmas.night()
    local c = Config.Lights or {}
    local _, hour = GetWorldTime()
    return c.Always == true or D8Xmas.StreetNight(tonumber(hour) or 0, tonumber(c.From) or 20, tonumber(c.To) or 6)
end

local function state()
    if not Xmas.on('lights') then return 'gone' end
    return Xmas.night() and 'on' or 'off'
end

-- the last days before Christmas, and Christmas itself: a little more
local function more()
    local date = (Xmas.now or D8Xmas.Now(Config.Season)).date
    return date >= 1218 and date <= 1226
end

local function tell(src)
    local c = Config.Lights or {}
    TriggerClientEvent('d8-christmas:streets', src, state(), more(), tonumber(c.Distance) or 100, tonumber(c.Most) or 90, c.RealLight ~= false)
end

local function look()
    local is = state() .. (more() and '+' or '')
    if is == told then return end
    told = is
    tell(-1)
end

RegisterNetEvent('d8-christmas:streetsHello', { rate = 1, burst = 3 }, function() tell(source) end)

Xmas.part('lights', {
    missing = function() if not Xmas.native('AddLightFigure') then return 'needs Day8Core 0.7.235' end end,
    start = look,
    stop = look,
})

CreateThread(function()
    while true do
        Wait(3000)
        if Xmas.on('lights') then look() end
    end
end)
