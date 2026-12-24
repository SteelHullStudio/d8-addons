-- d8-christmas, Christmas Decorations: the block, giving it out, where the lights go, and the strings between hooks
-- (stub natives). Run from the repository root: luajit tests/decorations_test.lua
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local function near(a, b) return math.abs(a - b) < 0.01 end
local R = 'resources/d8-christmas/'
local function load_(f, env) local fn = assert(loadfile(R .. f)); if env then setfenv(fn, env) end; return fn() end
print = function() end
table.unpack = table.unpack or unpack

-- ---- the content ------------------------------------------------------------------------------------------------
load_('config.default.lua')
local function content(craft)
    local made = { blocks = {}, recipes = {} }
    local env = { D8Xmas = nil, Config = { Decorations = { Craft = craft } }, ipairs = ipairs, pairs = pairs, type = type, table = table, math = math, tostring = tostring, tonumber = tonumber }
    env.Block = function(n, d) made.blocks[#made.blocks + 1] = n; made[n] = d end
    env.Asset = function(from, to) made.asset = from; return '#@modfolder:' .. to end
    env.Recipe = function(n, d) made.recipes[n] = d end
    load_('shared/decorations.lua', env)
    load_('content/decorations.lua', env)
    return made, env.D8Xmas
end
local made, shared = content(true)
local item = made.d8xmasDecoration
check(item and item.properties.SelectAlternates == true, 'the decoration is a block with variants')
check(item.properties.PlaceAltBlockValue == 'd8xmasDecoStar,d8xmasDecoComet,d8xmasDecoSnowflake,d8xmasDecoBell,d8xmasDecoSleigh,d8xmasDecoTree,d8xmasDecoSnowman,d8xmasDecoPresent,d8xmasDecoIcicles,d8xmasDecoHook,d8xmasModelTreeSmall,d8xmasModelTreeLarge,d8xmasModelSnowman,d8xmasModelCandyCane,d8xmasModelWreath,d8xmasModelStocking,d8xmasModelPresents,d8xmasModelLantern',
    'the order of the choices never changes: an item keeps its choice as a number (only add at the end)')
for _, d in ipairs(shared.Decorations) do
    check(made[d.block] ~= nil, d.block .. ' is a block')
    local f = io.open(R .. made[d.block].icon, 'rb')
    check(f ~= nil, d.block .. ' has its icon')
    if f then f:close() end
    for _, lang in ipairs({ 'en', 'nl', 'de', 'fr', 'es', 'it', 'pt', 'pl', 'ru', 'tr', 'ja', 'ko', 'zh', 'zh-tw' }) do check(made[d.block].name[lang], d.block .. ' has a name in ' .. lang) end
end
-- The game opens a bundle once: what its blocks and entities use must not be the file the scripts use, nor a copy with the
-- same inner name (tools/bundle_copy.py gives it its own)
do
    local function text(f) local h = assert(io.open(f, 'rb')) local t = h:read('*a') h:close() return t end
    local forGame, scripts = {}, ''
    for _, f in ipairs({ 'content/airdrop.lua', 'content/decorations.lua' }) do for a in text(R .. f):gmatch("Asset%('([^']+)'") do forGame[a] = true end end
    for _, f in ipairs({ 'client/hats.lua', 'client/photos.lua', 'server/presents.lua', 'server/santa.lua', 'server/squares.lua', 'shared/cars.lua' }) do scripts = scripts .. text(R .. f) end
    local inner = text(R .. 'data/d8christmas.unity3d'):match('CAB%-%x+')
    for a in pairs(forGame) do
        check(not scripts:find(a, 1, true), a .. ' is only for the game')
        local own = text(R .. a):match('CAB%-%x+')
        check(inner ~= nil and own ~= nil and own ~= inner, a .. ' has an inner name of its own (tools/bundle_copy.py)')
    end
end
local large, wreath, bell = made.d8xmasModelTreeLarge, made.d8xmasModelWreath, made.d8xmasDecoBell
check(large.properties.Model == '#@modfolder:Resources/d8xmasworld.unity3d?Deco_TreeLarge' and made.asset == 'content/d8xmasworld.unity3d', 'a model comes from our own bundle')
check(large.properties.MultiBlockDim == '3,5,3' and large.properties.OnlySimpleRotations == true, 'the large tree takes its room, so that the game shows it red where it does not fit')
check(large.properties.LODCullScale == 0.35 and not wreath.properties.LODCullScale, 'a large tree stays in sight from further away')
check(wreath.properties.HandleFace == 'South' and wreath.properties.ModelOffset == '0,0.5,-0.5' and not wreath.properties.MultiBlockDim, 'a wreath hangs with its back against the wall')
check(large.extends == 'd8xmasDecoStar' and bell.properties == nil, 'models give the decoration back as well; the lights stay as they were')
for _, d in ipairs(shared.Decorations) do
    check((d.figure and 1 or 0) + (d.hook and 1 or 0) + (d.model and 1 or 0) == 1, d.block .. ' is one thing')
    local size = d.size or { 1, 1, 1 }
    for _, st in ipairs(d.lamps and d.lamps.strokes or {}) do
        for _, p in ipairs(st.points) do
            check(math.abs(p[1]) <= size[1] / 2 + 0.25 and p[2] >= 0 and p[2] <= size[2] and math.abs(p[3]) <= size[3] / 2 + 0.25, d.block .. ': its lamps are on the model')
        end
    end
end
local pickup, drops = nil, {}
for _, e in ipairs(made.d8xmasDecoStar.raw) do
    if e.name == 'CanPickup' then pickup = e.param1 end
    if e[1] == 'drop' then drops[e.event] = e.name end
end
check(pickup == 'd8xmasDecoration', 'picking one up gives the decoration back, not the choice')
check(drops.Destroy == 'd8xmasDecoration' and drops.Fall == 'd8xmasDecoration', 'so does breaking it, and when it falls')
check(made.d8xmasDecoHook.extends == 'd8xmasDecoStar', 'the other choices take that over')
check(made.recipes.d8xmasDecoration ~= nil, 'it can be made')
check(content(false).recipes.d8xmasDecoration == nil, 'Craft = false: no recipe')
check(content({ count = 5, ingredients = { { 'wood', 1 } } }).recipes.d8xmasDecoration.count == 5, 'Craft = a recipe of your own')

-- ---- where the light goes ---------------------------------------------------------------------------------------
load_('shared/season.lua'); load_('shared/decorations.lua'); load_('shared/parts.lua'); load_('shared/streets.lua')
local X = D8Xmas
local function turn(r) local t = X.TurnOf(r); return t.x .. ' ' .. t.y .. ' ' .. t.z .. ' ' .. t.heading end
check(turn(0) == '0 1 0 0' and turn(1) == '0 1 0 90' and turn(24) == '0 1 0 45' and turn(27) == '0 1 0 315', 'standing on a floor it looks the way it is turned')
check(X.TurnOf(4).y == -1 and X.TurnOf(7).y == -1, 'under a ceiling')
check(turn(8) == '0 0 1 0' and turn(12) == '-1 0 0 270' and turn(16) == '0 0 -1 180' and turn(20) == '1 0 0 90', 'on a wall it looks away from that wall')
local star, tree, ice = X.DecorationOf.d8xmasDecoStar, X.DecorationOf.d8xmasDecoTree, X.DecorationOf.d8xmasDecoIcicles
local _, y = X.FigurePlace(tree, 10, 50, 20, 0)
check(near(y, 50.02), 'a tree stands on the floor')
_, y = X.FigurePlace(star, 10, 50, 20, 0)
check(y - 0.65 >= 50, 'a star on a floor does not sink into it')
_, y = X.FigurePlace(star, 10, 50, 20, 4)
check(y + 0.8 <= 51, 'a star under a ceiling does not stick through it')
local x, _, z, h = X.FigurePlace(star, 10, 50, 20, 8)
check(near(x, 10.5) and near(z, 20.14) and h == 0, 'a star on a wall hangs just off it')
_, y = X.FigurePlace(ice, 10, 50, 20, 8)
check(y == 51, 'icicles on a wall hang from the top of the block')

-- ---- the strings between hooks -----------------------------------------------------------------------------------
local function pairsOf(list)
    local hooks = {}
    for i, p in ipairs(list) do hooks[i] = { x = p[1], y = p[2], z = p[3], n = i } end
    local out = {}
    for _, p in ipairs(X.HookPairs(hooks)) do out[#out + 1] = p[1].n .. '-' .. p[2].n end
    table.sort(out)
    return table.concat(out, ' ')
end
check(pairsOf({ { 0, 0, 0 }, { 16, 0, 0 } }) == '1-2', 'two hooks 16 metres apart get a string')
check(pairsOf({ { 0, 0, 0 }, { 16.5, 0, 0 } }) == '', 'further apart they do not')
check(pairsOf({ { 0, 0, 0 }, { 5, 0, 0 }, { 10, 0, 0 }, { 15, 0, 0 } }) == '1-2 2-3 3-4', 'a row becomes one garland')
check(pairsOf({ { 0, 0, 0 }, { 8, 0, 0 }, { 8, 0, 8 }, { 0, 0, 8 } }) == '1-2 1-4 2-3 3-4', 'a square gets its four sides, not the diagonals')
local many, paused = {}, 0
for i = 1, 200 do many[i] = { x = (i * 7) % 31, y = 0, z = (i * 13) % 37 } end
X.HookPairs(many, function() paused = paused + 1 end)
check(paused >= 10, 'a long list of hooks is spread over frames')

-- ---- the server --------------------------------------------------------------------------------------------------
local events, net, sent, notes, given, chats, kvp, pdata, exported, commands, removed, waiting = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
local world = {}
local people = { [1] = { source = 1, isAdmin = true, name = 'Ann', position = { x = 0, y = 50, z = 0 } }, [2] = { source = 2, name = 'Bo Peep', position = { x = 20, y = 50, z = 0 } }, [3] = { source = 3, name = 'Bob', position = { x = 900, y = 50, z = 0 } } }
local online = { 1, 2, 3 }
function GetCurrentResourceName() return 'd8-christmas' end
function AddEventHandler(n, f) events[n] = events[n] or {}; table.insert(events[n], f) end
function RegisterNetEvent(n, o, f) net[n] = f or o end
function RegisterCommand(n, f) commands[n] = f end
function TriggerClientEvent(n, to, ...) sent[#sent + 1] = { n = n, to = to, ... } end
function CreateThread(f) waiting[#waiting + 1] = f end
function Wait() end
function GetPlayer(s) return people[s] end
function GetPlayers() return online end
function GetPlayerName(s) return people[s] and people[s].name end
function IsPlayerAceAllowed() return false end
function GetPlayerData(s, k) return pdata[s .. k] end
function SetPlayerData(s, k, v) pdata[s .. k] = v end
function GetResourceKvp(k) return kvp[k] end
function SetResourceKvp(k, v) kvp[k] = v end
function SendChatMessage(s, t) chats[#chats + 1] = { s, t } end
function Notify(s, t) notes[#notes + 1] = { s, t } end
function GiveItem(s, i, n) if people[s].dead then return false, 'not in the world' end; given[#given + 1] = s .. ':' .. i .. ':' .. n; return true end
function GetBlock(bx, by, bz) return { name = world[bx .. ',' .. by .. ',' .. bz] or 'air' } end
function SetBlock(bx, by, bz, n) removed[#removed + 1] = bx .. ',' .. by .. ',' .. bz .. '=' .. n; return true end
exports = function(n, f) exported[n] = f end
AddLightFigure = function() end
Config.Force = 'on'
local hour = 12
function GetWorldTime() return 7, hour, 0 end
load_('server/main.lua'); load_('server/decorations.lua'); local clock_ = waiting[#waiting]; load_('server/streets.lua')
waiting = {}        -- the clock of the season is not needed here
Xmas.refresh()
local function take(t) local s = table.concat(t, ' '); for i = #t, 1, -1 do t[i] = nil end; return s end
local function fire(n, ...) for _, f in ipairs(events[n] or {}) do f(...) end end

check(Xmas.on('decorations'), 'the part runs in the season')
commands.christmas(2, { 'give', 'all' })
check(#given == 0, 'a player who is no admin gives nothing')
people[3].dead = true
commands.christmas(1, { 'give', 'all' })
check(take(given) == '1:d8xmasDecoration:10 2:d8xmasDecoration:10', 'give all: everybody who is in the world, the amount of the config')
check(notes[1][2]:find('hold R', 1, true) and #notes[1][2] <= 200, 'with a line that says how it works, short enough')
check(chats[#chats][2] == '2 players got 10 Christmas Decorations.', 'and the admin hears how many')
people[3].dead = nil
commands.christmas(0, { 'give', 'bo', 'peep', '5' })
check(take(given) == '2:d8xmasDecoration:5', 'from the console, by a name with a space, with an amount')
commands.christmas(1, { 'give', 'bo' })
check(#given == 0, 'a start of a name that fits two players gives nobody anything')
commands.christmas(1, { 'give', '3', '99999' })
check(take(given) == '3:d8xmasDecoration:1000', 'by number, and never more than 1000')
check(exported.GiveDecorations(1, 3) == 1 and take(given) == '1:d8xmasDecoration:3', 'the export')

local function join(s) fire('playerSpawned', people[s], 'JoinMultiplayer'); for _, f in ipairs(waiting) do f() end; waiting = {} end
join(1)
check(#given == 0, 'who had them with give all gets nothing again on joining')
join(3); join(3)
check(take(given) == '3:d8xmasDecoration:10', 'who joins later gets them once')
fire('playerSpawned', people[3], 'Died'); check(#waiting == 0, 'dying is not joining')
pdata = {}; Config.Decorations.AlsoLater = false; join(3)
check(#given == 0, 'AlsoLater = false: nobody later')
Config.Decorations.AlsoLater = true

sent = {}
fire('blockPlaced', 1, { x = 3, y = 50, z = 4, name = 'd8xmasDecoStar', previous = 'air', rotation = 8 })
check(#sent == 2 and sent[1][4] == 'd8xmasDecoStar' and sent[1][5] == 8, 'who is near hears of a new one at once, who is far does not')
sent = {}; fire('blockPlaced', 1, { x = 3, y = 50, z = 4, name = 'woodShapes:cube', previous = 'air', rotation = 0 })
check(#sent == 0, 'other blocks send nothing')
fire('blockDestroyed', 1, { x = 3, y = 50, z = 4, name = 'd8xmasDecoStar' })
check(#sent == 2 and sent[1][4] == nil, 'and at once when it is taken away')

check(Xmas.decorationMode() == 'lit', 'lit in the season')
sent, source = {}, 1
net['d8-christmas:decorationsHello'](); check(sent[1][1] == 'lit' and sent[1][3] == false, 'by day the lamps in the trees are off')
hour = 21; net['d8-christmas:decorationsHello'](); check(sent[2][3] == true, 'after dusk they are on')
do
    local loop, turns = coroutine.create(clock_), 0
    local wait = Wait
    Wait = function() coroutine.yield() end
    sent = {}
    for _ = 1, 4 do assert(coroutine.resume(loop)) end
    check(#sent == 1 and sent[1].to == -1 and sent[1][3] == true, 'one message to everybody at dusk, and no more until dawn')
    hour = 7; for _ = 1, 3 do assert(coroutine.resume(loop)) end
    check(#sent == 2 and sent[2][3] == false, 'and one at dawn')
    Wait = wait
end
source = 1
world['3,50,4'] = 'd8xmasDecoStar'; world['5,50,4'] = 'woodShapes:cube'; world['900,50,0'] = 'd8xmasDecoStar'
net['d8-christmas:decorationsSeen']({ { 3, 50, 4 } })
check(#removed == 0, 'nothing is taken away in the season')
Config.Force = 'off'; Xmas.refresh()
check(Xmas.decorationMode() == 'dark', 'dark after it')
Config.Decorations.AfterSeason = 'stay'; check(Xmas.decorationMode() == 'lit', "'stay'")
Config.Decorations.AfterSeason = 'gone'; check(Xmas.decorationMode() == 'gone', "'gone'")
net['d8-christmas:decorationsSeen']({ { 3, 50, 4 }, { 5, 50, 4 }, { 900, 50, 0 }, 'x', { 'a' } })
check(take(removed) == '3,50,4=air', "'gone' takes away ours near the player, and nothing else")
Config.Parts.decorations = false; check(Xmas.decorationMode() == 'dark', 'switched off by the admin: dark')
Config.Parts.decorations = true; Config.Force = 'on'; Xmas.refresh()
AddLightFigure = nil
local n, why = Xmas.giveDecorations('all')
check(n == 0 and why == 'needs Day8Core 0.7.235', 'an older Day8Core: nothing is given, and it says why')

-- ---- a player's game ---------------------------------------------------------------------------------------------
local lights, calls, list, clock, frames = {}, 0, {}, 0, 0
AddLightFigure = function(id, o) assert(#id <= 64); lights[id] = o; calls = calls + 1 end
AddLightString = AddLightFigure
RemoveLights = function(id) lights[id] = nil; calls = calls + 1 end
GetBlocksNamed = function() return list, true end
GetGameTimer = function() return clock end
TriggerServerEvent = function(name, d) sent[#sent + 1] = { n = name, d } end
local thread
CreateThread = function(f) thread = coroutine.create(f) end
Wait = function(ms) coroutine.yield(ms) end
load_('client/decorations.lua')
local function run(ms)
    local till = clock + ms
    while clock < till do
        local ok, wait = coroutine.resume(thread)
        assert(ok, wait)
        frames = frames + 1
        clock = clock + math.max(16, wait or 0)
    end
end
local function count() local c = 0; for _ in pairs(lights) do c = c + 1 end; return c end
list = { { name = 'd8xmasDecoStar', x = 1, y = 50, z = 1, rotation = 8 }, { name = 'd8xmasDecoHook', x = 5, y = 50, z = 1, rotation = 0 }, { name = 'd8xmasDecoHook', x = 12, y = 50, z = 1, rotation = 0 } }
run(6000); check(count() == 0, 'nothing is drawn before the server told how it is')
list[4] = { name = 'd8xmasModelTreeLarge', x = 40, y = 50, z = 1, rotation = 1 }; list[5] = { name = 'd8xmasModelSnowman', x = 44, y = 50, z = 1, rotation = 1 }
net['d8-christmas:decorations']('lit', { Sag = 0.1 }, true); run(600)
local lamps; for id, o in pairs(lights) do if id:find('TreeLarge', 1, true) then lamps = o end end
check(count() == 3 and lamps and lamps.pos.x == 40.5 and lamps.pos.y == 50 and lamps.heading == 90, 'at dusk the lamps of a tree go on, in the tree; a snowman has none')
net['d8-christmas:decorations']('lit', { Sag = 0.1 }, false); run(600)
check(count() == 2, 'at dawn they go off, the other lights stay')
list[4], list[5] = nil, nil
net['d8-christmas:decorations']('lit', { Sag = 0.1 }); run(600)
check(count() == 2, 'a star, and a string between two hooks')
local str; for id, o in pairs(lights) do if id:sub(1, 1) == 's' then str = o end end
check(str and near(str.from.y, 50.3) and near(str.sag, 0.7), 'the string hangs from the hooks, with the sag of the config')
calls = 0; run(20000); check(calls == 0, 'nothing is done as long as nothing changes')
net['d8-christmas:decoration'](2, 50, 7, 'd8xmasDecoBell', 0); run(400)
check(count() == 3 and calls == 1, 'one put down is there within half a second')
net['d8-christmas:decoration'](5, 50, 1); run(400)
check(count() == 2, 'a hook taken away: its string goes at once, also when the list still has it')
clock = clock + 60000; run(5000)
check(count() == 2 and next(lights) ~= nil, 'later the list of the game counts again')
for i = 1, 300 do list[#list + 1] = { name = 'd8xmasDecoStar', x = i, y = 60, z = 30, rotation = 0 } end
frames = 0; net['d8-christmas:decoration'](2, 50, 7); run(3000)
check(count() == 302 and frames >= 20, 'a street full of them is drawn a little per frame')
net['d8-christmas:decorations']('dark'); run(400); check(count() == 0, 'dark: all lights off')
sent = {}; net['d8-christmas:decorations']('gone'); run(400)
check(count() == 0 and sent[1] and #sent[1][1] == 24, 'gone: reports what it sees, a few at a time')

io.write(('decorations_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
