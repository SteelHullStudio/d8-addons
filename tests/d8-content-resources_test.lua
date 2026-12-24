-- d8-lootbags, d8-skillpoints, d8-rooftop, d8-vending, d8-pallets, d8-starterkit: what their content scripts make
-- from config.lua (stand-ins for the content functions). Run from the repository root:
--   luajit tests/d8-content-resources_test.lua

local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end

local function manifestScripts(R)
    local list, inBlock = {}, false
    for line in io.lines(R .. 'resource.lua') do
        if line:match('^content_scripts') then inBlock = true
        elseif inBlock and line:match('^}') then inBlock = false
        elseif inBlock then local f = line:match("'([^']+)'"); if f then list[#list + 1] = f end end
    end
    return list
end

local function run(res, owner, started)
    local R = 'resources/' .. res .. '/'
    local env = setmetatable({}, { __index = _G })
    local out = { patches = {}, recipes = {}, texts = {}, printed = {} }
    env.PatchXml = function(file, op, xpath, value) out.patches[#out.patches + 1] = { file = file, op = op, xpath = xpath, value = value } end
    env.Recipe = function(name, def) out.recipes[#out.recipes + 1] = { name = name, def = def } end
    env.Text = function(key, t) out.texts[key] = t end
    env.ResourceStarted = function(name) return started ~= nil and started[name] == true end
    env.print = function(s) out.printed[#out.printed + 1] = s end
    local def = assert(loadfile(R .. 'config.default.lua')); setfenv(def, env); def()
    for k, v in pairs(owner or {}) do env.Config[k] = v end
    out.ok, out.err = true, nil
    for _, f in ipairs(manifestScripts(R)) do
        local chunk = assert(loadfile(R .. f)); setfenv(chunk, env)
        out.ok, out.err = pcall(chunk)
        if not out.ok then break end
    end
    return out
end

local function find(out, file, needle)
    local list = {}
    for _, p in ipairs(out.patches) do
        if p.file == file and p.xpath:find(needle, 1, true) then list[#list + 1] = p end
    end
    return list
end

local function older(res, name)
    local o = run(res, nil, { [name] = true })
    check(o.ok and #o.patches == 0 and #o.recipes == 0, res .. ': ' .. name .. ' runs: nothing made')
    check(#o.printed == 1 and o.printed[1]:find(name, 1, true) ~= nil, res .. ': and one log line naming ' .. name)
end

-- ==== d8-lootbags ====
local o = run('d8-lootbags')
check(o.ok and #o.patches == 4, 'lootbags: the classic mod\'s zombie classes (' .. #o.patches .. ' patches)')
check(o.patches[1].value == '0.25' and o.patches[1].xpath:find("contains(@name, 'zombie')", 1, true), 'lootbags: 25 percent = 0.25 on every zombie')
check(#find(o, 'entityclasses.xml', "@name='zombieWightFeral'") == 1, 'lootbags: the feral wight by name')
o = run('d8-lootbags', { LootBagPercent = 10 })
check(o.patches[1].value == '0.1', 'lootbags: LootBagPercent 10 = 0.1')
o = run('d8-lootbags', { LootBagPercent = 150 })
check(not o.ok, 'lootbags: 150 percent is refused')
older('d8-lootbags', 'feel-more_loot_bags_15')

-- ==== d8-skillpoints ====
o = run('d8-skillpoints')
check(o.ok and #o.patches == 1 and o.patches[1].value == '3' and o.patches[1].xpath == '/progression/level/@skill_points_per_level', 'skillpoints: 3 per level')
o = run('d8-skillpoints', { SkillPointsPerLevel = 5, MaxLevel = 200 })
check(#o.patches == 2 and o.patches[1].value == '5' and o.patches[2].value == '200', 'skillpoints: 5 per level and level 200 at most')
o = run('d8-skillpoints', { SkillPointsPerLevel = 2.5 })
check(not o.ok, 'skillpoints: 2.5 is refused')
older('d8-skillpoints', 'feel-skill_points')

-- ==== d8-rooftop ====
o = run('d8-rooftop')
check(o.ok and #o.recipes == 6, 'rooftop: six recipes (' .. #o.recipes .. ')')
check(o.recipes[1].name == 'capChimney' and o.recipes[1].def.craft_area == 'workbench' and o.recipes[1].def.ingredients[1][1] == 'resourceElectricParts', 'rooftop: the cap chimney at the workbench')
o = run('d8-rooftop', { Satellites = false, CraftArea = '' })
check(#o.recipes == 3 and o.recipes[1].def.craft_area == nil, 'rooftop: chimneys only, in the backpack')
o = run('d8-rooftop', nil, { ['feel-chimneys'] = true })
check(#o.recipes == 3 and o.recipes[1].name == 'satelliteUnitLarge' and #o.printed == 1, 'rooftop: the chimney mod runs: only the satellites here, one log line')

-- ==== d8-vending ====
o = run('d8-vending')
check(o.ok, 'vending runs: ' .. tostring(o.err))
local ids = {}
for _, p in ipairs(find(o, 'blocks.xml', 'TraderID')) do ids[p.xpath:match("@name='([^']+)'")] = p.value end
check(ids.cntVendingMachine2 == '60' and ids.cntVendingMachineEnergy == '61' and ids.cntVendingMachineWaterBroken == '62' and ids.cntVendingMachine == nil,
    'vending: the classic mod\'s machine ids, player machines untouched')
local traders = find(o, 'traders.xml', '/traders')
check(#traders == 2, 'vending: stock groups and trader infos')
local energy
for _, t in ipairs(traders[2].value) do if t.id == '61' then energy = t end end
check(energy and energy.reset_interval == '1' and energy.override_buy_markup == '3' and energy[2][2].group == 'feelVendingEnergy' and energy[2][2].count == '2,3',
    'vending: energy machine restocks daily at 3x, 2 - 3 of the energy group')
o = run('d8-vending', { RestockDays = 3 })
local t3 = find(o, 'traders.xml', '/traders')
check(o.ok and t3[2] and t3[2].value[1].reset_interval == '3', 'vending: RestockDays 3 (' .. tostring(o.err) .. ')')
older('d8-vending', 'feel-themed_vending')

-- ==== d8-pallets ====
o = run('d8-pallets')
check(o.ok, 'pallets runs: ' .. tostring(o.err))
local blocks = find(o, 'blocks.xml', '/blocks/block')
check(#blocks == 212, 'pallets: 212 blocks become containers (' .. #blocks .. ')')
local loot = find(o, 'loot.xml', '/lootcontainers')[1].value
local nGroups, nContainers, cement, tall = 0, 0, nil, nil
for _, e in ipairs(loot) do
    if e[1] == 'lootgroup' then nGroups = nGroups + 1 else nContainers = nContainers + 1 end
    if e.name == 'feelPallets_cement_full' then cement = e end
    if e.name == 'laundryPileTall' then tall = e end
end
check(nGroups == 59 and nContainers == 212, 'pallets: 59 groups and 212 containers, as the classic mod')
check(cement and cement[2].count == '20,30', 'pallets: a full cement pallet gives 20 - 30')
check(tall and tall.destroy_on_close == 'false' and tall[2].group == 'feelPallets_laundry_full' and blocks[1].value[2][2][2].value == 'laundryPileTall',
    'pallets: each block rolls its own container, named after the block')
o = run('d8-pallets', { AmountScale = 0.5, KindsOff = { 'laundry' }, Keep = { 'palletBagBlankTileWhite' } })
loot = find(o, 'loot.xml', '/lootcontainers')[1].value
for _, e in ipairs(loot) do if e.name == 'feelPallets_cement_full' then cement = e end end
check(cement[2].count == '10,15', 'pallets: AmountScale 0.5 halves the amounts')
check(#find(o, 'blocks.xml', 'laundryPileTall') == 0 and #find(o, 'blocks.xml', 'palletBagBlankTileWhite') == 0, 'pallets: KindsOff and Keep leave those blocks alone')
older('d8-pallets', 'feel-lootables')

-- ==== d8-starterkit ====
o = run('d8-starterkit')
check(o.ok, 'starterkit runs: ' .. tostring(o.err))
check(#o.recipes == 15 and o.recipes[1].name == 'FeelCharacterHunter' and o.recipes[1].def.ingredients[1][1] == 'FeelChooseCharacter', 'starterkit: 15 packs crafted from Choose Your Class')
local items = find(o, 'items.xml', '/items')[1].value
check(#items == 16 and items[1].name == 'FeelChooseCharacter', 'starterkit: the chooser and 15 pack items, the classic names')
local hunter = items[2]
local create
for _, p in ipairs(hunter) do if type(p) == 'table' and p.class == 'Action0' then create = p[2].value end end
check(create and create:find('gunRifleT1HuntingRifle', 1, true) and create:sub(1, 13) == 'keystoneBlock', 'starterkit: the hunter pack has its rifle and the basics')
local icons = 0
for _, it in ipairs(items) do for _, p in ipairs(it) do if type(p) == 'table' and p.name == 'CustomIcon' and p.value:match('^Character') then icons = icons + 1 end end end
check(icons == 0, 'starterkit: only the game\'s own icons, no image files')
check(type(o.texts.FeelCharacterHunter) == 'table' and o.texts.FeelCharacterHunter.nl == 'Startpakket: Jager', 'starterkit: texts in the game\'s languages')
check(#find(o, 'entityclasses.xml', 'ItemsOnEnterGame') == 3, 'starterkit: new characters get the chooser in the three survival modes')
local own = { { key = 'Cook', icon = 'foodBaconAndEggs', tint = 'aa8844', items = { { 'foodBaconAndEggs', 5 } }, name = 'Starter Pack: Cook' } }
o = run('d8-starterkit', { Classes = own, GiveOnNewCharacter = false })
check(o.ok and #o.recipes == 1 and o.texts.FeelCharacterCook == 'Starter Pack: Cook', 'starterkit: an own class from config.lua, with its name')
check(#find(o, 'entityclasses.xml', 'ItemsOnEnterGame') == 0, 'starterkit: GiveOnNewCharacter false')
o = run('d8-starterkit', { Classes = { { key = 'X', tint = 'red', items = { { 'foodBaconAndEggs', 1 } } } } })
check(not o.ok, 'starterkit: a tint that is not rrggbb is refused')
o = run('d8-starterkit', { Texts = { FeelChooseCharacterDesc = 'Pick one.' } })
check(o.texts.FeelChooseCharacterDesc == 'Pick one.' and type(o.texts.FeelChooseCharacter) == 'table', 'starterkit: a text from config.lua replaces the built-in one')
older('d8-starterkit', 'Feel_Starter_Kit')

io.write(string.format('d8 content resources: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
