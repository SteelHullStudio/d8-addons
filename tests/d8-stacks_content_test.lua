-- d8-stacks: what the content scripts make from config.lua (stand-ins for EditItem / EditBlock / ResourceStarted).
-- Run from the repository root: luajit tests/d8-stacks_content_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local R = 'resources/d8-stacks/'

local function manifestScripts()
    local list, inBlock = {}, false
    for line in io.lines(R .. 'resource.lua') do
        if line:match('^content_scripts') then inBlock = true
        elseif inBlock and line:match('^}') then inBlock = false
        elseif inBlock then local f = line:match("'([^']+)'"); if f then list[#list + 1] = f end end
    end
    return list
end

-- Runs the content with the defaults plus `owner` (what a server owner puts in config.lua) and the started names.
local function run(owner, started)
    local env = setmetatable({}, { __index = _G })
    local items, blocks, printed = {}, {}, {}
    env.EditItem = function(name, def) items[#items + 1] = { name, def.properties.Stacknumber } end
    env.EditBlock = function(name, def) blocks[#blocks + 1] = { name, def.properties.Stacknumber } end
    env.ResourceStarted = function(name) return started ~= nil and started[name] == true end
    env.print = function(s) printed[#printed + 1] = s end
    local def = assert(loadfile(R .. 'config.default.lua')); setfenv(def, env); def()
    for k, v in pairs(owner or {}) do env.Config[k] = v end
    local ok, err = true, nil
    for _, f in ipairs(manifestScripts()) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env)
        ok, err = pcall(chunk)
        if not ok then break end
    end
    local byName = {}
    for _, e in ipairs(items) do byName[e[1]] = e[2] end
    for _, e in ipairs(blocks) do byName[e[1]] = e[2] end
    return { items = items, blocks = blocks, size = byName, printed = printed, ok = ok, err = err }
end

-- The defaults are what the classic x30000 mod set: the game's size x 30000, at most 65535.
local r = run()
check(r.ok, 'defaults run: ' .. tostring(r.err))
check(#r.items == 251 and #r.blocks == 126, 'every listed item and block gets a stack (' .. #r.items .. ', ' .. #r.blocks .. ')')
check(r.size.meleeToolTorch == 65535, 'a torch (50) stacks to 65535')
check(r.size.meleeToolRepairT3Nailgun == 30000, 'a nailgun (1) stacks to 30000')
check(r.size.keystoneBlock == 30000, 'a land claim block (1) stacks to 30000')
local over = 0
for _, e in ipairs(r.items) do if e[2] > 65535 or e[2] < 1 then over = over + 1 end end
check(over == 0, 'no stack above 65535 or below 1')

-- The size from config.lua.
r = run({ Multiplier = 10 })
check(r.size.meleeToolTorch == 500 and r.size.ammo9mmBulletBall == 3000, 'Multiplier 10: torch 500, 9mm 3000')
r = run({ Multiplier = 1 })
check(#r.items == 0 and #r.blocks == 0, 'Multiplier 1: the game\'s own sizes, nothing patched')
r = run({ Max = 30000 })
check(r.size.meleeToolTorch == 30000, 'Max 30000 (a world with a Stack Size option): torch 30000')
r = run({ Max = 100000 })
check(r.size.meleeToolTorch == 65535, 'Max above 65535 stays 65535, the most the game saves')
r = run({ Items = { meleeToolTorch = 64, myModItem = 70000 }, Blocks = { keystoneBlock = 3 } })
check(r.size.meleeToolTorch == 64 and r.size.keystoneBlock == 3, 'exact sizes win')
check(r.size.myModItem == 65535, 'an item the list does not have gets its exact size, at most 65535')
r = run({ Keep = { 'meleeToolTorch' } })
check(r.size.meleeToolTorch == nil and r.size.meleeToolRepairT3Nailgun == 30000, 'Keep leaves an item at the game\'s own size')
r = run({ Multiplier = 0 })
check(not r.ok and tostring(r.err):find('Multiplier'), 'Multiplier 0 stops the content with a clear message')

-- An older stack mod on the same server: nothing double, one line in the log.
r = run(nil, { ['feel-betterstacks_multiply_30000'] = true })
check(r.ok and #r.items == 0 and #r.blocks == 0, 'the classic mod in Mods: d8-stacks changes nothing')
check(#r.printed == 1 and r.printed[1]:find('feel-betterstacks_multiply_30000', 1, true), 'and says so once, naming it')
r = run(nil, { ['feel-better_stacks'] = true })
check(#r.items == 0, 'its Day8 resource too')
r = run({ SkipWhenOlderModRuns = false }, { ['feel-better_stacks'] = true })
check(#r.items == 251, 'SkipWhenOlderModRuns = false: d8-stacks sets them anyway')

io.write(string.format('d8-stacks content: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
