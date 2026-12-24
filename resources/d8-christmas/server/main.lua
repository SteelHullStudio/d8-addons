-- d8-christmas server: the season and its parts. Looks at the date once a minute, starts and stops the parts, and answers
-- the admin page. A part is a table { start, stop, try } that its own file registers with Xmas.part.
local RES = GetCurrentResourceName()

Xmas = { active = false, phase = 'advent', now = nil }

local parts, running = {}, {}
local saved = {}          -- what admins chose on the page: { force = 'on', parts = { chat = false } }

function Xmas.log(text) print('[d8-christmas] ' .. text) end

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end
Xmas.native = native

local warned = {}
function Xmas.once(key, text)
    if warned[key] then return end
    warned[key] = true
    Xmas.log(text)
end

-- Registers a part. missing() may give a reason why it cannot run on this server; with = 'd8-weather' names the resource
-- that does the work: when that one starts again, the part is asked for again.
function Xmas.part(id, def) parts[id] = def end

function Xmas.wanted(id)
    local own = saved.parts and saved.parts[id]
    if own ~= nil and not D8Xmas.PartOf(id).fixed then return own == true end
    return not (Config.Parts and Config.Parts[id] == false)
end

function Xmas.missing(id)
    local p = parts[id]
    if not p then return 'comes with a later version' end
    if not p.missing then return nil end
    local ok, why = pcall(p.missing)
    return ok and why or nil
end

-- Is this part on right now?
function Xmas.on(id) return running[id] == true end

function Xmas.words(src)
    local now = Xmas.now or D8Xmas.Now(Config.Season)
    return { name = src and GetPlayerName(src) or 'survivor', days = D8Xmas.DaysToGo(now.month, now.day) }
end

local function call(id, what, ...)
    local p = parts[id]
    if not p or not p[what] then return end
    local ok, err = pcall(p[what], ...)
    if not ok then Xmas.log(('%s, %s: %s'):format(id, what, tostring(err))) end
end

-- Brings every part to what it should be now.
function Xmas.refresh()
    local now = D8Xmas.Now(Config.Season)
    Xmas.now = now
    local before = Xmas.phase
    Xmas.phase = D8Xmas.Phase(now.date)
    local active = D8Xmas.Active(Config.Season, now, saved.force or Config.Force)
    if active ~= Xmas.active then
        Xmas.active = active
        Xmas.log(active and 'it is Christmas time' or 'the Christmas season is over')
    end
    for _, p in ipairs(D8Xmas.Parts) do
        local id = p.id
        local should = active and Xmas.wanted(id) and Xmas.missing(id) == nil
        if should and not running[id] then
            running[id] = true
            call(id, 'start')
        elseif not should and running[id] then
            running[id] = nil
            call(id, 'stop')
        elseif running[id] and before ~= Xmas.phase then
            call(id, 'phase')
        end
    end
end

-- The game itself does the work here: content/airdrop.lua changed the looks when the server started.
Xmas.part('airdrop', {})

-- ---------------------------------------------------------------------------------------------------------------
-- Who wants no chat lines and tunes, kept per player
-- ---------------------------------------------------------------------------------------------------------------
local quiet = {}

function Xmas.quiet(src)
    if quiet[src] == nil then
        local ok, v = pcall(GetPlayerData, src, 'quiet')
        quiet[src] = ok and v == true
    end
    return quiet[src]
end

local function setQuiet(src, on)
    quiet[src] = on
    pcall(SetPlayerData, src, 'quiet', on or nil)
end

AddEventHandler('playerDropped', function(player)
    quiet[type(player) == 'table' and player.source or player] = nil
end)

-- ---------------------------------------------------------------------------------------------------------------
-- The admin page
-- ---------------------------------------------------------------------------------------------------------------
function Xmas.allowed(src)
    local p = GetPlayer(src)
    if p and p.isAdmin then return true end
    local ok, res = pcall(IsPlayerAceAllowed, src, Config.AdminAce or 'd8christmas.admin')
    return ok and res == true
end

local function state()
    local list = {}
    for _, p in ipairs(D8Xmas.Parts) do
        local why = Xmas.missing(p.id)
        list[#list + 1] = {
            id = p.id, title = p.title, text = p.text, on = Xmas.wanted(p.id), running = running[p.id] == true,
            missing = why, try = why == nil and p.try or nil, fixed = p.fixed,
        }
    end
    local s, now = Config.Season or {}, Xmas.now
    return {
        parts = list, active = Xmas.active, force = saved.force or Config.Force or 'auto',
        from = s.From, to = s.To, today = ('%02d-%02d'):format(now.month, now.day), clock = ('%02d:%02d'):format(now.hour, now.min),
        phase = Xmas.phase, days = D8Xmas.DaysToGo(now.month, now.day), presents = Xmas.presentCount and Xmas.presentCount() or 0,
    }
end

local function show(src) TriggerClientEvent('d8-christmas:page', src, state()) end

RegisterNetEvent('d8-christmas:set', { rate = 6, burst = 12, args = { { type = 'string', max = 24 }, { type = 'string', max = 8 } } }, function(what, value)
    local src = source
    if not Xmas.allowed(src) then return end
    if what == 'force' then
        if value ~= 'auto' and value ~= 'on' and value ~= 'off' then return end
        saved.force = value
    else
        local p = D8Xmas.PartOf(what)
        if not p or p.fixed then return end
        saved.parts = saved.parts or {}
        saved.parts[what] = value == 'on'
    end
    SetResourceKvp('choices', saved)
    Xmas.log(('%s set %s to %s'):format(GetPlayerName(src) or src, what, value))
    Xmas.refresh()
    show(src)
end)

-- Try one thing at once, also outside the season.
RegisterNetEvent('d8-christmas:try', { rate = 2, burst = 4, args = { { type = 'string', max = 24 } } }, function(id)
    local src = source
    if not Xmas.allowed(src) or not D8Xmas.PartOf(id) or Xmas.missing(id) then return end
    call(id, 'try', src)
end)

RegisterCommand('christmas', function(src, args)
    local word = tostring(args and args[1] or ''):lower()
    if word == 'give' and Xmas.giveCommand then return Xmas.giveCommand(src, args) end
    if (word == 'car' or word == 'cars') and Xmas.carCommand then return Xmas.carCommand(src, args) end
    if src == 0 then
        Xmas.refresh()
        Xmas.log(('%s, %s'):format(Xmas.active and 'on' or 'off', Xmas.phase))
        return
    end
    if word == 'quiet' then
        local on = not Xmas.quiet(src)
        setQuiet(src, on)
        SendChatMessage(src, on and 'No more Christmas lines and tunes for you. /christmas quiet brings them back.'
            or 'The Christmas lines and tunes are back.')
        return
    end
    if not Xmas.allowed(src) then
        SendChatMessage(src, 'Merry Christmas! /christmas quiet turns the chat lines and tunes off for you.')
        return
    end
    Xmas.refresh()
    show(src)
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Start and stop
-- ---------------------------------------------------------------------------------------------------------------
-- A resource that does the work of a part started (again) or stopped: it knows nothing of what we asked before.
local function neighbour(name, isBack)
    local any = false
    for id, p in pairs(parts) do
        if p.with == name then running[id] = nil any = true end
    end
    -- a moment later, so that it is done with its own start
    if any and isBack then SetTimeout(1000, function() Xmas.refresh() end) end
end

AddEventHandler('onResourceStart', function(name)
    if name ~= RES then return neighbour(name, true) end
    local kept = GetResourceKvp('choices')
    if type(kept) == 'table' then saved = kept end
    Xmas.refresh()
    if not Xmas.active then Xmas.log('waiting for the season (' .. tostring(Config.Season and Config.Season.From) .. ')') end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES then return neighbour(name, false) end
    for id in pairs(running) do call(id, 'stop') end
    running = {}
end)

CreateThread(function()
    while true do
        Wait(60000)
        Xmas.refresh()
    end
end)

exports('IsChristmas', function() return Xmas.active end)
exports('GetPhase', function() return Xmas.phase end)
