-- d8-radio: opening a radio on the server, for a player who has not been placed in the world yet (stub natives).
-- Run from the repository root: luajit tests/d8-radio_server_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local R = 'resources/d8-radio/'
print = function() end

local handlers, toClient, notes = {}, {}, {}
local players = {
    [1] = { source = 1, entityId = 101, name = 'Ann', isAdmin = true, position = { x = 10.5, y = 41, z = 11.5 } },
    [2] = { source = 2, entityId = 102, name = 'Bo', isAdmin = true, position = { x = 0, y = 0, z = 0 } },   -- not placed yet
}
function RegisterNetEvent(name, opts, fn) handlers[name] = fn or opts end
function AddEventHandler(name, fn) handlers[name] = fn end
function TriggerClientEvent(name, target, data) toClient[#toClient + 1] = { name = name, target = target, data = data } end
function GetCurrentResourceName() return 'd8-radio' end
function exports() end
function CreateThread() end
function Wait() end
function GetGameTimer() return 0 end
function SendChatMessage() end
function Notify(src, text) notes[#notes + 1] = { src = src, text = text } end
function GetPlayer(src) return players[src] end
function GetPlayers() return { 1, 2 } end
function GetPlayerSteamId(src) return 'Steam_' .. src end
function IsPlayerAceAllowed() return true end
function GetBlock(x, y, z) return { x = x, y = y, z = z, name = 'cntRadio' } end
function GetResourceKvp() return nil end
function SetResourceKvp() end
GetEntityCoords = nil      -- servers have no GetEntityCoords

for _, f in ipairs({ 'config.default.lua', 'shared/util.lua', 'server/main.lua' }) do assert(loadfile(R .. f))() end

source = 2
local ok, err = pcall(handlers['d8-radio:requestOpen'], 10, 41, 12)
check(ok, 'a player not placed yet opens a radio: no error (' .. tostring(err) .. ')')
local told = false
for _, n in ipairs(notes) do if n.src == 2 and n.text == 'Move closer to the radio.' then told = true end end
check(told, 'and is told to come closer')

source = 1
ok, err = pcall(handlers['d8-radio:requestOpen'], 10, 41, 12)
local opened = false
for _, m in ipairs(toClient) do if m.target == 1 and m.name == 'd8-radio:openPanel' then opened = true end end
check(ok and opened, 'a player next to the radio gets the tuner (' .. tostring(err) .. ')')

io.write(('d8-radio_server_test: %d passed, %d failed'):format(passed, failed), '\n')
os.exit(failed == 0 and 0 or 1)
