-- d8-emotes: the server script on stub natives (the emote list, playing a clip on the player for everyone, the prop,
-- stopping, a single emote ending by itself, favourites) and every emote's clip in anims/emotes.json.
-- Run from the repository root: luajit tests/d8-emotes_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; print('FAIL ' .. what) end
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
function GetPlayer(src) if src == 1 then return { source = 1, entityId = 40, position = { x = 5, y = 60, z = -3 } } end return nil end
function GetPlayerData(src, key) return data[src .. ':' .. key] end
function SetPlayerData(src, key, v) data[src .. ':' .. key] = v end
function PlayAnimation(e, anim, opts) calls[#calls + 1] = { 'play', e, anim, opts }; return true end
function StopAnimation(e, anim) calls[#calls + 1] = { 'stop', e, anim }; return true end
function CreateObject(model, pos, rot, opts) nextHandle = nextHandle + 1; objects[nextHandle] = { model = model }; return nextHandle end
function AttachObjectToEntity(h, e, bone, off, rot) objects[h].attached = { e = e, bone = bone, off = off, rot = rot }; return true end
function DeleteObject(h) objects[h] = nil; return true end
function SetTimeout(ms, fn) timers[#timers + 1] = { ms = ms, fn = fn } end
local downed = {}
function IsPlayerDowned(src) return downed[src] == true end
function exports() end
local realPrint = print
print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end printed[#printed + 1] = table.concat(t, ' ') end

for _, f in ipairs({ ROOT .. 'config.default.lua', ROOT .. 'shared/util.lua', ROOT .. 'server/main.lua' }) do
    assert(loadfile(f))()
end
local function call(name, src, ...) source = src; handlers[name](...) end
local function last(name) for i = #toClient, 1, -1 do if toClient[i].name == name then return toClient[i] end end end

-- the list
local list = decode(readFile(ROOT .. 'data/emotes.json'))
local clips = decode(readFile(ROOT .. 'anims/emotes.json'))
check(#list == 12, 'the list has 12 emotes (' .. #list .. ')')
local missing = {}
for _, e in ipairs(list) do
    local file, clip = e.anim:match('^(.-)#(.+)$')
    if file ~= 'anims/emotes.json' or not clips[clip] then missing[#missing + 1] = e.name end
    local c = clips[clip]
    if c and (c.loop ~= e.loop or (c.mask == 'upper') ~= e.upperBody or math.abs(c.length - e.length) > 1e-6) then missing[#missing + 1] = e.name .. '(differs)' end
end
check(#missing == 0, 'every emote names a clip in anims/emotes.json with the same loop, mask and length ' .. table.concat(missing, ','))
check(printed[1] and printed[1]:find('Loaded 12 emote', 1, true), 'the server loads all 12 emotes: ' .. tostring(printed[1]))

-- a single emote on the player's entity for everyone
call('d8-emotes:play', 1, 'wave')
local c = calls[#calls]
check(c and c[1] == 'play' and c[2] == 40 and c[3] == 'd8-emotes:anims/emotes.json#wave' and c[4].upperBody == true and c[4].loop == false,
    'wave: PlayAnimation on the player entity with the clip of this resource, upper body, once')
check(last('d8-emotes:state') and last('d8-emotes:state').args[1] == 'wave', 'the client hears its emote plays')
check(#timers == 1 and timers[1].ms == 2300, 'a single emote ends by itself after its length (' .. (timers[1] and timers[1].ms or '-') .. ' ms)')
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
check(calls[#calls][1] == 'stop' and calls[#calls][2] == 40 and next(objects) == nil and last('d8-emotes:state').args[1] == false,
    'stop: StopAnimation on the player, the prop removed, the client told')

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

print = realPrint
print(passed .. ' passed, ' .. failed .. ' failed')
os.exit(failed == 0 and 0 or 1)
