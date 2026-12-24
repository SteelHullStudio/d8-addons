-- d8-emotes: the server script on stub natives (the emote list, playing a clip on the player for everyone, the prop,
-- stopping, a single emote ending by itself, favourites) and every emote's clip in anims/emotes.json.
-- Run from the repository root: luajit tests/d8-emotes_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

-- ---- a small JSON reader (the game's Lua has json.decode) ----
local function decode(s)
    local i = 1
    local function ws() i = s:find('[^%s]', i) or #s + 1 end
    local value
    local function str()
        local j, out = i + 1, {}
        while true do
            local c = s:sub(j, j)
            if c == '"' then i = j + 1; return table.concat(out) end
            if c == '\\' then j = j + 1; c = s:sub(j, j); out[#out + 1] = ({ n = '\n', t = '\t' })[c] or c
            else out[#out + 1] = c end
            j = j + 1
        end
    end
    function value()
        ws()
        local c = s:sub(i, i)
        if c == '{' then
            local t = {}; i = i + 1; ws()
            if s:sub(i, i) == '}' then i = i + 1; return t end
            while true do
                ws(); local k = str(); ws(); i = i + 1
                t[k] = value(); ws()
                local d = s:sub(i, i); i = i + 1
                if d == '}' then return t end
            end
        elseif c == '[' then
            local t = {}; i = i + 1; ws()
            if s:sub(i, i) == ']' then i = i + 1; return t end
            while true do
                t[#t + 1] = value(); ws()
                local d = s:sub(i, i); i = i + 1
                if d == ']' then return t end
            end
        elseif c == '"' then return str()
        elseif s:sub(i, i + 3) == 'true' then i = i + 4; return true
        elseif s:sub(i, i + 4) == 'false' then i = i + 5; return false
        elseif s:sub(i, i + 3) == 'null' then i = i + 4; return nil
        else
            local n = s:match('^-?[%d%.eE+-]+', i); i = i + #n; return tonumber(n)
        end
    end
    return value()
end
local function readFile(p) local f = assert(io.open(p, 'rb')); local t = f:read('*a'); f:close(); return t end

-- ---- stub natives ----
local ROOT = 'resources/d8-emotes/'
local handlers, events, toClient, calls, timers, data, printed = {}, {}, {}, {}, {}, {}, {}
local objects, nextHandle = {}, 100
json = { decode = decode }
function vector3(x, y, z) return { x = x, y = y, z = z } end
function GetCurrentResourceName() return 'd8-emotes' end
function LoadResourceFile(res, path) local f = io.open(ROOT .. path, 'rb'); if not f then return nil end local t = f:read('*a'); f:close(); return t end
function RegisterNetEvent(name, opts, fn) handlers[name] = fn end
function AddEventHandler(name, fn) events[name] = fn end
function TriggerClientEvent(name, target, ...) toClient[#toClient + 1] = { name = name, target = target, args = { ... } } end
function GetPlayer(src) if src == 1 then return { source = 1, entityId = 40, position = self1 } end return others[src] end
self1 = { x = 5, y = 60, z = -3 }
others, players, entityClass, voices = {}, { 1 }, 'playerMale', {}
function GetPlayers() return players end
local walkers = {}
function GetEntitiesInArea(_, _, kinds) if kinds and kinds[1] == 'zombie' then return walkers end return { { id = 40, kind = 'player', name = entityClass } } end
function PlayPlayerSound(src, name) voices[#voices + 1] = name return true end
function GetPlayerData(src, key) return data[src .. ':' .. key] end
function SetPlayerData(src, key, v) data[src .. ':' .. key] = v end
function PlayAnimation(e, anim, opts) calls[#calls + 1] = { 'play', e, anim, opts }; return true end
function StopAnimation(e, anim) calls[#calls + 1] = { 'stop', e, anim }; return true end
function CreateObject(model, pos, rot, opts) nextHandle = nextHandle + 1; objects[nextHandle] = { model = model }; return nextHandle end
function AttachObjectToEntity(h, e, bone, off, rot) objects[h].attached = { e = e, bone = bone, off = off, rot = rot }; return true end
function DeleteObject(h) objects[h] = nil; return true end
local clock = 0
function GetGameTimer() return clock end
local moved, blocks = {}, {}
function SetPlayerPosition(src, pos, rot) moved[src] = { pos = pos, rot = rot }; if others[src] then others[src].position = pos elseif src == 1 then self1 = pos end return true end
function GetPlayerName(src) return 'P' .. src end
function GetBlock(x, y, z) return { name = blocks[x .. ',' .. y .. ',' .. z] or (y < 60 and 'stone' or 'air') } end
function SetTimeout(ms, fn) timers[#timers + 1] = { ms = ms, fn = fn } end
local downed = {}
local frozen, commands, letGo = {}, {}, 0
function FreezeEntity(id, on) if not on then letGo = letGo + 1 end if id == 666 then return false, 'gone' end frozen[id] = on or nil return true end
function RegisterCommand(name, fn, opts) commands[name] = { fn = fn, opts = opts } end
function IsPlayerDowned(src) return downed[src] == true end
local own = {}
function exports(name, fn) own[name] = fn end
local vehicle, prone, pose = {}, {}, {}
function GetPlayerVehicle(src) return vehicle[src] end
function IsPlayerProne(src) return prone[src] == true end
function GetPlayerPose(src) return pose[src] end
local realPrint = print
print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, ' ') end

for _, f in ipairs({ ROOT .. 'config.default.lua', ROOT .. 'shared/util.lua', ROOT .. 'server/main.lua' }) do
    assert(loadfile(f))()
end
local function call(name, src, ...) source = src; handlers[name](...) end
local function last(name) for i = #toClient, 1, -1 do if toClient[i].name == name then return toClient[i] end end end

-- the lists
local list, seen, twice = {}, {}, {}
for _, file in ipairs(Config.EmoteFiles) do
    for _, e in ipairs(decode(readFile(ROOT .. file))) do
        if seen[e.name] then twice[#twice + 1] = e.name end
        seen[e.name] = true
        list[#list + 1] = e
    end
end
check(#list == 131, 'the lists have 131 emotes (' .. #list .. ')')
check(#twice == 0, 'no name twice ' .. table.concat(twice, ','))
local packs = {}
local function clipsOf(file) packs[file] = packs[file] or decode(readFile(ROOT .. file)); return packs[file] end
local missing, badKeys = {}, {}
for _, e in ipairs(list) do
    local file, clip = e.anim:match('^(.-)#(.+)$')
    local c = file and clipsOf(file)[clip]
    if not c then missing[#missing + 1] = e.name end
    for bone, tracks in pairs(c and c.bones or {}) do
        local lastT = -1
        for _, t in ipairs(tracks.t or { -1 }) do
            if t <= lastT or t > c.length + 1e-6 then badKeys[#badKeys + 1] = e.name .. ':' .. bone end
            lastT = t
        end
        if (tracks.r and #tracks.r ~= #tracks.t) or (tracks.p and #tracks.p ~= #tracks.t) then badKeys[#badKeys + 1] = e.name .. ':' .. bone .. ' (count)' end
    end
    if c and (c.loop ~= e.loop or (c.mask == 'upper') ~= e.upperBody or math.abs(c.length - e.length) > 1e-6) then missing[#missing + 1] = e.name .. '(differs)' end
end
-- Day8Core refuses to send a clip larger than 48 KB, and the server reads a whole file on its main thread the first time
-- a clip in it is played: a file with thirty clips stopped the server for a fifth of a second. One clip in a file, then.
-- (anims/emotes.json has the first twelve: scripts play those by that name.)
local big, shared, seen = {}, {}, {}
local function clipFile(id)
    local file, clip = id:match('^(.-)#(.+)$')
    if seen[id] then return end
    seen[id] = true
    local clips = clipsOf(file)
    if not clips[clip] then missing[#missing + 1] = id return end
    if file == 'anims/emotes.json' then return end
    if next(clips, next(clips)) ~= nil then shared[#shared + 1] = file end
    if #readFile(ROOT .. file) > 45000 then big[#big + 1] = id end
end
for _, e in ipairs(list) do
    clipFile(e.anim)
    if e.partner then
        clipFile(e.partner.anim)
        for _, id in ipairs(e.partner.random or {}) do clipFile(id) end
    end
end
do
    local text, at = readFile(ROOT .. 'anims/emotes.json'), {}
    for name in pairs(clipsOf('anims/emotes.json')) do at[#at + 1] = { name, text:find('"' .. name .. '"%s*:%s*{') or 1 } end
    table.sort(at, function(x, y) return x[2] < y[2] end)
    for k, x in ipairs(at) do if (at[k + 1] and at[k + 1][2] or #text) - x[2] > 45000 then big[#big + 1] = x[1] end end
end
check(#shared == 0, 'one clip in a file ' .. table.concat(shared, ','))
check(#big == 0, 'every clip is small enough to send ' .. table.concat(big, ','))
check(#missing == 0, 'every emote names a clip that is there, with the same loop, mask and length ' .. table.concat(missing, ','))
check(#badKeys == 0, 'the keys of every bone are in order and inside the clip ' .. table.concat(badKeys, ','))
check(printed[1] and printed[1]:find('Loaded 131 emote', 1, true), 'the server loads all 131 emotes: ' .. tostring(printed[1]))

-- a single emote on the player's entity for everyone
call('d8-emotes:play', 1, 'wave')
local c = calls[#calls]
check(c and c[1] == 'play' and c[2] == 40 and c[3] == 'd8-emotes:anims/emotes.json#wave' and c[4].upperBody == true and c[4].loop == false,
    'wave: PlayAnimation on the player entity with the clip of this resource, upper body, once')
check(last('d8-emotes:state') and last('d8-emotes:state').args[1] == 'wave', 'the client hears its emote plays')
check(#timers == 1 and timers[1].ms == 2700, 'a single emote ends by itself after its length (' .. (timers[1] and timers[1].ms or '-') .. ' ms)')
timers[1].fn()
check(last('d8-emotes:state').args[1] == false, 'when it ends the client hears it')

-- a prop emote: the game's own model in the hand, removed on stop
call('d8-emotes:play', 1, 'coffee')
local handle, obj = next(objects)
check(obj and obj.model == 'game:Other/Items/Food/masonJarCoffeePrefab.prefab' and obj.attached and obj.attached.e == 40 and obj.attached.bone == 'RightHand',
    'coffee: the jar is made on the server and attached to the right hand')
check(calls[#calls][3]:find('#coffee', 1, true) and calls[#calls][4].loop == true, 'coffee loops')
call('d8-emotes:play', 1, 'clipboard')
local n = 0 for _ in pairs(objects) do n = n + 1 end
check(n == 1 and select(2, next(objects)).model:find('bookScarletJournals', 1, true), 'a new emote replaces the prop of the one before')
-- an old timer of an earlier single emote does not end the new one
timers = {}
call('d8-emotes:play', 1, 'salute')
local saluteTimer = timers[1]
call('d8-emotes:play', 1, 'crossarms')
saluteTimer.fn()
check(last('d8-emotes:state').args[1] == 'crossarms', 'the end of an earlier single emote does not stop the newer one')
call('d8-emotes:stop', 1)
check(calls[#calls][2] == 40 and calls[#calls][3] == 'd8-emotes:anims/stand.json#stand' and calls[#calls][4].duration and calls[#calls][4].upperBody == true and next(objects) == nil and last('d8-emotes:state').args[1] == false,
    'stop: the player stands up straight for a moment in place of the emote, the prop removed, the client told')
-- standing up straight is the pose the full-body emotes begin and end with: the arms down
do
    local stand, fart = decode(readFile(ROOT .. 'anims/stand.json')).stand.bones, decode(readFile(ROOT .. 'anims/funny/fart.json')).fart.bones
    local off = 0
    for bone, track in pairs(fart) do
        local a, b, d = stand[bone].r[1], track.r[#track.r], 0
        for i = 1, 4 do d = d + a[i] * b[i] end
        off = math.max(off, 1 - math.abs(d))
    end
    check(off < 0.001, 'the clip after an emote is standing with the arms down')
    check(readFile(ROOT .. 'anims/stand.json') == readFile('resources/d8-sit/anims/stand.json'), 'and the same one after sitting')
end
call('d8-emotes:play', 1, 'dance1'); call('d8-emotes:stop', 1)
check(decode(readFile(ROOT .. 'anims/stand.json')).stand.mask == 'full' and calls[#calls][3]:find('#stand$') and calls[#calls][4].upperBody == false,
    'the clip for that sets the whole body after a full-body emote; after an upper-body one the legs walk on')

-- sounds: at their moment, to players near enough, not after the emote was stopped
local soundFiles = {}
for _, e in ipairs(list) do for _, s in ipairs(e.sounds or {}) do for _, f in ipairs(s.files or {}) do soundFiles[#soundFiles + 1] = f end end end
local lost = {}
for _, f in ipairs(soundFiles) do local ok = pcall(readFile, ROOT .. f); if not ok then lost[#lost + 1] = f end end
check(#soundFiles > 0 and #lost == 0, 'every sound file is there ' .. table.concat(lost, ','))
players = { 1, 2, 3 }
others = { [2] = { source = 2, entityId = 41, position = { x = 9, y = 60, z = -3 } }, [3] = { source = 3, entityId = 42, position = { x = 90, y = 60, z = -3 } } }
timers, toClient = {}, {}
call('d8-emotes:play', 1, 'fart')
local soundTimer for _, t in ipairs(timers) do if t.ms < 5000 then soundTimer = t end end
soundTimer.fn()
local heard = {}
for _, m in ipairs(toClient) do if m.name == 'd8-emotes:sound' then heard[m.target] = m.args end end
check(heard[1] and heard[2] and not heard[3] and heard[2][1] == 40 and heard[2][2]:find('^audio/fart'), 'fart: heard by the player and one 4 m away, not by one 85 m away')
clock = clock + 5000
timers, toClient = {}, {}
call('d8-emotes:play', 1, 'burp')
local early = timers
call('d8-emotes:stop', 1)
for _, t in ipairs(early) do t.fn() end
check(last('d8-emotes:sound') == nil, 'an emote that was stopped makes no sound any more')
for class, want in pairs({ playerFemale = 'player2vomit', playerMale = 'player1vomit' }) do
    clock = clock + 5000
    entityClass, voices, timers = class, {}, {}
    call('d8-emotes:play', 1, 'vomit')
    for _, t in ipairs(timers) do if t.ms < 6000 then t.fn() end end
    check(#voices == 1 and voices[1] == want, 'vomit: a ' .. class .. ' has the voice ' .. want .. ' (' .. tostring(voices[1]) .. ')')
end
call('d8-emotes:stop', 1)
Config.Sounds, timers = false, {}
call('d8-emotes:play', 1, 'fart')
check(#timers == 1, 'Sounds = false: no sounds')
Config.Sounds = true
call('d8-emotes:stop', 1)
-- one emote after another: heard once a second at most, but every pat of one hug
local function noise(name) timers = {}; call('d8-emotes:play', 1, name); table.sort(timers, function(a, b) return a.ms < b.ms end); toClient = {}
    for _, t in ipairs(timers) do if t.ms < 3500 then t.fn() end end
    local n = 0 for _, m in ipairs(toClient) do if m.name == 'd8-emotes:sound' and m.target == 1 then n = n + 1 end end return n end
clock = clock + 5000
check(noise('hiccup') == 3, 'hiccup: all three of one emote are heard')
clock = clock + 500
check(noise('spit') == 0, 'another emote half a second later makes no sound')
clock = clock + 1000
check(noise('spit') == 1, 'a second later it does')
call('d8-emotes:stop', 1)
check(D8Emotes.NormalizeSounds({ { at = 1, files = { '../x.wav', 'http://a/b.wav' } } }) == nil, 'only sound files of this resource')
timers = {}

-- refusals
call('d8-emotes:play', 1, 'moonwalk')
check(last('d8-emotes:state').args[1] == false and last('d8-emotes:state').args[2] == 'unknown emote', 'an unknown emote is refused')
local before = #calls
call('d8-emotes:play', 9, 'wave')
check(#calls == before, 'nothing plays for a player who is not in the game')

-- going down during an emote: only the emote's own clip is stopped, and the prop goes
call('d8-emotes:play', 1, 'coffee')
events['playerDowned']({ source = 1 })
check(calls[#calls][1] == 'stop' and calls[#calls][3] == 'd8-emotes:anims/emotes.json#coffee' and next(objects) == nil,
    'going down stops the emote by name, not the downed pose')
before = #calls
call('d8-emotes:stop', 1)
check(#calls == before, 'stopping without an emote touches no animation')

-- a downed player cannot emote (the lying pose stays)
downed[1] = true
before = #calls
call('d8-emotes:play', 1, 'wave')
check(#calls == before and last('d8-emotes:state').args[2] == 'not while you are down', 'no emotes while downed')
downed[1] = nil

-- refused in a vehicle and while crawling; seated only the upper body
local function refused(name) local b = #calls; call('d8-emotes:play', 1, name); local c = calls[#calls]; return #calls == b or c[1] ~= 'play' end
vehicle[1] = 77
check(refused('wave'), 'no emotes in a vehicle')
vehicle[1] = nil
prone[1] = true
check(refused('wave'), 'no emotes while crawling')
prone[1] = nil
pose[1] = { pose = 'sit' }
check(refused('dance1'), 'seated: no whole-body emote')
check(not refused('coffee'), 'seated: coffee is fine')
pose[1] = nil
call('d8-emotes:stop', 1)
-- a refusal leaves a looping emote from before as it was, also in the player's own game
local showing = 'd8-emotes:anims/emotes.json#coffee'
function GetPlayingAnimation() return showing end
pose[1] = { pose = 'sit' }
call('d8-emotes:play', 1, 'coffee')
before = #calls
call('d8-emotes:play', 1, 'dance1')
local s = last('d8-emotes:state').args
check(#calls == before and s[1] == 'coffee' and s[2] == 'stand up first' and own.GetActiveEmote(1) == 'coffee' and next(objects), 'a dance refused on a seat: the coffee goes on')
showing = 'd8-emotes:anims/emotes.json#dance1'
call('d8-emotes:play', 1, 'dance1')
check(calls[#calls][1] == 'play' and calls[#calls][3]:find('#coffee$') and calls[#calls][4].loop == true, 'their game showed the dance already: back to the coffee, for everyone')
call('d8-emotes:stop', 1)
before = #calls
call('d8-emotes:play', 1, 'dance1')
check(#calls == before + 1 and calls[#calls][1] == 'stop' and calls[#calls][3] == showing and last('d8-emotes:state').args[1] == false, 'refused with nothing before it: the clip stops')
call('d8-emotes:play', 1, 'wave')
call('d8-emotes:play', 1, 'dance1')
check(own.GetActiveEmote(1) == nil and last('d8-emotes:state').args[1] == false, 'refused during a single emote: that one is over')
pose[1], GetPlayingAnimation = nil, nil
-- standing up from a seat is no reason to stop an emote; sitting down is
call('d8-emotes:play', 1, 'dance1')
events['playerPoseChanged'](1, 'none')
check(own.GetActiveEmote(1) == 'dance1', 'a pose that ends leaves the emote alone')
events['playerPoseChanged'](1, 'sit')
check(own.GetActiveEmote(1) == nil, 'sitting down ends a dance')
-- the emote list goes to a game once: a respawn and every teleport raise playerSpawned as well
local function lists() local n = 0 for _, m in ipairs(toClient) do if m.name == 'd8-emotes:sync' then n = n + 1 end end return n end
toClient = {}
events['playerSpawned']({ source = 1 }, 'JoinMultiplayer'); events['playerSpawned']({ source = 1 }, 'Teleport')
check(lists() == 1 and last('d8-emotes:down').args[1] == false, 'the list goes to a player once, not again at a teleport')
call('d8-emotes:requestSync', 1)
check(lists() == 2, 'a game that asks for it gets it')
events['playerDied']({ source = 1 })
check(refused('wave'), 'a dead player cannot emote')
events['playerRespawned']({ source = 1 })
check(not refused('wave'), 'after respawning they can')
call('d8-emotes:stop', 1)

-- favourites
call('d8-emotes:setSlot', 1, 2, 'dance1')
check(data['1:favourites'] and data['1:favourites'].slots[2] == 'dance1' and data['1:favourites'].starred.dance1, 'a quick-slot is saved and starred')
call('d8-emotes:setSlot', 1, 3, 'dance1')
check(data['1:favourites'].slots[2] == false and data['1:favourites'].slots[3] == 'dance1', 'an emote sits in one quick-slot at a time')

-- leaving or dying stops it
call('d8-emotes:play', 1, 'coffee')
events['playerDied']({ source = 1 })
check(next(objects) == nil and calls[#calls][1] == 'stop', 'dying stops the emote and removes the prop')
call('d8-emotes:play', 1, 'coffee')
events['playerDropped']({ source = 1 })
check(next(objects) == nil, 'leaving removes the prop')

-- what PlayAnimation gets: a Day8Core before 0.7.214 refuses a clip with an option that is in the table without a value
-- (LuaJIT leaves such a key out by itself, so the source is read too)
local options = io.open('resources/d8-emotes/shared/util.lua'):read('*a'):match('function D8Emotes%.PlayOptions.-\nend')
local env = setmetatable({ D8Emotes = {} }, { __index = _G })
local function play(config) env.Config = config; local n, o = 0, env.D8Emotes.PlayOptions({ loop = true }); for _ in pairs(o) do n = n + 1 end; return n, o end
setfenv(assert(loadstring(options)), env)()
local none, plain = play({})
local both, full = play({ DefaultBlendIn = 0.2, DefaultBlendOut = '0.4' })
check(not options:find('or nil', 1, true) and none == 2 and plain.loop == true and plain.upperBody == false, 'an emote without blend times names none')
check(both == 4 and full.blendIn == 0.2 and full.blendOut == 0.4, 'and with them both are given')

-- ---- together: ask, accept, put opposite each other, play, end ----
local function fire(ms) local due = timers; timers = {} for _, t in ipairs(due) do if t.ms <= ms then t.fn() else timers[#timers + 1] = t end end end
local function told(target) for i = #toClient, 1, -1 do local m = toClient[i] if m.name == 'd8-emotes:tell' and m.target == target then return m.args[1] end end end
local function fresh()
    call('d8-emotes:stop', 1); call('d8-emotes:stop', 2)
    events['playerDropped'](1); events['playerDropped'](2)
    self1 = { x = 5, y = 60, z = -3 }
    players, others = { 1, 2, 3 }, { [2] = { source = 2, entityId = 41, position = { x = 7.5, y = 60, z = -3 } }, [3] = { source = 3, entityId = 42, position = { x = 40, y = 60, z = -3 } } }
    timers, toClient, calls, moved, blocks = {}, {}, {}, {}, {}
    clock = clock + 100000
end
local together = {}
for _, e in ipairs(list) do if e.partner then
    together[#together + 1] = e.name
    local file, clip = e.partner.anim:match('^(.-)#(.+)$')
    local c = clipsOf(file)[clip]
    check(c and math.abs(c.length - e.length) < 1e-6 and not c.loop, e.name .. ': the other player has a clip as long as this one')
end end
check(#together == 8, 'eight emotes together')

fresh()
call('d8-emotes:play', 1, 'slap2')
local asked = last('d8-emotes:asked')
check(asked and asked.target == 2 and asked.args[1] == 'P1' and asked.args[2] == 'Slap' and #calls == 0 and not moved[1], 'the nearest player is asked; nobody moves or plays yet')
call('d8-emotes:answer', 3, true)
check(not moved[1], 'someone who was not asked cannot say yes')
call('d8-emotes:answer', 2, true)
check(moved[1] and math.abs(moved[1].pos.x - 6.5) < 1e-6 and math.abs(moved[1].rot - 90) < 1e-6 and moved[2].pos.x == 7.5 and math.abs(moved[2].rot - 270) < 1e-6,
    'after yes: the one who asked stands 1 m in front of the other, face to face')
check(#calls == 0, 'the clips wait until both are in place')
fire(700)
check(#calls == 2 and calls[1][2] == 40 and calls[1][3]:find('#slap2$') and calls[2][2] == 41 and calls[2][3]:find('#slap2_other$'), 'both clips start together, each their own part')
check(last('d8-emotes:state').target == 2 and last('d8-emotes:state').args[3] == 'anims/together/slap2_other.json#slap2_other', 'the other one hears which clip is theirs, so stopping works at once')
local slaps = 0
toClient = {}
fire(800)
for _, m in ipairs(toClient) do if m.name == 'd8-emotes:sound' and m.target == 1 then slaps = slaps + 1 end end
check(slaps == 1, 'the slap is heard once, not once per player (' .. slaps .. ')')
call('d8-emotes:stop', 2)
check(own.GetActiveEmote(1) == nil and own.GetActiveEmote(2) == nil, 'when one stops, the other stops too')

fresh()
call('d8-emotes:play', 1, 'hug2'); call('d8-emotes:answer', 2, true); fire(700)
call('d8-emotes:play', 1, 'wave')
check(own.GetActiveEmote(1) == 'wave' and own.GetActiveEmote(2) == nil, 'another emote of one ends it for the other')
fresh()
call('d8-emotes:play', 1, 'hug2'); call('d8-emotes:answer', 2, true); fire(700)
events['playerDied']({ source = 2 })
check(own.GetActiveEmote(1) == nil, 'the other one dying ends it')
events['playerRespawned']({ source = 2 })
fresh()
call('d8-emotes:play', 1, 'highfive2'); call('d8-emotes:answer', 2, true); fire(700); fire(2500)
check(own.GetActiveEmote(1) == nil and own.GetActiveEmote(2) == nil and #calls == 4, 'it ends by itself for both')

fresh()
call('d8-emotes:play', 1, 'hug2'); call('d8-emotes:answer', 2, false)
check(told(1) == 'P2 said no' and not moved[1], 'no: nobody moves')
clock = clock + 5000
call('d8-emotes:play', 1, 'hug2')
check(told(1) == 'Hug: P2 said no', 'after a no that player is left alone for a while')
fresh()
local function questions() local n = 0 for _, m in ipairs(toClient) do if m.name == 'd8-emotes:asked' and m.args[1] then n = n + 1 end end return n end
call('d8-emotes:play', 1, 'hug2'); clock = clock + 2000
call('d8-emotes:play', 1, 'hug2'); clock = clock + 2000
call('d8-emotes:play', 1, 'slap2')
check(questions() == 1 and told(1) == 'Slap: P2 has not answered yet', 'one question at a time, not a new one every second and a half')
fresh()
call('d8-emotes:play', 1, 'sitground'); toClient = {}; others[2].position = { x = 30, y = 60, z = -3 }
call('d8-emotes:play', 1, 'hug2')
check(own.GetActiveEmote(1) == 'sitground' and last('d8-emotes:state') == nil and told(1) == 'Hug: nobody close enough', 'nobody to hug: sitting on the ground goes on, and can still be stopped')
fresh()
call('d8-emotes:play', 1, 'hug2'); fire(12000)
check(told(1) == 'P2 did not answer', 'no answer: the question ends')
clock = clock + 5000; call('d8-emotes:play', 1, 'hug2')
check(questions() == 1 and told(1) == 'Hug: P2 did not answer', 'and that player is left alone for ten seconds')
clock = clock + 6000; call('d8-emotes:play', 1, 'hug2')
check(questions() == 2, 'after that they can be asked again')
fresh()
call('d8-emotes:play', 1, 'hug2'); fire(12000)
call('d8-emotes:answer', 2, true)
check(not moved[1], 'a yes that comes too late does nothing')
fresh()
call('d8-emotes:play', 1, 'hug2'); clock = clock + 2000; call('d8-emotes:play', 2, 'hug2')
check(moved[1] and moved[2], 'asking each other for the same emote is a yes')
fresh()
call('d8-emotes:play', 1, 'hug2'); call('d8-emotes:answer', 2, true); others[2].position = { x = 9, y = 60, z = -3 }; fire(700)
check(#calls == 0 and told(1):find('moved away'), 'walking off before it begins: nothing plays')

local function why() return (told(1) or ''):match('^Hug: (.+)$') end
fresh(); others[2].position = { x = 9, y = 60, z = -3 }; call('d8-emotes:play', 1, 'hug2')
check(why() == 'nobody close enough', 'nobody within 3 m')
fresh(); blocks['6,61,-3'] = 'concreteShapes:cube'; call('d8-emotes:play', 1, 'hug2')
check(why() == 'something is in between', 'not through a wall')
fresh(); blocks['6,61,-3'] = 'tallGrassDiagonal'; call('d8-emotes:play', 1, 'hug2')
check(last('d8-emotes:asked'), 'tall grass is no wall')
fresh(); blocks['6,60,-3'] = 'terrDestroyedStone'; call('d8-emotes:play', 1, 'hug2')
check(last('d8-emotes:asked'), 'uneven ground is fine')
fresh(); blocks['6,60,-3'] = 'cntDesk'; call('d8-emotes:play', 1, 'hug2')
check(why() == 'not enough room here', 'not into a desk')
fresh(); blocks['6,59,-3'] = 'air'; call('d8-emotes:play', 1, 'hug2')
check(why() == 'not enough room here', 'not over the edge')
fresh(); others[2].position.y = 60.8; call('d8-emotes:play', 1, 'hug2')
check(why() == 'stand on the same level first', 'not on different heights')
fresh(); vehicle[2] = 5; call('d8-emotes:play', 1, 'hug2')
check(why() == 'P2 cannot do that now', 'not with someone in a vehicle'); vehicle[2] = nil
fresh(); call('d8-emotes:play', 1, 'hug2'); pose[2] = { pose = 'sit' }; call('d8-emotes:answer', 2, true)
check(not moved[1], 'sitting down after the question: refused'); pose[2] = nil
fresh(); Config.Together = false; call('d8-emotes:play', 1, 'hug2')
check(last('d8-emotes:asked') == nil, 'Together = false turns it off'); Config.Together = true
fresh(); check(own.PlayEmoteTogether(1, 2, 'highfive2') == true and moved[1], 'a server script can start it without asking')
check(own.PlayEmoteTogether(1, 1, 'highfive2') == false and own.PlayEmoteTogether(1, 2, 'wave') == false, 'but not with yourself, or an emote for one')
fresh()

-- rock paper scissors: each of the two draws their own hand
local hands, equal, differ = {}, false, false
for _ = 1, 60 do
    fresh(); own.PlayEmoteTogether(1, 2, 'rps2'); fire(700)
    local a, b = calls[1][3]:match('#rps2_(%a+)$'), calls[2][3]:match('#rps2_(%a+)$')
    hands[a or '?'], hands[b or '?'] = true, true
    if a == b then equal = true else differ = true end
end
check(hands.rock and hands.paper and hands.scissors and not hands['?'], 'rock paper scissors: all three come up')
check(equal and differ, 'the two draw on their own: a draw and a winner both happen')
for _, k in ipairs({ 'rock', 'paper', 'scissors' }) do
    check(clipsOf('anims/together/rps2_' .. k .. '.json')['rps2_' .. k].length == own.GetEmote('rps2').length, k .. ' is as long as the emote')
end

-- zombies: every game plays the clip, a full-body emote holds the zombie, an upper-body one lets it walk
fresh()
local function zombieEvents(target) local t = {} for _, m in ipairs(toClient) do if m.name == 'd8-emotes:zombie' and m.target == target then t[#t + 1] = m.args end end return t end
check(own.PlayZombieEmote(70, 'zombiedance') == true and frozen[70] and zombieEvents(-1)[1][1] == 70 and zombieEvents(-1)[1][2] == 'anims/zombie/zombiedance.json#zombiedance' and zombieEvents(-1)[1][3] == true,
    'a zombie dances: held, and every game hears it')
toClient = {}
call('d8-emotes:requestSync', 3)
check(#zombieEvents(3) == 1, 'a player who joins sees the zombie dancing')
fire(30000)
check(not frozen[70] and zombieEvents(-1)[1][2] == false, 'after ZombieSeconds it walks on')
fresh()
own.PlayZombieEmote(70, 'zombiearms')
check(not frozen[70], 'an upper-body emote lets it walk')
local older = timers
own.PlayZombieEmote(70, 'zombiedance')
for _, t in ipairs(older) do if t.ms == 30000 then t.fn() break end end
check(frozen[70], 'the end of an earlier emote does not stop the newer one')
letGo = 0
own.PlayZombieEmote(70, 'dance1')
check(frozen[70] and letGo == 0, 'from one held emote to the next it is not let go')
events['entityKilled']({ entityId = 70 })
check(not frozen[70], 'a killed zombie is let go, so its body falls')
check(own.StopZombieEmote(70) == false, 'and its emote is over')
check(select(2, own.PlayZombieEmote(70, 'hug2')) == 'this emote is for two players' and select(2, own.PlayZombieEmote(70, 'x')) == 'unknown emote' and own.PlayZombieEmote(666, 'dance1') == false,
    'refused: an emote for two, an unknown one, a zombie that is gone')
check(commands.zombies.opts.restricted == true and commands.zombies.opts.ace == 'd8-emotes.zombies', '/zombies is for admins and the ace')
walkers = { { id = 70 }, { id = 71 } }
commands.zombies.fn(1, { 'dance1' })
check(frozen[70] and frozen[71] and told(1) == '2 zombie(s): dance1', '/zombies dance1: those near you')
commands.zombies.fn(1, { 'c' })
check(not frozen[70] and not frozen[71], '/zombies c stops them')
walkers = {}
commands.zombies.fn(1, { 'dance1' })
check(told(1) == 'no zombies near you', 'nobody there')
commands.zombies.fn(0, { 'dance1' })
Config.Zombies = false
check(own.PlayZombieEmote(70, 'dance1') == false, 'Zombies = false turns it off')
Config.Zombies = true
fresh()

print = realPrint
print(passed .. ' passed, ' .. failed .. ' failed')
os.exit(failed == 0 and 0 or 1)
