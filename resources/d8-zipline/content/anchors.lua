-- d8-zipline: the two blocks, on the game's own small relay model. The names are what the rest of the resource looks for.
local T = Config.Text or {}

local function block(o, name, description, extra)
    local p = {
        CreativeMode = 'Player', Material = 'Mmetal', Shape = 'ModelEntity',
        Model = '@:Entities/Electrical/relayPrefab.prefab', ImposterDontBlock = true, WaterFlow = 'permitted', HandleFace = 'Bottom',
        Collide = 'movement,melee,bullet,arrow,rocket', StabilitySupport = false,
        MaxDamage = o.MaxDamage or 1500, Stacknumber = 50, EconomicValue = 120,
        SoundPickup = 'relay_grab', SoundPlace = 'relay_place',
        Group = 'Building,advBuilding', FilterTags = 'MC_playerBlocks,SC_playerHelpers', SortOrder1 = 'B156', SortOrder2 = '0001',
        RepairItems = { resourceForgedIron = 3 },
    }
    for k, v in pairs(extra or {}) do p[k] = v end
    return { name = name, description = description, properties = p }
end

local function drops(name)
    return {
        { 'drop', event = 'Harvest', name = 'terrStone', count = '0', tool_category = 'Disassemble' },
        { 'drop', event = 'Destroy', name = name, count = '1' }, -- (no pick-up with the use key: that key runs the cable)
        { 'drop', event = 'Fall', name = name, count = '1', prob = '1', stick_chance = '0' },
    }
end

local A, W = Config.Anchor or {}, Config.WinchAnchor or {}

local anchor = block(A, T.AnchorName or 'Zipline Anchor', T.AnchorDesc or '')
anchor.icon = 'icons/d8ziplineAnchor.png'
anchor.raw = drops('d8ziplineAnchor')
Block('d8ziplineAnchor', anchor)

-- The winch is a consumer of the game's own electricity: connect it with the wire tool.
if (Config.Winch or {}).Enabled ~= false then
    local winch = block(W, T.WinchName or 'Zipline Winch', T.WinchDesc or '', {
        Class = 'Powered', RequiredPower = W.RequiredPower or 20, SortOrder2 = '0002', CustomIconTint = 'ffd0a0',
    })
    winch.icon = 'icons/d8ziplineWinch.png'
    winch.raw = drops('d8ziplineWinch')
    Block('d8ziplineWinch', winch)
end

for name, craft in pairs({ d8ziplineAnchor = A.Craft, d8ziplineWinch = (Config.Winch or {}).Enabled ~= false and W.Craft or nil }) do
    if type(craft) == 'table' then
        Recipe(name, { count = craft.count or 1, craft_time = craft.craft_time or 20, craft_area = craft.craft_area, ingredients = craft.ingredients })
    end
end
