-- d8-buildassist default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Chat command and keys. Players can change the keys in the game's key settings.
    Command = 'build',           -- /build opens the panel, /build off ends build mode
    PanelKey = 'O',              -- open / close the panel (and turn build mode on); K is the ORP phone
    CornerAKey = 'LBRACKET',            -- set selection corner A to the block you look at
    CornerBKey = 'RBRACKET',            -- set selection corner B
    PickKey = 'P',               -- pick the block you look at as the block to repeat / fill with
    ApplyKey = '',               -- optional key that applies the current action ('' = panel or /buildapply)
    UndoKey = '',                -- optional key for undo ('' = panel or /buildundo)

    -- How far the client looks for blocks when you set corners or pick (metres).
    AimDistance = 8.0,

    -- Server: every block an action touches (and the block it copies) must be
    -- within this many metres of the player's eyes.
    MaxReach = 10.0,

    -- Limits per action.
    MaxLine = 16,                            -- blocks in one line (each way with "both sides")
    MaxFill = { x = 8, y = 6, z = 8 },       -- largest fill area
    MaxSelection = { x = 16, y = 8, z = 16 },-- largest upgrade / rotate selection
    MaxBlocksPerAction = 64,                 -- blocks changed at most by one action
    CooldownMs = 1500,                       -- between two actions of one player
    PreviewCooldownMs = 300,                 -- between two previews

    -- Undo of your last action (blocks that changed since are left alone).
    UndoSeconds = 60,
    UndoRefund = true,                       -- give the materials back

    -- Cell lists of other resources (exports PlanCells / BuildCells, used by d8-autoroof)
    MaxCellsPerCall = 2048,                  -- blocks one list may place at most
    CellsPerTick = 8,                        -- blocks placed per step
    CellsTickMs = 100,                       -- milliseconds between two steps
    SyncMaxCells = 128,                      -- PlanCells answers at once up to this many; longer lists: PlanCellsAsync
    BudgetMs = 2,                            -- planning time per server tick, all players together
    MaxJobs = 3,                             -- players planned in the same tick; the others wait their turn

    -- Which helpers players may use.
    Modes = { line = true, fill = true, upgrade = true, rotate = true },

    -- Blocks that may not be repeated or used to fill (substrings of the name).
    -- Blocks with storage or a function, multi-blocks and terrain are never copied.
    DeniedBlocks = { 'landclaim', 'keystone', 'bedroll', 'landmine', 'spike' },
    AllowTerrain = false,

    -- Creative: players with this ace (7DTD admins always) build for free.
    -- Claims, protected areas, reach and limits still apply.
    CreativeAce = 'd8buildassist.creative',
    CreativeMaxBlocksPerAction = 256,
    -- In a world of your own (Singleplayer in the Day8 Launcher) you are always admin, so there the ace would make
    -- everything free. Building costs materials there, as in the game itself; true makes it free.
    CreativeInSingleplayer = false,

    -- Preview colours (r, g, b, a 0-255).
    Colors = {
        Selection = { r = 227, g = 86, b = 26, a = 230 },
        Ghost = { r = 143, g = 207, b = 60, a = 220 },
        Template = { r = 245, g = 235, b = 226, a = 230 },
    },
}
