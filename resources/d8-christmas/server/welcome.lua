-- d8-christmas server: the greeting for who joins, and the short tunes.

-- Plays one of our tunes for a player, unless they asked for quiet.
function Xmas.jingle(src, name, always)
    if not always and (not Xmas.on('jingles') or Xmas.quiet(src)) then return end
    TriggerClientEvent('d8-christmas:jingle', src, name, tonumber(Config.Jingles and Config.Jingles.Volume) or 0.5)
end

local function greet(src)
    local w = Config.Welcome or {}
    local words = Xmas.words(src)
    TriggerClientEvent('d8-christmas:welcome', src, {
        title = D8Xmas.Fill(w.Title and w.Title[Xmas.phase] or 'Merry Christmas, {name}!', words),
        text = D8Xmas.Fill(w.Text and w.Text[Xmas.phase] or '', words),
        seconds = tonumber(w.Seconds) or 9,
        top = tonumber(w.Top) or 22,
    })
end

Xmas.part('welcome', { try = greet })

local JOINED = { JoinMultiplayer = true, EnterMultiplayer = true, NewGame = true, LoadedGame = true }

AddEventHandler('playerSpawned', function(player, how)
    if not JOINED[how] then return end
    local src = type(player) == 'table' and player.source or player
    CreateThread(function()
        Wait(7000)          -- the world is still coming in
        if not GetPlayer(src) then return end
        if Xmas.on('welcome') then greet(src) end
        if Config.Jingles and Config.Jingles.Join ~= false then Xmas.jingle(src, 'welcome') end
    end)
end)

-- Church bells when a real hour begins.
local lastHour = nil

Xmas.part('jingles', {
    start = function() lastHour = Xmas.now and Xmas.now.hour end,
    try = function(src) Xmas.jingle(src, 'welcome', true) end,
})

CreateThread(function()
    while true do
        Wait(20000)
        if Xmas.on('jingles') and Config.Jingles and Config.Jingles.Hour ~= false then
            local hour = D8Xmas.Now(Config.Season).hour
            if lastHour ~= nil and hour ~= lastHour then
                for _, src in ipairs(GetPlayers()) do
                    if not Xmas.fighting(src) then Xmas.jingle(src, 'hour') end
                end
            end
            lastHour = hour
        end
    end
end)
