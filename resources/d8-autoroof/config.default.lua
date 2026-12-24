-- d8-autoroof settings. Copy this file to config.lua to change it; anything left out keeps the value here.
Config = {}

-- Open the roof menu: a key (players change it on the Day8 tab of the game's Controls settings; false: none). HOME is
-- free in the game: it binds every letter by default (L and Z are its selection tools in creative mode). And a
-- chat command (false: none). Ace: only players with it may roof (false: everybody).
Config.Key = 'HOME'
Config.Command = 'roof'
Config.Ace = false

-- How far the wall you point at may be (metres).
Config.MaxDistance = 8

-- Limits of what is looked at and built.
Config.MaxWallHeight = 32      -- how far up from the block you point at the wall top is looked for
Config.MaxSize = 48            -- the building's longest side (blocks)
Config.MaxWallCells = 2000     -- wall-top cells at most
Config.MaxRoofBlocks = 1500    -- blocks one roof places at most
Config.MaxLayers = 24          -- roof layers at most
Config.MaxBoxes = 120          -- preview boxes (the core draws 128 per resource)
Config.PreviewCooldownMs = 300 -- the menu waits this long after a change before it asks again

-- The roof is worked out over several server ticks: at most BudgetMs per tick for all players together (d8-buildassist
-- has its own 2 ms for checking the cells), MaxJobs players in the same tick, the others wait their turn. A newer
-- request of a player replaces the one still running. The walls found are used again for OutlineCacheSeconds while
-- the player only changes the menu on the same wall (a build always looks again).
Config.BudgetMs = 2
Config.MaxJobs = 3
Config.OutlineCacheSeconds = 30

-- Building: blocks per step, milliseconds between steps, and how long the roof can be undone (seconds).
Config.PerTick = 8
Config.TickMs = 100
Config.UndoSeconds = 600

-- An open area behind an even number of walls (a yard inside the building) of at least this many cells stays
-- open when courtyards = 'auto'. A small closed room in the middle of a house is roofed.
Config.CourtyardMinCells = 16

-- Stability, estimated like the game counts it: a block resting on something keeps Max, each step sideways costs
-- Step; at 0 it falls. Warn shows it in the preview; Refuse = true does not build a roof that would partly fall.
Config.Stability = { Warn = true, Max = 15, Step = 1, Refuse = false }

-- The kinds of roof, in the menu's order. distance: what the slope measures (none = flat, side = shed, ridge =
-- gable, edge = hip, center = pyramid). A kind of one's own: height = function(x, z, ctx) return layers end
-- (ctx.edge["x,z"] = steps from the eaves, ctx.run(x, z, 'x' | 'z') = cells before and after, ctx.info = the menu).
Config.Kinds = {
    { id = 'flat',    label = 'Flat',    distance = 'none', flat = true },
    { id = 'shed',    label = 'Shed',    distance = 'side' },
    { id = 'gable',   label = 'Gable',   distance = 'ridge' },
    { id = 'hip',     label = 'Hip',     distance = 'edge' },
    { id = 'pyramid', label = 'Pyramid', distance = 'center' },
}

-- Pitch: layers up per cell inwards. 0.5 makes a stepped roof.
Config.Pitches = {
    { id = 'normal', label = '45 degrees', value = 1 },
    { id = 'steep',  label = 'Steep',      value = 2 },
    { id = 'low',    label = 'Low, stepped', value = 0.5 },
}

Config.MaxOverhang = 3

-- Materials: the game's shape families (the item paid is the family's own, one per block).
Config.Materials = {
    { id = 'wood',       label = 'Wood',            family = 'woodShapes' },
    { id = 'cobblestone', label = 'Cobblestone',    family = 'cobblestoneShapes' },
    { id = 'concrete',   label = 'Concrete',        family = 'concreteShapes' },
    { id = 'steel',      label = 'Steel',           family = 'steelShapes' },
    { id = 'brick',      label = 'Brick',           family = 'brickShapes' },
    { id = 'metal',      label = 'Corrugated metal', family = 'corrugatedMetalShapes' },
    { id = 'frame',      label = 'Frame',           family = 'frameShapes' },
}

-- Shape sets: which shape of the family each piece is. slope rises towards one side, outer is the corner of a
-- hip, inner the valley where two wings meet, cap the ridge or top, fill the blocks below (gable ends, steps),
-- flat a flat roof.
Config.ShapeSets = {
    { id = 'ramps',  label = 'Ramps',  pieces = { slope = 'ramp', outer = 'rampCorner', inner = 'rampInsideCornerFull', cap = 'cube', fill = 'cube', flat = 'cube' } },
    { id = 'blocks', label = 'Blocks', pieces = { slope = 'cube', outer = 'cube', inner = 'cube', cap = 'cube', fill = 'cube', flat = 'cube' } },
}

-- The block rotation (0-3) per side the slope rises to (its high side). From the game's own data: a ramp at
-- rotation 0 is high at the south (its slope plane faces up and north, its south face is closed), and each rotation
-- step turns a block 90 degrees, north to east. The inside corner at rotation 0 is high at the south-west.
Config.Facing = { s = 0, w = 1, n = 2, e = 3 }
Config.InnerFacing = { sw = 0, nw = 1, ne = 2, se = 3 }
-- The outside corner (high at one corner): the game's data does not show its direction; assumed like the inside
-- corner. Not yet checked in the game: if hip corners face the wrong way, turn these.
Config.CornerFacing = { sw = 0, nw = 1, ne = 2, se = 3 }

-- What the menu starts with. low = 'aimed': a shed's low side is the wall you point at.
Config.Defaults = {
    kind = 'gable', pitch = 'normal', overhang = 1, material = 'wood', shapes = 'ramps',
    fillEnds = true, underlay = true, courtyards = 'auto', ridge = 'auto', low = 'aimed',
}

-- Preview colours (0-255).
Config.Colors = {
    Build = { r = 120, g = 210, b = 90, a = 230 },
    Blocked = { r = 230, g = 70, b = 60, a = 230 },
    Falls = { r = 245, g = 160, b = 40, a = 240 },
}

Config.Texts = {
    Title = 'Roof',
    KeyLabel = 'Roof the building you look at',
    NoBuildAssist = 'd8-autoroof needs d8-buildassist 0.1.7 or newer.',
    NoAce = 'You may not build roofs.',
    LookAtWall = 'Look at a wall of your building.',
    nowall = 'There is no wall there.',
    notloaded = 'Part of the building is not loaded.',
    toolarge = 'That building is too large for one roof.',
    TooFar = 'Get closer to the wall.',
    TooMany = 'That roof would take {count} blocks; at most {max} at once.',
    Falls = '{count} blocks would probably fall: make the roof smaller, steeper or put walls under it.',
    Refused = 'Not built: part of it would fall.',
    Nothing = 'There is nothing to build here.',
    Building = 'Building the roof: {count} blocks.',
    Built = 'Roof built: {count} blocks.',
    Undone = 'Roof taken down: {count} blocks, material back.',
    NothingToUndo = 'No roof to take down.',
    -- the menu
    Kind = 'Kind', Pitch = 'Pitch', Overhang = 'Overhang', Material = 'Material', Shapes = 'Shapes',
    FillEnds = 'Gable ends closed', Underlay = 'Supports under the slopes', Courtyards = 'Courtyards open',
    Ridge = 'Ridge', Low = 'Low side', Auto = 'Auto', Aimed = 'The wall I point at',
    North = 'North', East = 'East', South = 'South', West = 'West', AlongX = 'East-west', AlongZ = 'North-south',
    Blocks = 'Blocks', Cost = 'Cost', Have = 'have', Lack = 'lack', Skipped = 'Left out',
    Build = 'Build', Undo = 'Undo', Close = 'Close',
}
