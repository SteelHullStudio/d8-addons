-- d8-tv: where the glass is on every vanilla TV model of 7 Days to Die 3.5 (and on the TV-like screens: computer
-- monitors and laptops), so a channel fills exactly the TV's own screen.
--
-- The numbers were measured from the game's own models (the flat screen part every TV model has), see
-- tests/measure_models.py; tests/fit_test.lua checks the table against the game's blocks.xml.
--
-- D8Tv.Models: one entry per model (the Model of blocks.xml without "Prefab.prefab"). Metres, in the model's own
-- space: x = the model's x axis, y = up, z = the direction the glass faces at block rotation 0 (north). The model's
-- origin is where the game puts the model on its block (see D8Tv.Blocks).
--   glass  = { x, y, z }        the middle of the glass (on the curved CRT glass: the plane through its front-most point)
--   size   = { w, h }           the glass's width and height
--   tilt   = { pitch, yaw, roll }  only for a glass that does not face straight along +z (degrees, as Unity turns:
--                                  roll, then pitch, then yaw); the laptop's lid leans back, the fallen TVs lie face down
--   curved = true               the glass bulges (the CRT): the flat screen goes in front of its front-most point
--   opening = { w, h }          on a curved glass, the opening in the bezel around it: the flat screen fills that
--                               (same middle), so from an angle the bezel's inner edge shows before the glass does
--   box    = { x0, y0, z0, x1, y1, z1 }  the whole model as the game draws it; the client compares it with the model
--            in the game to find how far the game lifted or lowered it (a TV standing on soil follows the ground)
--
-- D8Tv.Blocks: one entry per block name: the model it shows and how the game sets that model on the block, as in
-- blocks.xml (ModelOffset; MultiBlockDim for a TV of several blocks). The game puts the model at
--   block + (0.5, 0, 0.5) + rotation * (offset + (dx, -0.5, dz)) + (0, 0.5, 0)
-- where dx (dz) is -0.5 when the TV is an even number of blocks wide (deep), else 0, and the block is the TV's first
-- (parent) block. tv = false: known, but not a TV unless its name is in Config.TvBlockNames (the fallen TVs lie face
-- down; monitors and laptops are not TVs by default).
--
-- Modded TVs: add their models and blocks in config.lua (Config.TvModels, Config.TvBlocks), in the same format.

D8Tv = D8Tv or {}

D8Tv.Models = {
    -- Flat TVs: the glass faces +z, the stand models stand on the block's floor, the wall models hang at its back.
    TVExtraSmallStand              = { glass = {  0.0000,  0.3371, -0.0958 }, size = { 0.9327, 0.4856 },
                                       box = { -0.4802, 0.0011, -0.1961, 0.4802, 0.5963, 0.0136 } },
    TVExtraSmallStandEBS           = { glass = {  0.0000,  0.3371, -0.0958 }, size = { 0.9327, 0.4856 },
                                       box = { -0.4802, 0.0011, -0.1961, 0.4802, 0.5963, 0.0136 } },
    TVExtraSmallStandFallen        = { glass = {  0.0000,  0.0418, -0.0037 }, size = { 0.9327, 0.4856 }, tilt = { 79.46, -180.00, -180.00 },
                                       box = { -0.4802, -0.0237, -0.3540, 0.4802, 0.2018, 0.2573 } },
    TVExtraSmallWall               = { glass = {  0.0000,  0.3371, -0.4458 }, size = { 0.9327, 0.4856 },
                                       box = { -0.4802, 0.0582, -0.4796, 0.4802, 0.5963, -0.4382 } },
    TVExtraSmallWallEBS            = { glass = {  0.0000,  0.3371, -0.4458 }, size = { 0.9327, 0.4856 },
                                       box = { -0.4802, 0.0582, -0.4796, 0.4802, 0.5963, -0.4382 } },
    TVSmallStand3Block             = { glass = {  0.0000,  0.5210, -0.3122 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, -0.0126, -0.4714, 0.8261, 0.9326, -0.1384 } },
    TVSmallStand3BlockEBS          = { glass = {  0.0000,  0.5210, -0.3122 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, -0.0126, -0.4714, 0.8261, 0.9326, -0.1384 } },
    TVSmallStand3BlockFallen       = { glass = {  0.0388,  0.0991,  0.2397 }, size = { 1.6046, 0.7711 }, tilt = { 80.60, -170.80, -180.00 },
                                       box = { -0.8468, -0.0127, -0.3636, 0.9206, 0.3433, 0.7813 } },
    TVSmallWall3Block              = { glass = {  0.0000,  0.5210, -0.4722 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, 0.0780, -0.5258, 0.8261, 0.9326, -0.4601 } },
    TVSmallWall3BlockEBS           = { glass = {  0.0000,  0.5210, -0.4722 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, 0.0780, -0.5258, 0.8261, 0.9326, -0.4601 } },
    TVSmallStand2Block             = { glass = {  0.0000,  0.5410, -0.3122 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, 0.0074, -0.4714, 0.8261, 0.9526, -0.1384 } },
    TVSmallStand2BlockEBS          = { glass = {  0.0000,  0.5410, -0.3122 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, 0.0074, -0.4714, 0.8261, 0.9526, -0.1384 } },
    TVSmallWall2Block              = { glass = {  0.0000,  0.5210, -0.4722 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, 0.0780, -0.5258, 0.8261, 0.9326, -0.4601 } },
    TVSmallWall2BlockEBS           = { glass = {  0.0000,  0.5210, -0.4722 }, size = { 1.6046, 0.7711 },
                                       box = { -0.8261, 0.0780, -0.5258, 0.8261, 0.9326, -0.4601 } },
    TVLargeStand3Block             = { glass = {  0.0090,  0.8930, -0.2843 }, size = { 2.4397, 1.2702 },
                                       box = { -1.2470, -0.0110, -0.4583, 1.2650, 1.5710, -0.0405 } },
    TVLargeStand3BlockEBS          = { glass = {  0.0090,  0.8930, -0.2843 }, size = { 2.4397, 1.2702 },
                                       box = { -1.2470, -0.0110, -0.4583, 1.2650, 1.5710, -0.0405 } },
    TVLargeWall3Block              = { glass = { -0.4990,  1.0230, -0.4203 }, size = { 2.4397, 1.2702 },
                                       box = { -1.7550, 0.2934, -0.5086, 0.7570, 1.7010, -0.4004 } },
    TVLargeWall3BlockEBS           = { glass = { -0.4990,  1.0230, -0.4203 }, size = { 2.4397, 1.2702 },
                                       box = { -1.7550, 0.2934, -0.5086, 0.7570, 1.7010, -0.4004 } },
    TVLargeStand4Block             = { glass = {  0.0090,  0.8930, -0.2843 }, size = { 2.4397, 1.2702 },
                                       box = { -1.2470, -0.0110, -0.4583, 1.2650, 1.5710, -0.0405 } },
    TVLargeStand4BlockEBS          = { glass = {  0.0090,  0.8930, -0.2843 }, size = { 2.4397, 1.2702 },
                                       box = { -1.2470, -0.0110, -0.4583, 1.2650, 1.5710, -0.0405 } },
    TVLargeWall4Block              = { glass = { -0.4990,  1.0230, -0.4203 }, size = { 2.4397, 1.2702 },
                                       box = { -1.7550, 0.2934, -0.5086, 0.7570, 1.7010, -0.4004 } },
    TVLargeWall4BlockEBS           = { glass = { -0.4990,  1.0230, -0.4203 }, size = { 2.4397, 1.2702 },
                                       box = { -1.7550, 0.2934, -0.5086, 0.7570, 1.7010, -0.4004 } },

    -- The old tube TV: a curved glass, about 4:3, that bulges 4.4 cm; the screen fills the opening in the bezel.
    tvCRT                          = { glass = {  0.0000,  0.4137,  0.2622 }, size = { 0.6361, 0.4849 }, curved = true, opening = { 0.6598, 0.5065 },
                                       box = { -0.4000, 0.0000, -0.2587, 0.4000, 0.7358, 0.2622 } },
    tvCRTPlayerOff                 = { glass = {  0.0000,  0.4137,  0.2622 }, size = { 0.6361, 0.4849 }, curved = true, opening = { 0.6598, 0.5065 },
                                       box = { -0.4000, 0.0000, -0.2587, 0.4000, 0.7358, 0.2622 } },
    tvCRTPlayerOn                  = { glass = {  0.0000,  0.4137,  0.2622 }, size = { 0.6361, 0.4849 }, curved = true, opening = { 0.6598, 0.5065 },
                                       box = { -0.4000, 0.0000, -0.2587, 0.4000, 0.7358, 0.2622 } },

    -- Computer monitors (16:10) and laptops: TV-like screens, not TVs by default.
    monitor                        = { glass = { -0.0012,  0.3888,  0.0813 }, size = { 0.6609, 0.4182 },
                                       box = { -0.3504, 0.0039, -0.1941, 0.3479, 0.6130, 0.0859 } },
    monitorScreen2                 = { glass = { -0.0012,  0.3888,  0.0813 }, size = { 0.6609, 0.4182 },
                                       box = { -0.3504, 0.0039, -0.1941, 0.3479, 0.6130, 0.0859 } },
    monitorKeyboardMouse           = { glass = { -0.0174,  0.3888,  0.0773 }, size = { 0.6609, 0.4182 },
                                       box = { -0.4618, -0.0004, -0.1981, 0.3317, 0.6130, 0.3522 } },
    monitorKeyboardMouseScreen2    = { glass = { -0.0174,  0.3888,  0.0773 }, size = { 0.6609, 0.4182 },
                                       box = { -0.4618, -0.0004, -0.1981, 0.3317, 0.6130, 0.3522 } },
    monitorKeyboardMouse2          = { glass = { -0.0174,  0.3888,  0.0773 }, size = { 0.6609, 0.4182 },
                                       box = { -0.4094, -0.0004, -0.1981, 0.3317, 0.6130, 0.3734 } },
    monitorKeyboardMouse2Screen2   = { glass = { -0.0174,  0.3888,  0.0773 }, size = { 0.6609, 0.4182 },
                                       box = { -0.4094, -0.0004, -0.1981, 0.3317, 0.6130, 0.3734 } },
    monitorKeyboardMousePC         = { glass = { -0.5174,  0.3888,  0.0773 }, size = { 0.6609, 0.4182 },
                                       box = { -1.1984, -0.0005, -0.1981, -0.1683, 0.6130, 0.3522 } },
    monitorKeyboardMousePCScreen2  = { glass = { -0.5174,  0.3888,  0.0773 }, size = { 0.6609, 0.4182 },
                                       box = { -1.1984, -0.0005, -0.1981, -0.1683, 0.6130, 0.3522 } },
    laptopOpen                     = { glass = {  0.0010,  0.2385, -0.2093 }, size = { 0.5406, 0.3330 }, tilt = { -9.44, 0.00, 0.00 },
                                       box = { -0.2989, 0.0000, -0.2588, 0.2989, 0.4481, 0.2553 } },
    laptopOpenScreen2              = { glass = {  0.0010,  0.2385, -0.2093 }, size = { 0.5406, 0.3330 }, tilt = { -9.44, 0.00, 0.00 },
                                       box = { -0.2989, 0.0000, -0.2588, 0.2989, 0.4481, 0.2553 } },
}

D8Tv.Blocks = {
    -- TVs (blocks.xml "TV's"; tvBlockVariantHelper is the creative menu entry that places one of them)
    tvSmallStand1x1            = { model = 'TVSmallStand3Block',       offset = { 0, 0, 0 } },
    tvSmallStand1x1EBS         = { model = 'TVSmallStand3BlockEBS',    offset = { 0, 0, 0 } },
    tvSmallStand1x1Fallen      = { model = 'TVSmallStand3BlockFallen', offset = { 0, 0, 0 }, tv = false },
    tvSmallWall1x1             = { model = 'TVSmallWall3Block',        offset = { 0, 0, 0.05 } },
    tvSmallWall1x1EBS          = { model = 'TVSmallWall3BlockEBS',     offset = { 0, 0, 0.05 } },
    tvSmallStand2x1            = { model = 'TVSmallStand2Block',       offset = { 0, 0, 0.05 }, dim = { 2, 1, 1 } },
    tvSmallStand2x1EBS         = { model = 'TVSmallStand2BlockEBS',    offset = { 0, 0, 0.05 }, dim = { 2, 1, 1 } },
    tvSmallWall2x1             = { model = 'TVSmallWall2Block',        offset = { 0, 0, 0.05 }, dim = { 2, 1, 1 } },
    tvSmallWall2x1EBS          = { model = 'TVSmallWall2BlockEBS',     offset = { 0, 0, 0.05 }, dim = { 2, 1, 1 } },
    tvLargeStand2x2            = { model = 'TVLargeStand3Block',       offset = { 0, 0, 0 },    dim = { 2, 2, 1 } },
    tvLargeStand2x2EBS         = { model = 'TVLargeStand3BlockEBS',    offset = { 0, 0, 0 },    dim = { 2, 2, 1 } },
    tvLargeWall2x2             = { model = 'TVLargeWall3Block',        offset = { 0.5, 0, 0 },  dim = { 2, 2, 1 } },
    tvLargeWall2x2EBS          = { model = 'TVLargeWall3BlockEBS',     offset = { 0.5, 0, 0 },  dim = { 2, 2, 1 } },
    tvLargeStand3x2            = { model = 'TVLargeStand4Block',       offset = { 0, 0, 0 } },
    tvLargeStand3x2EBS         = { model = 'TVLargeStand4BlockEBS',    offset = { 0, 0, 0 } },
    tvLargeWall3x2             = { model = 'TVLargeWall4Block',        offset = { 0.5, 0, 0 } },
    tvLargeWall3x2EBS          = { model = 'TVLargeWall4BlockEBS',     offset = { 0.5, 0, 0 } },
    tvExtraSmallStand1x1       = { model = 'TVExtraSmallStand',        offset = { 0, 0, 0 } },
    tvExtraSmallStand1x1EBS    = { model = 'TVExtraSmallStandEBS',     offset = { 0, 0, 0 } },
    tvExtraSmallStandFallen1x1 = { model = 'TVExtraSmallStandFallen',  offset = { 0, 0, 0 }, tv = false },
    tvExtraSmallWall1x1        = { model = 'TVExtraSmallWall',         offset = { 0, 0, 0 } },
    tvExtraSmallWall1x1EBS     = { model = 'TVExtraSmallWallEBS',      offset = { 0, 0, 0 } },
    tvCRT                      = { model = 'tvCRT',                    offset = { 0, 0, 0 } },
    tvCRT_PlayerOff            = { model = 'tvCRTPlayerOff',           offset = { 0, 0, 0 } },
    tvCRT_PlayerOn             = { model = 'tvCRTPlayerOn',            offset = { 0, 0, 0 } },
    tvCRTNoGndAlign            = { model = 'tvCRT',                    offset = { 0, 0, 0 } },
    tvBlockVariantHelper       = { model = 'TVSmallStand3Block',       offset = { 0, 0, 0 } },

    -- TV-like screens: add a name to Config.TvBlockNames to make it a TV
    decoComputerMonitor                      = { model = 'monitor',                       offset = { 0, 0, 0 },   tv = false },
    decoComputerMonitorScreen2               = { model = 'monitorScreen2',                offset = { 0, 0, 0 },   tv = false },
    decoComputerMonitorKeyboardMouse         = { model = 'monitorKeyboardMouse',          offset = { 0, 0, 0 },   tv = false },
    decoComputerMonitorKeyboardMouseScreen2  = { model = 'monitorKeyboardMouseScreen2',   offset = { 0, 0, 0 },   tv = false },
    decoComputerMonitorKeyboardMouse2        = { model = 'monitorKeyboardMouse2',         offset = { 0, 0, 0 },   tv = false },
    decoComputerMonitorKeyboardMouse2Screen2 = { model = 'monitorKeyboardMouse2Screen2',  offset = { 0, 0, 0 },   tv = false },
    decoComputerMonitorKeyboardMousePC       = { model = 'monitorKeyboardMousePC',        offset = { 0.5, 0, 0 }, dim = { 2, 1, 1 }, tv = false },
    decoComputerMonitorKeyboardMousePCScreen2 = { model = 'monitorKeyboardMousePCScreen2', offset = { 0.5, 0, 0 }, dim = { 2, 1, 1 }, tv = false },
    decoLaptop                               = { model = 'laptopOpen',                    offset = { 0, 0, 0 },   tv = false },
    decoLaptopScreen2                        = { model = 'laptopOpenScreen2',             offset = { 0, 0, 0 },   tv = false },
}

-- Vanilla blocks with "TV" in their name that are no TVs: the store pallets of boxed TVs are loot containers.
D8Tv.NotTvs = {
    cntStoreElectronicsPalletTvFallen = true,
    cntStoreElectronicsPalletTvStanding = true,
}
