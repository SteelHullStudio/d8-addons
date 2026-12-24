-- d8-wildlife: what the content scripts patch for each switch in config.lua (stand-ins for PatchXml / ResourceStarted).
-- Run from the repository root: luajit tests/d8-wildlife_content_test.lua [folder with the classic Day8 conversions]
-- With the folder (7-Days-To-Die/day8/[feel]) it also checks that everything on equals the all-in-one remove mod.

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local R = 'resources/d8-wildlife/'

local function manifestScripts()
    local list, inBlock = {}, false
    for line in io.lines(R .. 'resource.lua') do
        if line:match('^content_scripts') then inBlock = true
        elseif inBlock and line:match('^}') then inBlock = false
        elseif inBlock then local f = line:match("'([^']+)'"); if f then list[#list + 1] = f end end
    end
    return list
end

local function newEnv(started)
    local env = setmetatable({}, { __index = _G })
    env.patches, env.printed, env.classes = {}, {}, {}
    env.PatchXml = function(file, op, xpath, value)
        env.patches[#env.patches + 1] = { file = file, op = op, xpath = xpath, value = value }
        local c = file == 'entityclasses.xml' and xpath:match("@name='([^']+)'")
        if c then env.classes[c] = true end
    end
    env.ResourceStarted = function(name) return started ~= nil and started[name] == true end
    env.print = function(s) env.printed[#env.printed + 1] = s end
    return env
end

local function run(owner, started)
    local env = newEnv(started)
    local def = assert(loadfile(R .. 'config.default.lua')); setfenv(def, env); def()
    for k, v in pairs(owner or {}) do env.Config[k] = v end
    for _, f in ipairs(manifestScripts()) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env); chunk()
    end
    return env
end

local function has(env, file, needle)
    for _, p in ipairs(env.patches) do
        if p.file == file and p.xpath:find(needle, 1, true) then return true end
    end
    return false
end

local ALL = { 'animalBear', 'animalBearSmall', 'animalZombieBear', 'animalBoar', 'animalZombieBoar', 'animalBossGrace',
    'animalZombieDog', 'animalSnake', 'animalZombieVulture', 'animalZombieVultureRadiated', 'animalWolf', 'animalDireWolf',
    'animalCoyote', 'animalInsectSwarm', 'animalBeeSwarm' }

-- Defaults: every animal of the all-in-one mod is gone.
local e = run()
local missing = {}
for _, c in ipairs(ALL) do if not e.classes[c] then missing[#missing + 1] = c end end
check(#missing == 0, 'defaults hide every animal class (' .. table.concat(missing, ',') .. ')')
check(has(e, 'blocks.xml', "sleeperBearAnimal") and has(e, 'gameevents.xml', "spawn_bear"), 'bear sleepers and Twitch bears become hostile chickens')
check(has(e, 'challenges.xml', "killWolves") and has(e, 'challenges.xml', "killCoyotes"), 'the wolf and coyote challenges count hostile chickens')
check(has(e, 'entitygroups.xml', '/entitygroups'), 'the hostile chicken groups are there')
check(#e.printed == 0, 'nothing to say in the log')

-- One switch off: that animal is the game's own again, the rest stays gone.
e = run({ Bears = false })
check(not e.classes.animalBear and not has(e, 'blocks.xml', 'sleeperBearAnimal') and not has(e, 'challenges.xml', 'killBears'), 'Bears = false: bears are the game\'s own')
check(e.classes.animalWolf and e.classes.animalBoar, 'the other animals stay gone')
e = run({ InsectSwarms = false })
check(not e.classes.animalInsectSwarm and e.classes.animalBeeSwarm, 'InsectSwarms = false keeps the Rancher swarm, bees stay gone')

-- Only the radiated vultures.
e = run({ RadiatedVulturesOnly = true })
check(e.classes.animalZombieVultureRadiated and not e.classes.animalZombieVulture, 'RadiatedVulturesOnly: radiated gone, normal vultures stay')
check(has(e, 'gameevents.xml', 'spawn_radvulture') and not has(e, 'gameevents.xml', "'spawn_vulture'") and not has(e, 'blocks.xml', 'sleeperVultureAnimal'),
    'RadiatedVulturesOnly: only the radiated Twitch vulture changes, vulture sleepers stay')

-- Everything off: an add-on nobody uses changes nothing.
local off = {}
for _, k in ipairs({ 'Bears', 'Boars', 'Dogs', 'Snakes', 'Vultures', 'Wolves', 'InsectSwarms', 'BeeSwarms' }) do off[k] = false end
e = run(off)
check(#e.patches == 0, 'every switch off: no patch at all (' .. #e.patches .. ')')

-- An older remove mod on the same server: its animals are left to it, nothing double, one line in the log.
e = run(nil, { Feel_Remove_Bears = true })
check(not e.classes.animalBear and not has(e, 'blocks.xml', 'sleeperBearAnimal') and e.classes.animalWolf, 'the classic bear mod in Mods: bears left to it, the rest done here')
check(#e.printed == 1 and e.printed[1]:find('Feel_Remove_Bears', 1, true), 'and says so once, naming it')
e = run(nil, { ['feel-remove_all'] = true })
check(#e.patches == 0 and #e.printed == 1, 'the all-in-one mod runs: d8-wildlife patches nothing and says so once')
e = run(nil, { Feel_Remove_Swarms = true })
check(not e.classes.animalInsectSwarm and not e.classes.animalBeeSwarm and #e.printed == 1, 'the swarm mod: both swarms left to it, one line')
e = run({ SkipWhenOlderModRuns = false }, { Feel_Remove_All = true })
check(e.classes.animalBear and #e.printed == 0, 'SkipWhenOlderModRuns = false: d8-wildlife does it anyway')

-- Everything on equals the classic all-in-one conversion (the same patches; its sleepers use one group name).
local classic = arg and arg[1]
if classic then
    local c = newEnv(nil)
    c.Config = {}
    local d = classic .. '/feel-remove_all/'
    for _, f in ipairs({ 'blocks', 'challenges', 'entitygroups', 'gameevents' }) do
        local chunk = assert(loadfile(d .. 'content/' .. f .. '.lua')); setfenv(chunk, c); chunk()
    end
    local src = io.open(d .. 'server/entityclasses.lua'):read('*a')
    for name in src:gmatch("EditEntityClass%('([^']+)'") do c.classes[name] = true end
    local function key(p)
        local v = p.value
        if type(v) == 'table' then
            local s = {}
            local function walk(t) for k, x in pairs(t) do if type(x) == 'table' then walk(x) elseif k ~= 'value' or tostring(x):find('feelHostileChickens', 1, true) == nil then s[#s + 1] = tostring(k) .. '=' .. tostring(x) end end end
            walk(v); table.sort(s); v = table.concat(s, ';')
        end
        return p.file .. '|' .. p.op .. '|' .. p.xpath .. '|' .. tostring(v)
    end
    local function set(env, skipClasses)
        local s = {}
        for _, p in ipairs(env.patches) do
            if not (skipClasses and p.file == 'entityclasses.xml') and not (p.file == 'entitygroups.xml') then s[key(p)] = true end
        end
        return s
    end
    local mine, theirs = set(run(), true), set(c, false)
    local onlyMine, onlyTheirs = 0, 0
    for k in pairs(mine) do if not theirs[k] then onlyMine = onlyMine + 1; io.write('  only d8-wildlife: ' .. k:sub(1, 140), '\n') end end
    for k in pairs(theirs) do if not mine[k] then onlyTheirs = onlyTheirs + 1; io.write('  only classic: ' .. k:sub(1, 140), '\n') end end
    check(onlyMine == 0 and onlyTheirs == 0, 'everything on = the all-in-one mod (' .. onlyMine .. ' / ' .. onlyTheirs .. ' differ)')
    local e2 = run()
    local diff = 0
    for k in pairs(c.classes) do if not e2.classes[k] then diff = diff + 1 end end
    for k in pairs(e2.classes) do if not c.classes[k] then diff = diff + 1 end end
    check(diff == 0, 'and the same animal classes')
end

io.write(string.format('d8-wildlife content: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
