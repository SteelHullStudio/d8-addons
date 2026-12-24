-- d8-christmas server: Christmas Decorations. Gives them out, tells the players' games whether the lights are on, and
-- passes on at once what somebody puts down. The figures and strings themselves are drawn by each game.
local ITEM = D8Xmas.DecorationItem
local NEAR = 130        -- who is this near hears of a block at once; the others find it by themselves

local function conf() return Config.Decorations or {} end

local function amountOf(n)
    n = math.floor(tonumber(n) or tonumber(conf().Amount) or 10)
    return math.max(1, math.min(1000, n))
end

-- The season as one word that stays the same past New Year: the year in which it began.
local function season()
    local d = os.date('*t', os.time() + math.floor((tonumber(Config.Season and Config.Season.Hours) or 0) * 3600))
    return tostring(d.month >= 7 and d.year or d.year - 1)
end

-- 'lit', 'dark' or 'gone': what the players' games do with the decorations now.
function Xmas.decorationMode()
    if Xmas.on('decorations') then return 'lit' end
    if Xmas.active or not Xmas.wanted('decorations') then return 'dark' end      -- switched off by an admin
    local after = conf().AfterSeason
    return after == 'stay' and 'lit' or after == 'gone' and 'gone' or 'dark'
end

-- The lamps in the trees and the candles go on with the lights in the streets, also when that part is off.
local told = nil
local function tell(src) TriggerClientEvent('d8-christmas:decorations', src, Xmas.decorationMode(), conf().String, Xmas.night()) end

RegisterNetEvent('d8-christmas:decorationsHello', { rate = 1, burst = 3 }, function() tell(source) end)

-- ---------------------------------------------------------------------------------------------------------------
-- Giving
-- ---------------------------------------------------------------------------------------------------------------
local function give(src, amount)
    local ok, done, why = pcall(GiveItem, src, ITEM, amount)
    if not ok or done == false then return false, tostring(ok and why or done) end
    Notify(src, ('You got %d Christmas Decorations! Take them in your hand and hold R to choose: a star, a snowman, a string of lights. Merry Christmas!'):format(amount), { type = 'success', seconds = 14 })
    return true
end

local function mark(src) pcall(SetPlayerData, src, 'decorations', season()) end

-- target: 'all' (or -1), or the number of a player. Gives back how many players got them, and why not when it is nobody.
function Xmas.giveDecorations(target, amount)
    local missing = Xmas.missing('decorations')
    if missing then return 0, missing end
    amount = amountOf(amount)
    if target ~= 'all' and target ~= -1 then
        local ok, why = give(target, amount)
        return ok and 1 or 0, why
    end
    if conf().AlsoLater ~= false then SetResourceKvp('decorationsRound', { season = season(), amount = amount }) end
    local n = 0
    for _, src in ipairs(GetPlayers()) do
        if give(src, amount) then
            n = n + 1
            mark(src)
        end
    end
    return n
end

-- Who comes in later in the same season gets them once as well.
local function late(src)
    if conf().AlsoLater == false or not Xmas.on('decorations') then return end
    local round = GetResourceKvp('decorationsRound')
    if type(round) ~= 'table' or round.season ~= season() then return end
    local ok, had = pcall(GetPlayerData, src, 'decorations')
    if not ok or had == round.season then return end        -- when it cannot be read: rather nothing than twice
    if give(src, amountOf(round.amount)) then mark(src) end
end

local JOINED = { JoinMultiplayer = true, EnterMultiplayer = true, NewGame = true, LoadedGame = true }

AddEventHandler('playerSpawned', function(player, how)
    if not JOINED[how] then return end
    local src = type(player) == 'table' and player.source or player
    CreateThread(function()
        Wait(17000)         -- after the greeting
        if GetPlayer(src) then late(src) end
    end)
end)

-- A player by number or by (the start of) the name.
local function find(text)
    local id = tonumber(text)
    if id and GetPlayer(id) then return id end
    text = text:lower()
    local found = {}
    for _, src in ipairs(GetPlayers()) do
        local name = (GetPlayerName(src) or ''):lower()
        if name == text then return src end
        if text ~= '' and name:sub(1, #text) == text then found[#found + 1] = src end
    end
    if #found == 1 then return found[1] end
    return nil, #found > 1 and 'More than one player is called that. Use the number.' or 'No player called that.'
end

-- /christmas give all [amount], /christmas give <player> [amount]
function Xmas.giveCommand(src, args)
    local function say(text)
        if src == 0 then Xmas.log(text) else SendChatMessage(src, text) end
    end
    if src ~= 0 and not Xmas.allowed(src) then return say('Only admins can give out decorations.') end
    local words = {}
    for i = 2, #args do words[#words + 1] = tostring(args[i]) end
    local amount = #words > 1 and tonumber(words[#words]) or nil
    if amount then words[#words] = nil end
    local who = table.concat(words, ' ')
    if who == '' then return say('Use: /christmas give all [amount], or /christmas give <player> [amount]') end
    local target, why = 'all', nil
    if who:lower() ~= 'all' then
        target, why = find(who)
        if not target then return say(why) end
    end
    local n, reason = Xmas.giveDecorations(target, amount)
    if n == 0 then return say('Nobody got decorations' .. (reason and ': ' .. reason or '.')) end
    say(('%s got %d Christmas Decorations.'):format(target == 'all' and (n == 1 and '1 player' or n .. ' players') or GetPlayerName(target) or who, amountOf(amount)))
end

exports('GiveDecorations', function(target, amount) return Xmas.giveDecorations(target, amount) end)

-- ---------------------------------------------------------------------------------------------------------------
-- What is put down and taken away
-- ---------------------------------------------------------------------------------------------------------------
local function toNear(b, ...)
    for _, src in ipairs(GetPlayers()) do
        local p = GetPlayer(src)
        local at = p and p.position
        if at and math.abs(at.x - b.x) <= NEAR and math.abs(at.z - b.z) <= NEAR then
            TriggerClientEvent('d8-christmas:decoration', src, ...)
        end
    end
end

AddEventHandler('blockPlaced', function(_, b)
    if D8Xmas.DecorationOf[b.name] then toNear(b, b.x, b.y, b.z, b.name, b.rotation or 0)
    elseif D8Xmas.DecorationOf[b.previous or ''] then toNear(b, b.x, b.y, b.z) end
end)

AddEventHandler('blockDestroyed', function(_, b)
    if D8Xmas.DecorationOf[b.name] then toNear(b, b.x, b.y, b.z) end
end)

-- After the season, with AfterSeason = 'gone': a game reports the decorations it sees around its player. Only what
-- really is one of ours, near that player, is taken away.
RegisterNetEvent('d8-christmas:decorationsSeen', { rate = 1, burst = 3 }, function(list)
    if type(list) ~= 'table' or Xmas.decorationMode() ~= 'gone' then return end
    local p = GetPlayer(source)
    local at = p and p.position
    if not at then return end
    for i = 1, math.min(#list, 24) do
        local e = list[i]
        local x, y, z = type(e) == 'table' and tonumber(e[1]), type(e) == 'table' and tonumber(e[2]), type(e) == 'table' and tonumber(e[3])
        if x and y and z and math.abs(at.x - x) <= NEAR and math.abs(at.z - z) <= NEAR then
            local b = GetBlock(x, y, z)
            if b and D8Xmas.DecorationOf[b.name] then SetBlock(x, y, z, 'air') end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(3000)
        local night = Xmas.night()
        if night ~= told then
            told = night
            if Xmas.decorationMode() == 'lit' then tell(-1) end
        end
    end
end)

Xmas.part('decorations', {
    missing = function() if not Xmas.native('AddLightFigure') then return 'needs Day8Core 0.7.235' end end,
    start = function() tell(-1) end,
    stop = function() tell(-1) end,
    try = function(src)
        local n, why = Xmas.giveDecorations('all')
        SendChatMessage(src, n > 0 and ('%s got Christmas Decorations.'):format(n == 1 and '1 player' or n .. ' players') or 'Nobody got decorations' .. (why and ': ' .. why or '.'))
    end,
})
