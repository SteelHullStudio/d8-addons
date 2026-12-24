-- d8-christmas: the calendar, the parts, chat lines, presents, loot and Santa on the server, with stand-in natives and a
-- clock of its own. Run from the repository root: luajit tests/d8-christmas_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-christmas/'
local out = print
table.unpack = table.unpack or unpack

-- ---------------------------------------------------------------------------------------------------------------
-- A small stand-in for the server: a clock, threads, players, objects
-- ---------------------------------------------------------------------------------------------------------------
local clock, threads, timers = 0, {}, {}
local date = { year = 2026, month = 12, day = 24, hour = 12, min = 0, sec = 0 }
local realTime, realDate = os.time, os.date
local logs, handlers, net, client, chat, notes, objects, points, given, moves, filled, kvp, pdata = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
local commands, resources = {}, {}
local calls = {}
local world = { roof = false, ground = 60, water = false, blood = false, moving = true }
local players = {}

local function base() return realTime({ year = date.year, month = date.month, day = date.day, hour = date.hour, min = date.min, sec = date.sec }) end
os.time = function(t) if t then return realTime(t) end return base() + math.floor(clock / 1000) end

print = function(...) logs[#logs + 1] = table.concat({ ... }, ' ') end
local function on(name, fn) handlers[name] = handlers[name] or {}; table.insert(handlers[name], fn) end
local function raise(name, ...) for _, fn in ipairs(handlers[name] or {}) do fn(...) end end
local function thread(fn, at) threads[#threads + 1] = { co = coroutine.create(fn), at = at or clock } end
local function run(ms)
    local till = clock + ms
    while true do
        local best = nil
        for _, t in ipairs(threads) do if t.at <= till and (not best or t.at < best.at) then best = t end end
        for _, t in ipairs(timers) do if t.at <= till and (not best or t.at < best.at) then best = t end end
        if not best then break end
        clock = math.max(clock, best.at)
        if best.fn then
            for i, t in ipairs(timers) do if t == best then table.remove(timers, i) break end end
            best.fn()
        else
            local ok, wait = coroutine.resume(best.co)
            if not ok then error(wait .. '\n' .. debug.traceback(best.co)) end
            if coroutine.status(best.co) == 'dead' then
                for i, t in ipairs(threads) do if t == best then table.remove(threads, i) break end end
            else
                best.at = clock + math.max(1, wait or 1)
            end
        end
    end
    clock = till
end

local function natives()
    _G.GetCurrentResourceName = function() return 'd8-christmas' end
    _G.AddEventHandler = on
    _G.TriggerEvent = function(name, ...) raise(name, ...) end
    _G.RegisterNetEvent = function(name, opts, fn) net[name] = { opts = opts, fn = fn } end
    _G.TriggerClientEvent = function(name, src, ...) client[#client + 1] = { name = name, src = src, args = { ... } } end
    _G.CreateThread = function(fn) thread(fn) end
    _G.Wait = function(ms) coroutine.yield(ms) end
    _G.SetTimeout = function(ms, fn) timers[#timers + 1] = { at = clock + ms, fn = fn } return #timers end
    _G.GetGameTimer = function() return clock end
    _G.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
    _G.GetPlayers = function() local l = {} for src in pairs(players) do l[#l + 1] = src end table.sort(l) return l end
    _G.GetPlayer = function(src) return players[src] end
    _G.GetPlayerName = function(src) return players[src] and players[src].name end
    _G.IsPlayerAceAllowed = function(src, ace) return players[src] and players[src].ace == ace end
    _G.SendChatMessage = function(src, text) chat[#chat + 1] = { src = src, text = text } end
    _G.Notify = function(src, text) notes[#notes + 1] = { src = src, text = text } end
    _G.SetPlayerData = function(src, key, v) pdata[src .. key] = v end
    _G.GetPlayerData = function(src, key) return pdata[src .. key] end
    _G.SetResourceKvp = function(k, v) kvp[k] = v end
    _G.GetResourceKvp = function(k) return kvp[k] end
    _G.RegisterCommand = function(name, fn) commands[name] = fn end
    _G.GetTerrainHeight = function(x, z) return world.ground + (math.floor(x) + math.floor(z)) % 3 end
    _G.GetBlock = function(x, y, z)
        local top = world.ground + (x + z) % 3
        if y <= top then return { name = world.water and 'water' or 'terrForestGround' } end
        return { name = 'air' }
    end
    _G.GetWorldPOIs = function() return world.pois or {} end
    _G.IsUnderRoof = function() return world.roof end
    _G.IsBloodMoon = function() return world.blood end
    local n = 0
    _G.CreateObject = function(model, pos, rot, opts) n = n + 1; objects[n] = { model = model, pos = pos, rot = rot, opts = opts } return n end
    _G.DeleteObject = function(h) objects[h] = nil return true end
    _G.MoveObject = world.moving and function(h, pos, rot, ms, opts) moves[#moves + 1] = { h = h, pos = pos, ms = ms, opts = opts }; if objects[h] then objects[h].pos = pos end return true end or nil
    _G.AddInteraction = function(id, o) points[id] = o end
    _G.RemoveInteraction = function(id) points[id] = nil end
    _G.GiveItem = function(src, item, count) given[#given + 1] = { src = src, item = item, count = count } return true end
    _G.FillLootContainer = function(target, items, opts) filled[#filled + 1] = { target = target, items = items, opts = opts }; raise('lootContainerFilled', { lootList = 'garbage', position = target, slots = 10 }, items, 'd8-christmas') return #items, 0 end
    _G.GetResourceState = function(name) return resources[name] and 'started' or 'missing' end
    _G.exports = setmetatable({}, { __call = function() end, __index = function(_, name) return resources[name] end })
end

local function player(src, x, z, more)
    local p = { source = src, entityId = 100 + src, name = 'Player' .. src, isAdmin = false, position = { x = x, y = 61, z = z } }
    for k, v in pairs(more or {}) do p[k] = v end
    players[src] = p
    return p
end

local function start()
    clock, threads, timers = 0, {}, {}
    logs, handlers, net, client, chat, notes, objects, points, given, moves, filled = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
    commands, D8Xmas, Xmas, Config = {}, nil, nil, nil
    natives()
    assert(loadfile(R .. 'config.default.lua'))()
    for _, f in ipairs({ 'shared/season.lua', 'shared/parts.lua', 'server/main.lua', 'server/welcome.lua', 'server/chat.lua', 'server/presents.lua', 'server/loot.lua', 'server/santa.lua', 'server/neighbours.lua', 'server/squares.lua', 'server/hats.lua' }) do assert(loadfile(R .. f))() end
end
local function go() raise('onResourceStart', 'd8-christmas') end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function sent(name, src) local l = {} for _, m in ipairs(client) do if m.name == name and (not src or m.src == src) then l[#l + 1] = m end end return l end
local function set(m, d, h) date.month, date.day, date.hour = m, d, h or 12 end
local function press(src, id) raise('interactionPressed', players[src], id) end
local function call(name, src, ...) source = src; net[name].fn(...); source = nil end

-- ---------------------------------------------------------------------------------------------------------------
-- The calendar
-- ---------------------------------------------------------------------------------------------------------------
start()
local S = Config.Season
local function active(m, d, force) return D8Xmas.Active(S, { date = m * 100 + d }, force or 'auto') end
check(not active(11, 30) and active(12, 1) and active(12, 24) and active(12, 31) and active(1, 1) and active(1, 6) and not active(1, 7) and not active(7, 1), 'the season runs from 1 December to 6 January')
check(active(7, 1, 'on') and not active(12, 24, 'off'), 'on and off go before the date')
check(D8Xmas.DaysToGo(12, 1) == 24 and D8Xmas.DaysToGo(12, 25) == 0 and D8Xmas.DaysToGo(12, 26) == 364 and D8Xmas.DaysToGo(1, 1) == 358, 'days to go')
check(D8Xmas.Phase(1224) == 'eve' and D8Xmas.Phase(1225) == 'christmas' and D8Xmas.Phase(1226) == 'christmas' and D8Xmas.Phase(1228) == 'holidays' and D8Xmas.Phase(1231) == 'lastday' and D8Xmas.Phase(101) == 'newyear' and D8Xmas.Phase(104) == 'after' and D8Xmas.Phase(1205) == 'advent', 'the kind of day')
check(D8Xmas.Date('12-01') == 1201 and D8Xmas.Date('1-6') == 106 and D8Xmas.Date('13-01') == nil and D8Xmas.Date('x') == nil and D8Xmas.Date(nil) == nil, 'dates in the settings')
check(D8Xmas.Between(1224, 1220, 1226) and not D8Xmas.Between(1227, 1220, 1226), 'a season inside one year')
set(12, 24, 23)
check(D8Xmas.Now({ Hours = 2 }).date == 1225 and D8Xmas.Now({}).date == 1224, 'a server in another time zone')
check(D8Xmas.Fill('Hi {name}, {days} left{none}', { name = 'Ann', days = 3 }) == 'Hi Ann, 3 left', 'words in a text')
for _, phase in ipairs({ 'advent', 'eve', 'christmas', 'holidays', 'lastday', 'newyear', 'after' }) do
    check(Config.Welcome.Title[phase] and Config.Welcome.Text[phase], 'a welcome for ' .. phase)
end
for id in pairs(Config.Parts) do check(D8Xmas.PartOf(id) ~= nil, 'the setting ' .. id .. ' is a part of the page') end
for _, p in ipairs(D8Xmas.Parts) do check(Config.Parts[p.id] ~= nil, 'the part ' .. p.id .. ' has a setting') end

-- ---------------------------------------------------------------------------------------------------------------
-- Outside the season nothing happens; it starts and ends by itself
-- ---------------------------------------------------------------------------------------------------------------
players = {}
set(11, 30, 23)
start(); player(1, 0, 0); go()
run(30 * 60000)
check(not Xmas.active and #chat == 0 and count(objects) == 0, 'nothing happens in November')
raise('lootContainerFilled', { lootList = 'mailbox', position = { x = 1, y = 2, z = 3 }, slots = 10 }, {}, 'game')
raise('playerSpawned', players[1], 'JoinMultiplayer'); run(20000)
check(#filled == 0 and #sent('d8-christmas:welcome') == 0, 'no presents and no welcome in November')
run(60 * 60000)          -- past midnight: 1 December
check(Xmas.active and Xmas.on('chat') and Xmas.on('presents'), 'it starts by itself on 1 December')
set(1, 6, 23); clock = 0; for _, t in ipairs(threads) do t.at = 0 end
run(2 * 60000)
check(Xmas.active, 'still on in the evening of 6 January')
local had = count(objects)
run(3600000)
check(not Xmas.active and count(objects) == 0 and count(points) == 0, 'on 7 January it is over and the presents are gone (there were ' .. had .. ')')

-- ---------------------------------------------------------------------------------------------------------------
-- Welcome and tunes
-- ---------------------------------------------------------------------------------------------------------------
set(12, 24, 12)
players = {}
start(); player(1, 0, 0); go()
raise('playerSpawned', players[1], 'JoinMultiplayer'); run(8000)
local w = sent('d8-christmas:welcome', 1)
check(#w == 1 and w[1].args[1].title == 'Merry Christmas Eve, Player1!' and w[1].args[1].seconds == 9 and w[1].args[1].top == 22, 'who joins is greeted by name')
check(#sent('d8-christmas:jingle', 1) == 1, 'with a tune')
raise('playerSpawned', players[1], 'Teleport'); raise('playerSpawned', players[1], 'Died'); run(8000)
check(#sent('d8-christmas:welcome', 1) == 1, 'no second greeting after a teleport or a death')
player(2, 5, 5); pdata['2quiet'] = true
raise('playerSpawned', players[2], 'EnterMultiplayer'); run(8000)
check(#sent('d8-christmas:welcome', 2) == 1 and #sent('d8-christmas:jingle', 2) == 0, 'who asked for quiet gets the greeting without a tune')
raise('playerSpawned', players[1], 'JoinMultiplayer'); players[1] = nil; raise('playerDropped', { source = 1 }); run(8000)
check(#sent('d8-christmas:welcome', 1) == 1, 'who is gone again gets nothing')

-- ---------------------------------------------------------------------------------------------------------------
-- Chat lines
-- ---------------------------------------------------------------------------------------------------------------
players, pdata = {}, {}
start(); Config.Parts.presents = false; player(1, 0, 0); player(2, 10, 0); go()
run(13 * 60000)
check(#chat == 0, 'not a line in the first minutes')
run(12 * 60000)
check(#chat == 2 and chat[1].text == chat[2].text and chat[1].text:find('^%[f2c14e%]') and not chat[1].text:find('{'), 'then one line for everybody')
run(6 * 3600000)
local mine, twice = {}, false
for _, c in ipairs(chat) do if c.src == 1 then if mine[#mine] == c.text then twice = true end mine[#mine + 1] = c.text end end
check(#mine >= 14 and #mine <= 27 and not twice, 'about every 14 to 24 minutes, never the same twice in a row (' .. #mine .. ' in six hours)')
local before = #chat
commands.christmas(1, { 'quiet' }); check(chat[#chat].text:find('No more') ~= nil, 'a player can ask for quiet')
before = #chat; run(50 * 60000)
local to1 = 0; for i = before + 1, #chat do if chat[i].src == 1 then to1 = to1 + 1 end end
check(to1 == 0 and #chat > before, 'and gets no lines any more, the others do')
commands.christmas(1, { 'quiet' }); check(chat[#chat].text:find('back') ~= nil and pdata['1quiet'] == nil, 'and can have them back')
before = #chat
for _ = 1, 240 do raise('playerDamaged', players[1], { amount = 1 }); run(15000) end
to1 = 0; for i = before + 1, #chat do if chat[i].src == 1 then to1 = to1 + 1 end end
check(to1 == 0, 'never in a fight')
world.blood = true; before = #chat; run(3600000); check(#chat == before, 'never during a blood moon'); world.blood = false

-- ---------------------------------------------------------------------------------------------------------------
-- Presents in the open
-- ---------------------------------------------------------------------------------------------------------------
players, pdata = {}, {}
start(); Config.Parts.chat = false; player(1, 100, 100); player(2, 2000, 0); go()
run(10 * 60000)
check(count(objects) >= 1 and count(objects) == count(points), 'after ten minutes there are presents, each can be picked up')
for _, o in pairs(objects) do
    local d = math.min(math.sqrt((o.pos.x - 100) ^ 2 + (o.pos.z - 100) ^ 2), math.sqrt((o.pos.x - 2000) ^ 2 + o.pos.z ^ 2))
    check(d >= 17 and d <= 56, ('a present lies 18 to 55 metres from a player (%.1f)'):format(d))
    check(o.pos.y == GetTerrainHeight(o.pos.x, o.pos.z) and o.model:find('^data/d8christmas.unity3d%?Present_[ABC]$') ~= nil, 'on the ground, as one of the three')
end
run(3 * 3600000)
local near = 0; for _, o in pairs(objects) do if (o.pos.x - 100) ^ 2 + (o.pos.z - 100) ^ 2 < 130 * 130 then near = near + 1 end end
check(near <= 2, 'never more than two near one player (' .. near .. ')')
local id = nil; for k in pairs(points) do id = k end
press(1, id)
check(#given == 1 and given[1].item == 'd8xmasPresent' and given[1].src == 1 and points[id] == nil and count(objects) == count(points), 'who opens it gets the present and it is gone')
press(2, id); check(#given == 1, 'the second player gets nothing')
press(1, 'present99999'); press(1, 'other'); press(1, 'present'); check(#given == 1, 'an unknown point gives nothing')
check(#sent('d8-christmas:presentGone') >= 1 and #sent('d8-christmas:present') >= 1, 'the bells start and stop')
world.roof = true; local n0 = count(objects); run(3 * 3600000); check(count(objects) == 0, 'no presents under a roof (old ones went after 25 minutes)'); world.roof = false
world.water = true; run(3600000); check(count(objects) == 0, 'no presents in the water'); world.water = false
player(3, 100, 100, { isAdmin = true }); call('d8-christmas:try', 3, 'presents'); check(count(objects) == 1, 'an admin can put one down at once')
local tried = nil; for _, o in pairs(objects) do tried = o end
check(math.sqrt((tried.pos.x - 100) ^ 2 + (tried.pos.z - 100) ^ 2) <= 10, 'close by')
call('d8-christmas:try', 1, 'presents'); check(count(objects) == 1, 'another player can not')
raise('onResourceStop', 'd8-christmas'); check(count(objects) == 0 and count(points) == 0, 'everything is gone when the resource stops')
local most = 0
players = {}; start(); Config.Presents.MaxOnServer = 5; for i = 1, 12 do player(i, i * 1000, 0) end; go()
for _ = 1, 40 do run(5 * 60000); most = math.max(most, count(objects)) end
check(most == 5, 'never more than MaxOnServer (' .. most .. ')')

-- ---------------------------------------------------------------------------------------------------------------
-- Presents in containers
-- ---------------------------------------------------------------------------------------------------------------
players = {}
start(); Config.Parts.presents = false; player(1, 0, 0); go()
check(Xmas.chanceOf('mailbox') == 12 and Xmas.chanceOf('zPackReg') == 5 and Xmas.chanceOf('reinforcedChestT2') == 20 and Xmas.chanceOf('fridgeOfNobody') == 2 and Xmas.chanceOf('airDrop') == 100, 'the chance by kind, by pattern and by default')
math.randomseed(7)
local function box(list, n, by, extra)
    filled = {}
    for i = 1, n do local c = { lootList = list, position = { x = i, y = 1, z = 1 }, slots = 10 }; for k, v in pairs(extra or {}) do c[k] = v end raise('lootContainerFilled', c, { { name = 'a' } }, by or 'game') end
    return #filled
end
local m = box('mailbox', 4000)
check(m > 400 and m < 560, 'about 12 of 100 mailboxes hold one (' .. m .. ' of 4000)')
check(filled[1].opts.append == true and filled[1].items[1].name == 'd8xmasPresent' and filled[1].items[1].count == 1, 'it is added to what is in there')
check(box('airDrop', 1, 'game', { entityId = 77 }) == 1 and filled[1].target == 77 and filled[1].items[1].count == 3, 'an air drop always holds three')
check(box('mailbox', 2000, 'orp-loot') > 150, 'also when a loot resource fills them')
check(box('mailbox', 2000, 'd8-christmas') == 0, 'never on top of our own')
check(box('mailbox', 2000, 'game', { playerStorage = true }) == 0, 'never in the crates of players')
filled = {}; for i = 1, 300 do raise('lootContainerFilled', { lootList = 'airDrop', entityId = i, slots = 1 }, { { name = 'a' } }, 'game') end
check(#filled == 0, 'never in a full container')
call('d8-christmas:set', 1, 'loot', 'off'); check(box('mailbox', 1000) > 0, 'a player can not switch it off')
players[1].isAdmin = true; call('d8-christmas:set', 1, 'loot', 'off'); check(box('mailbox', 1000) == 0 and not Xmas.on('loot'), 'an admin can')

-- ---------------------------------------------------------------------------------------------------------------
-- The admin page
-- ---------------------------------------------------------------------------------------------------------------
local page = sent('d8-christmas:page', 1); page = page[#page].args[1]
check(page.active and page.today == '12-24' and page.days == 1 and page.from == '12-01' and #page.parts == #D8Xmas.Parts, 'the page tells the day and the parts')
local byId = {}; for _, p in ipairs(page.parts) do byId[p.id] = p end
check(byId.airdrop.on and byId.airdrop.fixed and not byId.airdrop.missing, 'the air drop is shown as it was set in the config')
call('d8-christmas:set', 1, 'airdrop', 'off'); check(Xmas.wanted('airdrop') and kvp.choices.parts.airdrop == nil, 'and is not switched on the page')
check(byId.loot.on == false and byId.chat.on and byId.snow.missing == 'needs d8-weather' and byId.music.missing == 'needs d8-radio', 'and what is on, off or missing')
check(kvp.choices.parts.loot == false, 'the choice is kept')
start(); Config.Parts.presents = false; players[1].isAdmin = true; go(); check(not Xmas.on('loot') and Xmas.on('chat'), 'also after a restart')
call('d8-christmas:set', 1, 'loot', 'on'); check(Xmas.on('loot'), 'and can be switched back')
call('d8-christmas:set', 1, 'force', 'off'); check(not Xmas.active and not Xmas.on('chat'), 'Christmas off at once')
call('d8-christmas:set', 1, 'force', 'maybe'); call('d8-christmas:set', 1, 'nonsense', 'on'); check(kvp.choices.force == 'off' and kvp.choices.parts.nonsense == nil, 'nonsense is refused')
call('d8-christmas:set', 1, 'force', 'auto'); check(Xmas.active, 'and back to the date')
player(4, 0, 0, { ace = 'd8christmas.admin' }); before = #client; commands.christmas(4, {}); check(client[#client].name == 'd8-christmas:page' and client[#client].src == 4, 'a player with the ace may open it')
player(5, 0, 0); before = #client; commands.christmas(5, {}); check(#client == before and chat[#chat].src == 5, 'another player gets a friendly word')
commands.christmas(0, {}); check(logs[#logs]:find('on, eve') ~= nil, 'the console tells how it stands')
kvp = {}

-- ---------------------------------------------------------------------------------------------------------------
-- Santa
-- ---------------------------------------------------------------------------------------------------------------
players = {}
set(12, 24, 16)
start(); Config.Parts.presents = false; Config.Parts.chat = false; player(1, 0, 0); player(2, 30, 10); player(3, 3000, 3000); go()
check(#Xmas.groups(90) == 2, 'players close together are one group')
run(100000)
local sleighs = 0; for _, o in pairs(objects) do if o.model:find('SleighTeam') then sleighs = sleighs + 1 end end
check(sleighs == 1 and #sent('d8-christmas:sleigh') >= 1, 'on Christmas Eve he comes by himself')
run(90000)
local left = 0; sleighs = 0; for _, o in pairs(objects) do if o.model:find('SleighTeam') then sleighs = sleighs + 1 elseif o.model:find('Present_') then left = left + 1 end end
check(sleighs == 0 and left == 6, 'he flies on, and leaves two presents for each of the three (' .. left .. ')')
check(count(points) == 6, 'they can be picked up when they are down')
local owner, key = nil, nil
for k in pairs(points) do press(3, k) end
local got3 = 0; for _, g in ipairs(given) do if g.src == 3 then got3 = got3 + 1 end end
check(got3 >= 2, 'a player gets the own presents')
start(); Config.Parts.presents = false; Config.Parts.chat = false; players = {}; player(1, 0, 0); player(2, 10, 0); go()
run(100000); run(25000)
local names = {}; for k in pairs(points) do names[#names + 1] = k end
given, notes = {}, {}; for _, k in ipairs(names) do press(2, k) end
check(#given == 2 and #notes == 2 and notes[1].text:find('Player1') ~= nil, 'the first minute a present is for the player it was dropped for')
run(70000); for _, k in ipairs(names) do press(2, k) end
check(#given == 4, 'after that for everybody')
local flights = 0; for _, c in ipairs(sent('d8-christmas:sleigh')) do flights = flights + 1 end
run(3600000 * 2); local more = #sent('d8-christmas:sleigh') - flights
check(more == 3, 'and again every 40 minutes (' .. more .. ' in two hours)')
set(12, 24, 9); start(); Config.Parts.presents = false; players = {}; player(1, 0, 0); go(); run(3600000); check(#sent('d8-christmas:sleigh') == 0, 'not in the morning')
set(12, 23, 18); start(); Config.Parts.presents = false; players = {}; player(1, 0, 0, { isAdmin = true }); go(); run(3600000); check(#sent('d8-christmas:sleigh') == 0, 'not on another day')
call('d8-christmas:try', 1, 'santa'); run(1000); check(#sent('d8-christmas:sleigh') == 1, 'an admin can call him')
call('d8-christmas:try', 1, 'santa'); check(notes[#notes].text:find('already') ~= nil, 'one at a time'); run(60000)
world.moving = false; start(); players = {}; player(1, 0, 0, { isAdmin = true }); go()
check(not Xmas.on('santa') and Xmas.missing('santa'):find('0.7.226') ~= nil, 'an older Day8 has no flight, and says so')
call('d8-christmas:try', 1, 'santa'); check(#sent('d8-christmas:sleigh') == 0, 'and nothing breaks'); world.moving = true

-- ---------------------------------------------------------------------------------------------------------------
-- d8-weather and d8-radio, when they are there
-- ---------------------------------------------------------------------------------------------------------------
resources['d8-weather'] = { WhiteChristmas = function(_, on) calls[#calls + 1] = 'snow ' .. tostring(on) return true end }
resources['d8-radio'] = { PlayOnSpeakers = function(_, o) calls[#calls + 1] = 'play ' .. o.list .. ' ' .. tostring(o.resource) return 5 end, StopOnSpeakers = function(_, id) calls[#calls + 1] = 'stop ' .. id end }
set(12, 24, 12); start(); go()
check(Xmas.on('snow') and Xmas.on('music') and calls[1] == 'snow true' and calls[2] == 'play christmas d8-christmas', 'snow and carols are asked from the resources that make them')
raise('onResourceStop', 'd8-christmas'); table.sort(calls); check(calls[3] == 'snow true' and calls[2] == 'snow false' and calls[4] == 'stop 5', 'and given back')
calls = {}; resources['d8-weather'].SetWhiteChristmas = function(_, on, o) calls[#calls + 1] = 'cover ' .. tostring(on) .. ' ' .. tostring(o and o.amount) return true end
set(12, 31, 23); start(); go(); check(calls[1] == 'snow true' and calls[2] == 'play christmas d8-christmas', 'the export that lets it snow goes before the one that only lays snow')
run(3700000); check(#calls == 3 and calls[3] == 'play newyear d8-christmas', 'at midnight the song of New Year takes over'); set(12, 24, 12)
calls = {}; start(); Config.Snow.Falling = false; go(); check(calls[1] == 'cover true 1', 'and only snow on the ground when the setting says so')
calls = {}; resources['d8-weather'].Aurora = function(_, on, o) calls[#calls + 1] = 'aurora ' .. tostring(on) .. ' ' .. tostring(o.owner) return true end
start(); go(); check(calls[2] == 'aurora true d8-christmas', 'northern lights on Christmas Eve')
set(12, 25, 12); clock = 0; for _, t in ipairs(threads) do t.at = 0 end; run(120000); check(table.concat(calls, ','):find('aurora false d8-christmas', 1, true) ~= nil, 'and not the day after'); set(12, 24, 12)
-- d8-christmas starts before them, and either may be reloaded later: then it must be asked again
do
    local w, r = resources['d8-weather'], resources['d8-radio']
    resources['d8-weather'], resources['d8-radio'] = nil, nil
    calls = {}; start(); go(); check(#calls == 0 and not Xmas.on('snow'), 'nothing to ask while they are not there')
    resources['d8-weather'] = w; raise('onResourceStart', 'd8-weather'); check(#calls == 0, 'their own start goes first')
    run(2000); check(calls[1] == 'snow true' and Xmas.on('snow'), 'snow as soon as d8-weather runs, not a minute later')
    resources['d8-radio'] = r; raise('onResourceStart', 'd8-radio'); run(2000); check(Xmas.on('music'), 'and carols as soon as d8-radio runs')
    calls = {}; raise('onResourceStop', 'd8-weather'); raise('onResourceStart', 'd8-weather'); run(2000)
    check(table.concat(calls, ','):find('snow true', 1, true) ~= nil and not table.concat(calls, ','):find('play', 1, true), 'a reloaded d8-weather gets the snow again, and the carols play on')
    calls = {}; raise('onResourceStop', 'd8-tv'); raise('onResourceStart', 'd8-tv'); run(2000); check(#calls == 0, 'another resource changes nothing')
    resources['d8-weather'] = { WhiteChristmas = function() error('broken') end }; start(); go()
    local told = false; for _, l in ipairs(logs) do if tostring(l):find('snow, d8%-weather') then told = true end end
    check(told, 'a call that goes wrong is in the log')
    resources['d8-weather'] = w
end
resources['d8-weather'] = {}; start(); go(); check(Xmas.missing('snow') == 'needs a newer d8-weather', 'an older d8-weather is told apart')
resources = {}

-- ---------------------------------------------------------------------------------------------------------------
-- What the game gets at the start of the server
-- ---------------------------------------------------------------------------------------------------------------
local LOTS = { { name = 'house_old_01', x = 0, z = 0, sizeX = 20, sizeZ = 20 }, { name = 'park_01', x = 10, y = 60, z = 0, sizeX = 40, sizeZ = 40 }, { name = 'parking_lot_01', x = 0, z = 0, sizeX = 9, sizeZ = 9 },
    { name = 'trader_bob', x = 2000, y = 60, z = 0, sizeX = 60, sizeZ = 60 }, { name = 'trader_jen', x = 300, y = 60, z = 0, sizeX = 60, sizeZ = 40 }, { name = 'downtown_filler_plaza_02', x = 900, y = 60, z = 0, sizeX = 42, sizeZ = 42 } }
set(12, 24, 12); players = {}; world.pois = LOTS
start(); player(1, 300, 0); go()
local P = D8Xmas.SquarePlaces(LOTS, {})
check(#P == 4 and P[1].name == 'trader_jen' and P[2].name == 'trader_bob' and P[3].name == 'park_01', 'trees at the traders first, then parks and plazas, never on a parking lot')
check(#D8Xmas.SquarePlaces(LOTS, { Traders = false }) == 2 and #D8Xmas.SquarePlaces(LOTS, { Parks = false }) == 2 and #D8Xmas.SquarePlaces(LOTS, { Most = 1 }) == 1, 'and the settings for it')
local function decos(name) local l = {} for _, o in pairs(objects) do if o.model:find(name, 1, true) then l[#l + 1] = o end end return l end
run(30000)
check(#decos('Deco_') == 0 and Xmas.squares() == 0, 'no tree where the ground is not level')
local rough = _G.GetTerrainHeight; _G.GetTerrainHeight = function() return world.ground end
local rock = _G.GetBlock; _G.GetBlock = function(_, y) return { name = y <= world.ground and 'terrAsphalt' or 'air' } end
run(130000); check(#decos('Deco_') == 0, 'nor on a road')
_G.GetBlock = function(_, y) return { name = y <= world.ground and 'terrForestGround' or 'air' } end
run(130000)
local tree = decos('Deco_TreeLarge')
check(#tree == 1 and Xmas.squares() == 1, 'one tree beside the trader where the player is, not yet at the others')
local tx, tz = tree[1] and tree[1].pos.x or 300, tree[1] and tree[1].pos.z or 0
check(math.abs(tx - 300) > 30 or math.abs(tz) > 20, 'outside the walls of the trader')
check(#decos('Deco_Snowman') == 1 and #decos('Deco_Presents') == 2 and #decos('Deco_CandyCane') == 2, 'with a snowman, presents and candy canes')
run(300000); check(#decos('Deco_TreeLarge') == 1, 'and it stays at one')
players[1].position.x = 2000; run(10000); check(#decos('Deco_TreeLarge') == 2, 'the next one when a player comes there')
raise('onResourceStop', 'd8-christmas'); check(#decos('Deco_') == 0, 'and all of it is gone when the resource stops')
_G.GetTerrainHeight, _G.GetBlock, world.pois = rough, rock, nil

-- Hats: the server says so, the player's game puts them on
start(); player(1, 0, 0); go(); run(2000)
local h = sent('d8-christmas:hats')
check(#h == 1 and h[1].src == -1 and h[1].args[1] == true and h[1].args[2] == 35, 'every game hears that zombies wear hats')
call('d8-christmas:hatsHello', 1); check(#sent('d8-christmas:hats', 1) == 1, 'and who joins later too')
start(); local near, heads = {}, {}
_G.GetNearbyEntities = function() return near end
_G.TriggerServerEvent = function() end
_G.AttachObjectToEntity = function(o, id, bone, at) heads[o] = { id = id, bone = bone, at = at } return true end
D8Xmas = {}; assert(loadfile(R .. 'client/hats.lua'))()
for id = 1, 100 do near[id] = { entityId = id, entityClass = id % 2 == 0 and 'zombieArleneFeral' or 'zombieJoe', x = id, y = 60, z = 0, isAlive = true } end
run(20000); check(count(objects) == 0, 'no hats before the server says so')
net['d8-christmas:hats'].opts(true, 35, 12); run(20000)
check(count(objects) == 12, 'never more hats than the setting')
local fits = true; for o, a in pairs(heads) do fits = fits and a.bone == 'Head' and D8Xmas.HatLot(a.id) < 35 and objects[o].model:find('SantaHat') and a.at.y == (a.id % 2 == 0 and 0.189 or 0.18) end
check(fits, 'on the head, for the zombies whose turn it is')
for _, e in ipairs(near) do e.isAlive = false end; run(6000); check(count(objects) == 0, 'who is dead or gone loses the hat')
near = { { entityId = 100, entityClass = 'zombieSoldier', x = 0, y = 0, z = 0, isAlive = true }, { entityId = 300, entityClass = 'zombieSoldierRadiated', x = 0, y = 0, z = 0, isAlive = true } }
net['d8-christmas:hats'].opts(true, 100, 12); run(6000); check(count(objects) == 0, 'who has a helmet gets none')
check(D8Xmas.HatFor('zombieSomethingNew') and not D8Xmas.HatFor('animalBear') and not D8Xmas.HatFor(nil), 'a zombie of another mod gets a usual hat, an animal none')
near = { { entityId = 100, entityClass = 'zombieJoe', x = 0, y = 0, z = 0, isAlive = true } }; run(6000); local one = count(objects)
net['d8-christmas:hats'].opts(false); check(one == 1 and count(objects) == 0, 'and all hats are gone when the part goes off')

-- The sets for pictures
start(); D8Xmas = {}
assert(loadfile(R .. 'client/photos.lua'))()
net['d8-christmas:photo'].opts('square', { x = 10, y = 61, z = 20 }); check(count(objects) == #D8Xmas.PhotoSets.square and objects[1].pos.y == 61 and objects[1].pos.x == 10.5, 'a set for a picture stands on the ground')
net['d8-christmas:photo'].opts('flight', { x = 10, y = 61, z = 20 }); check(count(objects) == 1, 'the next set takes the place of the last')
net['d8-christmas:photo'].opts('nothing', { x = 1, z = 1 }); net['d8-christmas:photo'].opts('square', 'x'); check(count(objects) == 0, 'an unknown set is no set')
net['d8-christmas:photo'].opts('santa', { x = 10, y = 61, z = 20 }); net['d8-christmas:photoGone'].opts(); check(count(objects) == 0, 'and it goes when the picture is done')

local made = {}
local function content(m, d, change)
    made = { items = {}, recipes = {}, containers = {}, patches = {}, texts = {}, assets = {} }
    set(m, d); natives(); D8Xmas, Config = nil, nil
    assert(loadfile(R .. 'config.default.lua'))(); if change then change() end
    _G.Item = function(n, def) made.items[n] = def end
    _G.Recipe = function(n, def) made.recipes[n] = def end
    _G.LootContainer = function(n, def) made.containers[n] = def end
    _G.PatchXml = function(f, op, path, v) made.patches[#made.patches + 1] = { f, op, path, v } end
    _G.Text = function(k, v) made.texts[k] = v end
    _G.Asset = function(f) made.assets[#made.assets + 1] = f return '#@modfolder:Resources/d8christmas.unity3d' end
    for _, f in ipairs({ 'shared/season.lua', 'content/items.lua', 'content/airdrop.lua' }) do assert(loadfile(R .. f))() end
    local n = 0; for _, p in ipairs(made.patches) do if p[1] == 'entityclasses.xml' then n = n + 1 end end
    return n
end
check(content(12, 24) == 2 and content(7, 1) == 0 and content(1, 7) == 0 and content(1, 6) == 2, 'the sleigh brings the air drop in the season only')
check(content(7, 1, function() Config.Force = 'on' end) == 2 and content(12, 24, function() Config.Force = 'off' end) == 0 and content(12, 24, function() Config.Parts.airdrop = false end) == 0, 'and follows the settings')
content(7, 1)
check(made.items.d8xmasPresent and made.items.d8xmasCocoa and made.items.d8xmasGingerbread and made.items.d8xmasCandyCane, 'the items are there all year, so nothing a player keeps breaks')
local c = made.containers.d8xmasPresent
check(c and c.count == 2 and #c.items == #Config.Gifts and made.items.d8xmasPresent.properties.Action0.LootList == 'd8xmasPresent', 'a present holds two of the gifts')
for n, it in pairs(made.items) do
    local f = io.open(R .. (it.icon or ''), 'rb'); check(f ~= nil, n .. ' has its icon'); if f then f:close() end
    check(type(it.name) == 'table' and it.name.en and it.name.nl and it.name['zh-tw'], n .. ' has a name in the languages of the game')
end
content(7, 1, function() Config.Gifts = {} end); check(#made.containers.d8xmasPresent.items == 1, 'an empty list of gifts still gives something')

out(('d8-christmas_test: %d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
