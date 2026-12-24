-- d8-christmas server: a friendly line in the chat now and then. Never during a fight or a blood moon, never the same one
-- twice in a row, and not for a player who typed /christmas quiet.
local lastHit = {}
local recent = {}
local nextAt = nil

AddEventHandler('playerDamaged', function(player)
    lastHit[type(player) == 'table' and player.source or player] = GetGameTimer()
end)

AddEventHandler('playerDropped', function(player)
    lastHit[type(player) == 'table' and player.source or player] = nil
end)

-- Was this player hit a moment ago?
function Xmas.fighting(src)
    local at = lastHit[src]
    return at ~= nil and GetGameTimer() - at < (tonumber(Config.Chat and Config.Chat.FightSeconds) or 45) * 1000
end

local function bloodMoon()
    local f = Xmas.native('IsBloodMoon')
    if not f then return false end
    local ok, on = pcall(f)
    return ok and on == true
end

-- The lines for today: the ones for every day and the ones for this kind of day.
local function linesOf(phase)
    local lines, out = (Config.Chat and Config.Chat.Lines) or {}, {}
    for _, group in ipairs({ 'any', phase }) do
        for _, line in ipairs(lines[group] or {}) do out[#out + 1] = line end
    end
    return out
end

local function pick()
    local list = linesOf(Xmas.phase)
    if #list == 0 then return nil end
    local keep = math.min(#list - 1, 6)
    while #recent > keep do table.remove(recent, 1) end
    for _ = 1, 30 do
        local line = list[math.random(#list)]
        local used = false
        for _, r in ipairs(recent) do if r == line then used = true end end
        if not used then
            recent[#recent + 1] = line
            return line
        end
    end
    return list[math.random(#list)]
end

local function plan()
    local c = Config.Chat or {}
    local least = math.max(1, tonumber(c.MinMinutes) or 14)
    local most = math.max(least, tonumber(c.MaxMinutes) or 24)
    nextAt = GetGameTimer() + math.floor((least + math.random() * (most - least)) * 60000)
end

local function say(line, src)
    local text = ('[%s]%s[-]'):format(tostring(Config.Chat and Config.Chat.Color or 'f2c14e'), D8Xmas.Fill(line, Xmas.words(src)))
    SendChatMessage(src, text:sub(1, 480))
end

Xmas.part('chat', {
    start = plan,
    stop = function() nextAt = nil end,
    try = function(src)
        local line = pick()
        if line then say(line, src) end
    end,
})

CreateThread(function()
    while true do
        Wait(15000)
        if nextAt and GetGameTimer() >= nextAt then
            plan()
            local players = GetPlayers()
            if #players > 0 and not bloodMoon() then
                local line = pick()
                if line then
                    for _, src in ipairs(players) do
                        if not Xmas.quiet(src) and not Xmas.fighting(src) then say(line, src) end
                    end
                end
            end
        end
    end
end)
