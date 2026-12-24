-- d8-starterkit: "Choose Your Class" (FeelChooseCharacter), one pack item and one recipe per class, and the start item.

local OLDER = { 'Feel_Starter_Kit', 'feel-starterkit' }
if Config.SkipWhenOlderModRuns ~= false then
    for _, name in ipairs(OLDER) do
        if ResourceStarted(name) then
            print('[d8-starterkit] ' .. name .. ' runs on this server: it gives the starter kits, d8-starterkit changes nothing. Remove one of the two.')
            return
        end
    end
end

local CHOOSER = 'FeelChooseCharacter'
local own = Config.Texts or {}
-- A text from config.lua (Config.Texts) wins over the built-in one.
local function text(key, default) Text(key, own[key] or default) end
local classes = Config.Classes or {}
if #classes == 0 then return end

local function tintProperty(list, tint)
    if type(tint) == 'string' and tint ~= '' then
        if not tint:match('^%x%x%x%x%x%x$') then error("d8-starterkit: a tint is 'rrggbb' (6 hex digits), not '" .. tint .. "'") end
        list[#list + 1] = { 'property', name = 'CustomIconTint', value = tint }
    end
end

local chooser = { 'item', name = CHOOSER,
    { 'property', name = 'DescriptionKey', value = CHOOSER .. 'Desc' },
    { 'property', name = 'Meshfile', value = 'Items/Misc/Book' },
    { 'property', name = 'CustomIcon', value = Config.ChooserIcon or 'bookArmoredUp' },
    { 'property', name = 'Material', value = 'Mpaper' },
    { 'property', name = 'HoldType', value = '21' },
    { 'property', name = 'Stacknumber', value = '1' },
    { 'property', name = 'Weight', value = '1' },
    { 'property', name = 'Group', value = 'Special Items' },
    { 'property', class = 'Preview',
        { 'property', name = 'Zoom', value = '10' }, { 'property', name = 'Pos', value = '0,-0.2' }, { 'property', name = 'Rot', value = '90,45,0' } },
}
tintProperty(chooser, Config.ChooserTint)
local items = { chooser }

local seen = {}
for i, c in ipairs(classes) do
    local key = c.key
    if type(key) ~= 'string' or not key:match('^%w+$') then error('d8-starterkit: Config.Classes[' .. i .. '].key must be letters and digits') end
    if seen[key] then error('d8-starterkit: class ' .. key .. ' is there twice') end
    seen[key] = true
    local names, counts = {}, {}
    for j, e in ipairs(c.items or {}) do
        local n = tonumber(e[2] or 1)
        if type(e[1]) ~= 'string' or n == nil or n < 1 or n % 1 ~= 0 then error('d8-starterkit: ' .. key .. ' items[' .. j .. '] must be { item, whole count }') end
        names[#names + 1] = e[1]
        counts[#counts + 1] = tostring(n)
    end
    if #names == 0 then error('d8-starterkit: class ' .. key .. ' has no items') end
    local item = 'FeelCharacter' .. key
    local def = { 'item', name = item,
        { 'property', name = 'Extends', value = 'noteTestersDelightAdmin' },
        { 'property', name = 'CreativeMode', value = 'None' },
        { 'property', name = 'CustomIcon', value = c.icon or 'medicalFirstAidKit' },
        { 'property', name = 'DescriptionKey', value = item .. 'Desc' },
        { 'property', name = 'EconomicValue', value = '0' },
        { 'property', class = 'Action0',
            { 'property', name = 'Create_item', value = table.concat(names, ', ') },
            { 'property', name = 'Create_item_count', value = table.concat(counts, ', ') },
        },
    }
    tintProperty(def, c.tint)
    items[#items + 1] = def
    Recipe(item, { count = 1, ingredients = { { CHOOSER, 1 } } })
    local texts = D8StarterKitTexts[item]
    text(item, c.name or texts or ('Starter Pack: ' .. key))
    text(item .. 'Desc', c.description or D8StarterKitTexts[item .. 'Desc'] or table.concat(names, ', '))
end

PatchXml('items.xml', 'append', '/items', items)
text(CHOOSER, D8StarterKitTexts[CHOOSER])
text(CHOOSER .. 'Desc', D8StarterKitTexts[CHOOSER .. 'Desc'])

if Config.GiveOnNewCharacter ~= false then
    for _, mode in ipairs({ 'GameModeSurvival', 'GameModeSurvivalSP', 'GameModeSurvivalMP' }) do
        PatchXml('entityclasses.xml', 'append',
            "/entity_classes/entity_class[@name='playerMale']/property[@class='ItemsOnEnterGame']/property[@name='" .. mode .. "']/@value",
            ',' .. CHOOSER)
    end
end
