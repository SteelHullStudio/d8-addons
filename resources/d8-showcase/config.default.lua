-- d8-showcase default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.
--
-- A run teleports the admin who starts it from scene to scene, sets time and weather, places blocks and vehicles,
-- opens other resources' screens with demo data, flies a camera and saves screenshots in the admin's own game:
--   <game data folder>/Day8/screenshots/d8-showcase/<family>-<resource>-<shot>.png  (+ manifest.json)
-- Under Proton the game data folder is
--   steamapps/compatdata/251570/pfx/drive_c/users/steamuser/AppData/LocalLow/The Fun Pimps/7 Days To Die
--
-- Positions in a scene are offsets from its place: { x, y, z } where y is metres above the ground at the place
-- (the server finds the ground after the teleport). A scene may give origin = { x = , y = , z = } instead of place.
-- Headings and camera yaw: 0 = north, 90 = east. Use /showcase pos to print where you stand and look.
--
-- Shot modes:
--   'clean' : no HUD, no NUI pages, no crosshair, no hands (raw picture for titles and frames added later)
--   'ui'    : like clean, but the scene's own page (page = 'resource', default: the scene's resource) stays
--   'full'  : everything as the player sees it (HUD and pages), only the crosshair and hands off
-- A shot may have a camera of its own (camera = { ... } as for the scene; the shots after it keep it), and a scene
-- with many shots may take longer than SceneTimeout (timeout = seconds).

-- A small floor under the player and the props, for scenes in the sky studio that need the player's own aim.
local function pad(x0, x1, z0, z1)
    local t = {}
    for x = x0, x1 do for z = z0, z1 do t[#t + 1] = { name = 'concreteShapes:cube', at = { x, -1, z } } end end
    return t
end
local function withPad(list, ...)
    local t = pad(...)
    for i = 1, #list do t[#t + 1] = list[i] end
    return t
end


-- =====================================================================================================================
-- Day8 addon scenes (they run on a plain Day8 server; scenes of addons that are not there are skipped)
-- =====================================================================================================================
local DAY8_SCENES = (function()
-- d8-showcase: marketing scenes for the Day8 addons (family 'd8'), for a plain Day8 server in Navezgane.
-- Merged into d8-showcase/config.default.lua (Config.Scenes / Config.Order); pad and withPad come from there.
--
-- Conventions used below
--   * Furniture, doors and TVs use rotation 2 for "front faces south" (towards a camera at -z), as the TV scene
--     already did. Check new blocks once with /showcase rotations d8 and flip the rotation where needed.
--   * Scenes that need the player's own aim (crops, concrete, build assist, sit) have no camera in the studio,
--     or stand on the ground (sit) where a camera does not move the player away.
--   * Absolute map coordinates (minimap teammates, map centre) are around Diersville (x 1050, z 692).


-- Radio stations as the tuner lists them (ids from d8-radio's default config, so the 3D streams really play).
local STATIONS = {
    { id = 'example-groove', name = 'Groove Salad' },
    { id = 'example-drone', name = 'Drone Zone' },
    { id = 'example-country', name = 'Boot Liquor' },
    { id = 'example-paradise', name = 'Radio Paradise' },
}

-- TV channels as the remote lists them (ids from d8-tv's default config).
local CHANNELS = {
    { id = 'news', name = 'Clock & News', type = 'clock', hasAudio = false },
    { id = 'slides', name = 'Slideshow', type = 'slides', hasAudio = true },
    { id = 'info', name = 'Server Info', type = 'info', hasAudio = false },
}

-- d8-tv (0.3 and newer) puts the screen on the TV's own glass, sized from its model: the block name is enough
local function tvState(channel)
    return { event = 'd8-tv:state', args = { 'showcase-tv', { channel = channel, block = { at = { 0, 0, 3 } }, face = 'south',
        blockName = 'tvLargeStand2x2', elapsed = 4, slideOffset = 0, volume = 0 } } }
end

-- d8-tv-fit: every vanilla TV block with its screen on, to check that each screen covers exactly its TV's glass.
-- Three rows face south (rotation 2): the large TVs (z 9), the small ones (z 1), the extra small ones and the tube
-- TVs (z -5). Above them float TVs turned the other ways: west, north, 45 degrees, upside down and east.
-- { block, x, y, z, rotation, channel }
local TV_FIT = {
    { 'tvLargeStand2x2', -11, 0, 9, 2 }, { 'tvLargeStand2x2EBS', -8, 0, 9, 2 },
    { 'tvLargeWall2x2', -5, 0, 9, 2 }, { 'tvLargeWall2x2EBS', -2, 0, 9, 2 },
    { 'tvLargeStand3x2', 1, 0, 9, 2 }, { 'tvLargeStand3x2EBS', 4, 0, 9, 2 },
    { 'tvLargeWall3x2', 7, 0, 9, 2 }, { 'tvLargeWall3x2EBS', 10, 0, 9, 2 },
    { 'tvSmallStand1x1', -11, 0, 1, 2 }, { 'tvSmallStand1x1EBS', -8, 0, 1, 2 },
    { 'tvSmallWall1x1', -5, 0, 1, 2 }, { 'tvSmallWall1x1EBS', -2, 0, 1, 2 },
    { 'tvSmallStand2x1', 1, 0, 1, 2 }, { 'tvSmallStand2x1EBS', 4, 0, 1, 2 },
    { 'tvSmallWall2x1', 7, 0, 1, 2 }, { 'tvSmallWall2x1EBS', 10, 0, 1, 2 },
    { 'tvExtraSmallStand1x1', -9, 0, -5, 2 }, { 'tvExtraSmallStand1x1EBS', -7, 0, -5, 2 },
    { 'tvExtraSmallWall1x1', -5, 0, -5, 2 }, { 'tvExtraSmallWall1x1EBS', -3, 0, -5, 2 },
    { 'tvCRT', -1, 0, -5, 2 }, { 'tvCRTNoGndAlign', 1, 0, -5, 2 },
    { 'tvCRT_PlayerOff', 3, 0, -5, 2 }, { 'tvCRT_PlayerOn', 5, 0, -5, 2 },
    { 'tvBlockVariantHelper', 8, 0, -5, 2 },
    { 'tvLargeWall2x2', -13, 7, 0, 3, 'news' }, { 'tvLargeWall2x2', -6, 7, 0, 0, 'news' },
    { 'tvSmallWall1x1', 0, 7, 0, 24, 'news' }, { 'tvLargeWall3x2', 6, 8, 0, 6, 'news' },
    { 'tvLargeWall2x2', 13, 7, 0, 1, 'news' },
}
local tvFitBlocks, tvFitStates, tvFitCleanup = {}, {}, {}
for i, t in ipairs(TV_FIT) do
    local key = ('fit-%d-%s'):format(i, t[1])
    tvFitBlocks[#tvFitBlocks + 1] = { name = t[1], at = { t[2], t[3], t[4] }, rotation = t[5] }
    tvFitStates[i] = { event = 'd8-tv:state', args = { key, { channel = t[6] or 'info', block = { at = { t[2], t[3], t[4] } },
        blockName = t[1], face = 'south', elapsed = 4, slideOffset = 0, volume = 0 } } }
    tvFitCleanup[#tvFitCleanup + 1] = { event = 'd8-tv:state', args = { key } }
end

-- A game shows at most 4 world screens of one resource at once: each shot switches the others off and its own TVs
-- (their places in TV_FIT) on, and waits for their pages (wait seconds, default 3).
local function tvFitShot(name, camera, on, wait)
    local before = {}
    for _, off in ipairs(tvFitCleanup) do before[#before + 1] = off end
    for _, i in ipairs(on) do before[#before + 1] = tvFitStates[i] end
    before[#before + 1] = { wait = wait or 3 }
    return { name = name, mode = 'clean', camera = camera, before = before }
end

-- A camera in block coordinates (a block at x covers x to x + 1), like the glass middles d8-tv puts these TVs' screens
-- at: the studio's origin is the middle of its block, so half a block comes off x and z.
local function tvFitAt(pos, lookAt, fov)
    return { pos = { pos[1] - 0.5, pos[2], pos[3] - 0.5 }, lookAt = { lookAt[1] - 0.5, lookAt[2], lookAt[3] - 0.5 }, fov = fov or 40 }
end

-- a camera straight in front of a glass middle, or between two of them
local function tvFitCam(x, y, z, back, fov)
    return tvFitAt({ x, y + 0.1, z - back }, { x, y, z }, fov)
end

-- The garden for the crop scenes: a 5 x 2 bed of farm plots on a small floor; the player looks at (0, 1, 2).
local function garden(front, back)
    local t = {}
    for i, x in ipairs({ -2, -1, 0, 1, 2 }) do
        t[#t + 1] = { name = 'farmPlotBlock', at = { x, 0, 2 } }
        t[#t + 1] = { name = front[i], at = { x, 1, 2 } }
        t[#t + 1] = { name = 'farmPlotBlock', at = { x, 0, 3 } }
        t[#t + 1] = { name = back[i], at = { x, 1, 3 } }
    end
    return withPad(t, -3, 3, -1, 4)
end

-- A short wall of freshly poured concrete (placed for the player, so d8-concrete cures it) in front of the player.
-- Three concrete blocks in a row as they look while curing: wet (d8-concrete's wet texture, else the game's dark grey),
-- nearly dry (grey) and cured (the block's own texture). Painted by the showcase itself; d8-concrete leaves them alone
-- (they are not poured by a player).
local function stagesRow()
    local t = {}
    for i, paint in ipairs({ { 'd8_wet_concrete', 'Concrete_dark_grey' }, { 'd8_drying_concrete', 'Concrete_grey' }, false }) do
        t[#t + 1] = { name = 'concreteShapes:cube', at = { i - 2, 0, 2 }, paint = paint or nil }
    end
    return withPad(t, -2, 2, -1, 1)
end

local function pour(paint)
    local t = {}
    for x = -1, 1 do
        -- not as a player: d8-concrete leaves the wall alone and the paint (the stage's look) stays as set here
        for y = 0, 1 do t[#t + 1] = { name = 'concreteShapes:cube', at = { x, y, 2 }, paint = paint } end
    end
    return withPad(t, -2, 2, -1, 1)
end

return {
    Scenes = {
        -- =============================================================================================================
        -- The hero street shot
        -- =============================================================================================================
        ['d8-world-town'] = {
            family = 'd8', resource = 'world',
            title = 'Diersville at golden hour',
            caption = 'A Day8 server in Navezgane: the main street of Diersville as the sun goes down.',
            place = 'diersville', time = { 18, 40 }, weather = 'clear',
            player = { at = { 30, 0, -3 }, heading = 270 },
            vehicles = {
                { item = 'vehicleTruck4x4Placeable', at = { -6, 0.5, 4 }, heading = 80 },
                { item = 'vehicleMotorcyclePlaceable', at = { 6, 0.5, -3.5 }, heading = 250 },
            },
            -- a slow dolly down to eye level, looking west into the low sun along the street
            camera = {
                from = { pos = { 40, 5, -5 }, lookAt = { -40, 2, 3 } },
                pos = { 22, 1.9, -3.5 }, lookAt = { -40, 2.2, 2 }, fov = 52, duration = 5, focus = { aperture = 5.6 },
            },
            shots = {
                { name = 'golden', mode = 'clean', main = true },
                { name = 'golden-hud', mode = 'full' },
            },
        },

        -- =============================================================================================================
        -- HUD scenes (the player's own view on the street)
        -- =============================================================================================================
        ['d8-weight'] = {
            family = 'd8', resource = 'd8-weight', requires = { 'd8-weight' },
            title = 'Carry weight',
            caption = 'Everything you carry has a weight: the readout turns amber when you are heavy and red when overloaded.',
            place = 'diersville', time = { 15, 0 }, weather = 'clear',
            player = { at = { 8, 0, -2 }, heading = 268 },
            setup = { { event = 'd8-weight:update', args = { { kg = 44.6, cap = 52, tier = 'heavy' } } } },
            shots = {
                { name = 'heavy', mode = 'ui', main = true },
                { name = 'light', mode = 'ui', before = { { event = 'd8-weight:update', args = { { kg = 17.8, cap = 52, tier = 'light' } } } } },
                { name = 'overloaded', mode = 'ui', before = { { event = 'd8-weight:update', args = { { kg = 58.3, cap = 52, tier = 'overloaded' } } } } },
                { name = 'overloaded-hud', mode = 'full' },
            },
            -- the server only resends the readout when its own numbers change: an item given here (and taken back
            -- right after the cleanup) makes it send the real weight twice
            cleanup = { { give = 'resourceRockSmall', count = 1 }, { wait = 1.5 } },
        },

        ['d8-minimap'] = {
            family = 'd8', resource = 'd8-minimap', requires = { 'd8-minimap' },
            title = 'Minimap',
            caption = 'A live minimap drawn from the terrain around you, with teammates, waypoints and three zoom levels.',
            place = 'diersville', time = { 16, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                { export = 'd8-minimap', fn = 'SetMinimapVisible', args = { true } },
                { export = 'd8-minimap', fn = 'AddWaypoint', args = { 1066, 711, 'Stash' } },
                { export = 'd8-minimap', fn = 'AddWaypoint', args = { 940, 700, 'Hardware store' } },
                -- two teammates nearby (the server only sends this list when more players are online)
                { event = 'd8-minimap:players', args = { { { id = 2, name = 'Mia', x = 1061, z = 701 }, { id = 3, name = 'Daniel', x = 1042, z = 681 } } } },
                { wait = 1 },
            },
            shots = {
                { name = 'map', mode = 'ui', main = true },
                { name = 'map-hud', mode = 'full' },
                { name = 'zoom-close', mode = 'ui', before = { { command = '+d8_minimap_zoomin' }, { command = '+d8_minimap_zoomin' }, { wait = 0.6 } } },
                { name = 'zoom-wide', mode = 'ui', before = { { command = '+d8_minimap_zoomout' }, { command = '+d8_minimap_zoomout' }, { command = '+d8_minimap_zoomout' }, { wait = 0.6 } } },
                { name = 'settings', mode = 'ui', before = { { export = 'd8-minimap', fn = 'OpenMinimapSettings' }, { wait = 0.6 } } },
            },
            cleanup = {
                { command = 'minimap' },                 -- closes the settings drawer (it is a toggle)
                { command = '+d8_minimap_zoomin' },      -- back to the default zoom (1.0x)
                { event = 'd8-minimap:players', args = { {} } },
                { export = 'd8-minimap', fn = 'ClearWaypoints' },
            },
        },

        ['d8-radar'] = {
            family = 'd8', resource = 'd8-radar', requires = { 'd8-radar' },
            title = 'Lidar radar',
            caption = 'A holographic floorplan radar of the buildings around you, with live pings, in four colour themes.',
            place = 'diersville', time = { 17, 0 }, weather = 'clear',
            player = { at = { -20, 0, 8 }, heading = 0 },
            setup = {
                { export = 'd8-radar', fn = 'SetRadarTheme', args = { 'ice' } },
                { export = 'd8-radar', fn = 'SetRadarVisible', args = { true } },
                { wait = 1.5 },
            },
            shots = {
                { name = 'ice', mode = 'ui', main = true },
                { name = 'ice-hud', mode = 'full' },
                { name = 'amber', mode = 'ui', before = { { export = 'd8-radar', fn = 'SetRadarTheme', args = { 'amber' } }, { wait = 0.8 } } },
                { name = 'emerald', mode = 'ui', before = { { export = 'd8-radar', fn = 'SetRadarTheme', args = { 'emerald' } }, { wait = 0.8 } } },
                { name = 'dark', mode = 'ui', before = { { export = 'd8-radar', fn = 'SetRadarTheme', args = { 'dark' } }, { wait = 0.8 } } },
                { name = 'settings', mode = 'ui', before = { { export = 'd8-radar', fn = 'OpenRadarSettings' }, { wait = 0.6 } } },
            },
            cleanup = {
                { command = 'radar settings' },          -- closes the settings drawer (it is a toggle)
                { export = 'd8-radar', fn = 'SetRadarTheme', args = { 'dark' } },
                { export = 'd8-radar', fn = 'SetRadarVisible', args = { false } },
            },
        },

        -- =============================================================================================================
        -- Screens over the street (they close themselves)
        -- =============================================================================================================
        ['d8-map'] = {
            family = 'd8', resource = 'd8-map', requires = { 'd8-map' },
            title = 'World map',
            caption = 'The whole world with roads, water and relief, every POI, blips and your waypoint, built only on public natives.',
            place = 'diersville', time = { 15, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                -- shown on this client only; the server's own waypoint for the player is not touched
                { event = 'd8-map:waypoint', args = { { x = 940, y = 60, z = 700, label = 'Hardware store' } } },
                { event = 'd8-map:open', args = { { center = { x = 1010, z = 696 }, zoom = 7 } } },
                -- the image is made from the world's files the first time: give it time
                { wait = 7 },
            },
            shots = {
                { name = 'town', mode = 'ui', main = true },
                { name = 'overview', mode = 'ui', before = { { event = 'd8-map:open', args = { { center = { x = 0, z = 0 }, zoom = 1 } } }, { wait = 3 } } },
                { name = 'region', mode = 'ui', before = { { event = 'd8-map:open', args = { { center = { x = 900, z = 500 }, zoom = 2.5 } } }, { wait = 3 } } },
            },
            cleanup = { { event = 'd8-map:close' }, { event = 'd8-map:waypoint', args = { false } } },
        },

        ['d8-radio'] = {
            family = 'd8', resource = 'd8-radio', requires = { 'd8-radio' },
            title = 'Radio tuner',
            caption = 'Tune radios on blocks, in cars or on your walkman; everyone nearby hears the same song.',
            place = 'backdrop', time = { 16, 30 }, weather = 'clear',
            player = { at = { 4, 0, -4 }, heading = 270 },
            vehicles = { { item = 'vehicleTruck4x4Placeable', at = { -7, 0.5, 3 }, heading = 100 } },
            camera = { pos = { 1.5, 1.6, -1.5 }, lookAt = { -9, 1.2, 3 }, fov = 55, focus = { aperture = 4 } },
            setup = {
                -- real 3D streams next to the camera, so the tuner reads "Playing" (stopped again in the cleanup)
                { event = 'd8-radio:state', args = { 'showcase-radio', { kind = 'block', station = 'example-groove', volume = 0.35, range = 24, elapsed = 0, pos = { at = { 0, 1, 1 } } } } },
                { event = 'd8-radio:state', args = { 'showcase-car', { kind = 'vehicle', station = 'example-country', volume = 0.35, range = 14, elapsed = 0, pos = { at = { -7, 1, 3 } } } } },
                { event = 'd8-radio:openPanel', args = { { key = 'showcase-radio', mode = 'block', title = 'Boombox',
                    state = { on = true, station = 'example-groove', volume = 0.7 }, stations = STATIONS, maxVolume = 1.0 } } },
                { wait = 3 },
            },
            shots = {
                { name = 'block', mode = 'ui', main = true },
                { name = 'car', mode = 'ui', before = {
                    { event = 'd8-radio:openPanel', args = { { key = 'showcase-car', mode = 'vehicle', title = '4x4 Truck',
                        state = { on = true, station = 'example-country', volume = 0.55 }, stations = STATIONS, maxVolume = 1.0 } } },
                    { wait = 2.5 },
                } },
                -- the walkman plays only after a click in the panel; the status line may read "Waiting for the stream"
                { name = 'walkman', mode = 'ui', delay = 0.2, before = {
                    { event = 'd8-radio:openPanel', args = { { key = 'walkman', mode = 'walkman', title = 'Walkman',
                        state = { on = true, station = 'example-paradise', volume = 0.45 }, stations = STATIONS, maxVolume = 1.0 } } },
                } },
                { name = 'walkman-hud', mode = 'full' },
            },
            cleanup = {
                { event = 'd8-radio:closePanel' },
                { event = 'd8-radio:state', args = { 'showcase-radio' } },
                { event = 'd8-radio:state', args = { 'showcase-car' } },
            },
        },

        -- =============================================================================================================
        -- Sets built on the open ground south of Diersville (the stage)
        -- =============================================================================================================
        ['d8-doors'] = {
            family = 'd8', resource = 'd8-doors', requires = { 'd8-doors' },
            title = 'Lockpicking',
            caption = 'Pick a locked door pin by pin; every mistake can break your pick, and doors close behind you.',
            place = 'stage', time = { 21, 0 }, weather = 'clear',
            -- the player stands right at the door, seen from behind over the shoulder
            player = { at = { 0.4, 0, 0.9 }, heading = 0 },
            -- the front of a small house: a concrete wall with a door in the middle and a plant beside it
            blocks = {
                { name = 'concreteShapes:cube', at = { -1, 0, 2 } }, { name = 'concreteShapes:cube', at = { -1, 1, 2 } }, { name = 'concreteShapes:cube', at = { -1, 2, 2 } },
                { name = 'concreteShapes:cube', at = { 1, 0, 2 } }, { name = 'concreteShapes:cube', at = { 1, 1, 2 } }, { name = 'concreteShapes:cube', at = { 1, 2, 2 } },
                { name = 'concreteShapes:cube', at = { -2, 0, 2 } }, { name = 'concreteShapes:cube', at = { -2, 1, 2 } }, { name = 'concreteShapes:cube', at = { -2, 2, 2 } },
                { name = 'concreteShapes:cube', at = { 2, 0, 2 } }, { name = 'concreteShapes:cube', at = { 2, 1, 2 } }, { name = 'concreteShapes:cube', at = { 2, 2, 2 } },
                { name = 'concreteShapes:cube', at = { 0, 2, 2 } },
                { name = 'exteriorHouseDoorBrown', at = { 0, 0, 2 }, rotation = 2 },
                { name = 'plantHouseTallPottedGreen', at = { -1, 0, 1 }, rotation = 2 },
            },
            camera = {
                from = { pos = { -2.6, 2.2, -3.4 }, lookAt = { 0.5, 1.1, 2 } },
                pos = { -1.6, 1.55, -2.2 }, lookAt = { 0.5, 1.1, 2 }, fov = 50, duration = 3, focus = { aperture = 2.8 },
            },
            shots = {
                { name = 'door', mode = 'clean' },
                { name = 'lockpick', mode = 'ui', main = true, before = {
                    { event = 'd8-doors:openLockpick', args = { { token = 'showcase', pins = 3, sweetWidth = 0.16, speed = 0.78, maxBreaks = 2, owned = false } } },
                    { wait = 0.6 },
                } },
                { name = 'lockpick-hard', mode = 'ui', before = {
                    { event = 'd8-doors:openLockpick', args = { { token = 'showcase-hard', pins = 5, sweetWidth = 0.09, speed = 1.15, maxBreaks = 1, owned = true } } },
                    { wait = 0.6 },
                } },
                { name = 'lockpick-hud', mode = 'full' },
            },
            cleanup = { { event = 'd8-doors:closeLockpick' } },
        },

        ['d8-autosort'] = {
            family = 'd8', resource = 'd8-autosort', requires = { 'd8-autosort' },
            title = 'Quick sort',
            caption = 'Empty your bag into the crates around you with one key, by matching stacks or by category.',
            place = 'studio', keepPlayer = true, time = { 14, 0 }, weather = 'clear',
            player = { at = { -0.5, 0, 1.6 }, heading = 0 },
            -- a storage corner: crates in a row, two stacked
            blocks = withPad({
                { name = 'cntWoodWritableCrate', at = { -2, 0, 3 }, rotation = 2 }, { name = 'cntWoodWritableCrate', at = { -1, 0, 3 }, rotation = 2 },
                { name = 'cntWoodWritableCrate', at = { 0, 0, 3 }, rotation = 2 }, { name = 'cntWoodWritableCrate', at = { 1, 0, 3 }, rotation = 2 },
                { name = 'cntWoodWritableCrate', at = { 2, 0, 3 }, rotation = 2 },
                { name = 'cntWoodWritableCrate', at = { -1, 1, 3 }, rotation = 2 }, { name = 'cntWoodWritableCrate', at = { 0, 1, 3 }, rotation = 2 },
                { name = 'cntWoodWritableCrate', at = { 1, 1, 3 }, rotation = 2 },
            }, -3, 3, 0, 4),
            camera = { pos = { 1.6, 1.7, -1.6 }, lookAt = { 0, 0.9, 3 }, fov = 55, focus = { aperture = 2.8 } },
            setup = { { export = 'd8-autosort', fn = 'OpenFilterPanel' }, { wait = 0.6 } },
            shots = {
                { name = 'panel', mode = 'ui', main = true },
                -- the panel closes as after "Sort now"; the toast stays 3.4 s, so it is taken at once
                { name = 'summary', mode = 'ui', delay = 0.3, before = {
                    { command = 'sortui' },
                    { event = 'd8-autosort:sortSummary', args = { { message = 'Sorted 42 items into 3 crates.', totalItems = 42 } } },
                } },
                { name = 'summary-hud', mode = 'full', delay = 0.3, before = {
                    { event = 'd8-autosort:sortSummary', args = { { message = 'Sorted 42 items into 3 crates.', totalItems = 42 } } },
                } },
            },
        },

        -- d8-sit poses the player through the server (SetPlayerPose) after the client aims at the furniture: /sit and
        -- /lie do exactly that. The furniture stands where a level look at eye height hits it; the camera only shows
        -- the result (on the ground the player keeps their own spot when a scene has a camera).
        ['d8-sit'] = {
            family = 'd8', resource = 'd8-sit', requires = { 'd8-sit' },
            title = 'Sit anywhere',
            caption = 'Sit on any chair, bench or sofa and lie down on beds: vanilla and modded furniture is found by name.',
            place = 'studio', keepPlayer = true, time = { 16, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, -0.6 }, heading = 0 },
            -- a raised porch with a sofa, a plant and a chair
            blocks = withPad({
                { name = 'concreteShapes:cube', at = { -2, 0, 0 } }, { name = 'concreteShapes:cube', at = { -1, 0, 0 } }, { name = 'concreteShapes:cube', at = { 0, 0, 0 } },
                { name = 'concreteShapes:cube', at = { 1, 0, 0 } }, { name = 'concreteShapes:cube', at = { 2, 0, 0 } },
                { name = 'concreteShapes:cube', at = { -2, 0, 1 } }, { name = 'concreteShapes:cube', at = { -1, 0, 1 } }, { name = 'concreteShapes:cube', at = { 0, 0, 1 } },
                { name = 'concreteShapes:cube', at = { 1, 0, 1 } }, { name = 'concreteShapes:cube', at = { 2, 0, 1 } },
                { name = 'couchUglyLargeBrown', at = { 0, 1, 1 }, rotation = 2 },
                { name = 'plantHouseTallPottedGreen', at = { -2, 1, 1 }, rotation = 2 },
                { name = 'officeChair01Black', at = { 2, 1, 0 }, rotation = 3 },
            }, -3, 3, -2, -1),
            camera = {
                from = { pos = { 4, 2.6, -3.5 }, lookAt = { 0.4, 1.6, 1.2 } },
                pos = { 2.9, 2.1, -2.6 }, lookAt = { 0.4, 1.6, 1.2 }, fov = 48, duration = 3, focus = { aperture = 2.8 },
                showPlayer = true,
            },
            -- the seat is given directly: /sit aims through the active camera, which is the showcase camera here
            setup = { { event = 'd8-sit:sitAt', args = { { at = { 0, 1, 1 } }, 'sit', 180 } }, { wait = 2 } },
            shots = { { name = 'sofa', mode = 'clean', main = true }, { name = 'sofa-hud', mode = 'full' } },
            cleanup = { { command = 'stand' }, { wait = 0.5 } },
        },

        ['d8-sit-bed'] = {
            family = 'd8', resource = 'd8-sit', requires = { 'd8-sit' },
            title = 'Lie down on a bed',
            caption = 'Beds, bunks, cots and sofas let you lie down; move away and you stand up again.',
            place = 'studio', keepPlayer = true, time = { 16, 45 }, weather = 'clear',
            -- the player stands at the foot of a bunk bed (two blocks tall, so a level look hits it) and lies down
            player = { at = { 0.5, 0, -0.8 }, heading = 0 },
            blocks = withPad({
                { name = 'bunkBedMade', at = { 0, 0, 1 }, rotation = 2 },
                { name = 'plantHousePottedGreen', at = { 2, 0, 2 } },
                { name = 'officeChair01Black', at = { -2, 0, 1 }, rotation = 1 },
            }, -3, 3, -2, 3),
            camera = { pos = { 3.4, 1.6, -0.4 }, lookAt = { 0.5, 0.9, 1.6 }, fov = 50, focus = { aperture = 2.8 }, showPlayer = true },
            setup = { { event = 'd8-sit:sitAt', args = { { at = { 0, 0, 1 } }, 'lie', 180 } }, { wait = 2 } },
            shots = { { name = 'bed', mode = 'clean' } },
            cleanup = { { command = 'stand' }, { wait = 0.5 } },
        },

        -- =============================================================================================================
        -- The sky studio (one after another, so the studio stays loaded)
        -- =============================================================================================================
        ['d8-tv'] = {
            family = 'd8', resource = 'd8-tv', requires = { 'd8-tv' },
            title = 'TV screens',
            caption = 'TV blocks show live channels in the world: clock and news, a slideshow and server info.',
            place = 'studio', time = { 17, 0 }, weather = 'clear',
            player = { at = { 0, 0, -4 }, heading = 0 },
            -- a floating living room: floor, the TV on its stand facing south, a sofa facing it, a plant
            blocks = withPad({
                { name = 'tvLargeStand2x2', at = { 0, 0, 3 }, rotation = 2 },
                { name = 'couchUglyLargeBrown', at = { 0, 0, -1 }, rotation = 0 },
                { name = 'plantHouseTallPottedGreen', at = { 2, 0, 3 } },
            }, -3, 3, -3, 4),
            camera = {
                from = { pos = { -2.6, 2.3, -3.2 }, lookAt = { 0.3, 1.1, 3 } },
                pos = { -1.4, 1.65, -2.4 }, lookAt = { 0.3, 1.15, 3 }, fov = 50, duration = 3, focus = { aperture = 2.8 },
            },
            setup = {
                { event = 'd8-tv:info', args = { { name = 'Navezgane Survivors', players = 14, maxPlayers = 24, day = 12, hour = 17, minute = 0 } } },
                tvState('news'),
                { wait = 3.5 },
            },
            shots = {
                { name = 'news', mode = 'clean', main = true },
                { name = 'slides', mode = 'clean', before = { tvState('slides'), { wait = 4 } } },
                { name = 'info', mode = 'clean', before = { tvState('info'), { wait = 3.5 } } },
                { name = 'remote', mode = 'ui', before = {
                    -- fitted: the screen sits on the TV's measured glass, so the remote has no TURN SCREEN (as d8-tv sends it)
                    { event = 'd8-tv:openRemote', args = { { key = 'showcase-tv', title = 'Flatscreen TV', fitted = true,
                        state = { on = true, channel = 'info', volume = 0.6, face = 'south' }, channels = CHANNELS, maxVolume = 1.0 } } },
                    { wait = 0.6 },
                } },
            },
            cleanup = { { event = 'd8-tv:closeRemote' }, { event = 'd8-tv:state', args = { 'showcase-tv' } } },
        },

        -- Not part of a full run: /showcase d8-tv-fit. Every vanilla TV with its screen on, close up, from the side
        -- (no gap and nothing sticking out) and turned every way, to check d8-tv's model table (TV_FIT above).
        ['d8-tv-fit'] = {
            family = 'd8', resource = 'd8-tv-fit', requires = { 'd8-tv' }, manual = true,
            title = 'TV screens on every vanilla TV',
            caption = 'Each screen covers exactly the glass of its TV: every model, multi-block TVs, the tube TV and turned TVs.',
            place = 'studio', time = { 12, 30 }, weather = 'clear', timeout = 300,
            blocks = tvFitBlocks,
            camera = { pos = { 0, 7, -16 }, lookAt = { 0, 0.8, 3 }, fov = 55 },
            setup = {
                { event = 'd8-tv:info', args = { { name = 'Navezgane Survivors', players = 14, maxPlayers = 24, day = 12, hour = 12, minute = 30 } } },
                { wait = 2 },
            },
            shots = {
                -- four pages loading at once need a little longer
                (function() local s = tvFitShot('overview', nil, { 1, 15, 21, 28 }, 6) s.main = true return s end)(),
                -- the large TVs (glass 2.44 x 1.27 m), two at a time, then along the row and close from the side
                tvFitShot('large-stand-2x2', tvFitCam(-8.51, 0.89, 9.78, 4.7), { 1, 2 }),
                tvFitShot('large-wall-2x2', tvFitCam(-2.50, 1.02, 9.92, 4.7), { 3, 4 }),
                tvFitShot('large-stand-3x2', tvFitCam(2.99, 0.89, 9.78, 4.7), { 5, 6 }),
                tvFitShot('large-wall-3x2', tvFitCam(9.00, 1.02, 9.92, 4.7), { 7, 8 }),
                tvFitShot('large-side', tvFitAt({ 13.5, 1.4, 6.5 }, { 0, 1.0, 9.85 }, 45), { 5, 6, 7, 8 }),
                tvFitShot('large-stand-side', tvFitAt({ 3.7, 1.1, 7.8 }, { 1.49, 0.89, 9.78 }), { 5 }),
                tvFitShot('large-wall-side', tvFitAt({ 1.2, 1.2, 7.9 }, { -1.0, 1.02, 9.92 }), { 4 }),
                -- the small TVs (glass 1.60 x 0.77 m)
                tvFitShot('small-stand-1x1', tvFitCam(-9.0, 0.52, 1.81, 4.0), { 9, 10 }),
                tvFitShot('small-wall-1x1', tvFitCam(-3.0, 0.52, 1.92, 4.0), { 11, 12 }),
                tvFitShot('small-stand-2x1', tvFitCam(3.5, 0.54, 1.76, 4.0), { 13, 14 }),
                tvFitShot('small-wall-2x1', tvFitCam(9.5, 0.52, 1.92, 4.0), { 15, 16 }),
                tvFitShot('small-side', tvFitAt({ 13.5, 1.0, -1.2 }, { 0, 0.55, 1.85 }, 45), { 13, 14, 15, 16 }),
                -- the extra small TVs (glass 0.93 x 0.49 m), the creative menu helper, and the tube TVs: their glass is
                -- curved, so the flat screen fills the opening in the bezel in front of it; the player tube TV's glass glows,
                -- so a strip of glass beside the screen would show (straight on, at 15 and at 40 degrees)
                tvFitShot('extrasmall-stand', tvFitCam(-7.5, 0.34, -4.40, 2.4), { 17, 18 }),
                tvFitShot('extrasmall-wall', tvFitCam(-3.5, 0.34, -4.05, 2.4), { 19, 20 }),
                tvFitShot('helper', tvFitCam(8.5, 0.52, -4.19, 2.0), { 25 }),
                tvFitShot('crt', tvFitCam(0.5, 0.41, -4.76, 2.4), { 21, 22 }),
                tvFitShot('crt-player', tvFitCam(4.5, 0.41, -4.76, 2.4), { 23, 24 }),
                tvFitShot('crt-close', tvFitCam(5.5, 0.41, -4.76, 1.3), { 24 }),
                tvFitShot('crt-15', tvFitAt({ 5.89, 0.5, -6.21 }, { 5.5, 0.41, -4.76 }), { 24 }),
                tvFitShot('crt-40', tvFitAt({ 6.46, 0.55, -5.91 }, { 5.5, 0.41, -4.76 }), { 24 }),
                tvFitShot('extrasmall-side', tvFitAt({ 11, 0.8, -6.6 }, { -3, 0.4, -4.4 }, 45), { 22, 23, 24, 25 }),
                -- turned: west, north, 45 degrees, upside down, east (clock pages, so up and down show)
                tvFitShot('turned-west', tvFitAt({ -16.8, 8.1, 0.0 }, { -12.08, 8.02, 0.0 }), { 26 }),
                tvFitShot('turned-north', tvFitAt({ -6.0, 8.1, 4.78 }, { -6.0, 8.02, 0.08 }), { 27 }),
                tvFitShot('turned-45', tvFitAt({ 2.33, 7.6, 2.33 }, { 0.2, 7.52, 0.2 }), { 28 }),
                tvFitShot('upside-down', tvFitAt({ 6.5, 8.05, -3.78 }, { 6.5, 7.98, 0.92 }), { 29 }),
                tvFitShot('turned-east', tvFitAt({ 17.8, 8.1, 1.0 }, { 13.08, 8.02, 1.0 }), { 30 }),
            },
            cleanup = tvFitCleanup,
        },

        ['d8-buildassist'] = {
            family = 'd8', resource = 'd8-buildassist', requires = { 'd8-buildassist' },
            title = 'Build assist',
            caption = 'Pick a block and repeat it in a line, fill, upgrade or rotate whole areas, with a ghost preview and the cost first.',
            place = 'studio', time = { 13, 0 }, weather = 'clear',
            -- the player looks at the front of a short concrete wall at an angle (heading 29 hits the south face
            -- of (3, 1, 6)); /buildpick picks it and the line of ghost blocks grows from that face towards the
            -- player's right, so it is seen from the side
            player = { at = { 0.5, 0, 0.5 }, heading = 29 },
            blocks = withPad({
                { name = 'concreteShapes:cube', at = { 3, 0, 6 } }, { name = 'concreteShapes:cube', at = { 3, 1, 6 } },
                { name = 'concreteShapes:cube', at = { 3, 0, 7 } }, { name = 'concreteShapes:cube', at = { 3, 1, 7 } },
                { name = 'concreteShapes:cube', at = { 3, 0, 8 } }, { name = 'concreteShapes:cube', at = { 3, 1, 8 } },
                { name = 'concreteShapes:cube', at = { 3, 0, 9 } }, { name = 'concreteShapes:cube', at = { 3, 1, 9 } },
            }, -1, 2, -1, 2),
            setup = {
                -- enough blocks in the bag that the cost line is not red (the real plan from the server is shown)
                { give = 'concreteShapes:cube', count = 24 },
                { wait = 1 },
                { command = 'buildpick' },
                { wait = 2 },
            },
            shots = {
                { name = 'ghost', mode = 'clean' },
                { name = 'strip', mode = 'ui' },
                { name = 'panel', mode = 'ui', main = true, before = { { command = 'build' }, { wait = 1.5 } } },
                { name = 'panel-hud', mode = 'full' },
            },
            cleanup = { { command = 'build off' } },
        },

        ['d8-crops'] = {
            family = 'd8', resource = 'd8-crops', requires = { 'd8-crops' },
            title = 'Crop growth tooltip',
            caption = 'Aim at a crop to see its stage, how far it has grown and how long until harvest.',
            place = 'studio', time = { 11, 0 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = garden(
                { 'plantedCorn2', 'plantedCorn2', 'plantedCorn2', 'plantedCorn2', 'plantedCorn2' },
                { 'plantedCorn3Harvest', 'plantedCorn3Harvest', 'plantedCorn3Harvest', 'plantedCorn3Harvest', 'plantedCorn3Harvest' }),
            setup = { { wait = 2 } },
            shots = {
                { name = 'growing', mode = 'ui', main = true, before = { { event = 'd8-crops:preview', args = { { label = 'Corn', stageLabel = 'Growing', percent = 62, timeLabel = '1h 24m', seconds = 10 } } }, { wait = 0.6 } } },
                { name = 'growing-hud', mode = 'full', before = { { event = 'd8-crops:preview', args = { { label = 'Corn', stageLabel = 'Growing', percent = 62, timeLabel = '1h 24m', seconds = 10 } } }, { wait = 0.6 } } },
            },
        },

        ['d8-crops-seedling'] = {
            family = 'd8', resource = 'd8-crops', requires = { 'd8-crops' },
            title = 'Crop growth: just planted',
            caption = 'A fresh seedling: the tooltip shows the stage and the time left until harvest.',
            place = 'studio', time = { 11, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = garden(
                { 'plantedPotato1', 'plantedPotato1', 'plantedPotato1', 'plantedPotato1', 'plantedPotato1' },
                { 'plantedPotato2', 'plantedPotato2', 'plantedPotato2', 'plantedPotato2', 'plantedPotato2' }),
            setup = { { wait = 2 } },
            shots = { { name = 'seedling', mode = 'ui', before = { { event = 'd8-crops:preview', args = { { label = 'Potato', stageLabel = 'Seedling', percent = 8, timeLabel = '3h 05m', seconds = 10 } } }, { wait = 0.6 } } } },
        },

        ['d8-crops-harvest'] = {
            family = 'd8', resource = 'd8-crops', requires = { 'd8-crops' },
            title = 'Crop growth: ready to harvest',
            caption = 'Fully grown crops are marked ready to harvest.',
            place = 'studio', time = { 12, 0 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = garden(
                { 'plantedPumpkin3Harvest', 'plantedPumpkin3Harvest', 'plantedPumpkin3Harvest', 'plantedPumpkin3Harvest', 'plantedPumpkin3Harvest' },
                { 'plantedCorn3Harvest', 'plantedCorn3Harvest', 'plantedCorn3Harvest', 'plantedCorn3Harvest', 'plantedCorn3Harvest' }),
            setup = { { wait = 2 } },
            shots = { { name = 'mature', mode = 'ui', before = { { event = 'd8-crops:preview', args = { { label = 'Pumpkin', stageLabel = 'Mature', percent = 100, timeLabel = 'Ready', seconds = 10 } } }, { wait = 0.6 } } } },
        },

        ['d8-crops-berries'] = {
            family = 'd8', resource = 'd8-crops', requires = { 'd8-crops' },
            title = 'Crop growth: berries',
            caption = 'Every crop of the game and of mods is read the same way.',
            place = 'studio', time = { 12, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = garden(
                { 'plantedBlueberry2', 'plantedBlueberry2', 'plantedBlueberry2', 'plantedBlueberry2', 'plantedBlueberry2' },
                { 'plantedBlueberry3Harvest', 'plantedBlueberry3Harvest', 'plantedBlueberry3Harvest', 'plantedBlueberry3Harvest', 'plantedBlueberry3Harvest' }),
            setup = { { wait = 2 } },
            shots = { { name = 'berries', mode = 'ui', before = { { event = 'd8-crops:preview', args = { { label = 'Blueberry', stageLabel = 'Growing', percent = 74, timeLabel = '48m 20s', seconds = 10 } } }, { wait = 0.6 } } } },
        },

        -- d8-concrete cures over in-game time. In the studio the props are placed before the scene sets its clock,
        -- so a later time of day makes the concrete older: 'd8-concrete-fresh' (07:00) must run right before
        -- 'd8-concrete' (17:30), whose wall is then poured at about 07:10 and is ~43 % cured ("Setting").
        ['d8-concrete-fresh'] = {
            family = 'd8', resource = 'd8-concrete', requires = { 'd8-concrete' },
            title = 'Freshly poured concrete',
            caption = 'Fresh concrete is dark and wet at first; aim at it to see how long until it has cured.',
            place = 'studio', time = { 15, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = pour({ 'd8_wet_concrete', 'Concrete_dark_grey' }),
            -- the tooltip as it looks on wet concrete (d8-concrete:preview): the real one depends on the clock
            setup = { { wait = 2 } },
            shots = {
                { name = 'wet', mode = 'ui', before = { { event = 'd8-concrete:preview', args = { { label = 'Concrete', stage = 'Wet', percent = 6, remaining = '9h 20m', seconds = 10 } } }, { wait = 0.6 } } },
                { name = 'wet-hud', mode = 'full', before = { { event = 'd8-concrete:preview', args = { { label = 'Concrete', stage = 'Wet', percent = 6, remaining = '9h 20m', seconds = 10 } } }, { wait = 0.6 } } },
            },
        },

        ['d8-concrete-stages'] = {
            family = 'd8', resource = 'd8-concrete', requires = { 'd8-concrete' },
            title = 'Concrete that cures',
            caption = 'Poured concrete starts dark and wet, dries to grey and cures into finished concrete over a day.',
            place = 'studio', time = { 12, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = stagesRow(),
            -- a little above the row, looking down at it: the three blocks fill the picture, the town behind them
            camera = { pos = { 0, 1.6, -0.6 }, lookAt = { 0, 0.3, 2.5 }, fov = 50 },
            setup = { { wait = 3 } },
            shots = {
                { name = 'stages', mode = 'clean', main = true },
            },
        },

        ['d8-concrete'] = {
            family = 'd8', resource = 'd8-concrete', requires = { 'd8-concrete' },
            title = 'Curing concrete',
            caption = 'Fresh concrete cures over a day and gets stronger stage by stage; a finishing tool speeds it up.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = pour({ 'd8_drying_concrete', 'Concrete_grey' }),
            setup = { { wait = 2 } },
            shots = {
                { name = 'setting', mode = 'ui', before = { { event = 'd8-concrete:preview', args = { { label = 'Concrete', stage = 'Setting', percent = 43, remaining = '5h 30m', seconds = 10 } } }, { wait = 0.6 } } },
                { name = 'finished', mode = 'ui', before = { { event = 'd8-concrete:preview', args = { { label = 'Concrete', stage = 'Hardening', percent = 71, remaining = '2h 45m', finished = true, seconds = 10 } } }, { wait = 0.6 } } },
                { name = 'finished-hud', mode = 'full', before = { { event = 'd8-concrete:preview', args = { { label = 'Concrete', stage = 'Hardening', percent = 71, remaining = '2h 45m', finished = true, seconds = 10 } } }, { wait = 0.6 } } },
            },
        },
    },

    Order = {
        -- HUD scenes first
        'd8-world-town', 'd8-weight', 'd8-minimap', 'd8-radar',
        -- screens that close themselves
        'd8-map', 'd8-radio',
        -- sets on the ground (stage)
        'd8-doors',
        -- the sky studio, one after another
        'd8-autosort', 'd8-sit', 'd8-sit-bed', 'd8-tv', 'd8-buildassist', 'd8-crops', 'd8-crops-seedling', 'd8-crops-harvest', 'd8-crops-berries',
        'd8-concrete-fresh', 'd8-concrete', 'd8-concrete-stages',
    },

    Notes = {
        'Block and item names that are not yet used elsewhere in the showcase (check once with /showcase rotations d8): '
            .. 'exteriorHouseDoorBrown, plantHouseTallPottedGreen, plantHousePottedGreen, officeChair01Black, couchUglyLargeBrown, '
            .. 'bunkBedMade, cntWoodWritableCrate, plantedCorn3Harvest, plantedPotato1/2, plantedPumpkin3Harvest, '
            .. 'plantedBlueberry2/3Harvest, vehicleMotorcyclePlaceable. Rotation 2 is assumed to face south (as for the TV).',
        'd8-sit: /sit and /lie aim through the active camera, which is the showcase camera during a scene, so the scenes '
            .. 'seat the player with the d8-sit:sitAt event (d8-sit 0.1.2) on the furniture block instead.',
        'd8-sit-bed: the bunk bed must be lengthwise towards the player (foot towards -z) for the lying pose to line up; '
            .. 'flip its rotation if the player lies across it.',
        'd8-concrete: the "Setting" and "Hardening" stages rely on the clock jump between d8-concrete-fresh (07:00) and '
            .. 'd8-concrete (17:30); run both together and in this order. The "finished" shot needs the server to see the '
            .. 'given nailgun (GetItemCount); without it that shot still shows "Setting". Fully cured concrete shows no '
            .. 'tooltip at all (that is the design), so there is no "cured" shot.',
        'd8-buildassist: the panel mode (fill / upgrade / rotate, wall and floor areas) and the line length can only be '
            .. 'changed by clicks in the panel (NUI callbacks), not by events or commands, so only the line mode with its ghost '
            .. 'blocks is shown. The preview and cost come from the server for the picked block. The old scene injected a '
            .. 'preview without a picked block, so its panel showed the "no block picked" problem instead.',
        'd8-crops / d8-concrete: their tooltips follow the real aimed block every 0.4 s; a level look at eye height passes '
            .. 'over low plants, so the scenes show the tooltip with the preview events (d8-crops:preview, d8-concrete:preview), '
            .. 'which pause the aim check for a few seconds.',
        'd8-radio: the block and car tuners play real 3D streams of the default stations so the status reads "Playing" '
            .. '(needs internet on the game client). The walkman only starts from a click in its panel, so its status line '
            .. 'may read "Waiting for the stream". There is no vanilla radio block to show in the world.',
        'd8-tv: the slideshow channel shows the default placeholder images and captions ("Example slide ... replace in '
            .. 'config") from d8-tv\'s config; set real images there before taking marketing pictures.',
        'd8-weight: the readout is demo data; the cleanup gives and takes back one small rock so the server sends the '
            .. 'real weight again.',
        'd8-minimap: teammates are shown with a local d8-minimap:players event (the server only sends it with two or more '
            .. 'players online); zoom uses the zoom key commands and is put back to 1.0x in the cleanup.',
    },
}

end)()

-- =====================================================================================================================
-- Outpost Roleplay scenes
-- =====================================================================================================================
local ORP_SCENES = (function()
-- Outpost Roleplay showcase scenes for d8-showcase.
-- Loaded as a chunk: returns { Scenes = {...}, Order = {...}, Notes = {...} }.
--
-- Every screen is opened with the same client event, command or export the resource itself uses, with demo data
-- shaped exactly like the payload its server sends. Menus of server-side resources (bank, trader, vehicles, job
-- centre, housing, EMS, police, jobs) are orp-target menus: the scene sends 'orp-target:menu' with the items the
-- resource's own server would build, and keeps the 'orp-target' page in the picture (page = 'orp-target').
-- Chat replies of server commands (dispatch, billing, police records) are drawn by orp-chat ('chatLineReceived'),
-- notifications and Press-E prompts by orp-notify ('notifyReceived', 'interactionShown').

-- ---------------------------------------------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------------------------------------------
local function menu(m) return { event = 'orp-target:menu', args = { m } } end
local CLOSE_MENU = { event = 'orp-target:closeMenu' }

local function chat(text, author, channel, color)
    return { event = 'chatLineReceived', args = { { author = author, text = text, channel = channel or 'global', color = color } } }
end
local function sys(text) return chat(text, nil, 'system') end

local function note(text, kind, title, seconds)
    return { event = 'notifyReceived', args = { text, { type = kind or 'info', title = title, seconds = seconds or 14 } } }
end

-- A shot of a page other than the scene's own resource
local function ui(name, page, before) return { name = name, mode = 'ui', page = page, before = before } end

-- Common camera views (offsets from the place). The street runs east-west; houses stand north and south of it.
local VIEW_WEST  = { pos = { 0, 1.7, 0 }, lookAt = { -30, 1.4, 3 }, fov = 60 }
local VIEW_EAST  = { pos = { 0, 1.7, 0 }, lookAt = { 30, 1.6, -2 }, fov = 60 }
local VIEW_NORTH = { pos = { 0, 1.7, -4 }, lookAt = { -2, 2.6, 25 }, fov = 62 }
local VIEW_SOUTH = { pos = { 0, 1.7, 4 }, lookAt = { 3, 2.4, -25 }, fov = 62 }
local VIEW_HIGH  = { pos = { 6, 5.5, -7 }, lookAt = { -35, 1.5, 8 }, fov = 55 }

-- ---------------------------------------------------------------------------------------------------------------
-- Demo data shared by several scenes
-- ---------------------------------------------------------------------------------------------------------------
local HUD_POLICE = { job = 'Police', grade = 'Sergeant', duty = true, cash = 1240, bank = 48210, black = 0 }
local STATS_GOOD = { health = 92, maxHealth = 100, stamina = 74, maxStamina = 100, food = 81, maxFood = 100, water = 66, maxWater = 100, temperature = 71 }
local STATS_HURT = { health = 47, maxHealth = 100, stamina = 38, maxStamina = 100, food = 55, maxFood = 100, water = 41, maxWater = 100, temperature = 64 }

-- orp-target PlayerOptions (orp-target/config.default.lua), as the server filters them for one job and state
local GIVE_CASH = { label = 'Give cash', icon = '$', command = 'pay 14 {amount}',
    inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 1000000 } } }
local SEND_INVOICE = { label = 'Send an invoice', icon = '#', command = 'bill 7 {amount} {reason}',
    inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 10000 },
               { name = 'reason', label = 'Reason', type = 'text', maxLength = 80, placeholder = 'Repair, treatment, ride...' } } }
local OFFER_JOB = { label = 'Offer a job', icon = '+', command = 'hire 14', description = 'Bosses: offers this person a job in your company' }
local GIVE_KEY = { label = 'Give a key of your vehicle', icon = 'K', command = 'givekeys 14', description = 'Stand next to a vehicle you own' }

-- Casino: the payload orp-casino's server sends with 'orp-casino:open', every game in a lively state
local CARD = function(r, s) return { r = r, s = s } end
local function casinoPayload(tab)
    return {
        tab = tab, casinoName = 'Outpost Grand Casino', currency = '$', chipRate = 1, cashoutFeePercent = 0,
        playerName = 'Mia Kowalski', balances = { chips = 12500, cash = 1240, bank = 48210 }, jackpot = 284650,
        limits = { minBet = 10, maxBet = 5000, maxBuyChips = 250000, maxCashoutChips = 250000 },
        recentWins = {
            { player = 'Daniel Reyes', game = 'Outpost Slots', payout = 8000, bet = 100, label = 'Triple Duke Coin', jackpot = false, time = '14:52' },
            { player = 'Lena Okafor', game = 'The Vault', payout = 21250, bet = 2500, label = 'Vault cracked', jackpot = true, time = '14:31' },
            { player = 'Mia Kowalski', game = 'Blackjack', payout = 625, bet = 250, label = 'Blackjack', jackpot = false, time = '14:20' },
            { player = 'Tom Becker', game = 'Roulette', payout = 3500, bet = 100, label = 'Straight 17', jackpot = false, time = '13:58' },
            { player = 'Rosa Lindqvist', game = 'Poker', payout = 2250, bet = 250, label = 'Full House', jackpot = false, time = '13:41' },
            { player = 'Jesse Hart', game = 'Craps', payout = 1000, bet = 500, label = 'Pass line', jackpot = false, time = '13:17' },
        },
        games = {
            blackjack = { phase = 'player', minBet = 25, maxBet = 5000, activeHand = 1, canDouble = true, canSplit = false,
                message = 'Your move: Hit, Stand, Double or Split.',
                hands = { { cards = { CARD('A', 'S'), CARD('7', 'H') }, bet = 500, total = 18, soft = true, status = 'playing' } },
                dealer = { CARD('9', 'D'), { hidden = true } }, dealerTotal = 9 },
            roulette = { minBet = 10, maxBet = 2500, maxTotalBet = 10000,
                history = { { number = 32, color = 'red' }, { number = 0, color = 'green' }, { number = 11, color = 'black' },
                            { number = 23, color = 'red' }, { number = 4, color = 'black' }, { number = 36, color = 'red' },
                            { number = 15, color = 'black' }, { number = 9, color = 'red' } } },
            slots = { jackpot = 284650, minBet = 10, maxBet = 1000, jackpotFullMinBet = 50, freeSpins = 0, freeSpinBet = 0 },
            poker = { phase = 'done', minBet = 25, maxBet = 2500, rank = 'full_house', message = 'Full House! You win 2250 chips (9x)!',
                hand = { CARD('K', 'H'), CARD('K', 'S'), CARD('K', 'D'), CARD('4', 'C'), CARD('4', 'H') },
                paytable = { royal_flush = 250, straight_flush = 50, four_of_a_kind = 25, full_house = 9, flush = 6, straight = 4,
                             three_of_a_kind = 3, two_pair = 2, jacks_or_better = 1 } },
            craps = { point = 6, bets = { pass = 500, dontPass = 0, come = 250, field = 100 }, comePoints = { { point = 8, amount = 250 } },
                totalBet = 850, lastDice = { 4, 2 }, lastSum = 6, lastPayout = 0, message = 'The point is 6. Roll again before a 7!',
                minBet = 25, maxBet = 5000, maxTotalBet = 10000 },
            vault = { phase = 'cracking', stage = 3, maxStages = 5, multipliers = { 1.35, 1.95, 2.95, 4.75, 8.50 }, dialsPerTumbler = 4,
                bet = 1000, potentialPayout = 2950, jackpotSharePercent = 15, jackpotMinBet = 250, minBet = 50, maxBet = 5000, tripped = false,
                message = 'Tumbler 3 cracked! Tumbler 4/5 armed. Pick a dial (1-4).' },
        },
    }
end
local function casinoOpen(tab) return { event = 'orp-casino:open', args = { casinoPayload(tab) } } end

-- Admin panel: the state orp-admin's server builds (buildPanelState)
local ADMIN_JOBS = {
    { id = 'ambulance', label = 'EMS', grades = { { grade = 0, label = 'EMT' }, { grade = 1, label = 'Paramedic' }, { grade = 2, label = 'Doctor' }, { grade = 3, label = 'Chief of Medicine' } } },
    { id = 'electrician', label = 'Electrician', grades = { { grade = 0, label = 'Apprentice' }, { grade = 1, label = 'Lineman' }, { grade = 2, label = 'Electrician' }, { grade = 3, label = 'Master Electrician' }, { grade = 4, label = 'Grid Chief' } } },
    { id = 'mechanic', label = 'Mechanic', grades = { { grade = 0, label = 'Trainee' }, { grade = 1, label = 'Mechanic' }, { grade = 2, label = 'Owner' } } },
    { id = 'police', label = 'Police', grades = { { grade = 0, label = 'Recruit' }, { grade = 1, label = 'Officer' }, { grade = 2, label = 'Sergeant' }, { grade = 3, label = 'Lieutenant' }, { grade = 4, label = 'Chief' } } },
    { id = 'railways', label = 'Railways', grades = { { grade = 0, label = 'Yard Shunter' }, { grade = 1, label = 'Train Driver' }, { grade = 2, label = 'Senior Driver' }, { grade = 3, label = 'Dispatcher' }, { grade = 4, label = 'Railway Director' } } },
    { id = 'taxi', label = 'Taxi', grades = { { grade = 0, label = 'Driver' }, { grade = 1, label = 'Owner' } } },
    { id = 'unemployed', label = 'Unemployed', grades = { { grade = 0, label = 'Unemployed' } } },
}
local function adminOpen(tab)
    return { event = 'orp-admin:open', args = { {
        tab = tab, selfId = 1, perms = { staff = true, admin = true, spawn = true }, selfSafe = true,
        players = {
            { source = 1, steamName = 'kowalski_m', charName = 'Mia Kowalski', job = 'police', jobLabel = 'Police', grade = 2, gradeLabel = 'Sergeant', cash = 1240, bank = 48210, isStaff = true },
            { source = 3, steamName = 'dreyes', charName = 'Daniel Reyes', job = 'mechanic', jobLabel = 'Mechanic', grade = 2, gradeLabel = 'Owner', cash = 312, bank = 9875, isStaff = false },
            { source = 4, steamName = 'okafor.l', charName = 'Lena Okafor', job = 'ambulance', jobLabel = 'EMS', grade = 1, gradeLabel = 'Paramedic', cash = 86, bank = 15430, isStaff = false },
            { source = 7, steamName = 'tbecker', charName = 'Tom Becker', job = 'taxi', jobLabel = 'Taxi', grade = 0, gradeLabel = 'Driver', cash = 455, bank = 2210, isStaff = false },
            { source = 9, steamName = 'rosa_l', charName = 'Rosa Lindqvist', job = 'electrician', jobLabel = 'Electrician', grade = 3, gradeLabel = 'Master Electrician', cash = 780, bank = 21900, isStaff = true },
            { source = 11, steamName = 'samu', charName = 'Samuel Ortiz', job = 'railways', jobLabel = 'Railways', grade = 1, gradeLabel = 'Train Driver', cash = 140, bank = 6320, isStaff = false },
            { source = 14, steamName = 'jhart', charName = 'Jesse Hart', job = 'unemployed', jobLabel = 'Unemployed', grade = 0, gradeLabel = 'Unemployed', cash = 35, bank = 410, isStaff = false },
            { source = 16, steamName = 'ivy.c', charName = 'Ivy Chen', job = 'police', jobLabel = 'Police', grade = 1, gradeLabel = 'Officer', cash = 620, bank = 12040, isStaff = false },
        },
        reports = {
            { id = 31, source = 14, name = 'Jesse Hart', text = 'Stuck under the map near the water tower, can someone pull me out?', timeAgo = 240, online = true },
            { id = 30, source = 7, name = 'Tom Becker', text = 'Someone keeps ramming my taxi at the hospital without any roleplay.', timeAgo = 900, online = true, claimedName = 'Rosa Lindqvist' },
            { id = 29, source = 22, name = 'Noah Fischer', text = 'Lost my truck after the restart, plate NAV-118.', timeAgo = 3600, online = false },
        },
        jobs = ADMIN_JOBS,
        weather = { available = true, presets = { 'clear', 'cloudy', 'rain', 'storm', 'fog', 'snow', 'bloodmoon' } },
        config = { pageSize = 72, maxSpawnCount = 10000, defaultBanDuration = '7d' },
    } } }
end

-- Electrician tablet: the payload of 'orp-electrician:showPanel'
local function elecPanel(tab)
    return { event = 'orp-electrician:showPanel', args = { {
        tab = tab, currency = '$',
        player = { isElectrician = true, gradeLabel = 'Master Electrician', onDuty = true, canControlGrid = true, canControlProperty = true,
                   nearWorkshop = true, charId = '76561198000000009' },
        grid = {
            enabled = true, mode = 'day8', substationsOnline = 4, substationsTotal = 5, activeFaults = 3, windFeeds = 2, trippedBreakers = 1,
            plant = { label = 'Navezgane Municipal Power Plant', on = true, outputWatts = 41200, capacityWatts = 60000, demandWatts = 38650,
                      fuelPercent = 64, storedWh = 1920000, capacityWh = 3000000, shedding = false, pos = { x = -1420, y = 82, z = 1950 } },
            substations = {
                { id = 'sub_southwest', label = 'Southwest Substation (Bank St)', district = 'Old Town', online = true, tripped = false, loadPercent = 72, demandWatts = 12960, rating = 18000, windFeeds = 1, pos = { x = -1640, y = 82, z = 1760 } },
                { id = 'sub_east', label = 'Diersville Substation (Hospital)', district = 'Diersville', online = true, tripped = false, loadPercent = 88, demandWatts = 17600, rating = 20000, windFeeds = 0, pos = { x = 1120, y = 62, z = 720 } },
                { id = 'sub_north', label = 'North Station Substation', district = 'Station Street', online = true, tripped = false, loadPercent = 41, demandWatts = 6150, rating = 15000, windFeeds = 1, pos = { x = -330, y = 76, z = 1870 } },
                { id = 'sub_south', label = 'South Commercial Substation', district = 'South Motel', online = false, tripped = true, loadPercent = 0, demandWatts = 0, rating = 15000, windFeeds = 0, pos = { x = 900, y = 62, z = -1870 } },
                { id = 'sub_central', label = 'Central Industrial Substation', district = 'Crossroads', online = true, tripped = false, loadPercent = 57, demandWatts = 1940, rating = 3400, windFeeds = 0, pos = { x = 110, y = 62, z = 360 } },
            },
        },
        faults = {
            { id = 118, label = 'Blown Substation Fuse', status = 'claimed', district = 'South Motel', reward = 320, repairItem = 'resourceElectricParts', repairItemCount = 2,
              description = 'Replace the blown high-voltage cartridge fuse and reclose the substation breaker.', claimedName = 'Rosa Lindqvist', pos = { x = 900, y = 62, z = -1870 } },
            { id = 121, label = 'Downed Feeder Line', status = 'open', district = 'Diersville', reward = 360, repairItem = 'resourceElectricParts', repairItemCount = 3,
              description = 'Splice and re-energize the tripped medium-voltage feeder line.', pos = { x = 1110, y = 62, z = 710 } },
            { id = 122, label = 'Broken Streetlight Relay', status = 'open', district = 'Old Town', reward = 210, repairItem = 'resourceElectricParts', repairItemCount = 1,
              description = 'Repair the dusk-to-dawn photocell relay on the district streetlight circuit.', pos = { x = -1566, y = 82, z = 1820 } },
        },
        workOrders = {
            { id = 54, typeLabel = 'Wire Property to City Grid', status = 'claimed', requesterName = 'Daniel Reyes', requesterId = '3', fee = 600,
              claimedName = 'Rosa Lindqvist', notes = 'Garage at the auto mechanic, needs a 3-phase feed for the lift.', pos = { x = 1403, y = 77, z = 656 } },
            { id = 57, typeLabel = 'Install Dusk-to-Dawn Lighting', status = 'open', requesterName = 'Lena Okafor', requesterId = '4', fee = 400,
              notes = 'Cottage, Hospital Road: porch and driveway lights.', pos = { x = 1045, y = 62, z = 712 } },
            { id = 58, typeLabel = 'Install Electrical Panel', status = 'open', requesterName = 'Tom Becker', requesterId = '7', fee = 450,
              notes = 'Room 3 at Motel East, no panel yet.', pos = { x = 1390, y = 77, z = 710 } },
        },
        orderTypes = {
            { id = 'install_panel', label = 'Install Electrical Panel', suggestedFee = 450 },
            { id = 'upgrade_breaker', label = 'Upgrade Property Breaker Tier', suggestedFee = 750 },
            { id = 'wire_property', label = 'Wire Property to City Grid', suggestedFee = 600 },
            { id = 'dusk_lighting', label = 'Install Dusk-to-Dawn Lighting', suggestedFee = 400 },
            { id = 'parts_delivery', label = 'Electrical Parts Delivery', suggestedFee = 300 },
        },
        workshop = {
            { id = 'wire_tool', label = 'Wire Tool', category = 'Tools', count = 1, minGrade = 0, unlocked = true, canCraft = true,
              ingredients = { { item = 'Forged Iron', need = 2, have = 14 }, { item = 'Mechanical Parts', need = 2, have = 6 }, { item = 'Duct Tape', need = 1, have = 3 } } },
            { id = 'fuse_kit', label = 'Fuse & Breaker Repair Kit', category = 'Tools', count = 2, minGrade = 0, unlocked = true, canCraft = true,
              ingredients = { { item = 'Forged Iron', need = 1, have = 14 }, { item = 'Electrical Parts', need = 2, have = 9 }, { item = 'Duct Tape', need = 1, have = 3 } } },
            { id = 'wire_relay', label = 'Wire Relay / Distribution Panel', category = 'Controls', count = 2, minGrade = 0, unlocked = true, canCraft = true,
              ingredients = { { item = 'Forged Iron', need = 2, have = 14 }, { item = 'Electrical Parts', need = 4, have = 9 } } },
            { id = 'ceiling_light', label = 'Ceiling Light', category = 'Lighting', count = 2, minGrade = 0, unlocked = true, canCraft = false,
              ingredients = { { item = 'Forged Iron', need = 2, have = 14 }, { item = 'Electrical Parts', need = 2, have = 9 }, { item = 'Scrap Polymers', need = 2, have = 1 } } },
            { id = 'timer_relay', label = 'Timer Relay', category = 'Controls', count = 1, minGrade = 1, unlocked = true, canCraft = true,
              ingredients = { { item = 'Forged Iron', need = 4, have = 14 }, { item = 'Electrical Parts', need = 6, have = 9 }, { item = 'Mechanical Parts', need = 2, have = 6 } } },
            { id = 'spotlight', label = 'Spotlight', category = 'Lighting', count = 1, minGrade = 1, unlocked = true, canCraft = false,
              ingredients = { { item = 'Forged Iron', need = 6, have = 14 }, { item = 'Electrical Parts', need = 4, have = 9 }, { item = 'Headlight', need = 1, have = 0 } } },
        },
        customers = {
            { id = 'e_cottage', label = 'Cottage, Hospital Road', residentName = 'Lena Okafor', substationLabel = 'Diersville Substation (Hospital)', connected = true, cut = false,
              watts = 186, dayKwh = 3.4, tier = 'standard', tierLabel = 'Standard Residential', tierWatts = 250, pos = { x = 1045, y = 62, z = 712 } },
            { id = 'e_victorian', label = 'Victorian, Hospital Road', residentName = 'Mia Kowalski', substationLabel = 'Diersville Substation (Hospital)', connected = true, cut = false,
              watts = 512, dayKwh = 9.8, tier = 'commercial', tierLabel = 'Commercial Service', tierWatts = 750, pos = { x = 1100, y = 62, z = 715 } },
            { id = 'motel_east', label = 'Motel East (by the hospital)', residentName = 'Tom Becker', substationLabel = 'Diersville Substation (Hospital)', connected = true, cut = true,
              watts = 0, dayKwh = 0.6, tier = 'standard', tierLabel = 'Standard Residential', tierWatts = 250, pos = { x = 1390, y = 77, z = 710 } },
            { id = 'sw_bungalow', label = 'Bungalow, Bank Street', residentName = 'Daniel Reyes', substationLabel = 'Southwest Substation (Bank St)', connected = false, cut = false,
              watts = 0, dayKwh = 0, tier = 'standard', tierLabel = 'Standard Residential', tierWatts = 250, pos = { x = -1672, y = 82, z = 1750 } },
        },
        breakerTiers = {
            { id = 'standard', label = 'Standard Residential', watts = 250 },
            { id = 'commercial', label = 'Commercial Service', watts = 750 },
            { id = 'industrial', label = 'Industrial Three-Phase', watts = 2000 },
        },
    } } }
end

-- Railways panel: the payload of 'orp-railways:showPanel' (dispatch.lua buildPanel)
local function railPanel(tab)
    return { event = 'orp-railways:showPanel', args = { {
        tab = tab, currency = '$',
        player = { name = 'Samuel Ortiz', job = 'railways', jobLabel = 'Railways', grade = 3, gradeLabel = 'Dispatcher', isEmployee = true, onDuty = true,
                   isDispatcher = true, hasDriverLicense = true, hasDispatcherLicense = true, nearestTrainId = 12, nearFuelPump = true, nearRepairBay = false },
        licenses = { driver = { label = 'Train driver licence', cost = 1500 }, dispatcher = { label = 'Rail dispatcher licence', cost = 3500, minGrade = 2 } },
        prices = { shunter = 12000, minecart = 2500, maxCarts = 5, fuelPerUnit = 2, repairPerPct = 35 },
        activeContract = { id = 87, cargoLabel = 'Industrial Coal', units = 25, originLabel = 'Coal Works Terminal (S)', destinationLabel = 'Diersville Rail Yard', trainId = 12, pay = 1840 },
        contracts = {
            { id = 91, status = 'open', cargoLabel = 'Processed Timber', units = 20, weightKg = 4800, originLabel = 'Sawmill Siding (NE)', destinationLabel = 'Industrial Park Freight (SW)', distance = 3620, issuer = 'Navezgane Lumber Co.', pay = 687 },
            { id = 92, status = 'open', cargoLabel = 'Forged Steel Beams', units = 15, weightKg = 9750, originLabel = 'Industrial Park Freight (SW)', destinationLabel = 'Perishton Freight Depot (NW)', distance = 2140, issuer = 'Perishton Works', pay = 656 },
            { id = 93, status = 'open', cargoLabel = 'Raw Iron Ore', units = 25, weightKg = 12500, originLabel = 'East Mine Ore Loader', destinationLabel = 'Coal Works Terminal (S)', distance = 2870, issuer = 'East Mine Office', pay = 630 },
            { id = 94, status = 'open', cargoLabel = 'Grain Sacks', units = 20, weightKg = 2600, originLabel = 'North Farm Platform', destinationLabel = 'Diersville Rail Yard', distance = 1980, issuer = 'Big Farm Co-op', pay = 427 },
            { id = 95, status = 'open', cargoLabel = 'Fuel Drums', units = 18, weightKg = 3960, originLabel = 'Desert Junction (SE)', destinationLabel = 'Sawmill Siding (NE)', distance = 4410, issuer = 'Canyon Pass-N-Gas', pay = 1011 },
        },
        routes = {
            { id = 'eastern_ore', label = 'Eastern Ore Line', basePay = 220, onTimeBonusPercent = 25,
              stations = { 'Diersville Rail Yard', 'East Mine Ore Loader', 'Desert Junction (SE)', 'Diersville Rail Yard' } },
            { id = 'northern_timber', label = 'Northern Timber Loop', basePay = 200, onTimeBonusPercent = 25,
              stations = { 'Diersville Rail Yard', 'North Farm Platform', 'Sawmill Siding (NE)', 'Diersville Rail Yard' } },
            { id = 'industrial_coal', label = 'Industrial Coal Express', basePay = 280, onTimeBonusPercent = 30,
              stations = { 'Industrial Park Freight (SW)', 'Coal Works Terminal (S)', 'Desert Junction (SE)', 'Industrial Park Freight (SW)' } },
            { id = 'navezgane_grand', label = 'Navezgane Grand Freight', basePay = 320, onTimeBonusPercent = 35,
              stations = { 'Perishton Freight Depot (NW)', 'North Farm Platform', 'Diersville Rail Yard', 'East Mine Ore Loader', 'Coal Works Terminal (S)', 'Industrial Park Freight (SW)' } },
        },
        depots = {
            { id = 'diersville_depot', label = 'Diersville Central Depot', slots = 6, usedSlots = 4, rentHours = 24, rentPrice = 1200, buyPrice = 25000, mySlot = { index = 2, mode = 'buy' } },
            { id = 'industrial_depot', label = 'Industrial Park Rail Depot', slots = 5, usedSlots = 2, rentHours = 24, rentPrice = 1000, buyPrice = 22000, mySlot = { index = 1, mode = 'rent' } },
            { id = 'coal_depot', label = 'Coal Works Siding Depot', slots = 4, usedSlots = 4, rentHours = 24, rentPrice = 900, buyPrice = 18000 },
        },
        fleet = {
            { id = 'f1', label = 'Ortiz Freight No. 1', depotId = 'diersville_depot', carts = 4, fuel = 1650, maxFuel = 2000, condition = 91, spawnedTrainId = 12 },
            { id = 'f2', label = 'Old Reliable', depotId = 'industrial_depot', carts = 2, fuel = 540, maxFuel = 2000, condition = 63 },
        },
        trains = {
            { id = 12, cars = 5, driver = 'Samuel Ortiz', speedKmh = 46, fuel = 1650, maxFuel = 2000, condition = 91, x = 1188, z = 512, derailed = false },
            { id = 15, cars = 3, driver = 'Noah Fischer', speedKmh = 0, fuel = 820, maxFuel = 2000, condition = 74, x = 1673, z = 1598, derailed = false },
            { id = 17, cars = 6, driver = 'Ivy Chen', speedKmh = 38, fuel = 1210, maxFuel = 2000, condition = 31, x = 452, z = -2090, derailed = false },
            { id = 19, cars = 2, driver = nil, speedKmh = 0, fuel = 300, maxFuel = 2000, condition = 12, x = -1572, z = -655, derailed = true },
        },
        switches = {
            { id = 4, name = 'Yard throat west', branch = 1, branches = 2, x = 1196, z = 538 },
            { id = 7, name = 'Sawmill spur', branch = 2, branches = 2, x = 1640, z = 1580 },
            { id = 9, name = 'Desert Junction', branch = 1, branches = 3, x = 1820, z = -1460 },
        },
        barriers = {
            { key = 'b1', name = 'Hospital Road crossing', state = 'closed', closed = true },
            { key = 'b2', name = 'Route 66 crossing', state = 'open', closed = false },
            { key = 'b3', name = 'Coal Works gate', state = 'open', closed = false },
        },
    } } }
end

-- Crafting stations: the payload of 'orp-crafting:open' (buildStationPayload: ingredients carry need and have)
local function station(id, label, recipes) return { event = 'orp-crafting:open', args = { { id = id, label = label, recipes = recipes } } } end
local MECHANIC_BENCH = station('mechanic_bench', 'Mechanic Workbench', {
    { id = 'repair_kit', item = 'resourceRepairKit', label = 'Repair Kit', count = 1, timeMs = 4000, canCraft = true,
      ingredients = { { item = 'resourceForgedIron', need = 2, have = 18 }, { item = 'resourceDuctTape', need = 1, have = 4 } } },
    { id = 'lockpick', item = 'resourceLockPick', label = 'Lockpick', count = 2, timeMs = 3000, canCraft = true,
      ingredients = { { item = 'resourceForgedIron', need = 1, have = 18 }, { item = 'resourceMechanicalParts', need = 1, have = 7 } } },
})
local MEDICAL_STATION = station('medical_station', 'Medical Prep Station', {
    { id = 'first_aid_bandage', item = 'medicalFirstAidBandage', label = 'First Aid Bandage', count = 2, timeMs = 3000, canCraft = true,
      ingredients = { { item = 'medicalBandage', need = 2, have = 12 }, { item = 'medicalAloeCream', need = 1, have = 3 } } },
    { id = 'first_aid_kit', item = 'medicalFirstAidKit', label = 'First Aid Kit', count = 1, timeMs = 5000, canCraft = false,
      ingredients = { { item = 'medicalFirstAidBandage', need = 2, have = 4 }, { item = 'drugAntibiotics', need = 1, have = 0 } } },
})
local PUBLIC_BENCH = station('public_camp', 'Outpost Workbench', {
    { id = 'bandage', item = 'medicalBandage', label = 'Cloth Bandage', count = 1, timeMs = 2000, canCraft = true,
      ingredients = { { item = 'resourceCloth', need = 2, have = 9 } } },
    { id = 'boiled_water', item = 'drinkJarBoiledWater', label = 'Boiled Water', count = 1, timeMs = 2500, canCraft = true,
      ingredients = { { item = 'drinkJarRiverWater', need = 1, have = 3 }, { item = 'resourceWood', need = 2, have = 40 } } },
})

-- Power panel: the payload of 'orp-power:show'
local POWER_PANEL = { event = 'orp-power:show', args = { {
    key = 'showcase', name = 'Cottage, Hospital Road', live = true, canEdit = true, hideWires = true,
    limits = { circuits = 8, perCircuit = 24, radius = 14 },
    circuits = {
        { id = 'c1', name = 'Living room', on = true, lamps = 4, switches = 2 },
        { id = 'c2', name = 'Kitchen', on = true, lamps = 3, switches = 1, timer = { on = '06:00', off = '22:00' } },
        { id = 'c3', name = 'Porch', on = false, lamps = 2, switches = 0, timer = { on = 'dusk', off = 'dawn' } },
        { id = 'c4', name = 'Garage', on = false, lamps = 1, switches = 1 },
    },
    nearby = {
        { key = 'a', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Ceiling light 01', watts = 5, powered = true, distance = 2.4, circuit = 'c1' },
        { key = 'b', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Ceiling light 01', watts = 5, powered = true, distance = 3.1, circuit = 'c1' },
        { key = 'c', x = 0, y = 0, z = 0, kind = 'switch', label = 'Switch', watts = 1, powered = false, distance = 3.6, circuit = 'c1' },
        { key = 'd', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Ceiling light 02', watts = 5, powered = true, distance = 5.2, circuit = 'c2' },
        { key = 'e', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Porch light 04 brass', watts = 5, powered = false, distance = 6.8, circuit = 'c3' },
        { key = 'f', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Spotlight', watts = 20, powered = false, distance = 9.2, circuit = 'c4' },
        { key = 'g', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Industrial light', watts = 10, powered = false, distance = 11.0 },
        { key = 'h', x = 0, y = 0, z = 0, kind = 'lamp', label = 'Ceiling light 02', watts = 5, powered = false, distance = 12.5, elsewhere = true },
    },
    meter = { property = 'Cottage, Hospital Road', watts = 35, kwh = 4.8, cost = 120, day = 3.4, price = 25, arrears = 0, maxArrears = 3, cut = false },
} } }

-- Identity: the open payload (orp-identity:open) with three characters, one slot free for the create variant
local IDENTITY_OPTIONS = {
    races = { { id = 'White', label = 'Light', color = '#e8c4a8' }, { id = 'Asian', label = 'Warm', color = '#d9ad7c' },
              { id = 'Native', label = 'Tan', color = '#a86e48' }, { id = 'Black', label = 'Deep', color = '#5b3a29' } },
    variants = { 1, 2, 3, 4 },
    eyeColors = { { id = 'Blue05', label = 'Blue', color = '#4a7fbd' }, { id = 'Green05', label = 'Green', color = '#5f8a5a' },
                  { id = 'Brown05', label = 'Brown', color = '#5e3b23' } },
    hair = { { id = 'buzzcut', label = 'Buzz cut' }, { id = 'ponytail', label = 'Ponytail' }, { id = 'midpart_long', label = 'Long' } },
    hairColors = { { id = '04 Brown', label = 'Brown', color = '#5b3d24' }, { id = '06 Black', label = 'Black', color = '#17130f' } },
    mustache = { 0, 1, 2 }, chops = { 0, 1 }, beard = { 0, 1, 2 },
    outfits = { body = { { id = 'LumberJack', label = 'Lumberjack' } }, hands = { { id = 'LumberJack', label = 'Work gloves' } }, feet = { { id = 'LumberJack', label = 'Work boots' } } },
}
local LOOK_MIA = { male = false, appearance = { race = 'White', variant = 2, eyeColor = 'Green05', hair = 'ponytail', hairColor = '04 Brown', mustache = 0, chops = 0, beard = 0 },
    body = { weight = -10, height = 0, muscle = 10 }, clothing = { body = 'LumberJack', hands = 'LumberJack', feet = 'LumberJack' } }
local LOOK_DANIEL = { male = true, appearance = { race = 'Native', variant = 1, eyeColor = 'Brown05', hair = 'buzzcut', hairColor = '06 Black', mustache = 1, chops = 1, beard = 2 },
    body = { weight = 20, height = 10, muscle = 30 }, clothing = { body = 'LumberJack', hands = 'LumberJack', feet = 'LumberJack' } }
local LOOK_LENA = { male = false, appearance = { race = 'Black', variant = 3, eyeColor = 'Brown05', hair = 'midpart_long', hairColor = '06 Black', mustache = 0, chops = 0, beard = 0 },
    body = { weight = 0, height = -10, muscle = 0 }, clothing = { body = 'LumberJack', hands = 'LumberJack', feet = 'LumberJack' } }
local function identityOpen(third, create)
    return { event = 'orp-identity:open', args = { {
        server = 'Outpost Roleplay', maxSlots = 3, mustChoose = false, selected = 1, create = create,
        slots = {
            { slot = 1, name = 'Mia Kowalski', job = 'Police', grade = 'Sergeant', cash = 1240, bank = 48210, lastPlayedAgo = 7200, playtime = 2860, look = LOOK_MIA },
            { slot = 2, name = 'Daniel Reyes', job = 'Mechanic', grade = 'Owner', cash = 312, bank = 9875, lastPlayedAgo = 345600, playtime = 640, look = LOOK_DANIEL },
            third,
        },
        options = IDENTITY_OPTIONS,
        rules = { nameMin = 2, nameMax = 16, minAge = 18, maxAge = 90, year = 2026 },
    } } }
end
local IDENTITY_CLOSE = { event = 'orp-identity:reply', args = { 'play', { ok = true } } }

-- ---------------------------------------------------------------------------------------------------------------
-- Scenes
-- ---------------------------------------------------------------------------------------------------------------
local Scenes = {}

-- HUD and the readouts that live on it ----------------------------------------------------------------------------

Scenes['orp-hud'] = {
    family = 'orp', resource = 'orp-hud', requires = { 'orp-hud' },
    title = 'Outpost RP HUD',
    caption = 'Health, stamina, food, water, temperature, job, duty and money at a glance.',
    place = 'diersville', time = { 11, 0 }, weather = 'clear',
    player = { at = { 10, 0, 0 }, heading = 275 },
    setup = {
        { event = 'orp-hud:update', args = { HUD_POLICE } },
        { event = 'playerStatsChanged', args = { STATS_GOOD } },
    },
    shots = {
        { name = 'hud', mode = 'ui' },
        -- a paycheck lands: the bank line counts up with a +delta
        { name = 'payday', mode = 'ui', before = { { event = 'orp-hud:money', args = { { account = 'bank', delta = 250, balance = 48460 } } }, { wait = 0.4 } } },
        { name = 'hud-full', mode = 'full' },
    },
}

Scenes['orp-health'] = {
    family = 'orp', resource = 'orp-health', requires = { 'orp-health', 'orp-hud' },
    title = 'Injuries and illnesses',
    caption = 'Bleeding, sprains, broken bones and infections that grow worse untreated, listed above your vitals.',
    place = 'backdrop', time = { 13, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    setup = {
        { event = 'playerStatsChanged', args = { STATS_HURT } },
        { event = 'orp-health:status', args = { {
            { name = 'bleeding', label = 'Bleeding', kind = 'injury', icon = 'medicalBandage', left = 74, treated = false },
            { name = 'brokenLeg', label = 'Broken leg', kind = 'injury', icon = 'medicalPlasterCast', treated = true },
            { name = 'infection', label = 'Infection', kind = 'illness', icon = 'drugAntibiotics', stage = 2, maxStage = 4, treated = false },
        } } },
        { wait = 1 },
    },
    shots = { { name = 'conditions', mode = 'ui', page = 'orp-hud' }, { name = 'conditions-hud', mode = 'full' } },
    cleanup = {
        { event = 'orp-health:refresh' },   -- the real status back from the server (orp-health 0.1.2)
        { event = 'playerStatsChanged', args = { STATS_GOOD } },
    },
}

Scenes['orp-hygiene'] = {
    family = 'orp', resource = 'orp-hygiene', requires = { 'orp-hygiene', 'orp-hud' },
    title = 'Hygiene',
    caption = 'Work, heat and days without a shower make you dirty; wash at a shower, a sink or in water.',
    place = 'diersville', time = { 15, 0 }, weather = 'clear',
    player = { at = { -6, 0, 2 }, heading = 180 },
    setup = {
        { event = 'orp-hygiene:status', args = { { name = 'hygiene', label = 'Dirty · hygiene 28%', kind = 'illness', icon = 'orpSoap' } } },
        note('You smell. Find a shower, a sink or some water.', 'info', nil, 14),
        { wait = 1 },
    },
    shots = { { name = 'line', mode = 'ui', page = 'orp-hud' }, { name = 'line-hud', mode = 'full' } },
    cleanup = { { event = 'orp-hygiene:status', args = { false } } },
}

Scenes['orp-weather'] = {
    family = 'orp', resource = 'orp-weather', requires = { 'orp-weather' },
    title = 'Weather line',
    caption = 'Sky, temperature, wind and shelter in one line under the compass.',
    place = 'backdrop', time = { 14, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    setup = {
        -- temperatures are in Fahrenheit (the line converts to Celsius)
        { event = 'd8-weather:syncState', args = { { biomes = { pine_forest = { precip = 'none', temp = 74, phenomena = {} } }, events = {}, ui = { showHudBadge = false } } } },
        { wait = 1.5 },
    },
    shots = { { name = 'line', mode = 'ui' }, { name = 'line-hud', mode = 'full' } },
    cleanup = { { event = 'd8-weather:syncState', args = { { biomes = {}, events = {}, ui = { showHudBadge = false } } } } },
}

Scenes['orp-weather-front'] = {
    family = 'orp', resource = 'orp-weather', requires = { 'orp-weather' },
    title = 'Weather warning',
    caption = 'An incoming weather front shows as a warning with the minutes left to find shelter.',
    place = 'diersville', time = { 15, 30 }, weather = 'soft',
    player = { at = { 0, 0, 0 }, heading = 90 },
    setup = {
        { event = 'd8-weather:syncState', args = { { biomes = { pine_forest = { precip = 'none', temp = 41, phenomena = {} } },
            events = { { biome = 'pine_forest', kind = 'blizzard_front', remainingSec = 340 } }, ui = { showHudBadge = false } } } },
        { wait = 1.5 },
    },
    shots = { { name = 'front', mode = 'ui' }, { name = 'front-hud', mode = 'full' } },
    cleanup = { { event = 'd8-weather:syncState', args = { { biomes = {}, events = {}, ui = { showHudBadge = false } } } } },
}

Scenes['orp-minimap'] = {
    family = 'orp', resource = 'orp-minimap', requires = { 'orp-minimap' },
    title = 'Minimap',
    caption = 'A live minimap of the streets around you, turning with you, with players and your waypoint.',
    place = 'diersville', time = { 12, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    setup = {
        { export = 'orp-minimap', fn = 'SetMinimapVisible', args = { true } },
        { event = 'orp-map:waypoint', args = { { x = 940, z = 700 } } },
        { wait = 1.5 },
    },
    shots = {
        { name = 'map', mode = 'ui' },
        { name = 'zoomed', mode = 'ui', before = { { command = '+orp_minimap_in' }, { command = '+orp_minimap_in' }, { wait = 1 } } },
        { name = 'map-hud', mode = 'full' },
    },
    cleanup = { { command = '+orp_minimap_out' }, { command = '+orp_minimap_out' }, { event = 'orp-map:waypoint', args = { false } } },
}

Scenes['orp-notify'] = {
    family = 'orp', resource = 'orp-notify', requires = { 'orp-notify' },
    title = 'Notifications and prompts',
    caption = 'Clean notifications for every resource and Press-E prompts in the Outpost style.',
    place = 'diersville', time = { 10, 30 }, weather = 'clear',
    player = { at = { 4, 0, -2 }, heading = 300 },
    setup = {
        note('Paycheck: $250 on your bank (Police, Sergeant).', 'success', 'Payday'),
        note('Waypoint set: Hardware store, 110 m west.', 'info'),
        note('Your Repair Kit x2 is ready at the workbench.', 'success'),
        note('Too far away to search.', 'error'),
        { event = 'interactionShown', args = { 'showcase_prompt', 'Press {key} to use the ATM', 0 } },
        { wait = 0.6 },
    },
    shots = { { name = 'stack', mode = 'ui' }, { name = 'stack-hud', mode = 'full' } },
    cleanup = { { event = 'interactionHidden', args = { 'showcase_prompt' } } },
}

Scenes['orp-chat'] = {
    family = 'orp', resource = 'orp-chat', requires = { 'orp-chat' },
    title = 'Chat',
    caption = 'City chat with system lines, whispers and colours, fading away when you play.',
    place = 'backdrop', time = { 12, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    setup = {
        -- the lines stay on screen until the cleanup (orp-chat 0.2.3)
        { event = 'orp-chat:hold', args = { true } },
        sys('[ffd200]Welcome to Outpost Roleplay.[-] Read the rules with /rules, find work at the Job Centre.'),
        chat('Anyone know if the hardware store restocked forged iron?', 'Daniel Reyes'),
        chat('Bob had 500 this morning, Joel too.', 'Rosa Lindqvist'),
        chat('Taxi free at the hospital, $40 anywhere in Diersville.', 'Tom Becker'),
        chat('meet me behind the waterworks, bring cash', 'Jesse Hart', 'whisper'),
        chat('Road closed on Hospital Road for 10 minutes, power crew at work.', 'Ivy Chen'),
        sys('Paycheck: $250 on your bank.'),
    },
    shots = { { name = 'feed', mode = 'ui' }, { name = 'feed-hud', mode = 'full' } },
    cleanup = { { event = 'orp-chat:hold', args = { false } } },
}

-- Server-side resources shown through chat, notifications and prompts ---------------------------------------------

Scenes['orp-dispatch'] = {
    family = 'orp', resource = 'orp-dispatch', requires = { 'orp-dispatch', 'orp-chat' },
    title = 'Dispatch calls',
    caption = 'Calls to 911, EMS, mechanics and taxis reach everyone on duty, with distance, direction and /respond.',
    place = 'diersville', time = { 14, 30 }, weather = 'clear',
    player = { at = { 12, 0, 0 }, heading = 270 },
    setup = {
        -- the lines stay on screen until the cleanup (orp-chat 0.2.3)
        { event = 'orp-chat:hold', args = { true } },
        { event = 'orp-hud:update', args = { HUD_POLICE } },
        sys('[ff4040]911 #41[-] Lena Okafor: 180 m NW Two men breaking into the pharmacy, one has a crowbar (/respond 41)'),
        sys('Ivy Chen responds to #41.'),
        sys('[ff4040]PANIC #42[-] Ivy Chen: 260 m NW PANIC: Police Ivy Chen needs help (/respond 42)'),
        sys('Call #42: 260 m NW, at (812, 731).'),
        sys('#40 14:21 ems Tom Becker: 90 m S Car crash on Hospital Road, driver not moving (1 responding)'),
    },
    shots = { ui('calls', 'orp-chat'), { name = 'calls-hud', mode = 'full' } },
    cleanup = { { event = 'orp-chat:hold', args = { false } } },
}

Scenes['orp-billing'] = {
    family = 'orp', resource = 'orp-billing', requires = { 'orp-billing', 'orp-target', 'orp-chat' },
    title = 'Invoices',
    caption = 'EMS, mechanics and taxis send invoices on duty; you pay them from the bank, the job gets the money.',
    place = 'backdrop', time = { 11, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 0 },
    setup = {
        -- the lines stay on screen until the cleanup (orp-chat 0.2.3)
        { event = 'orp-chat:hold', args = { true } },
        sys('[ffd200]Invoice #212 from EMS: $350[-] (Treatment and transport to the hospital). /bills, /paybill 212'),
        sys('#208 Mechanic $180: Tyre change and tow from Route 66'),
        sys('#212 EMS $350: Treatment and transport to the hospital'),
        sys('/paybill <number> or /paybill all (paid from your bank)'),
    },
    shots = {
        ui('bills', 'orp-chat'),
        -- the paramedic's side: a person's menu with 'Send an invoice'
        ui('send', 'orp-target', { menu({ title = 'Person', subtitle = 'ID 7', items = { GIVE_CASH, SEND_INVOICE, OFFER_JOB, GIVE_KEY } }), { wait = 0.4 } }),
    },
    cleanup = { { event = 'orp-chat:hold', args = { false } }, CLOSE_MENU },
}

Scenes['orp-fuel'] = {
    family = 'orp', resource = 'orp-fuel', requires = { 'orp-fuel', 'orp-notify' },
    title = 'Fuel stations',
    caption = 'Drive up to a pump, press E and the tank fills while you watch, paid from cash or bank.',
    place = 'diersville', time = { 13, 0 }, weather = 'clear',
    player = { at = { 2, 0, -3 }, heading = 290 },
    vehicles = { { item = 'vehicleTruck4x4Placeable', at = { -4, 0.5, 1 }, heading = 95 } },
    setup = {
        { event = 'interactionShown', args = { 'fuel:diersville_gas', 'Press {key} to refuel at Diersville Pass-N-Gas', 0 } },
        note('Refuelling (62 units, $124 via cash)...', 'info'),
        { wait = 0.6 },
    },
    shots = {
        { name = 'pump', mode = 'ui', page = 'orp-notify' },
        { name = 'full', mode = 'ui', page = 'orp-notify', before = { note('Tank full! Paid $124 (cash).', 'success'), { wait = 0.4 } } },
        { name = 'pump-hud', mode = 'full' },
    },
    cleanup = { { event = 'interactionHidden', args = { 'fuel:diersville_gas' } } },
}

-- orp-target and the menus of the server-side resources -----------------------------------------------------------

Scenes['orp-target'] = {
    family = 'orp', resource = 'orp-target', requires = { 'orp-target' },
    title = 'Interaction menu',
    caption = 'Aim at a vehicle, a person or a block and press Alt: every resource adds its own options.',
    place = 'diersville', time = { 12, 30 }, weather = 'clear',
    player = { at = { 3, 0, -2 }, heading = 300 },
    vehicles = { { item = 'vehicleTruck4x4Placeable', at = { -3, 0.5, 2 }, heading = 80 } },
    setup = {
        menu({ title = 'Vehicle NAV-4821', subtitle = 'fuel 62%, condition 88%, locked', items = {
            { label = 'Lock / unlock', icon = 'L', command = 'lock' },
            { label = 'Fill up', icon = 'F', command = 'refuel', description = 'At a gas station' },
            { label = 'Put in the garage', icon = 'G', command = 'garage store', description = 'At a garage' },
            { label = 'Impound', icon = '!', command = 'impound', confirm = 'Tow this vehicle to the impound lot?' },
        } }),
        { wait = 0.4 },
    },
    shots = {
        { name = 'vehicle', mode = 'ui' },
        { name = 'person', mode = 'ui', before = { menu({ title = 'Person', subtitle = 'ID 14', items = { GIVE_CASH, OFFER_JOB, GIVE_KEY } }), { wait = 0.4 } } },
    },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-bank'] = {
    family = 'orp', resource = 'orp-bank', requires = { 'orp-bank', 'orp-target' },
    title = 'Bank',
    caption = 'Deposit, withdraw, transfer to other players and read your statement at the bank and the ATMs.',
    place = 'diersville', time = { 10, 30 }, weather = 'clear',
    player = { at = { -8, 0, 1 }, heading = 0 },
    setup = {
        menu({ title = 'Navezgane Bank', subtitle = 'Cash $1240, bank $48210', items = {
            { label = 'Deposit', icon = '+', description = 'Cash into your account', command = 'deposit {amount}',
              inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 1240, default = 1240 } } },
            { label = 'Deposit all cash', icon = '+', right = '$1240', command = 'deposit all' },
            { label = 'Withdraw', icon = '-', description = 'Cash from your account', command = 'withdraw {amount}',
              inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 48210 } } },
            { label = 'Withdraw everything', icon = '-', right = '$48210', command = 'withdraw all', confirm = 'Take all $48210 out of the bank?' },
            { label = 'Transfer', icon = '>', description = 'To another player', command = 'transfer {id} {amount}',
              inputs = { { name = 'id', label = 'Player id', type = 'number', min = 1, max = 100000 },
                         { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 48210 } } },
            { label = 'Statement', icon = '?', command = 'statement', description = 'Your last transactions' },
        } }),
        { wait = 0.4 },
    },
    shots = {
        { name = 'bank', mode = 'ui', page = 'orp-target' },
        { name = 'statement', mode = 'ui', page = 'orp-target', before = { menu({ title = 'Statement', subtitle = 'Your last transactions, newest first', items = {
            { label = 'deposit $1100', description = '20-12 10:24', right = '$48210', disabled = true },
            { label = 'transfer in $350', description = '20-12 09:51', right = '$47110', disabled = true },
            { label = 'withdraw $500', description = '19-12 22:13', right = '$46760', disabled = true },
            { label = 'transfer out $1200', description = '19-12 18:40', right = '$47260', disabled = true },
            { label = 'deposit $2400', description = '19-12 15:02', right = '$48460', disabled = true },
            { label = 'withdraw $250', description = '18-12 20:37', right = '$46060', disabled = true },
            { label = 'deposit $780', description = '18-12 11:15', right = '$46310', disabled = true },
        } }), { wait = 0.4 } } },
        { name = 'atm', mode = 'ui', page = 'orp-target', before = { menu({ title = 'ATM at Trader Rekt', subtitle = 'Cash $1240, bank $48210', items = {
            { label = 'Deposit', icon = '+', description = 'Cash into your account', command = 'deposit {amount}',
              inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 1240, default = 1240 } } },
            { label = 'Deposit all cash', icon = '+', right = '$1240', command = 'deposit all' },
            { label = 'Withdraw', icon = '-', description = 'An ATM gives at most $5000 at a time', command = 'withdraw {amount}',
              inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 5000 } } },
        } }), { wait = 0.4 } } },
    },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-trader'] = {
    family = 'orp', resource = 'orp-trader', requires = { 'orp-trader', 'orp-target' },
    title = 'Shops and traders',
    caption = 'Stores, traders and buyers with live stock, deals of the day, job discounts and reputation.',
    place = 'backdrop', time = { 11, 0 }, weather = 'clear',
    player = { at = { 0, 0, -2 }, heading = 180 },
    setup = {
        menu({ title = "Rekt's Pawn & Trade", subtitle = 'Regular -5%', items = {
            { header = true, label = 'Buy' },
            { item = 'foodCanChili', label = 'foodCanChili', right = '$38', description = '22 in stock', command = 'buy 1 {count} {pay}' },
            { item = 'foodBaconAndEggs', label = 'foodBaconAndEggs', right = '$64', description = '14 in stock, deal of the day', command = 'buy 7 {count} {pay}' },
            { item = 'drinkJarCoffee', label = 'drinkJarCoffee', right = '$48', description = '25 in stock', command = 'buy 13 {count} {pay}' },
            { item = 'drinkCanMegaCrush', label = 'drinkCanMegaCrush', right = '$126', description = '3 in stock', command = 'buy 14 {count} {pay}' },
            { item = 'resourceRepairKit', label = 'resourceRepairKit', right = '$143', description = '18 in stock', command = 'buy 19 {count} {pay}' },
            { item = 'resourceElectricParts', label = 'resourceElectricParts', right = '$66', description = 'sold out', disabled = true, command = 'buy 17 {count} {pay}' },
            { header = true, label = 'Sell' },
            { item = 'meleeToolSalvageT1Wrench', label = 'meleeToolSalvageT1Wrench', right = '$105 each', description = 'You carry 1', command = 'sell meleeToolSalvageT1Wrench {count}' },
            { item = 'medicalFirstAidKit', label = 'medicalFirstAidKit', right = '$56 each', description = 'You carry 2', command = 'sell medicalFirstAidKit {count}' },
            { item = 'ammo9mmBulletBall', label = 'ammo9mmBulletBall', right = '$2 each', description = 'You carry 120', command = 'sell ammo9mmBulletBall {count}' },
        } }),
        { wait = 0.6 },
    },
    shots = {
        { name = 'shop', mode = 'ui', page = 'orp-target' },
        { name = 'store', mode = 'ui', page = 'orp-target', before = { menu({ title = 'Liberty Arms', subtitle = 'Police -20%', items = {
            { header = true, label = 'Buy' },
            { item = 'gunHandgunT1Pistol', label = 'gunHandgunT1Pistol', right = '$1440', description = '3 in stock, weapon licence', command = 'buy 1 {count} {pay}' },
            { item = 'gunHandgunT2Magnum44', label = 'gunHandgunT2Magnum44', right = '$2800', description = '2 in stock, weapon licence', command = 'buy 2 {count} {pay}' },
            { item = 'gunShotgunT1DoubleBarrel', label = 'gunShotgunT1DoubleBarrel', right = '$2240', description = '2 in stock, weapon licence', command = 'buy 3 {count} {pay}' },
            { item = 'gunRifleT1HuntingRifle', label = 'gunRifleT1HuntingRifle', right = '$3040', description = '1 in stock, weapon licence', command = 'buy 5 {count} {pay}' },
            { item = 'ammo9mmBulletBall', label = 'ammo9mmBulletBall', right = '$5', description = '480 in stock', command = 'buy 7 {count} {pay}' },
            { item = 'ammoShotgunShell', label = 'ammoShotgunShell', right = '$6', description = '300 in stock', command = 'buy 10 {count} {pay}' },
            { header = true, label = 'Other' },
            { label = 'Rob the store', icon = '!', command = 'robstore', description = 'The police get an alarm', confirm = 'Rob Liberty Arms?' },
        } }), { wait = 0.6 } } },
        { name = 'blackmarket', mode = 'ui', page = 'orp-target', before = { menu({ title = 'A man in the waterworks', items = {
            { header = true, label = 'Buy' },
            { item = 'gunHandgunT1Pistol', label = 'gunHandgunT1Pistol', right = 'black $4000', description = '2 in stock', command = 'buy 1 {count}' },
            { item = 'gunShotgunT2PumpShotgun', label = 'gunShotgunT2PumpShotgun', right = 'black $9000', description = '1 in stock', command = 'buy 2 {count}' },
            { item = 'ammo9mmBulletBall', label = 'ammo9mmBulletBall', right = 'black $15', description = '300 in stock', command = 'buy 3 {count}' },
            { item = 'drugSteroids', label = 'drugSteroids', right = 'black $400', description = '10 in stock', command = 'buy 5 {count}' },
            { item = 'drugRecog', label = 'drugRecog', right = 'black $350', description = '7 in stock', command = 'buy 6 {count}' },
        } }), { wait = 0.6 } } },
    },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-vehicles'] = {
    family = 'orp', resource = 'orp-vehicles', requires = { 'orp-vehicles', 'orp-target' },
    title = 'Vehicle dealer and garages',
    caption = 'Buy vehicles with your own plate and keys, store them in garages and get them back from the impound.',
    place = 'backdrop', time = { 14, 0 }, weather = 'clear',
    player = { at = { 6, 0, -3 }, heading = 285 },
    vehicles = {
        { item = 'vehicleTruck4x4Placeable', at = { -4, 0.5, 2 }, heading = 100 },
        { item = 'vehicleMotorcyclePlaceable', at = { -2, 0.5, -3 }, heading = 60 },
    },
    setup = {
        menu({ title = 'Navezgane Motors', subtitle = 'Paid from your bank', items = {
            { item = 'vehicleBicyclePlaceable', label = 'Bicycle', right = '$500', command = 'buyvehicle bicycle', confirm = 'Buy a Bicycle for $500 from your bank?' },
            { item = 'vehicleMinibikePlaceable', label = 'Minibike', right = '$2500', command = 'buyvehicle minibike', confirm = 'Buy a Minibike for $2500 from your bank?' },
            { item = 'vehicleMotorcyclePlaceable', label = 'Motorcycle', right = '$8000', command = 'buyvehicle motorcycle', confirm = 'Buy a Motorcycle for $8000 from your bank?' },
            { item = 'vehicleTruck4x4Placeable', label = '4x4 Truck', right = '$20000', command = 'buyvehicle truck4x4', confirm = 'Buy a 4x4 Truck for $20000 from your bank?' },
            { item = 'vehicleGyrocopterPlaceable', label = 'Gyrocopter', right = '$35000', command = 'buyvehicle gyrocopter', confirm = 'Buy a Gyrocopter for $35000 from your bank?' },
            { header = true, label = 'Sell' },
            { label = 'Sell a vehicle back', icon = '$', command = 'sellvehicle {plate}', description = 'Pick it up first; the dealer pays 50% of the price',
              inputs = { { name = 'plate', label = 'Plate', type = 'text', maxLength = 12 } } },
        } }),
        { wait = 0.6 },
    },
    shots = {
        { name = 'dealer', mode = 'ui', page = 'orp-target' },
        { name = 'garage', mode = 'ui', page = 'orp-target', before = { menu({ title = 'Garage at the auto mechanic', items = {
            { label = 'Put my vehicle in', icon = 'G', command = 'garage store', description = 'The vehicle you stand next to' },
            { header = true, label = 'Stored here and elsewhere' },
            { label = 'NAV-4821', description = '4x4 Truck, Garage at the auto mechanic', icon = 'V', command = 'garage take NAV-4821' },
            { label = 'NAV-1377', description = 'Motorcycle, Garage at Navezgane Motors', icon = 'V', command = 'garage take NAV-1377' },
            { label = 'NAV-0912', description = 'Minibike, Garage at the auto mechanic', icon = 'V', command = 'garage take NAV-0912' },
        } }), { wait = 0.4 } } },
        { name = 'impound', mode = 'ui', page = 'orp-target', before = { menu({ title = 'Impound lot (police station)', items = {
            { label = 'NAV-2205', description = '4x4 Truck', right = '$500', icon = '!', command = 'unimpound NAV-2205', confirm = 'Pay $500 from your bank to get NAV-2205 back?' },
        } }), { wait = 0.4 } } },
    },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-jobcenter'] = {
    family = 'orp', resource = 'orp-jobcenter', requires = { 'orp-jobcenter', 'orp-target' },
    title = 'Job Centre',
    caption = 'Take a public job with a salary per paycheck; police, EMS and companies hire through their boss.',
    place = 'diersville', time = { 10, 0 }, weather = 'clear',
    player = { at = { 14, 0, 0 }, heading = 90 },
    setup = {
        menu({ title = 'Job Centre', subtitle = 'Salary per paycheck; other jobs hire through their boss', items = {
            { label = 'Taxi', icon = '*', right = '$100', description = 'Your job now', disabled = true, command = 'takejob taxi' },
            { label = 'Mechanic', right = '$100', description = 'Repair and tow vehicles for the garage.', command = 'takejob mechanic', confirm = 'Leave your job as Taxi?' },
            { label = 'Trucker', right = '$50', description = 'Load cargo at the depot and deliver it across the map. Paid per delivery.', command = 'takejob trucker', confirm = 'Leave your job as Taxi?' },
            { label = 'Railways', right = '$90', description = 'Operate diesel locomotives, haul rail freight between stations, and manage rail traffic.', command = 'takejob railways', confirm = 'Leave your job as Taxi?' },
            { label = 'Electrician', right = '$100', description = 'Maintain the city power grid, craft electrical equipment, connect properties, and repair outages.', command = 'takejob electrician', confirm = 'Leave your job as Taxi?' },
            { label = 'Lumberjack', right = '$25', description = 'Chop wood and sell it at the lumber yard (sawmill).', command = 'takejob lumberjack', confirm = 'Leave your job as Taxi?' },
            { label = 'Miner', right = '$25', description = 'Mine ore and sell it at the mine or the quarry.', command = 'takejob miner', confirm = 'Leave your job as Taxi?' },
            { label = 'Farmer', right = '$25', description = 'Grow crops and sell them at the farmers market.', command = 'takejob farmer', confirm = 'Leave your job as Taxi?' },
            { label = 'Quit my job', icon = 'x', description = 'Taxi, Driver', command = 'quitjob', confirm = 'Quit your job as Taxi?' },
        } }),
        { wait = 0.4 },
    },
    shots = { { name = 'jobs', mode = 'ui', page = 'orp-target' } },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-jobs'] = {
    family = 'orp', resource = 'orp-jobs', requires = { 'orp-jobs', 'orp-target' },
    title = 'Job lockers and deliveries',
    caption = 'Lockers with supplies paid by the company, and timed delivery routes for truckers.',
    place = 'backdrop', time = { 15, 0 }, weather = 'clear',
    player = { at = { 2, 0, 0 }, heading = 270 },
    vehicles = { { item = 'vehicleTruck4x4Placeable', at = { -7, 0.5, 3 }, heading = 270 } },
    setup = {
        menu({ title = 'Garage (auto mechanic)', subtitle = 'mechanic on duty', items = {
            { item = 'resourceRepairKit', label = 'resourceRepairKit', right = '$150', description = 'x5, paid by the job account', command = 'locker 1' },
            { item = 'ammoGasCan', label = 'ammoGasCan', right = '$150', description = 'x50, paid by the job account', command = 'locker 2' },
        } }),
        { wait = 0.4 },
    },
    shots = {
        { name = 'locker', mode = 'ui', page = 'orp-target' },
        { name = 'delivery', mode = 'full', before = {
            CLOSE_MENU,
            sys('[ffd200]Route:[-] 8 cargo crates to Sawmill (north-east), 1240 m. Pay $640. Time limit 12 min. /route'),
            note('Delivered. $640 on your bank.', 'success'),
            { wait = 0.4 },
        } },
    },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-housing'] = {
    family = 'orp', resource = 'orp-housing', requires = { 'orp-housing', 'orp-target' },
    title = 'Housing',
    caption = 'Rent or buy the houses, motel rooms and apartments of the city, and give keys to friends.',
    place = 'diersville', time = { 13, 30 }, weather = 'clear',
    -- the cottage on Hospital Road stands right north of this spot
    player = { at = { -5, 0, -2 }, heading = 0 },
    setup = {
        menu({ title = 'Cottage, Hospital Road', subtitle = 'free', items = {
            { label = 'Rent', icon = 'R', right = '$140', command = 'rent', description = 'Every 24 h from your bank', confirm = 'Rent Cottage, Hospital Road for $140 every 24 h?' },
            { label = 'Buy', icon = '$', right = '$32000', command = 'buyproperty', confirm = 'Buy Cottage, Hospital Road for $32000 from your bank?' },
        } }),
        { wait = 0.4 },
    },
    shots = {
        { name = 'for-sale', mode = 'ui', page = 'orp-target' },
        { name = 'home', mode = 'ui', page = 'orp-target', before = { menu({ title = 'Victorian, Hospital Road', subtitle = 'Your home', items = {
            { label = 'Give a key', icon = 'K', command = 'givekey {id} e_victorian', inputs = { { name = 'id', label = 'Player id', type = 'number', min = 1, max = 100000 } } },
            { label = 'Take a key back', icon = 'K', command = 'takekey {id} e_victorian', inputs = { { name = 'id', label = 'Player id', type = 'number', min = 1, max = 100000 } } },
            { label = 'Sell to the city', icon = '$', command = 'sellproperty e_victorian', confirm = 'Sell Victorian, Hospital Road to the city? This cannot be undone.' },
        } }), { wait = 0.4 } } },
    },
    cleanup = { CLOSE_MENU },
}

Scenes['orp-ems'] = {
    family = 'orp', resource = 'orp-ems', requires = { 'orp-ems', 'orp-target' },
    title = 'EMS',
    caption = 'Medics revive downed players, bill treatments and take supplies paid by the EMS account.',
    place = 'diersville', time = { 12, 0 }, weather = 'clear',
    player = { at = { 20, 0, 1 }, heading = 250 },
    setup = {
        { event = 'orp-hud:update', args = { { job = 'EMS', grade = 'Paramedic', duty = true, cash = 86, bank = 15430, black = 0 } } },
        menu({ title = 'Person', subtitle = 'ID 7, downed', items = {
            GIVE_CASH, SEND_INVOICE,
            { label = 'Revive', icon = '+', command = 'revive 7' },
            OFFER_JOB, GIVE_KEY,
        } }),
        { wait = 0.4 },
    },
    shots = {
        { name = 'revive', mode = 'ui', page = 'orp-target' },
        { name = 'supplies', mode = 'ui', page = 'orp-target', before = { menu({ title = 'Medical supplies', subtitle = 'Hospital', items = {
            { item = 'medicalBandage', label = 'medicalBandage', right = '$50', description = 'x10, paid by the EMS account', command = 'takesupplies 1' },
            { item = 'medicalFirstAidKit', label = 'medicalFirstAidKit', right = '$150', description = 'x3, paid by the EMS account', command = 'takesupplies 2' },
            { item = 'medicalSplint', label = 'medicalSplint', right = '$60', description = 'x3, paid by the EMS account', command = 'takesupplies 3' },
            { item = 'drugPainkillers', label = 'drugPainkillers', right = '$100', description = 'x5, paid by the EMS account', command = 'takesupplies 4' },
            { item = 'drugAntibiotics', label = 'drugAntibiotics', right = '$120', description = 'x3, paid by the EMS account', command = 'takesupplies 5' },
        } }), { wait = 0.6 } } },
    },
    cleanup = { CLOSE_MENU, { event = 'orp-hud:update', args = { HUD_POLICE } } },
}

Scenes['orp-police'] = {
    family = 'orp', resource = 'orp-police', requires = { 'orp-police', 'orp-target' },
    title = 'Police',
    caption = 'Cuff, search, fine and jail suspects on duty, and read their record and licences.',
    place = 'backdrop', time = { 14, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    setup = {
        -- the lines stay on screen until the cleanup (orp-chat 0.2.3)
        { event = 'orp-chat:hold', args = { true } },
        { event = 'orp-hud:update', args = { HUD_POLICE } },
        menu({ title = 'Person', subtitle = 'ID 14, cuffed', items = {
            GIVE_CASH,
            { label = 'Uncuff', icon = '!', command = 'uncuff 14' },
            { label = 'Search', icon = '?', command = 'search 14' },
            { label = 'Write a fine', icon = '!', command = 'fine 14 {amount} {reason}',
              inputs = { { name = 'amount', label = 'Amount', type = 'number', min = 1, max = 100000 },
                         { name = 'reason', label = 'Reason', type = 'text', maxLength = 80, placeholder = 'Speeding, trespassing...' } } },
            { label = 'Jail', icon = '!', command = 'jail 14 {minutes} {reason}',
              inputs = { { name = 'minutes', label = 'Minutes', type = 'number', min = 1, max = 120, default = 10 },
                         { name = 'reason', label = 'Reason', type = 'text', maxLength = 80 } } },
            { label = 'Records', icon = '?', command = 'records 14' },
            OFFER_JOB, GIVE_KEY,
        } }),
        { wait = 0.4 },
    },
    shots = {
        { name = 'suspect', mode = 'ui', page = 'orp-target' },
        { name = 'records', mode = 'ui', page = 'orp-chat', before = {
            CLOSE_MENU,
            sys('[ffd200]Jesse Hart[-]: 2 unpaid fines ($750), cuffed'),
            sys('Licences: driver'),
            sys('20-12 14:22 cuffed '),
            sys('19-12 23:05 fine #77 $500: Reckless driving on Route 66'),
            sys('19-12 23:04 searched '),
            sys('17-12 20:41 jail 15 min: Burglary at Northside Pharmacy'),
            sys('16-12 18:12 fine #64 $250: Trespassing at the power plant'),
        } },
    },
    cleanup = { { event = 'orp-chat:hold', args = { false } }, CLOSE_MENU },
}

Scenes['orp-police-search'] = {
    family = 'orp', resource = 'orp-police', requires = { 'orp-police', 'orp-inventory' },
    title = 'Searching a suspect',
    caption = 'A search shows the suspect\'s pockets next to your own inventory, looking only.',
    place = 'backdrop', time = { 14, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    camera = VIEW_EAST,
    setup = {
        -- what orp-inventory's server sends for a search ('search:<id>', readOnly)
        { event = 'orp-inventory:openStash', args = { { id = 'search:14', label = 'Search: Jesse Hart', slots = 16, readOnly = true, items = {
            ['1'] = { name = 'gunHandgunT1Pistol', count = 1, quality = 2 },
            ['2'] = { name = 'ammo9mmBulletBall', count = 34, quality = 0 },
            ['3'] = { name = 'resourceLockPick', count = 3, quality = 0 },
            ['4'] = { name = 'drugPainkillers', count = 2, quality = 0 },
            ['5'] = { name = 'drinkCanMegaCrush', count = 1, quality = 0 },
            ['6'] = { name = 'casinoCoin', count = 1450, quality = 0 },
        } } } },
        { wait = 1.5 },
    },
    shots = { { name = 'pockets', mode = 'ui', page = 'orp-inventory' } },
    cleanup = { { command = '+orp_inventory' } },
}

-- Screens with the cursor ------------------------------------------------------------------------------------------

Scenes['orp-map'] = {
    family = 'orp', resource = 'orp-map', requires = { 'orp-map' },
    title = 'World map',
    caption = 'The real world map with roads, water and relief, every place by tier, blips and your waypoint.',
    place = 'diersville', time = { 12, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    setup = {
        { event = 'orp-map:waypoint', args = { { x = 940, z = 700, label = 'Hardware store' } } },
        { command = '+orp_map' },
        -- the image is made from the world's files the first time: give it time
        { wait = 6 },
    },
    shots = { { name = 'map', mode = 'ui' } },
    cleanup = { { command = '+orp_map' }, { event = 'orp-map:waypoint', args = { false } } },
}

Scenes['orp-inventory'] = {
    family = 'orp', resource = 'orp-inventory', requires = { 'orp-inventory' },
    title = 'Inventory and stash',
    caption = 'Toolbelt, backpack, equipment, vitals and carry weight, with your apartment stash side by side.',
    place = 'backdrop', time = { 15, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    camera = VIEW_WEST,
    setup = {
        -- a believable roleplay bag; everything given is taken back when the scene ends
        { give = 'drinkJarBoiledWater', count = 3 }, { give = 'drinkJarCoffee', count = 2 }, { give = 'drinkCanMegaCrush', count = 1 },
        { give = 'foodCanChili', count = 2 }, { give = 'foodCanBeef', count = 1 }, { give = 'foodCornBread', count = 2 },
        { give = 'medicalFirstAidBandage', count = 3 }, { give = 'medicalBandage', count = 5 }, { give = 'drugPainkillers', count = 2 },
        { give = 'medicalSplint', count = 1 }, { give = 'drugAntibiotics', count = 1 },
        { give = 'meleeToolFlashlight02', count = 1 }, { give = 'resourceLockPick', count = 4 }, { give = 'resourceRepairKit', count = 2 },
        { give = 'resourceDuctTape', count = 3 }, { give = 'casinoCoin', count = 850 },
        { event = 'playerStatsChanged', args = { STATS_GOOD } },
        { event = 'orp-inventory:openStash', args = { { id = 'apartment_stash', label = 'Apartment stash', slots = 24, items = {
            ['1'] = { name = 'gunRifleT1HuntingRifle', count = 1, quality = 3 },
            ['2'] = { name = 'ammo762mmBulletBall', count = 60 },
            ['3'] = { name = 'medicalFirstAidKit', count = 2 },
            ['4'] = { name = 'foodCanPasta', count = 6 },
            ['5'] = { name = 'drinkJarPureMineralWater', count = 8 },
            ['6'] = { name = 'resourceForgedIron', count = 45 },
            ['7'] = { name = 'resourceMechanicalParts', count = 12 },
            ['8'] = { name = 'resourceElectricParts', count = 9 },
            ['10'] = { name = 'resourceWood', count = 250 },
            ['11'] = { name = 'resourceNail', count = 180 },
            ['13'] = { name = 'drugVitamins', count = 2 },
        } } } },
        { wait = 1.5 },
    },
    shots = { { name = 'inventory', mode = 'ui' }, { name = 'inventory-hud', mode = 'full' } },
    cleanup = { { command = '+orp_inventory' } },
}

Scenes['orp-loot'] = {
    family = 'orp', resource = 'orp-loot', requires = { 'orp-loot', 'orp-inventory' },
    title = 'Loot window',
    caption = 'Hand-made loot for every crate, cupboard and trash pile, in a loot window next to your own bag.',
    place = 'diersville', time = { 13, 0 }, weather = 'clear',
    player = { at = { -10, 0, 2 }, heading = 180 },
    camera = VIEW_SOUTH,
    setup = {
        { event = 'containerOpened', args = { { target = 'showcase', label = 'Kitchen cupboard', kind = 'cupboard', slots = 16, size = { x = 8 },
            items = {
                { slot = 1, name = 'foodCanChili', count = 2 }, { slot = 2, name = 'foodCanSoup', count = 1 },
                { slot = 3, name = 'drinkJarBoiledWater', count = 1 }, { slot = 5, name = 'medicalBandage', count = 3 },
                { slot = 6, name = 'resourceDuctTape', count = 1 }, { slot = 9, name = 'drugPainkillers', count = 1 },
                { slot = 11, name = 'resourceCloth', count = 6 }, { slot = 14, name = 'ammo9mmBulletBall', count = 18 },
            } } } },
        { wait = 1.5 },
    },
    shots = { { name = 'cupboard', mode = 'ui', page = 'orp-inventory' } },
    cleanup = { { event = 'containerClosed' } },
}

Scenes['orp-phone'] = {
    family = 'orp', resource = 'orp-phone', requires = { 'orp-phone' },
    title = 'Smartphone',
    caption = 'Bank balance and transfers, text messages, 911 and services, and the city feed on your phone.',
    place = 'diersville', time = { 11, 30 }, weather = 'clear',
    player = { at = { 6, 0, 0 }, heading = 270 },
    camera = VIEW_HIGH,
    setup = {
        { event = 'orp-phone:state', args = { {
            name = 'Mia Kowalski', job = 'Police', number = '555-0142', bank = 48210, cash = 1240,
            contacts = {
                { id = 3, name = 'Daniel Reyes', number = '555-0187' }, { id = 4, name = 'Lena Okafor', number = '555-0231' },
                { id = 7, name = 'Tom Becker', number = '555-0119' }, { id = 9, name = 'Rosa Lindqvist', number = '555-0164' },
            },
            inbox = {
                { from = 'Daniel Reyes', fromId = 3, text = 'Your cruiser is ready, new tyres and the dent is gone.', time = '10:42' },
                { from = 'Lena Okafor', fromId = 4, text = 'Coffee at the bakery after shift?', time = '11:05' },
                { from = 'Tom Becker', fromId = 7, text = 'Outside the station in 2 min.', time = '11:21' },
            },
            feed = {
                { author = 'Rosa Lindqvist', text = 'Power back on Hospital Road. Thanks for your patience!', time = '11:18' },
                { author = 'Daniel Reyes', text = 'Reyes Garage open until 18:00. Tow service on /mechanic.', time = '10:55' },
                { author = 'Ivy Chen', text = 'Reminder: speed limit in Diersville is enforced.', time = '10:30' },
            },
        }, true } },
        { wait = 0.6 },
    },
    shots = { { name = 'bank', mode = 'ui' } },
    cleanup = { { command = '+orp_phone' } },
}

Scenes['orp-scoreboard'] = {
    family = 'orp', resource = 'orp-scoreboard', requires = { 'orp-scoreboard' },
    title = 'Player list',
    caption = 'Who is in the city, their job and who is on duty, with police, EMS and mechanics at a glance.',
    place = 'backdrop', time = { 15, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    camera = VIEW_EAST,
    setup = {
        { command = '+orp_scoreboard' },
        -- the server's own snapshot arrives first; the demo list replaces it
        { wait = 1 },
        { event = 'orp-scoreboard:snapshot', args = { {
            hostname = 'Outpost Roleplay', total = 38, maxPlayers = 64, duty = { police = 4, ems = 2, mechanic = 1 },
            players = {
                { id = 1, name = 'Mia Kowalski', job = 'Police', onDuty = true }, { id = 3, name = 'Daniel Reyes', job = 'Mechanic', onDuty = true },
                { id = 4, name = 'Lena Okafor', job = 'EMS', onDuty = true }, { id = 7, name = 'Tom Becker', job = 'Taxi', onDuty = true },
                { id = 9, name = 'Rosa Lindqvist', job = 'Electrician', onDuty = true }, { id = 11, name = 'Samuel Ortiz', job = 'Railways', onDuty = true },
                { id = 14, name = 'Jesse Hart', job = 'Unemployed', onDuty = false }, { id = 16, name = 'Ivy Chen', job = 'Police', onDuty = true },
                { id = 18, name = 'Marcus Webb', job = 'Police', onDuty = true }, { id = 19, name = 'Hannah Voss', job = 'EMS', onDuty = true },
                { id = 21, name = 'Owen Price', job = 'Trucker', onDuty = false }, { id = 22, name = 'Noah Fischer', job = 'Railways', onDuty = false },
                { id = 24, name = 'Clara Moreau', job = 'Farmer', onDuty = false }, { id = 25, name = 'Luis Romero', job = 'Lumberjack', onDuty = false },
                { id = 27, name = 'Ella Brandt', job = 'Police', onDuty = true }, { id = 30, name = 'Victor Hale', job = 'Miner', onDuty = false },
            },
        } } },
        { wait = 0.4 },
    },
    shots = { { name = 'players', mode = 'ui' } },
    cleanup = { { command = '+orp_scoreboard' } },
}

Scenes['orp-power'] = {
    family = 'orp', resource = 'orp-power', requires = { 'orp-power' },
    title = 'Electrical panel',
    caption = 'Put the lamps and switches of your home on named circuits with timers, and read your power meter.',
    place = 'diersville', time = { 14, 0 }, weather = 'clear',
    player = { at = { -5, 0, -2 }, heading = 0 },
    camera = VIEW_NORTH,
    setup = { POWER_PANEL, { wait = 0.6 } },
    shots = { { name = 'panel', mode = 'ui' } },
    cleanup = { { command = 'powerpanel' } },
}

Scenes['orp-identity'] = {
    family = 'orp', resource = 'orp-identity', requires = { 'orp-identity' },
    title = 'Character selection',
    caption = 'Up to three characters per player, each with their own job, money and look.',
    place = 'backdrop', time = { 15, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    camera = { pos = { 0, 2.2, 0 }, lookAt = { -30, 3, 3 }, fov = 55 },
    setup = {
        identityOpen({ slot = 3, name = 'Lena Okafor', job = 'EMS', grade = 'Paramedic', cash = 86, bank = 15430, lastPlayedAgo = 1209600, playtime = 215, look = LOOK_LENA }),
        { wait = 3 },
    },
    shots = { { name = 'characters', mode = 'ui' } },
    -- closes the screen the way a chosen character does (an in-game player gets no spawn picker from it)
    cleanup = { IDENTITY_CLOSE },
}

Scenes['orp-identity-create'] = {
    family = 'orp', resource = 'orp-identity', requires = { 'orp-identity' },
    title = 'Character creation',
    caption = 'Name, date of birth, face, hair, body and clothing, with a live model of your new character.',
    place = 'diersville', time = { 15, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    camera = { pos = { 0, 2.2, 0 }, lookAt = { 30, 3, -3 }, fov = 55 },
    setup = {
        -- 'create' opens the creator for the free slot at once
        identityOpen({ slot = 3, empty = true }, 3),
        { wait = 3 },
    },
    shots = { { name = 'create', mode = 'ui' } },
    cleanup = { IDENTITY_CLOSE },
}

Scenes['orp-casino'] = {
    family = 'orp', resource = 'orp-casino', requires = { 'orp-casino' },
    title = 'Casino',
    caption = 'Blackjack, roulette, slots, poker, craps and the Vault with chips, a progressive jackpot and a cashier.',
    place = 'backdrop', time = { 16, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    camera = VIEW_WEST,
    setup = { casinoOpen('lobby'), { wait = 1 } },
    shots = {
        { name = 'lobby', mode = 'ui' },
        { name = 'blackjack', mode = 'ui', before = { casinoOpen('blackjack'), { wait = 1 } } },
        -- a spin result as the server sends it: the wheel turns and lands on 17 (wheel index 8)
        { name = 'roulette', mode = 'ui', before = { casinoOpen('roulette'), { wait = 0.5 },
            { event = 'orp-casino:result', args = { { kind = 'game', game = 'roulette', subAction = 'spin', ok = true,
                message = '17 BLACK! You win 1750 chips.',
                balances = { chips = 13700, cash = 1240, bank = 48210 },
                state = { number = 17, color = 'black', wheelIndex = 8, payout = 1750, totalBet = 550,
                          history = { { number = 17, color = 'black' }, { number = 32, color = 'red' }, { number = 0, color = 'green' },
                                      { number = 11, color = 'black' }, { number = 23, color = 'red' }, { number = 4, color = 'black' },
                                      { number = 36, color = 'red' }, { number = 15, color = 'black' }, { number = 9, color = 'red' } } } } } },
            { wait = 3.8 } } },
        { name = 'slots', mode = 'ui', before = { casinoOpen('slots'), { wait = 0.5 },
            { event = 'orp-casino:result', args = { { kind = 'game', game = 'slots', subAction = 'spin', ok = true,
                message = 'TRIPLE DUKE COIN! 25x!',
                balances = { chips = 14950, cash = 1240, bank = 48210 },
                state = { reels = { 'duke', 'duke', 'duke' }, bet = 50, payout = 1250, winLabel = 'TRIPLE DUKE COIN! 25x!', isJackpot = false, freeSpins = 0, freeSpinBet = 0 } } } },
            { wait = 1.4 } } },
        { name = 'poker', mode = 'ui', before = { casinoOpen('poker'), { wait = 1 } } },
        { name = 'craps', mode = 'ui', before = { casinoOpen('craps'), { wait = 1 } } },
        { name = 'vault', mode = 'ui', before = { casinoOpen('vault'), { wait = 1 } } },
    },
    -- closed by the run itself; only an older orp-casino without closeUi needs Escape (the run waits a moment)
    cleanup = { { event = 'orp-casino:closeUi' }, { wait = 0.5 }, { manualClose = true } },
}

Scenes['orp-admin'] = {
    family = 'orp', resource = 'orp-admin', requires = { 'orp-admin' },
    title = 'Admin menu',
    caption = 'Spawn any item, manage the players online, handle reports and set the weather, all in one panel.',
    place = 'backdrop', time = { 14, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    camera = VIEW_HIGH,
    setup = { adminOpen('creative'), { wait = 2 } },
    shots = {
        { name = 'creative', mode = 'ui' },
        { name = 'players', mode = 'ui', before = { adminOpen('players'), { wait = 1 } } },
        { name = 'reports', mode = 'ui', before = { adminOpen('reports'), { wait = 1 } } },
        { name = 'tools', mode = 'ui', before = { adminOpen('tools'), { wait = 1 } } },
    },
    cleanup = { { event = 'orp-admin:closeUi' }, { wait = 0.5 }, { manualClose = true } },
}

-- Screens only the player can close (Escape) -----------------------------------------------------------------------

Scenes['orp-crafting'] = {
    family = 'orp', resource = 'orp-crafting', requires = { 'orp-crafting' },
    title = 'Job workbenches',
    caption = 'Workbenches for mechanics, medics and everyone, showing what you have and what is missing.',
    place = 'diersville', time = { 12, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    camera = VIEW_EAST,
    setup = { MECHANIC_BENCH, { wait = 1 } },
    shots = {
        { name = 'mechanic', mode = 'ui' },
        { name = 'medical', mode = 'ui', before = { MEDICAL_STATION, { wait = 1 } } },
        { name = 'workbench', mode = 'ui', before = { PUBLIC_BENCH, { wait = 1 } } },
        { name = 'progress', mode = 'ui', before = { { event = 'orp-crafting:progress', args = { 'Boiled Water', 8000 } }, { wait = 2.5 } } },
    },
    -- orp-crafting closes only from its page (Escape or the close button)
    cleanup = { { event = 'orp-crafting:close' }, { wait = 0.3 }, { manualClose = true } },
}

Scenes['orp-electrician'] = {
    family = 'orp', resource = 'orp-electrician', requires = { 'orp-electrician' },
    title = 'Electrician tablet',
    caption = 'Run the city grid: plant and substations, faults and work orders, the workshop and every meter.',
    place = 'diersville', time = { 10, 30 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    camera = VIEW_HIGH,
    setup = { elecPanel('grid'), { wait = 1 } },
    shots = {
        { name = 'grid', mode = 'ui' },
        { name = 'faults', mode = 'ui', before = { elecPanel('faults'), { wait = 0.6 } } },
        { name = 'workshop', mode = 'ui', before = { elecPanel('workshop'), { wait = 0.6 } } },
        { name = 'customers', mode = 'ui', before = { elecPanel('customers'), { wait = 0.6 } } },
    },
    cleanup = { { event = 'orp-electrician:close' }, { wait = 0.3 }, { manualClose = true } },
}

Scenes['orp-railways'] = {
    family = 'orp', resource = 'orp-railways', requires = { 'orp-railways' },
    title = 'Outpost Railways',
    caption = 'Haul freight contracts and timetabled routes, own depots and trains, and run the network as dispatcher.',
    place = 'backdrop', time = { 13, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    camera = VIEW_EAST,
    setup = { railPanel('contracts'), { wait = 1 } },
    shots = {
        { name = 'freight', mode = 'ui' },
        { name = 'depots', mode = 'ui', before = { railPanel('depot'), { wait = 0.6 } } },
        { name = 'licences', mode = 'ui', before = { railPanel('licences'), { wait = 0.6 } } },
        { name = 'dispatch', mode = 'ui', before = { railPanel('dispatch'), { wait = 0.6 } } },
    },
    cleanup = { { event = 'orp-railways:close' }, { wait = 0.3 }, { manualClose = true } },
}

Scenes['orp-spawn'] = {
    family = 'orp', resource = 'orp-spawn', requires = { 'orp-spawn' },
    title = 'Spawn picker',
    caption = 'Wake up where you logged off or pick a drop point in the city after choosing your character.',
    place = 'diersville', time = { 10, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    camera = VIEW_HIGH,
    setup = {
        { event = 'orp-spawn:open', args = { {
            { id = 'last', name = 'Last Location', subtitle = 'Continue at 1043, 697', x = 1043, y = 62, z = 697 },
            { id = 'diersville', name = 'Diersville', subtitle = 'Town centre & residential', x = 850, z = 665 },
            { id = 'perishton', name = 'Perishton', subtitle = 'Northwest crossroads', x = -1280, z = 1160 },
            { id = 'joel', name = 'Outpost Joel', subtitle = 'Pine forest trading post', x = -273, z = 449 },
            { id = 'hospital', name = 'Hospital', subtitle = 'EMS medical centre', x = 1151, z = 637 },
            { id = 'police', name = 'Police HQ', subtitle = 'Law enforcement station', x = -452, z = 1742 },
        } } },
        { wait = 0.6 },
    },
    shots = { { name = 'picker', mode = 'ui' } },
    -- the picker closes only by choosing: click any place (the server ignores a choice it did not offer)
    cleanup = { { event = 'orp-spawn:closePage' }, { wait = 0.3 }, { manualClose = true } },
}

-- ---------------------------------------------------------------------------------------------------------------
-- Order: HUD readouts first, then menus and screens the run closes itself, then screens only the player can close
-- (their pages stay drawn until Escape), the spawn picker last.
-- ---------------------------------------------------------------------------------------------------------------
local Order = {
    'orp-hud', 'orp-health', 'orp-hygiene', 'orp-weather', 'orp-weather-front', 'orp-minimap', 'orp-notify',
    'orp-chat', 'orp-dispatch', 'orp-billing', 'orp-fuel',
    'orp-target', 'orp-bank', 'orp-trader', 'orp-vehicles', 'orp-jobcenter', 'orp-jobs', 'orp-housing', 'orp-ems', 'orp-police',
    'orp-police-search', 'orp-map', 'orp-inventory', 'orp-loot', 'orp-phone', 'orp-scoreboard', 'orp-power',
    'orp-identity', 'orp-identity-create', 'orp-casino', 'orp-admin',
    'orp-crafting', 'orp-electrician', 'orp-railways', 'orp-spawn',
}

local Notes = {
    'orp-core: no screen of its own (characters, jobs and money show through orp-hud, orp-identity and the menus).',
    'orp-items, orp-ui: item/recipe data and the shared page style; seen in every inventory, menu and panel shot.',
    'orp-logs: server-side logging only, nothing to show.',
    'orp-loot: server-side loot tables; shown through the orp-inventory loot window (scene orp-loot, demo container).',
    'orp-bank, orp-trader, orp-vehicles, orp-jobcenter, orp-housing, orp-ems, orp-police, orp-jobs: no page of their own; their menus are orp-target menus sent with orp-target:menu and the items their servers build (shots keep page orp-target).',
    'orp-dispatch, orp-billing, police records: server chat replies, drawn by orp-chat via chatLineReceived. Chat lines cannot be removed; they fade after the chat fade time and later chat shots show earlier lines above.',
    'orp-dispatch: call blips are server AddBlip calls (map and compass); they cannot be placed from the client, so the shot shows the calls in chat only.',
    'orp-fuel: no screen; shown as its Press-E prompt and notifications (orp-notify) next to a placed truck. The real refuel needs a server-side vehicle at a configured pump.',
    'orp-phone: only the Bank tab can be shown; SMS, 911 and Feed are switched by clicks on the page, there is no message for them.',
    'orp-map: no zoom or pan message; the map opens at its default view with the waypoint.',
    'orp-crafting, orp-electrician, orp-railways, orp-spawn: closed by their new close events (orp-crafting:close, orp-electrician:close, orp-railways:close, orp-spawn:closePage); manualClose stays as a safety net.',
    'orp-casino: the cashier dialog opens only from a click; poker holds and roulette chips on the board are page-local, so the shots show results, not bets being placed.',
    'orp-identity-create: the creator opens at step 1 (Identity); later steps are reached only by clicking Next.',
    'orp-admin creative tab: item icons and list need a Day8Core with GetGameItems, else the fallback catalogue from the server.',
    'orp-weather: d8-weather (when running) resends its own state, which replaces the demo line after its next sync.',
    'orp-hud, orp-ems, orp-dispatch: HUD values are demo values until the server sends the next real update.',
}

return { Scenes = Scenes, Order = Order, Notes = Notes }

end)()


-- =====================================================================================================================
-- Weather, rails and the base screens (d8-weather, d8-rails, d8-admin, d8-pausemenu, examples)
-- =====================================================================================================================
local EXTRA_SCENES = (function()
-- d8-showcase: more marketing scenes (family 'd8') for d8-rails, d8-weather, the Day8 base resources (d8-admin,
-- d8-pausemenu) and the example for makers (example-client), for a plain Day8 server in Navezgane.
-- Loaded as a chunk: returns { Scenes = {...}, Order = {...}, Notes = {...}, WeatherPresets = {...} }.
-- WeatherPresets go into Config.Weather (rain, snow and fog 0..1; cloud and wind 0..100 as SetBiomeWeather takes them;
-- temp in degrees F).
--
-- Every screen is opened with the event or command the resource itself uses, with demo data shaped like the payload
-- its server sends. The railway scenes need a railway on the map first (RAIL below, see Notes).

-- A small floor under the player and the props, for scenes in the sky studio that need the player's own view.
local function pad(x0, x1, z0, z1)
    local t = {}
    for x = x0, x1 do for z = z0, z1 do t[#t + 1] = { name = 'concreteShapes:cube', at = { x, -1, z } } end end
    return t
end

local function cat(...)
    local t = {}
    for _, list in ipairs({ ... }) do for _, a in ipairs(list) do t[#t + 1] = a end end
    return t
end

local function times(n, action)
    local t = {}
    for i = 1, n do t[i] = action end
    return t
end

-- =====================================================================================================================
-- Weather presets (Config.Weather); d8-weather reads the same values and classifies storm and blizzard itself
-- =====================================================================================================================
local WEATHER = {
    storm = { rain = 1, snow = 0, cloud = 100, fog = 0.35, wind = 60, temp = 66 },
    blizzard = { rain = 0, snow = 1, cloud = 100, fog = 0.6, wind = 70, temp = 12 },
    fog = { rain = 0, snow = 0, cloud = 80, fog = 0.9, wind = 5, temp = 64 },
    -- a clear, windless night: d8-weather's aurora needs no cloud at all and no rain, between 22:00 and 04:00
    night = { rain = 0, snow = 0, cloud = 0, fog = 0, wind = 4, temp = 60 },
}
-- seconds a weather scene waits after setting its weather: the game blends a new weather in slowly, and a shot taken
-- at once still shows the old sky
local WEATHER_BLEND = 20

-- =====================================================================================================================
-- d8-weather: the client snapshot its server sends (WeatherBuildClientSnapshot), for the biome of the scenes
-- =====================================================================================================================
local W_UI = {
    showHudBadge = true, enableOverlays = true, overlayOpacity = 0.85, maxGustCameraRoll = 2.2, rainDropletsInVehicles = true,
    enableAmbienceAudio = true, ambienceVolume = 0.65, indoorAudioDamp = 0.35, indoorFogFactor = 0.22, forecastSlots = 5,
}

-- precip as d8-weather names it; w = the biome weather (left out: the HUD takes the live values of the game)
local function weatherSnap(precip, w, events, phenomena)
    local b = { precip = precip, phenomena = phenomena or { aurora = false, rainbow = false, mirage = false } }
    for k, v in pairs(w or {}) do b[k] = v end
    return { biomes = { pine_forest = b }, events = events or {}, powerMode = 'day8', turbineCount = 3, ui = W_UI }
end
local function weatherState(...) return { event = 'd8-weather:syncState', args = { weatherSnap(...) } } end

local function weatherEvent(id, kind, seconds, x, z, radius)
    return { id = id, kind = kind, biome = 'pine_forest', pos = { x = x, y = 62, z = z }, radius = radius, intensity = 1,
        endsAt = 0, remainingSec = seconds }
end
local TORNADO = weatherEvent('ev_4_812400', 'tornado', 118, 1150, 420, 52)
local EARTHQUAKE = weatherEvent('ev_5_903100', 'earthquake', 21, 1010, 700, 350)
local HORDE_FOG = weatherEvent('ev_6_955800', 'horde_fog', 264, 1050, 692, 600)

-- After a scene: no event, no precipitation; the server's next change sends the real state again.
local WEATHER_CALM = weatherState('none', {}, {})

-- =====================================================================================================================
-- d8-rails: the showcase railway (laid by the showcase itself for the run, see RAILWAY)
-- =====================================================================================================================
local RAIL = {
    -- the centre of the locomotive on the track (stand there and use /showcase pos)
    origin = { x = 1072, z = 356 },
    -- the way the locomotive faces (0 = north, 90 = east); the mine carts trail behind it
    heading = 90,
}

-- An offset along the railway: fwd metres ahead of the locomotive's centre, up metres above the ground, right metres to
-- its right side. Lengths (pieces.json): locomotive 8.2 m (front coupler at +4.1), mine carts 3.56 m, so the carts'
-- centres are at about -6, -9.5 and -13.
local function along(fwd, up, right)
    local h = math.rad(RAIL.heading)
    local function r2(v) return math.floor(v * 100 + 0.5) / 100 end
    return { r2(fwd * math.sin(h) + right * math.cos(h)), up, r2(fwd * math.cos(h) - right * math.sin(h)) }
end

-- out of the cameras' views, close enough that the railway is loaded
local RAIL_STANDBY = { at = along(6, 0, -8), heading = RAIL.heading }

-- A locomotive wreck 12 m to the left of the locomotive.
local WRECK = along(0, 0, -12)

-- The railway the showcase lays itself for these scenes (ops.railway, with d8-rails' exports) and takes up again when
-- the run ends: 48 m of straight track centred on the locomotive, a shunter with three mine carts, lights on, the wreck.
local RAILWAY = { heading = RAIL.heading, pieces = 24, consist = { 'shunter', 'minecart', 'minecart', 'minecart' },
    lights = true, wreck = { fwd = 0, right = -12 } }

-- The cab telemetry d8-rails' server sends to the driver four times a second (d8-rails:hud)
local function cabHud(t) return { event = 'd8-rails:hud', args = { t } } end
local CAB_RUN = { trainId = 1, speedKmh = 27, throttle = 0.65, brake = 0, reverse = false, handbrake = false, cruiseKmh = false,
    fuel = 640, maxFuel = 1000, lights = true, derailed = false, cars = 4 }
local CAB_CRUISE = { trainId = 1, speedKmh = 15, throttle = 0.3, brake = 0, reverse = false, handbrake = false, cruiseKmh = 15,
    fuel = 610, maxFuel = 1000, lights = true, derailed = false, cars = 4 }

-- A mine cart's storage as d8-rails' server sends it (sendCartState): item names as the game knows them
local CART_STORAGE = { event = 'd8-rails:cartStorageData', args = { {
    trainId = 1, carIndex = 3, maxSlots = 16,
    cartItems = {
        { name = 'resourceScrapIron', count = 380, quality = 0 }, { name = 'resourceCoal', count = 240, quality = 0 },
        { name = 'resourceClayLump', count = 150, quality = 0 }, { name = 'resourcePotassiumNitratePowder', count = 96, quality = 0 },
        { name = 'resourceOilShale', count = 64, quality = 0 }, { name = 'resourceLead', count = 42, quality = 0 },
    },
    playerItems = {
        { name = 'ammoGasCan', count = 6, quality = 0 }, { name = 'd8railKitEngine', count = 1, quality = 0 },
        { name = 'drinkJarBoiledWater', count = 3, quality = 0 }, { name = 'resourceForgedIron', count = 18, quality = 0 },
        { name = 'resourceRockSmall', count = 54, quality = 0 }, { name = 'resourceWood', count = 120, quality = 0 },
    },
} } }

-- Build mode steps through 16 entries (15 track pieces, then the crossing barrier); /railprev goes one back.
local PREV = { command = 'railprev' }

-- =====================================================================================================================
-- d8-admin: the menu state its server sends (d8-admin:show); the page adds the player's own modes
-- =====================================================================================================================
local ADMIN_SHOW = { event = 'd8-admin:show', args = { {
    me = 1, names = true, bans = { '1h', '12h', '1d', '7d', '30d', 'permanent' },
    rights = { teleport = true, heal = true, revive = true, kill = true, freeze = true, message = true, kick = true, ban = true,
        spectate = true, modes = true, names = true },
    players = {
        { source = 3, name = 'Daniel', admin = false, frozen = false, x = 1403, y = 77, z = 656 },
        { source = 16, name = 'Ivy', admin = false, frozen = false, x = 452, y = 64, z = -2090 },
        { source = 14, name = 'Jesse', admin = false, frozen = true, x = 1062, y = 62, z = 701 },
        { source = 4, name = 'Lena', admin = false, frozen = false, x = 1045, y = 62, z = 712 },
        { source = 1, name = 'Mia', admin = true, frozen = false, x = 990, y = 62, z = 692 },
        { source = 9, name = 'Rosa', admin = true, frozen = false, x = -330, y = 76, z = 1870 },
        { source = 11, name = 'Samuel', admin = false, frozen = false, x = 1188, y = 62, z = 512 },
        { source = 7, name = 'Tom', admin = false, frozen = false, x = 1390, y = 77, z = 710 },
    },
} } }

-- =====================================================================================================================
-- Scenes
-- =====================================================================================================================
local Scenes = {}

-- d8-weather: HUD badge and screen effects (the player's own view) ---------------------------------------------------

Scenes['d8-weather'] = {
    family = 'd8', resource = 'd8-weather', requires = { 'd8-weather' },
    title = 'Thunderstorms',
    caption = 'Server-wide weather with rain on your screen, lightning, gusts that sway the camera and a live weather badge.',
    -- on the open ground south of town: the storm's lightning is real and strikes around the player
    place = 'stage', time = { 16, 0 }, weather = 'storm',
    player = { at = { 0, 0, -6 }, heading = 20 },
    setup = { { wait = WEATHER_BLEND }, weatherState('storm', WEATHER.storm), { wait = 1 } },
    shots = {
        { name = 'storm', mode = 'ui', main = true },
        { name = 'storm-clean', mode = 'clean' },
        -- the real Storm Chill debuff shows among the buffs once the player has stood in the rain for a few seconds
        { name = 'storm-hud', mode = 'full' },
        { name = 'tornado', mode = 'ui', before = { weatherState('storm', WEATHER.storm, { TORNADO }), { wait = 0.4 } } },
    },
    cleanup = { WEATHER_CALM },
}

Scenes['d8-weather-blizzard'] = {
    family = 'd8', resource = 'd8-weather', requires = { 'd8-weather' },
    title = 'Blizzards',
    caption = 'Snow, frost on the edges of your screen and a biting wind; stay exposed and the cold slows you down.',
    place = 'diersville', time = { 14, 30 }, weather = 'blizzard',
    player = { at = { 30, 0, -3 }, heading = 270 },
    setup = { { wait = WEATHER_BLEND }, weatherState('blizzard', WEATHER.blizzard), { wait = 1 } },
    shots = {
        { name = 'blizzard', mode = 'ui' },
        { name = 'blizzard-clean', mode = 'clean' },
        { name = 'blizzard-hud', mode = 'full' },
    },
    cleanup = { WEATHER_CALM },
}

Scenes['d8-weather-fog'] = {
    family = 'd8', resource = 'd8-weather', requires = { 'd8-weather' },
    title = 'Horde fog',
    caption = 'An eerie fog rolls in at dusk and the weather badge warns that the horde comes with it.',
    place = 'diersville', time = { 20, 15 }, weather = 'fog',
    player = { at = { -10, 0, 2 }, heading = 90 },
    -- d8-weather counts fog as no precipitation, so its badge reads "Clear" above the warning
    setup = { { wait = WEATHER_BLEND }, weatherState('none', WEATHER.fog, { HORDE_FOG }), { wait = 1 } },
    shots = {
        { name = 'hordefog', mode = 'ui' },
        { name = 'hordefog-clean', mode = 'clean' },
        { name = 'hordefog-hud', mode = 'full' },
    },
    cleanup = { WEATHER_CALM },
}

Scenes['d8-weather-quake'] = {
    family = 'd8', resource = 'd8-weather', requires = { 'd8-weather' },
    title = 'Earthquakes',
    caption = 'The ground shakes: the camera rolls with every seismic wave and the badge warns of the quake.',
    place = 'backdrop', time = { 11, 0 }, weather = 'soft',
    player = { at = { 0, 0, 0 }, heading = 90 },
    setup = { { wait = 1 }, weatherState('none', {}, { EARTHQUAKE }), { wait = 0.5 } },
    shots = {
        -- one seismic wave right under the player (the camera tilts for 1.4 s)
        { name = 'quake', mode = 'ui', delay = 0.7, before = {
            { event = 'd8-weather:earthquakePulse', args = { { pos = { at = { 0, 0, 0 } }, radius = 350, maxRoll = 8 } } },
        } },
        { name = 'quake-hud', mode = 'full', delay = 0.7, before = {
            { event = 'd8-weather:earthquakePulse', args = { { pos = { at = { 0, 0, 0 } }, radius = 350, maxRoll = 8 } } },
        } },
    },
    cleanup = { { wait = 1.5 }, WEATHER_CALM },
}

Scenes['d8-weather-aurora'] = {
    family = 'd8', resource = 'd8-weather', requires = { 'd8-weather' },
    title = 'Northern lights',
    caption = 'On clear nights the northern lights ripple over the forest.',
    place = 'stage', time = { 23, 30 }, weather = 'night',
    player = { at = { 0, 0, 0 }, heading = 0 },
    -- a little upwards, over the treeline to the north
    camera = { pos = { 0, 2, -4 }, lookAt = { 0, 14, 60 }, fov = 62 },
    setup = { { wait = WEATHER_BLEND }, weatherState('none', WEATHER.night, {}, { aurora = true, rainbow = false, mirage = false }), { wait = 1 } },
    shots = {
        { name = 'aurora', mode = 'ui' },
        { name = 'aurora-hud', mode = 'full' },
    },
    cleanup = { WEATHER_CALM },
}

-- d8-rails: the showcase railway (RAIL) ----------------------------------------------------------------------------------

Scenes['d8-rails'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'Railways',
    caption = 'Lay your own track, then drive a diesel shunter with mine carts through Navezgane.',
    railway = RAILWAY,
    origin = RAIL.origin, time = { 18, 40 }, weather = 'clear',
    player = RAIL_STANDBY,
    -- a slow dolly to a low three-quarter view of the locomotive, the carts trailing behind it
    camera = {
        from = { pos = along(20, 3, 9), lookAt = along(-6, 1.6, 0) },
        pos = along(12, 1.6, 6), lookAt = along(-5, 1.8, 0), fov = 42, duration = 5, focus = { aperture = 5.6 },
    },
    shots = { { name = 'train', mode = 'clean', main = true } },
}

Scenes['d8-rails-driver'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'In the driver\'s seat',
    caption = 'Throttle, brake, reverser, handbrake and cruise control, with speed and fuel on the cab display.',
    railway = RAILWAY,
    origin = RAIL.origin, time = { 17, 30 }, weather = 'clear',
    player = RAIL_STANDBY,
    -- the chase view over the locomotive's roof, looking down the line ahead
    camera = { pos = along(-7, 6.2, 0.5), lookAt = along(30, 1.2, 0), fov = 62, focus = { aperture = 8 } },
    setup = { cabHud(CAB_RUN), { wait = 0.5 } },
    shots = {
        { name = 'driver', mode = 'ui' },
        { name = 'cruise', mode = 'ui', before = { cabHud(CAB_CRUISE), { wait = 0.4 } } },
    },
    cleanup = { { event = 'd8-rails:hud' } },
}

Scenes['d8-rails-cab'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'The cab',
    caption = 'Climb into the cab with F: third or first person, with the real cab display.',
    railway = RAILWAY,
    origin = RAIL.origin, time = { 17, 45 }, weather = 'clear',
    -- beside the locomotive, facing it: d8rail_cab seats the player in the nearest locomotive within 6 m
    player = { at = along(0, 0, 2.4), heading = (RAIL.heading + 270) % 360 },
    setup = { { command = 'd8rail_cab' }, { wait = 3 } },
    shots = {
        { name = 'cab', mode = 'full' },
        { name = 'cab-display', mode = 'ui' },
        { name = 'cab-first', mode = 'full', before = { { command = 'd8rail_camera' }, { wait = 1 } } },
    },
    -- back to the third-person cab camera, then out of the cab (the server sets the brake when the driver leaves)
    cleanup = { { command = 'd8rail_camera' }, { wait = 0.5 }, { command = 'd8rail_cab' }, { wait = 1.5 } },
}

Scenes['d8-rails-wreck'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'Locomotive wrecks',
    caption = 'Find a rusted locomotive, bring an engine kit and a running-gear kit, and it runs again.',
    railway = RAILWAY,
    origin = RAIL.origin, time = { 17, 0 }, weather = 'clear',
    -- within 4.5 m of the wreck, so its "Hold E to repair" prompt shows
    player = { at = along(0, 0, -9), heading = (RAIL.heading + 270) % 360 },
    -- from the far side of the wreck, the railway behind it
    camera = { orbit = { target = { WRECK[1], 1.5, WRECK[3] }, radius = 9, height = 2.6,
        from = (RAIL.heading + 245) % 360, to = (RAIL.heading + 290) % 360, fov = 50, duration = 5 }, focus = { aperture = 4 } },
    shots = {
        { name = 'wreck', mode = 'clean' },
        { name = 'wreck-prompt', mode = 'full' },
    },
}

Scenes['d8-rails-night'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'Night shift',
    caption = 'Headlights and a lit cab for runs after dark.',
    railway = RAILWAY,
    origin = RAIL.origin, time = { 21, 45 }, weather = 'clear',
    player = RAIL_STANDBY,
    camera = {
        from = { pos = along(15, 1.8, 4.5), lookAt = along(0, 1.9, 0) },
        pos = along(9, 1.3, 2.6), lookAt = along(0, 1.9, 0), fov = 48, duration = 4, focus = { aperture = 2.8 },
    },
    shots = { { name = 'night', mode = 'clean' } },
}

-- d8-rails: build mode in the sky studio (any server with d8-rails) ------------------------------------------------------

Scenes['d8-rails-build'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'Build your own railway',
    caption = 'Straights, curves, ramps, switches and crossing barriers, placed with a ghost preview that snaps to the track.',
    place = 'studio', time = { 13, 30 }, weather = 'clear',
    -- the ghost stands 4 m ahead of the player on the floor and runs away from them (heading 0)
    player = { at = { 0.5, 0, 0.5 }, heading = 0 },
    blocks = pad(-3, 6, -1, 11),
    setup = { { command = 'd8rail_build' }, { wait = 1.5 } },
    shots = {
        { name = 'barrier', mode = 'ui', before = { PREV, { wait = 1.2 } } },                       -- 16: crossing barrier
        { name = 'switch', mode = 'ui', before = cat(times(2, PREV), { { wait = 1.2 } }) },         -- 14: 3-way switch
        { name = 'switch-clean', mode = 'clean' },
        { name = 'curve', mode = 'ui', before = cat(times(9, PREV), { { wait = 1.2 } }) },          -- 5: 90 degree curve
    },
    -- four more steps make the full round of 16: the piece the player had picked before
    cleanup = cat(times(4, PREV), { { command = 'd8rail_build' } }),
}

-- Screens that close themselves --------------------------------------------------------------------------------------

Scenes['d8-admin'] = {
    family = 'd8', resource = 'd8-admin', requires = { 'd8-admin' },
    title = 'Admin menu',
    caption = 'Staff find any player and go to them, bring, heal, freeze, spectate, kick or ban, and fly or noclip themselves.',
    place = 'backdrop', time = { 15, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 270 },
    setup = { ADMIN_SHOW, { wait = 0.6 } },
    shots = { { name = 'panel', mode = 'ui', main = true } },
    cleanup = { { command = 'adminmenu' } },   -- closes the open menu
}

Scenes['d8-example-client'] = {
    family = 'd8', resource = 'example-client', requires = { 'example-client' },
    title = 'Your own page',
    caption = 'The example for makers: a key opens an HTML page, its button asks the server through client Lua.',
    place = 'backdrop', time = { 14, 0 }, weather = 'clear',
    player = { at = { 0, 0, 0 }, heading = 90 },
    setup = {
        { command = 'example_client' },
        { wait = 0.6 },
        -- the server's answer to "Ask the server" (the position and heading on the page are live)
        { event = 'example-client:answer', args = { 'Hello Mia, the server heard you.', 12.4, 'page' } },
        { wait = 0.4 },
    },
    shots = { { name = 'page', mode = 'ui', main = true } },
    cleanup = { { command = 'example_client' } },   -- the same key closes it
}

-- Screens only Escape closes (last) ------------------------------------------------------------------------------------

Scenes['d8-rails-storage'] = {
    family = 'd8', resource = 'd8-rails', requires = { 'd8-rails' },
    title = 'Mine cart cargo',
    caption = 'Every mine cart is a container on wheels: load ore and coal, and the train feels the weight.',
    origin = RAIL.origin, time = { 16, 30 }, weather = 'clear',
    player = RAIL_STANDBY,
    camera = { pos = along(-9.5, 2.8, 4.8), lookAt = along(-9.5, 0.6, 0), fov = 52, focus = { aperture = 4 } },
    setup = { CART_STORAGE, { wait = 0.6 } },
    shots = { { name = 'storage', mode = 'ui' } },
    cleanup = { { wait = 0.3 }, { manualClose = true } },
}

Scenes['d8-weather-panel'] = {
    family = 'd8', resource = 'd8-weather', requires = { 'd8-weather' },
    title = 'Weather control',
    caption = 'Admins set the weather per biome, start tornadoes, earthquakes and horde fog, and read the forecast.',
    place = 'backdrop', time = { 15, 30 }, weather = 'soft',
    player = { at = { 0, 0, 0 }, heading = 270 },
    setup = {
        -- the snapshot /weatherui sends; the badge behind the panel shows the same state
        { event = 'd8-weather:openAdminUi', args = { weatherSnap('none', {}, { TORNADO, HORDE_FOG }) } },
        -- the forecast strip fills from the game's own forecast within a second
        { wait = 1.5 },
    },
    shots = { { name = 'panel', mode = 'ui' } },
    cleanup = { { wait = 0.3 }, { manualClose = true }, WEATHER_CALM },
}

-- By hand only (not in Order) ----------------------------------------------------------------------------------------

-- The pause menu opens only from the game's Escape key: start /showcase d8-pausemenu, press Escape at once and leave
-- the menu open; the picture is taken about 8 s later where you stand. Press Resume afterwards.
Scenes['d8-pausemenu'] = {
    family = 'd8', resource = 'd8-pausemenu', requires = { 'd8-pausemenu' },
    manual = true,   -- not in a full run: start it with /showcase d8-pausemenu and press Escape
    title = 'Pause menu',
    caption = 'The server\'s own pause menu: resume, settings, buttons from the server\'s resources and quit.',
    time = { 17, 30 }, weather = 'clear',
    setup = { { wait = 8 } },
    shots = { { name = 'menu', mode = 'full', main = true } },
}

-- =====================================================================================================================
-- Order: HUD scenes first, then the railway, the studio, screens that close themselves, and the two only Escape closes
-- =====================================================================================================================
local Order = {
    -- the storm comes late: the rainbow d8-weather shows after rain would otherwise sit on the daytime badges
    'd8-weather-blizzard', 'd8-weather-quake', 'd8-weather-fog', 'd8-weather', 'd8-weather-aurora',
    'd8-rails', 'd8-rails-driver', 'd8-rails-cab', 'd8-rails-wreck', 'd8-rails-night',
    'd8-rails-build',
    'd8-admin', 'd8-example-client',
    'd8-rails-storage', 'd8-weather-panel',
}

local Notes = {
    'd8-rails: the showcase lays its own railway for these scenes (ops.railway: 48 m of straight track with d8-rails\' '
        .. 'PlaceManagedTrack, a shunter with three mine carts with SpawnManagedTrain, a wreck with SpawnWreck) at RAIL and '
        .. 'takes it up again when the run ends. RAIL should be open, fairly level ground; the track lies level with the '
        .. 'highest ground along it.',
    'd8-rails-driver is the moving look: a chase camera with demo cab telemetry (d8-rails:hud). d8-rails-cab really '
        .. 'seats the player (d8rail_cab), so its display shows the real standing train; driving for real would move the '
        .. 'saved train away from RAIL.',
    'd8-rails-build steps with /railprev because /railbuild <piece> failed on the client before d8-rails 0.1.1 (handler function(args)), '
        .. 'but client commands get (source, args, raw), so args[1] indexes a number. With that fixed (function(_, args)) '
        .. '/railbuild Switch45_3Way picks a piece directly. The shots assume the list starts at Straight Track (2m), as '
        .. 'after a start of d8-rails; the cleanup steps the full round back to where it started.',
    'd8-rails-storage lists items by their game names (resourceCoal ...), as d8-rails does; display names would read better.',
    'd8-rails-storage and d8-weather-panel close only with Escape (manualClose): their page stays drawn if nobody '
        .. 'presses it, so they run last.',
    'd8-weather: the storm and blizzard presets are classified by d8-weather itself, so its HUD, screen effects, '
        .. 'lightning and the Storm Chill / Blizzard Exposure debuffs are real. Each scene also sends a matching '
        .. 'd8-weather:syncState so the badge is right at once; the cleanup sends a calm state until the next real one.',
    'd8-weather (storm) stands on the stage, away from Diersville: its thunderstorm loop strikes real lightning 35-160 m '
        .. 'from the player, with damage and fire (protected areas are spared).',
    'd8-weather tornado, earthquake and horde fog warnings are demo state: the events start only on the server '
        .. '(/weatherevent). The quake tilt is d8-weather\'s own client effect (earthquakePulse) and may be caught part-way. '
        .. 'No tornado picture: without Config.Assets.TornadoFunnelModel the funnel is a primitive cylinder. The horde fog '
        .. 'picture has the game\'s fog only, not the event\'s green atmosphere.',
    'd8-weather issues seen: its presets give cloud 0..1 and wind in m/s, but SetBiomeWeather takes cloud and wind '
        .. '0..100 (so /weather storm makes an almost cloudless, calm storm); the aurora check (cloud <= 0.35) has the '
        .. 'same mix-up; fog reads "Clear" on the badge (fog has no precipitation). Wind turbines extend the vanilla '
        .. 'generator bank and look like it until turbine models are set, so they have no scene.',
    'd8-pausemenu opens only from the game\'s Escape (no native or event opens it): d8-pausemenu is a by-hand scene, '
        .. 'not in Order. d8-loadscreen and d8-queue (its line is text on the loading screen) show only while joining and '
        .. 'd8-welcome is a server chat line, so they have no scenes; their html/index.html pages show a preview in a '
        .. 'browser for pictures. d8-admin has one view (no tabs); it, d8-pausemenu and d8-queue are on the werk/queue '
        .. 'branch of day8-default-resources, not yet in stable.',
    'Examples: only example-client has a screen of its own. example-rails needs /railsdemo (a server command), ships no '
        .. 'bundles (its games draw placeholders) and registers the same track pieces and commands as d8-rails; the other '
        .. 'examples are server-side or draw at the player\'s spawn point.',
}

return { Scenes = Scenes, Order = Order, Notes = Notes, WeatherPresets = WEATHER }

end)()

-- =====================================================================================================================
-- Feel scenes (all in the sky studio)
-- =====================================================================================================================
local FEEL_SCENES = (function()
-- d8-showcase: marketing scenes for the Feel mods (family 'feel'), all in the sky studio, one after another.
-- Loaded as a chunk like the Outpost Roleplay set: returns { Scenes = {...}, Order = {...}, Notes = {...} }.
--
-- The main scene of every mod keeps its old id and shot name (feel-generators -> 'yard', feel-vehicles -> 'wrecks',
-- ...), so old links and file names keep working. Variants are 'feel-<mod>-<variant>', each with a shot of the same
-- name (file feel-<mod>-<variant>.png), so no two pictures of one mod overwrite each other.
--
-- Conventions used below
--   * Products float in the sky studio. A roof, a brick stack, a mast or a wall is added only where the product needs
--     it to make sense (chimney caps, satellite dishes, speakers).
--   * Every model turns its front to the south, towards the cameras. CAL holds the rotations measured with
--     /showcase rotations; everything else comes from GUESS (or 2, like the measured ones) and is listed in Notes.
--   * shot(target, distance, yaw, pitch, fov): the camera looks at the target, which is also the sharp point.
--     yaw 0 = due south of the target, negative = from the west (the side of the afternoon sun), positive = from the
--     east; pitch < 0 looks down. fit() gives the distance at which a subject fills the 16:9 frame (the fov is the
--     vertical one). stop() picks the f-stop from the distance and the subject's depth, so the product is sharp and
--     the land behind it is blurred. Every camera glides in from a little further out.
--   * Light: main shots 17:00-17:30, variants 16:00-16:45, close-up details 15:30, always 'clear'.
--   * Variant scenes wait 2 s after the teleport instead of ChunkWait: the studio and the land below are loaded by
--     then (each mod's main scene, which runs first, keeps the full wait).

-- pad and withPad come from config.default.lua; these copies are only for loading this file on its own.
local pad, withPad = pad, withPad

-- =====================================================================================================================
-- Rotations
-- =====================================================================================================================
-- Measured with /showcase rotations (front to the camera at -z). Keep these.
local CAL = {
    FeelMassiveGenerator = 0, FeelMidsizedGenerator = 2, FeelGenerator_Yellow = 2, FeelGenerator_Red = 2,
    FeelGenerator_Red_2 = 2,
    FeelSolarpanel_16 = 1, FeelSolarpanel_12 = 2, FeelSolarpanel_3 = 2,
    FeelSolarpanel_1 = 2, FeelSolarpanel_2 = 2, FeelSolarpanel_4 = 2, FeelSolarpanel_5 = 2,
    FeelSolarpanel_6 = 2, FeelSolarpanel_7 = 2, FeelSolarpanel_8 = 2,
    FeelSolarpanel_9 = 2, FeelSolarpanel_10 = 2, FeelSolarpanel_11 = 2,
    FeelSolarpanel_13 = 2, FeelSolarpanel_14 = 2, FeelSolarpanel_15 = 1, FeelSolarpanel_17 = 1,
    FeelBatterybank_1 = 0, FeelBatterybank_2 = 0, FeelBatterybox_1 = 2, FeelBatterybox_4 = 2, FeelBatterybox_7 = 2,
    FeelBatterybank_3 = 0,
    FeelBatterybox_2 = 2, FeelBatterybox_3 = 2, FeelBatterybox_5 = 2, FeelBatterybox_6 = 2,
    FeelBatterybox_8 = 2, FeelBatterybox_9 = 2,
    FeelWireRelayOther_1 = 2, FeelWireRelay_ElectricalBoxLarge_1 = 2, FeelWireRelay_ElectricalBoxMedium_1 = 2,
    FeelWireRelay_ElectricalBoxSmall_1 = 2, FeelWireRelay_metalPipeStraight = 1,
    FeelWireRelayOther_2 = 2, FeelWireRelayOther_3 = 2, FeelWireRelayOther_4 = 2,
    FeelWireRelay_ElectricalBoxLarge_2 = 2, FeelWireRelay_ElectricalBoxLarge_3 = 2, FeelWireRelay_ElectricalBoxLarge_4 = 2,
    FeelWireRelay_ElectricalBoxLarge_5 = 2, FeelWireRelay_ElectricalBoxLarge_6 = 2,
    FeelWireRelay_ElectricalBoxMedium_2 = 2, FeelWireRelay_ElectricalBoxMedium_3 = 2, FeelWireRelay_ElectricalBoxMedium_4 = 2,
    FeelWireRelay_ElectricalBoxMedium_5 = 2, FeelWireRelay_ElectricalBoxMedium_6 = 2,
    FeelWireRelay_ElectricalBoxSmall_2 = 2, FeelWireRelay_ElectricalBoxSmall_3 = 2, FeelWireRelay_ElectricalBoxSmall_4 = 2,
    FeelWireRelay_ElectricalBoxSmall_5 = 2, FeelWireRelay_ElectricalBoxSmall_6 = 2,
    -- round domes, the same from every side
    FeelWireRelay_metalPipeValve = 1, FeelWireRelay_metalPipeCap = 1,
    -- handle to the camera, the pipe along x
    FeelWireRelay_pipeSmallValve = 1, FeelWireRelay_pipeSmallValveRed = 1, FeelWireRelay_pipeSmallValveYellow = 1,
    FeelWireRelay_pipeSmallValve02Green = 1, FeelWireRelay_pipeSmallValveBlue = 1, FeelWireRelay_pipeSmallValve02Grey = 1,
    VendingMachine_Pink = 2, VendingMachine_Cyan = 2, VendingMachine_Yellow = 2, VendingMachine_Green = 2,
    VendingMachine_Orange = 2, VendingMachine_Purple = 2,
    VendingMachine_Beige = 2, VendingMachine_Blue = 2, VendingMachine_Coral = 2, VendingMachine_Gray = 2,
    cntVendingMachine2 = 2, cntVendingMachineEnergy = 2, cntVendingMachineWater = 2,
    cntVendingMachine2_player = 2, cntVendingMachineEnergy_player = 2, cntVendingMachineWater_player = 2,
    cntVendingMachineSnacksFull_player = 2, cntVendingMachineEnergyBroken = 2, cntVendingMachineWaterBroken = 2,
    CarWreck1Prefab = 2, feelVehicle_pickup_a = 2, feelVehicle_van_a = 2,
    -- the same models as feelVehicle_pickup_a and feelVehicle_van_a
    RoadWreckRanger_2_2 = 2, RoadWreckVan_1 = 2,
    -- wrecks: grille and headlights to the camera (overturned and crushed ones too)
    CarWreck1Prefab_snow = 2, CarWreck1Prefab_dust = 2, CarWreck1Prefab_burnt = 2,
    CarWreck2Prefab = 2, CarWreck3Prefab = 2, CarWreck4Prefab = 2, CarWreck5Prefab = 2, CarWreck6Prefab = 2,
    CarWreck7Prefab = 2, CarDerby1Prefab = 2, CarDerby2Prefab = 2, CarDerby3Prefab = 2, CarDerby4Prefab = 2,
    CarDirty1Prefab = 2, CarDirtyPrefab = 2, CarRusty1Prefab = 2, CarRusty2Prefab = 2,
    RoadWreckSedan_1 = 2, RoadWreckSedan_2 = 2, RoadWreckSedan_3 = 2, RoadWreckSedan_a = 2, RoadWreckSedan_b = 2,
    RoadWreckRanger_1_1 = 2, RoadWreckRanger_1_2 = 2, RoadWreckRanger_1_3 = 2, RoadWreckRanger_1_a = 2,
    RoadWreckRanger_1_b = 2, RoadWreckRanger_2_3 = 2, RoadWreckRanger_2_a = 2,
    RoadWreckRanger_2_2_snow = 2, RoadWreckRanger_2_2_dust = 2, RoadWreckRanger_2_2_burnt = 2,
    RoadWreckVan_2 = 2, RoadWreckVan_3 = 2, RoadWreckVan_a = 2, RoadWreckVan_b = 2,
    RoadWreckTruck_1 = 2, RoadWreckTruck_2 = 2, RoadWreckTruck_3 = 2, RoadWreckTruck_1_a = 2, RoadWreckTruck_2_a = 2,
    RoadWreckTruck_3_a = 2, RoadWreckTruck_1_b = 2, RoadWreckTruck_2_b = 2, RoadWreckTruck_3_b = 2,
    RoadWreckTruck_1_snow = 2, RoadWreckTruck_1_dust = 2, RoadWreckTruck_1_burnt = 2,
    RoadWreck_1_a = 2, RoadWreck_2_a = 2, RoadWreck_3_a = 2, RoadWreck_4 = 2,
    InlandCarWreck1 = 2, InlandCarWreck2 = 2, InlandCarWreck3 = 2, InlandCarWreck4 = 2, InlandCarWreck5 = 2,
    InlandCarWreck6 = 2, InlandCarWreck7 = 2, InlandCarWreck8 = 2, InlandCarWreck9 = 2, InlandCarWreck10 = 2,
    InlandCarWreck11 = 2, InlandCarWreck12 = 2, InlandCarWreck13 = 2, InlandCarWreck14 = 2, InlandCarWreck15 = 2,
    InlandCarWreck16 = 2, InlandCarWreck17 = 2, InlandCarWreck18 = 2, InlandCarWreck19 = 2, InlandCarWreck20 = 2,
    InlandCarWreck21 = 2, InlandCarWreck22 = 2, InlandCarWreck23 = 2, InlandCarWreck24 = 2,
    FeelLargeBed01 = 2, FeelHospitalBed01 = 1,
    -- foot end to the camera (the pillow at the back)
    bunkBedMade = 2, bunkBedMessy = 2, bunkBedMattress = 2, bunkBedFrame = 2,
    satelliteUnitLarge = 2, satelliteUnitSmallFloor = 2,
    FeelSpeaker_siren_1 = 2,
    capChimney = 0, capChimneyLargeSmoke = 0,
    -- log ends to the camera
    modularFireWoodStackA = 2,
}

-- Not measured yet: guessed from a measured model of the same family. Check with /showcase rotations <scene id>.
local GUESS = {
    FeelWireRelay_metalPipeCorner = 1, FeelWireRelay_metalPipeJoint = 1, FeelWireRelay_metalPipeFlange = 1,
    capChimneyLarge = 0, satelliteUnitSmallWall = 2,
}

local Scenes, Order = {}, {}
local pending = {}                 -- block names with a guessed rotation in the scene being built
local guessed, guessedMods = {}, {}

local function rot(name, want)
    if CAL[name] then return CAL[name] end
    pending[#pending + 1] = name
    if want then return want end
    -- snow, dust and burnt wrecks: the rotation of their clean model
    local base = name:gsub('_snow$', ''):gsub('_dust$', ''):gsub('_burnt$', '')
    return GUESS[name] or GUESS[base] or CAL[base] or 2
end

-- A product block (its front turned to the cameras); r forces a rotation that still counts as a guess.
local function B(name, x, y, z, r) return { name = name, at = { x, y, z }, rotation = rot(name, r) } end
-- A block whose rotation does not matter or was fine at 0 before (pallets, bricks, concrete).
local function P(name, x, y, z, r) return { name = name, at = { x, y, z }, rotation = r or 0 } end
local function S(name, x, y, z) return { name = name, at = { x, y, z } } end

-- Blocks of one kind side by side along x, centred on x = 0; gap = metres between their origins.
-- Returns the blocks and the x of the middle.
local function row(names, gap, z, y, r)
    local t, n = {}, #names
    local x0 = -math.floor((n - 1) * gap / 2)
    for i, name in ipairs(names) do t[#t + 1] = B(name, x0 + (i - 1) * gap, y or 0, z, r) end
    return t, x0 + (n - 1) * gap / 2
end

local function join(...)
    local t = {}
    for _, list in ipairs({ ... }) do
        if type(list) == 'table' then for _, b in ipairs(list) do t[#t + 1] = b end end
    end
    return t
end

-- =====================================================================================================================
-- Cameras
-- =====================================================================================================================
local function round(v) return math.floor(v * 100 + 0.5) / 100 end

-- The width a box w wide and d deep shows when seen yaw degrees off its front.
local function across(w, d, yaw)
    local r = math.rad(math.abs(yaw))
    return w * math.cos(r) + d * math.sin(r)
end

-- The distance at which a subject w wide and h high (metres, as seen) fills `fill` of a 16:9 frame at this fov.
local function fit(w, h, fov, fill)
    fill = fill or 0.72
    local half = math.tan(math.rad(fov / 2))
    return round(math.max((h / fill) / (2 * half), (w / fill) / (2 * half * 16 / 9)))
end

-- The f-stop that keeps a subject `depth` metres deep (along the view) sharp at `dist` metres with this lens: its
-- nearest part may blur by `budget` of the frame height at most. Everything far behind it still melts away, because
-- the land is many times further off than the product.
local STOPS = { 2.8, 4, 5.6, 8, 11 }
local function stop(dist, depth, lens, budget)
    local f, half = (lens or 70) / 1000, (depth or 1) / 2
    local need = f * f * half / ((dist - f) * math.max(dist - half, 0.3) * 0.024 * (budget or 0.003))
    for _, n in ipairs(STOPS) do if n >= need then return n end end
    return STOPS[#STOPS]
end

-- o: lens (mm), depth (m) and budget for the f-stop, or aperture to set it; duration, pull and swing for the glide.
local function shot(t, dist, yaw, pitch, fov, o)
    o = o or {}
    local function at(d, y, p)
        local ry, rp = math.rad(y), math.rad(p)
        local hd = d * math.cos(rp)
        return { round(t[1] + math.sin(ry) * hd), round(t[2] - math.sin(rp) * d), round(t[3] - math.cos(ry) * hd) }
    end
    local lens = o.lens or 70
    return {
        from = { pos = at(dist * (o.pull or 1.2), yaw + (o.swing or 6), pitch - 3), lookAt = t },
        pos = at(dist, yaw, pitch), lookAt = t, fov = fov, duration = o.duration or 2.5,
        focus = { aperture = o.aperture or stop(dist, o.depth, lens, o.budget), focalLength = lens },
    }
end

-- =====================================================================================================================
-- Scene builders
-- =====================================================================================================================
local function add(id, mod, def)
    def.family, def.resource, def.requires = 'feel', mod, { mod }
    def.place, def.weather = 'studio', 'clear'
    def.player = { at = { -6, 0, -6 }, heading = 0 }
    Scenes[id] = def
    Order[#Order + 1] = id
    if #pending > 0 then
        local g = guessed[mod]
        if not g then g = { names = {}, seen = {}, scenes = {} }; guessed[mod] = g; guessedMods[#guessedMods + 1] = mod end
        for _, n in ipairs(pending) do
            if not g.seen[n] then g.seen[n] = true; g.names[#g.names + 1] = n end
        end
        g.scenes[#g.scenes + 1] = id
        pending = {}
    end
end

-- The whole set: late-afternoon light, the whole set sharp (a little softness allowed at its ends), a slow glide in.
local function main(id, mod, o)
    local fov = o.fov or 40
    add(id, mod, {
        title = o.title, caption = o.caption, time = o.time or { 17, 15 },
        blocks = o.blocks,
        camera = shot(o.at, o.dist or fit(o.w, o.h, fov, o.fill or 0.85), o.yaw or -22, o.pitch or -12, fov,
            { depth = o.depth or 5, lens = o.lens, budget = 0.005, duration = 4, pull = 1.35, swing = 10 }),
        shots = { { name = o.shot, mode = 'clean', main = true } },
    })
end

-- One product (or a few of one kind) on its own: close, a longer lens, the product sharp and the land a soft blur.
local function variant(id, mod, o)
    local fov = o.fov or 30
    add(id, mod, {
        title = o.title, caption = o.caption, time = o.time or { 16, 30 }, wait = 2,
        blocks = o.blocks,
        camera = shot(o.at, o.dist or fit(o.w, o.h, fov, o.fill), o.yaw or -30, o.pitch or -8, fov,
            { depth = o.depth or 0.8, lens = o.lens or 85 }),
        shots = o.shots or { { name = o.shot, mode = 'clean' } },
    })
end

-- A detail: one part of a model up close (the target is the sharp point, a hand's width around it stays sharp).
local function detail(id, mod, o)
    o.time = o.time or { 15, 30 }
    o.depth = o.depth or 0.3
    o.lens = o.lens or 60
    o.fov = o.fov or 30
    variant(id, mod, o)
end

-- =====================================================================================================================
-- feel-generators
-- =====================================================================================================================
local GEN = 'feel-generators'

main('feel-generators', GEN, {
    shot = 'yard', title = 'Generators',
    caption = 'Generator banks in new colours, a one-block midsized generator and a massive 3x2 generator for big bases.',
    time = { 17, 15 },
    -- the massive one behind, the midsized one front left, the three banks front right
    blocks = {
        B('FeelMassiveGenerator', 0, 0, 4),
        B('FeelMidsizedGenerator', -3, 0, 1),
        B('FeelGenerator_Yellow', 2, 0, 1), B('FeelGenerator_Red', 3, 0, 1), B('FeelGenerator_Red_2', 4, 0, 1),
    },
    at = { 0.5, 0.8, 2.5 }, w = across(8.5, 4, 22), h = 2.2, yaw = -22, pitch = -14, fov = 40,
})

variant('feel-generators-massive', GEN, {
    shot = 'massive', title = 'Massive Generator',
    caption = 'The Massive Generator: a 3x2x2 engine for big bases, up to 45,250 W from a 20,000 fuel tank.',
    blocks = { B('FeelMassiveGenerator', 0, 0, 3) },
    at = { 0, 1.0, 2.5 }, w = across(3, 2, 32), h = 2.1, depth = 2.5, yaw = -32, pitch = -8,
})

detail('feel-generators-massive-detail', GEN, {
    shot = 'massive-detail', title = 'Massive Generator up close',
    caption = 'Up close: the casing, fittings and wear of the Massive Generator.',
    blocks = { B('FeelMassiveGenerator', 0, 0, 3) },
    -- the upper left of its front (the front face is at z = 1.5)
    at = { -0.7, 1.4, 1.7 }, dist = 1.9, yaw = -24, pitch = -10,
})

variant('feel-generators-midsized', GEN, {
    shot = 'midsized', title = 'Midsized Generator',
    caption = 'The Midsized Generator: one block, 32,750 W from a 12,000 fuel tank.',
    blocks = { B('FeelMidsizedGenerator', 0, 0, 3) },
    at = { 0, 0.5, 3 }, w = across(1, 1, 30), h = 1.0, yaw = 30, pitch = -10,
})

local genBanks, genMid = row({ 'FeelGenerator_Yellow', 'FeelGenerator_Red', 'FeelGenerator_Red_2' }, 2, 3)
variant('feel-generators-banks', GEN, {
    shot = 'banks', title = 'Generator banks',
    caption = 'Three generator bank models in yellow and red: 49,000 W and a 4,000 fuel tank each.',
    blocks = genBanks,
    at = { genMid, 0.5, 3 }, w = across(5, 1, 20), h = 1.1, fill = 0.8, yaw = -20, pitch = -12, fov = 32, depth = 2.5,
})

for i, v in ipairs({
    { 'yellow', 'FeelGenerator_Yellow', 'Generator bank, yellow' },
    { 'red', 'FeelGenerator_Red', 'Generator bank, red' },
    { 'red2', 'FeelGenerator_Red_2', 'Generator bank, red (second model)' },
}) do
    variant('feel-generators-' .. v[1], GEN, {
        shot = v[1], title = v[3],
        caption = v[3] .. ': 49,000 W and a 4,000 fuel tank.',
        blocks = { B(v[2], 0, 0, 3) },
        at = { 0, 0.5, 3 }, w = across(1, 1, 30), h = 1.05, fov = 28, fill = 0.7,
        yaw = (i % 2 == 1) and -30 or 30, pitch = -8,
    })
end

-- =====================================================================================================================
-- feel-solarpanels
-- =====================================================================================================================
local SOL = 'feel-solarpanels'

main('feel-solarpanels', SOL, {
    shot = 'array', title = 'Solar panels',
    caption = 'Solar power from single panels to wheeled 5x4 arrays: 17 models in fixed, portable and wheeled versions.',
    time = { 17, 15 },
    -- a wheeled array in the middle, a portable one left, a fixed 3x3 array right behind, single panels front right
    blocks = {
        B('FeelSolarpanel_16', 0, 0, 5),
        B('FeelSolarpanel_12', -5, 0, 2),
        B('FeelSolarpanel_2', 5, 0, 5),
        B('FeelSolarpanel_3', 3, 0, 1), B('FeelSolarpanel_4', 4, 0, 1), B('FeelSolarpanel_5', 5, 0, 1),
    },
    at = { 0, 1.4, 3.5 }, w = across(13, 6, 18), h = 4, depth = 8, yaw = -18, pitch = -15, fov = 44,
})

local wheeled, wheeledMid = row({ 'FeelSolarpanel_15', 'FeelSolarpanel_16', 'FeelSolarpanel_17' }, 4, 4)
variant('feel-solarpanels-wheeled', SOL, {
    shot = 'wheeled', title = 'Wheeled solar arrays',
    caption = 'Three wheeled solar arrays you can park anywhere, up to 1,080 W each.',
    blocks = wheeled,
    at = { wheeledMid, 1.7, 4 }, w = across(11, 5, 25), h = 4, fill = 0.85, yaw = -25, pitch = -12, fov = 40,
    depth = 9.1, lens = 70,
})

for i, v in ipairs({
    { 'FeelSolarpanel_15', 'Wheeled solar array 1', 720, 3.2 },
    { 'FeelSolarpanel_16', 'Wheeled solar array 2', 1080, 4 },
    { 'FeelSolarpanel_17', 'Wheeled solar array 3', 1080, 4 },
}) do
    variant('feel-solarpanels-wheeled-' .. i, SOL, {
        shot = 'wheeled-' .. i, title = v[2],
        caption = v[2] .. ': a 5-block solar array on wheels, ' .. v[3] .. ' W.',
        blocks = { B(v[1], 0, 0, 4) },
        at = { 0, v[4] / 2, 4 }, w = across(3, 5, 35), h = v[4], fill = 0.75, depth = 4,
        yaw = (i == 2) and 35 or -35, pitch = -10, fov = 32,
    })
end

local portable, portableMid = row({ 'FeelSolarpanel_12', 'FeelSolarpanel_13', 'FeelSolarpanel_14' }, 4, 3)
variant('feel-solarpanels-portable', SOL, {
    shot = 'portable', title = 'Portable solar panels',
    caption = 'Portable 3x2 solar panels in three versions, 720 W each.',
    blocks = portable,
    at = { portableMid, 0.9, 3.5 }, w = across(11, 2, 22), h = 2, fill = 0.85, yaw = -22, pitch = -14, fov = 36,
    depth = 6, lens = 70,
})

variant('feel-solarpanels-panel-1', SOL, {
    shot = 'panel-1', title = 'Solar panel 1',
    caption = 'A fixed 5x2 solar field for a roof or a yard, 720 W.',
    blocks = { B('FeelSolarpanel_1', 0, 0, 3) },
    at = { 0, 0.4, 3.5 }, w = across(5, 2, 25), h = 1.5, fill = 0.78, depth = 3, yaw = -25, pitch = -25, fov = 32,
})

variant('feel-solarpanels-panel-2', SOL, {
    shot = 'panel-2', title = 'Solar panel 2',
    caption = 'A fixed 3x3 solar array on its own frame, 720 W.',
    blocks = { B('FeelSolarpanel_2', 0, 0, 3) },
    at = { 0, 1.3, 3.5 }, w = across(3, 2, 30), h = 3, fill = 0.75, depth = 2.5, yaw = 30, pitch = -8,
})

for _, v in ipairs({
    { 'large', 'Large solar panels', { 'FeelSolarpanel_3', 'FeelSolarpanel_4', 'FeelSolarpanel_5' }, '540 W each', 5 },
    { 'medium', 'Medium solar panels', { 'FeelSolarpanel_6', 'FeelSolarpanel_7', 'FeelSolarpanel_8' }, '360 W each', 5 },
    { 'small', 'Small solar panels', { 'FeelSolarpanel_9', 'FeelSolarpanel_10', 'FeelSolarpanel_11' }, 'for a first base', 4.2 },
}) do
    local blocks, mid = row(v[3], 2, 3)
    variant('feel-solarpanels-' .. v[1], SOL, {
        shot = v[1], title = v[2],
        caption = v[2] .. ' in three versions, one block each, ' .. v[4] .. '.',
        blocks = blocks,
        at = { mid, 0.5, 3 }, w = across(v[5], 1, 20), h = 1.1, fill = 0.8, yaw = -20, pitch = -15, depth = 2.7,
    })
end

detail('feel-solarpanels-detail', SOL, {
    shot = 'detail', title = 'Solar cells up close',
    caption = 'Up close: the cells and frame of a wheeled solar array.',
    blocks = { B('FeelSolarpanel_16', 0, 0, 4) },
    -- the upper front end of the array (it reaches from z = 1.5 to 6.5)
    at = { 0, 2.6, 2.0 }, dist = 2.6, yaw = -25, pitch = -18,
})

-- =====================================================================================================================
-- feel-batterybanks
-- =====================================================================================================================
local BAT = 'feel-batterybanks'

main('feel-batterybanks', BAT, {
    shot = 'row', title = 'Battery banks',
    caption = 'Battery banks in yellow, red and black, and battery boxes in three sizes and three colours.',
    time = { 17, 0 },
    -- a stepped display: banks at the back, then large, medium and small boxes; columns red, black, brown/yellow
    blocks = {
        B('FeelBatterybank_2', -2, 0, 6), B('FeelBatterybank_3', 0, 0, 6), B('FeelBatterybank_1', 2, 0, 6),
        B('FeelBatterybox_3', -2, 0, 4), B('FeelBatterybox_2', 0, 0, 4), B('FeelBatterybox_1', 2, 0, 4),
        B('FeelBatterybox_4', -2, 0, 2), B('FeelBatterybox_5', 0, 0, 2), B('FeelBatterybox_6', 2, 0, 2),
        B('FeelBatterybox_9', -2, 0, 0), B('FeelBatterybox_8', 0, 0, 0), B('FeelBatterybox_7', 2, 0, 0),
    },
    at = { 0, 0.4, 3 }, w = across(5, 6.5, 24), h = 2.8, fill = 0.82, depth = 6, yaw = -24, pitch = -24, fov = 38,
})

for i, v in ipairs({
    { 'yellow', 'FeelBatterybank_1', 'Large yellow battery bank' },
    { 'red', 'FeelBatterybank_2', 'Large red battery bank' },
    { 'black', 'FeelBatterybank_3', 'Large black battery bank' },
}) do
    variant('feel-batterybanks-' .. v[1], BAT, {
        shot = v[1], title = v[3],
        caption = v[3] .. ': 1,600 W output in one block.',
        blocks = { B(v[2], 0, 0, 3) },
        at = { 0, 0.5, 3 }, w = across(1, 1, 30), h = 1.05, fov = 28, fill = 0.7,
        yaw = (i % 2 == 1) and -30 or 30, pitch = -8,
    })
end

detail('feel-batterybanks-bank-detail', BAT, {
    shot = 'bank-detail', title = 'Battery bank up close',
    caption = 'Up close: the yellow battery bank.',
    blocks = { B('FeelBatterybank_1', 0, 0, 3) },
    at = { 0, 0.75, 2.6 }, dist = 1.4, yaw = -20, pitch = -12,
})

for _, v in ipairs({
    { 'large', 'Large battery boxes', { 'FeelBatterybox_1', 'FeelBatterybox_2', 'FeelBatterybox_3' }, 2, '1,200 W', 0.9, 5 },
    { 'medium', 'Medium battery boxes', { 'FeelBatterybox_4', 'FeelBatterybox_5', 'FeelBatterybox_6' }, 1, '800 W', 0.7, 3.2 },
    { 'small', 'Small battery boxes', { 'FeelBatterybox_7', 'FeelBatterybox_8', 'FeelBatterybox_9' }, 1, 'the bank default', 0.5, 3.2 },
}) do
    local blocks, mid = row(v[3], v[4], 3)
    variant('feel-batterybanks-' .. v[1], BAT, {
        shot = v[1], title = v[2],
        caption = v[2] .. ' in brown, black and red, ' .. v[5] .. ' output each.',
        blocks = blocks,
        at = { mid, v[6] * 0.5, 3 }, w = across(v[7], 1, 22), h = v[6] + 0.2, fill = 0.82, yaw = -22, pitch = -14,
        depth = 2.5,
    })
end

-- =====================================================================================================================
-- feel-wirerelays
-- =====================================================================================================================
local WIRE = 'feel-wirerelays'
local function box(size, n) return 'FeelWireRelay_ElectricalBox' .. size .. '_' .. n end
local COLOURS6 = { 'Black', 'Red', 'Yellow', 'Green', 'Blue', 'Grey' }

main('feel-wirerelays', WIRE, {
    shot = 'boards', title = 'Wire relays',
    caption = 'Electrical boxes in three sizes and six colours, switch boards and pipes that all work as wire relays.',
    time = { 17, 15 },
    -- a power wall: switch boards at the ends, cabinets in the middle, small boxes at eye level, conduits on top
    blocks = {
        B('FeelWireRelayOther_1', -4, 1, 3),
        B(box('Large', 1), -3, 0, 3), B(box('Large', 3), -2, 0, 3), B(box('Large', 4), -1, 0, 3),
        B(box('Medium', 4), 0, 0, 3), B(box('Medium', 2), 1, 0, 3),
        B(box('Small', 5), 2, 1, 3), B(box('Small', 3), 3, 1, 3),
        B('FeelWireRelayOther_2', 4, 1, 3),
        B('FeelWireRelay_pipeSmall1x3Red', -2, 2, 3, 1), B('FeelWireRelay_pipeSmall1x3Yellow', 1, 2, 3, 1),
    },
    at = { 0, 1.1, 2.8 }, w = across(9, 1, 20), h = 3, depth = 4, yaw = -20, pitch = -8, fov = 38,
})

for _, v in ipairs({
    { 'large', 'Large', 'Large electrical boxes', 0, 2.1 },
    { 'medium', 'Medium', 'Medium electrical boxes', 0, 2.1 },
    { 'small', 'Small', 'Small electrical boxes', 1, 0.8 },
}) do
    local names = {}
    for n = 1, 6 do names[n] = box(v[2], n) end
    local blocks, mid = row(names, 1, 3, v[4])
    variant('feel-wirerelays-' .. v[1], WIRE, {
        shot = v[1], title = v[3],
        caption = v[3] .. ' in six colours: wire relays that look like part of the building.',
        blocks = blocks,
        at = { mid, v[4] + v[5] / 2, 3 }, w = across(6, 1, 18), h = v[5], fill = 0.85, yaw = -18, pitch = -6, fov = 32,
        depth = 2.9,
    })
end

detail('feel-wirerelays-large-detail', WIRE, {
    shot = 'large-detail', title = 'Electrical box up close',
    caption = 'Up close: the door and labels of a large red electrical box.',
    blocks = { B(box('Large', 4), 0, 0, 3) },
    at = { 0, 1.4, 2.55 }, dist = 1.5, yaw = -22, pitch = -6,
})

local boards, boardsMid = row({ 'FeelWireRelayOther_1', 'FeelWireRelayOther_2', 'FeelWireRelayOther_3', 'FeelWireRelayOther_4' }, 2, 3, 1)
variant('feel-wirerelays-switchboards', WIRE, {
    shot = 'switchboards', title = 'Switch boards',
    caption = 'Four switch boards for the wall that pass power on like a relay.',
    blocks = boards,
    at = { boardsMid, 1.5, 3.2 }, w = across(7, 1, 15), h = 1, fill = 0.85, yaw = -15, pitch = -5, fov = 32, depth = 2.3,
})

detail('feel-wirerelays-switchboard-detail', WIRE, {
    shot = 'switchboard-detail', title = 'Switch board up close',
    caption = 'Up close: a switch board, wired as a relay.',
    blocks = { B('FeelWireRelayOther_1', 0, 1, 3) },
    at = { 0, 1.5, 3.1 }, dist = 1.6, yaw = -25, pitch = -5,
})

-- six metal pipe pieces in two rows of three
variant('feel-wirerelays-metal-pipes', WIRE, {
    shot = 'metal-pipes', title = 'Metal pipe relays',
    caption = 'Straight, valve, corner, joint, cap and flange metal pipes that carry power through your walls.',
    blocks = {
        B('FeelWireRelay_metalPipeStraight', -2, 2, 3), B('FeelWireRelay_metalPipeValve', 0, 2, 3), B('FeelWireRelay_metalPipeCorner', 2, 2, 3),
        B('FeelWireRelay_metalPipeJoint', -2, 0, 3), B('FeelWireRelay_metalPipeCap', 0, 0, 3), B('FeelWireRelay_metalPipeFlange', 2, 0, 3),
    },
    at = { 0, 1.5, 3 }, w = across(5.3, 1, 18), h = 3, fill = 0.85, yaw = -18, pitch = -6, fov = 32, depth = 2.6,
})

-- six coloured pipe runs side by side, seen along their length
local pipeNames = {}
for i, c in ipairs(COLOURS6) do pipeNames[i] = 'FeelWireRelay_pipeSmall1x3' .. (c == 'Black' and '' or c) end
local pipes, pipesMid = row(pipeNames, 1, 3, 0, 0)
variant('feel-wirerelays-pipes', WIRE, {
    shot = 'pipes', title = 'Coloured pipe relays',
    caption = 'Small pipes in black, red, yellow, green, blue and grey: straight, corner, joint, cap, valve and wall pieces.',
    blocks = pipes,
    at = { pipesMid, 0.5, 2.5 }, dist = 5.5, depth = 3.5, yaw = -15, pitch = -16, fov = 40,
})

local valveNames = {
    'FeelWireRelay_pipeSmallValveRed', 'FeelWireRelay_pipeSmallValveYellow', 'FeelWireRelay_pipeSmallValve02Green',
    'FeelWireRelay_pipeSmallValveBlue', 'FeelWireRelay_pipeSmallValve02Grey', 'FeelWireRelay_pipeSmallValve',
}
local valves, valvesMid = row(valveNames, 1, 3, 1, 1)
variant('feel-wirerelays-valves', WIRE, {
    shot = 'valves', title = 'Pipe valves',
    caption = 'One pipe line, six valves: every small pipe piece comes in six colours.',
    blocks = valves,
    at = { valvesMid, 1.5, 3 }, w = across(6, 1, 25), h = 1, fill = 0.9, depth = 3.5, yaw = -25, pitch = -12,
})

-- =====================================================================================================================
-- feel-vendingmachines
-- =====================================================================================================================
local VEND = 'feel-vendingmachines'
local VEND_COLOURS = { 'Gray', 'Beige', 'Purple', 'Blue', 'Cyan', 'Green', 'Yellow', 'Orange', 'Coral', 'Pink' }
local vendNames = {}
for i, c in ipairs(VEND_COLOURS) do vendNames[i] = 'VendingMachine_' .. c end

-- all ten in a row, seen along it from the warm end: Pink in front, the row fades into the blur
local vendRow = row(vendNames, 1, 3)      -- x -4 .. 5, Coral at 4, Pink at 5
main('feel-vendingmachines', VEND, {
    shot = 'row', title = 'Vending machines',
    caption = 'Hi-tech vending machines in ten colours, and player versions of the town machines to run your own shop.',
    time = { 17, 15 },
    blocks = vendRow,
    at = { 4, 1.0, 3 }, dist = 5.6, depth = 1.6, yaw = 45, pitch = -8, fov = 45,
})

-- the colour chart: two rows of five, one above the other
local palette = join(
    row({ 'VendingMachine_Pink', 'VendingMachine_Coral', 'VendingMachine_Orange', 'VendingMachine_Yellow', 'VendingMachine_Green' }, 1, 3, 0),
    row({ 'VendingMachine_Cyan', 'VendingMachine_Blue', 'VendingMachine_Purple', 'VendingMachine_Beige', 'VendingMachine_Gray' }, 1, 3, 2))
variant('feel-vendingmachines-palette', VEND, {
    shot = 'palette', title = 'Ten colours',
    caption = 'Beige, blue, coral, cyan, gray, green, orange, pink, purple and yellow: one variant block places them all.',
    blocks = palette,
    at = { 0, 2.0, 3 }, w = across(5, 1, 12), h = 4.1, fill = 0.85, yaw = -12, pitch = -2, depth = 2,
})

for i, c in ipairs({ 'Beige', 'Blue', 'Coral', 'Cyan', 'Gray', 'Green', 'Orange', 'Pink', 'Purple', 'Yellow' }) do
    variant('feel-vendingmachines-' .. c:lower(), VEND, {
        shot = c:lower(), title = 'Vending machine, ' .. c:lower(),
        caption = 'The ' .. c:lower() .. ' hi-tech vending machine: place it, stock it and sell to other players.',
        blocks = { B('VendingMachine_' .. c, 0, 0, 3) },
        at = { 0, 1.0, 3 }, w = 1.4, h = 2.05, fov = 28, fill = 0.78, yaw = (i % 2 == 1) and -28 or 28, pitch = -5,
    })
end

detail('feel-vendingmachines-detail', VEND, {
    shot = 'detail', title = 'Vending machine up close',
    caption = 'Up close: the front of the cyan vending machine.',
    blocks = { B('VendingMachine_Cyan', 0, 0, 3) },
    at = { 0, 1.35, 2.55 }, dist = 1.5, yaw = -18, pitch = -4,
})

local players, playersMid = row({ 'cntVendingMachine2_player', 'cntVendingMachineEnergy_player', 'cntVendingMachineWater_player', 'cntVendingMachineSnacksFull_player' }, 1, 3)
variant('feel-vendingmachines-player', VEND, {
    shot = 'player', title = 'Player vending machines',
    caption = 'Player versions of the town machines: drinks, energy drinks, water and snacks, for your own shop.',
    blocks = players,
    at = { playersMid, 1.0, 3 }, w = across(4, 1, 22), h = 2.1, fill = 0.82, yaw = -22, pitch = -5, fov = 32, depth = 2.5,
})

-- =====================================================================================================================
-- feel-themed_vending
-- =====================================================================================================================
local THEME = 'feel-themed_vending'

main('feel-themed_vending', THEME, {
    shot = 'machines', title = 'Themed vending',
    caption = 'Town vending machines with their own stock: juice and tea, energy drinks and coffee, water.',
    time = { 17, 0 },
    blocks = (row({ 'cntVendingMachine2', 'cntVendingMachineEnergy', 'cntVendingMachineWater' }, 1, 3)),
    at = { 0, 1.0, 3 }, w = across(3, 1, 30), h = 2.1, fill = 0.8, yaw = -30, pitch = -6, fov = 32, depth = 2.5,
    lens = 85,
})

for i, v in ipairs({
    { 'drinks', 'cntVendingMachine2', 'Drinks machine', 'yucca juice, smoothies, goldenrod, red and honey tea and coffee' },
    { 'energy', 'cntVendingMachineEnergy', 'Energy drink machine', 'Megacrush, coffee and black strap coffee' },
    { 'water', 'cntVendingMachineWater', 'Water machine', 'boiled water and pure mineral water' },
}) do
    variant('feel-themed_vending-' .. v[1], THEME, {
        shot = v[1], title = v[3],
        caption = 'The ' .. v[3]:lower() .. ' sells ' .. v[4] .. ', restocked every day.',
        blocks = { B(v[2], 0, 0, 3) },
        at = { 0, 1.0, 3 }, w = 1.4, h = 2.05, fov = 28, fill = 0.78, yaw = (i % 2 == 1) and -28 or 28, pitch = -5,
    })
end

variant('feel-themed_vending-broken', THEME, {
    shot = 'broken', title = 'Broken machines',
    caption = 'The broken energy and water machines in town sell their themed stock too.',
    blocks = (row({ 'cntVendingMachineEnergyBroken', 'cntVendingMachineWaterBroken' }, 2, 3)),
    at = { 0, 1.0, 3 }, w = across(3, 1, 25), h = 2.1, fill = 0.8, yaw = 25, pitch = -5,
})

-- =====================================================================================================================
-- feel-vehicles (wrecks are blocks: 79 models, each also in a snow, dust and burnt version)
-- =====================================================================================================================
local VEH = 'feel-vehicles'

main('feel-vehicles', VEH, {
    shot = 'wrecks', title = 'Vehicle wrecks',
    caption = 'Lootable wrecks: classic cars, pickups, box vans and semi trucks, in snow, dust and burnt versions too.',
    time = { 17, 30 },
    -- a classic car front left, a pickup in the middle, a box van right, a semi truck behind them
    blocks = {
        B('CarWreck1Prefab', -6, 0, 0),
        B('feelVehicle_pickup_a', -1, 0, 1),
        B('feelVehicle_van_a', 6, 0, 2),
        B('RoadWreckTruck_1', 3, 0, 7),
    },
    at = { 0.5, 1.2, 3 }, w = across(14.5, 10, 25), h = 4, fill = 0.88, depth = 12, yaw = -25, pitch = -11, fov = 42,
})

-- Wreck lineups: up to PER_SCENE models of one kind side by side (set PER_SCENE = 1 for one hero per model).
local PER_SCENE = 3
local CAR = { gap = 4, width = 2.4, length = 5.5, height = 1.7, y = 0.8, xoff = 0.25, fov = 34 }
local BIG = { gap = 6, width = 3, length = 9, height = 3.9, y = 1.7, xoff = 0, fov = 38 }

local function wrecks(id, shotName, title, caption, names, class, yaw)
    local blocks, mid = row(names, class.gap, 3)
    local span = (#names - 1) * class.gap + class.width
    variant(id, VEH, {
        shot = shotName, title = title, caption = caption,
        blocks = blocks,
        at = { mid + class.xoff, class.y, 3 }, w = across(span, class.length, yaw), h = class.height + 1, fill = 0.86,
        yaw = yaw, pitch = -10, fov = class.fov, depth = across(span, class.length, 90 - math.abs(yaw)), lens = 70,
    })
end

local WRECK_TYPES = {
    { 'classic', 'classic cars', CAR, 'Abandoned classic cars: search them for loot, then take them apart for parts.',
        { 'CarWreck1Prefab', 'CarWreck2Prefab' } },
    { 'derby', 'demolition derby cars', CAR, 'Demolition derby cars, beaten up and full of scrap.',
        { 'CarDerby1Prefab', 'CarDerby2Prefab', 'CarDerby3Prefab', 'CarDerby4Prefab' } },
    { 'muscle', 'muscle cars', CAR, 'Dirty, rusty and crashed muscle cars.',
        { 'CarDirty1Prefab', 'CarDirtyPrefab', 'CarRusty1Prefab', 'CarRusty2Prefab', 'CarWreck7Prefab' } },
    { 'sedan', 'sedans', CAR, 'Abandoned, damaged and stripped sedans along the roads.',
        { 'CarWreck4Prefab', 'RoadWreckSedan_1', 'RoadWreckSedan_2', 'RoadWreckSedan_3', 'CarWreck3Prefab',
          'CarWreck5Prefab', 'CarWreck6Prefab', 'RoadWreckSedan_a', 'RoadWreckSedan_b' } },
    { 'suv', 'SUVs', CAR, 'Abandoned, damaged and stripped SUVs.',
        { 'RoadWreckRanger_1_1', 'RoadWreckRanger_1_2', 'RoadWreckRanger_1_3', 'RoadWreckRanger_1_a', 'RoadWreckRanger_1_b' } },
    { 'pickup', 'pickup trucks', CAR, 'Pickup trucks: take them apart for an engine, a battery and gas if you are lucky.',
        { 'RoadWreckRanger_2_2', 'RoadWreckRanger_2_3', 'RoadWreckRanger_2_a' } },
    { 'van', 'box vans', BIG, 'Box vans with a cargo hold of their own to search.',
        { 'RoadWreckVan_1', 'RoadWreckVan_2', 'RoadWreckVan_3', 'RoadWreckVan_a', 'RoadWreckVan_b' } },
    { 'semi', 'semi trucks', BIG, 'Semi truck cabs, abandoned, damaged and stripped, with their own loot.',
        { 'RoadWreckTruck_1', 'RoadWreckTruck_2', 'RoadWreckTruck_3', 'RoadWreckTruck_1_a', 'RoadWreckTruck_2_a',
          'RoadWreckTruck_3_a', 'RoadWreckTruck_1_b', 'RoadWreckTruck_2_b', 'RoadWreckTruck_3_b' } },
    { 'logging', 'logging trucks', BIG, 'Logging trucks, loaded and empty.',
        { 'RoadWreck_1_a', 'RoadWreck_2_a', 'RoadWreck_3_a', 'RoadWreck_1_b', 'RoadWreck_2_b', 'RoadWreck_3_b' } },
    { 'flatbed', 'flatbed truck', BIG, 'An abandoned flatbed truck.', { 'RoadWreck_4' } },
    { 'trailers', 'trailers', BIG, 'Cargo, parcel and refrigerated trailers, each with its own loot, and a bare chassis.',
        { 'RoadWreckTrailer_1', 'RoadWreckTrailer_3', 'RoadWreckTrailer_2', 'RoadWreckTrailer_4', 'RoadWreckTrailer_a' } },
    { 'overturned', 'overturned cars', CAR, 'Overturned cars for the wasteland and the roadside.',
        { 'InlandCarWreck2', 'InlandCarWreck4', 'InlandCarWreck15', 'InlandCarWreck16', 'InlandCarWreck19',
          'InlandCarWreck21', 'InlandCarWreck23', 'InlandCarWreck24' } },
    { 'crushed', 'crushed cars', CAR, 'Crushed cars: scrap iron, polymers and the odd part.',
        { 'InlandCarWreck1', 'InlandCarWreck3', 'InlandCarWreck17', 'InlandCarWreck18', 'InlandCarWreck20', 'InlandCarWreck22' } },
    { 'junk-vans', 'crushed and overturned vans', BIG, 'Crushed and overturned vans.',
        { 'InlandCarWreck5', 'InlandCarWreck12', 'InlandCarWreck14', 'InlandCarWreck9', 'InlandCarWreck10',
          'InlandCarWreck11', 'InlandCarWreck13' } },
    { 'chassis', 'truck chassis', BIG, 'Overturned truck chassis.', { 'InlandCarWreck6', 'InlandCarWreck7', 'InlandCarWreck8' } },
}

for k, t in ipairs(WRECK_TYPES) do
    local key, label, class, caption, models = t[1], t[2], t[3], t[4], t[5]
    -- split evenly: 5 -> 3 + 2, 4 -> 2 + 2, 7 -> 3 + 2 + 2
    local parts = math.ceil(#models / PER_SCENE)
    local size, extra = math.floor(#models / parts), #models % parts
    local i = 1
    for p = 1, parts do
        local group = {}
        for _ = 1, size + ((p <= extra) and 1 or 0) do group[#group + 1] = models[i]; i = i + 1 end
        local suffix = key .. (parts > 1 and ('-' .. p) or '')
        local title = 'Vehicle wrecks: ' .. label .. (parts > 1 and (' (' .. p .. '/' .. parts .. ')') or '')
        wrecks('feel-vehicles-' .. suffix, suffix, title, caption, group, class, (k % 2 == 1) and -28 or 28)
    end
end

-- the same wreck in its four looks: as found, in snow, in desert dust and burnt
local function weathered(base) return { base, base .. '_snow', base .. '_dust', base .. '_burnt' } end
wrecks('feel-vehicles-weathered-classic', 'weathered-classic', 'Classic car in four looks',
    'Every wreck comes as found, under snow, covered in desert dust and burnt out, to fit the biome.',
    weathered('CarWreck1Prefab'), CAR, -18)
wrecks('feel-vehicles-weathered-pickup', 'weathered-pickup', 'Pickup in four looks',
    'The same pickup as found, in the snow, in the desert and burnt out.',
    weathered('RoadWreckRanger_2_2'), CAR, 18)
wrecks('feel-vehicles-weathered-semi-1', 'weathered-semi-1', 'Semi truck: clean and snow',
    'A semi truck cab as found and under snow.', { 'RoadWreckTruck_1', 'RoadWreckTruck_1_snow' }, BIG, -25)
wrecks('feel-vehicles-weathered-semi-2', 'weathered-semi-2', 'Semi truck: dust and burnt',
    'A semi truck cab in desert dust and burnt out.', { 'RoadWreckTruck_1_dust', 'RoadWreckTruck_1_burnt' }, BIG, 25)

detail('feel-vehicles-detail', VEH, {
    shot = 'detail', title = 'Classic car up close',
    caption = 'Up close: rust, dents and a headlight on the abandoned classic car, salvage for mechanical parts.',
    blocks = { B('CarWreck1Prefab', 0, 0, 3) },
    -- its front left corner (the car reaches from about z = 0.8 to 6)
    at = { 0.1, 0.75, 1.2 }, dist = 2.4, yaw = -32, pitch = -6,
})

-- =====================================================================================================================
-- feel-beds
-- =====================================================================================================================
local BED = 'feel-beds'

main('feel-beds', BED, {
    shot = 'beds', title = 'Beds',
    caption = 'Beds that rest and heal you: a large bed, a hospital bed, bunk beds and mattresses.',
    time = { 17, 0 },
    blocks = {
        B('bunkBedMade', -4, 0, 3),
        B('FeelLargeBed01', -1, 0, 3),
        B('FeelHospitalBed01', 3, 0, 3),
    },
    at = { -0.5, 0.5, 3.5 }, w = across(8.5, 2, 18), h = 2.5, fill = 0.82, depth = 4, yaw = -18, pitch = -26, fov = 40,
})

variant('feel-beds-large', BED, {
    shot = 'large', title = 'Large bed',
    caption = 'The large bed: stand or crouch on it to rest and recover.',
    blocks = { B('FeelLargeBed01', 0, 0, 3) },
    at = { 0.5, 0.4, 3.5 }, w = across(2, 2, 35), h = 1.3, depth = 2.5, yaw = -35, pitch = -24, fov = 32,
})

detail('feel-beds-large-detail', BED, {
    shot = 'large-detail', title = 'Large bed up close',
    caption = 'Up close: pillows and covers of the large bed.',
    blocks = { B('FeelLargeBed01', 0, 0, 3) },
    -- the head end, away from the camera
    at = { 0.5, 0.6, 4.2 }, dist = 1.8, yaw = -25, pitch = -24,
})

variant('feel-beds-hospital', BED, {
    shot = 'hospital', title = 'Hospital bed',
    caption = 'The hospital bed: rest on it to heal.',
    blocks = { B('FeelHospitalBed01', 0, 0, 3) },
    at = { 0, 0.5, 3 }, w = across(2, 1, 30), h = 1.2, fill = 0.65, depth = 2, yaw = 30, pitch = -18,
})

local bunks, bunksMid = row({ 'bunkBedMade', 'bunkBedMessy', 'bunkBedMattress', 'bunkBedFrame' }, 2, 3)
variant('feel-beds-bunks', BED, {
    shot = 'bunks', title = 'Bunk beds',
    caption = 'Made, messy, mattress and bare frame: one variant block places every bunk bed look.',
    blocks = bunks,
    at = { bunksMid, 0.7, 3.5 }, w = across(7, 2, 22), h = 2.2, fill = 0.85, yaw = -22, pitch = -14, fov = 34,
    depth = 4.6,
})

variant('feel-beds-mattresses', BED, {
    shot = 'mattresses', title = 'Mattresses, bedroll and gurney',
    caption = 'The bedroll, the flat mattress and the gurney give a rest buff; the mattress variant block also places a curled one.',
    blocks = {
        B('mattressFlatThin', -3, 0, 3), B('mattressCurled', -1, 0, 3), B('bedroll', 1, 0, 3), B('gurneyBed', 4, 0, 3),
    },
    at = { 0.5, 0.4, 3.3 }, w = across(8, 2, 20), h = 1.5, fill = 0.85, yaw = -20, pitch = -22, fov = 34, depth = 4.7,
})

-- =====================================================================================================================
-- feel-loot_pallets (vanilla models that become containers: rotation 0 as before, firewood stacks guessed)
-- =====================================================================================================================
local LOOT = 'feel-loot_pallets'

main('feel-loot_pallets', LOOT, {
    shot = 'pallets', title = 'Lootable pallets',
    caption = 'Pallets, bags, bricks, lumber, tyres and boxes in towns can be searched: open one and get what it shows.',
    time = { 17, 0 },
    -- a building-site yard: stacked pallets behind, lumber, tyres, cans and firewood in front
    blocks = {
        P('palletBricksBaseRed', -4, 0, 4), P('palletBricksTopRed', -4, 1, 4),
        P('palletBagConcreteBaseFull', -2, 0, 4), P('palletBagConcreteTile', -2, 1, 4),
        P('palletTarpTileBlue', 0, 0, 4),
        P('palletCartonMilitaryBase', 2, 0, 4), P('palletCartonMilitaryCap', 2, 1, 4),
        P('palletBrownBoxesBase', 4, 0, 4), P('palletBrownBoxesTop', 4, 1, 4),
        P('woodPlanksStack', -3, 0, 1),
        P('decoCarTireStack', 0, 0, 1),
        P('palletCansBase', 2, 0, 1),
        B('modularFireWoodStackA', 4, 0, 1),
    },
    at = { 0, 0.8, 2.6 }, w = across(9, 4.5, 20), h = 3, depth = 6, yaw = -20, pitch = -22, fov = 40,
})

local bagBlocks = {}
for i, kind in ipairs({ 'Concrete', 'Sand', 'Fertilizer', 'Flour', 'CowFeed' }) do
    local x = -6 + i * 2
    bagBlocks[#bagBlocks + 1] = P('palletBag' .. kind .. 'BaseFull', x, 0, 3)
    bagBlocks[#bagBlocks + 1] = P('palletBag' .. kind .. 'Tile', x, 1, 3)
end
variant('feel-loot_pallets-bags', LOOT, {
    shot = 'bags', title = 'Bags on pallets', time = { 16, 0 },
    caption = 'Cement, sand, fertilizer, flour and cow feed: each pallet gives what is on it, 20 to 30 of it when full.',
    blocks = bagBlocks,
    at = { 0, 1.0, 3 }, w = across(9, 1, 15), h = 2.2, fill = 0.85, yaw = -15, pitch = -12, fov = 34, depth = 3.3,
})

local colourBlocks = {}
local LOW = { 'Red', 'Orange', 'Yellow', 'Green', 'Blue', 'Purple' }
local HIGH = { 'Pink', 'White', 'Brown', 'ArmyGreen', 'Grey', 'Black' }
for i = 1, 6 do
    colourBlocks[#colourBlocks + 1] = P('palletBagBlankBaseFull' .. LOW[i], i - 3, 0, 3)
    colourBlocks[#colourBlocks + 1] = P('palletBagBlankTile' .. HIGH[i], i - 3, 1, 3)
end
variant('feel-loot_pallets-colours', LOOT, {
    shot = 'colours', title = 'Plain bags in twelve colours', time = { 16, 0 },
    caption = 'Plain bags in twelve colours hold sand, cement or potassium nitrate.',
    blocks = colourBlocks,
    at = { 0.5, 1.0, 3 }, w = across(6, 1, 15), h = 2.1, fill = 0.85, yaw = -15, pitch = -8, depth = 2.6,
})

local tarpBlocks = {}
for i = 1, 6 do
    tarpBlocks[#tarpBlocks + 1] = P('palletTarpBase' .. LOW[i], i - 3, 0, 2)
    tarpBlocks[#tarpBlocks + 1] = P('palletTarpTile' .. HIGH[i], i - 3, 0, 4)
end
variant('feel-loot_pallets-tarps', LOOT, {
    shot = 'tarps', title = 'Tarp-covered pallets', time = { 16, 0 },
    caption = 'Tarp-covered pallets in twelve colours: stones, sand, clay or cobblestones under the cover.',
    blocks = tarpBlocks,
    at = { 0.5, 0.7, 3 }, w = across(6, 3, 15), h = 2.4, fill = 0.85, yaw = -15, pitch = -18, fov = 32, depth = 4.6,
})

variant('feel-loot_pallets-bricks', LOOT, {
    shot = 'bricks', title = 'Bricks and cinder blocks', time = { 16, 0 },
    caption = 'Grey bricks give stones, red, brown and orange ones clay; cinder blocks give stones and sometimes cement.',
    blocks = {
        P('palletBricksBase', -3, 0, 4), P('palletBricksTop', -3, 1, 4),
        P('palletBricksBaseBrown', -1, 0, 4), P('palletBricksTopBrown', -1, 1, 4),
        P('palletBricksBaseRed', 1, 0, 4), P('palletBricksTopRed', 1, 1, 4),
        P('palletBricksBaseOrange', 3, 0, 4), P('palletBricksTopOrange', 3, 1, 4),
        P('cinderBlocks01', -2, 0, 2), P('cinderBlocks02', 0, 0, 2), P('cinderBlocks03', 2, 0, 2),
    },
    at = { 0, 0.7, 3.2 }, w = across(7, 3, 18), h = 2.3, fill = 0.85, yaw = -18, pitch = -18, fov = 34, depth = 5.2,
})

variant('feel-loot_pallets-lumber', LOOT, {
    shot = 'lumber', title = 'Lumber and pipes', time = { 16, 0 },
    caption = 'OSB, plywood, planks and drywall stacks give wood, sand and paper; a pipe stack gives metal pipes.',
    blocks = {
        P('OSBWoodStack', -4, 0, 3), P('plywoodStack', -1, 0, 3), P('dryWallStack', 2, 0, 3),
        P('woodPlanksStack', 4, 0, 3), P('metalPipeStack', 6, 0, 3),
    },
    at = { 0.5, 0.5, 3 }, w = across(12, 4, 30), h = 2.5, fill = 0.88, yaw = -30, pitch = -28, fov = 36, depth = 9.5,
})

variant('feel-loot_pallets-goods', LOOT, {
    shot = 'goods', title = 'Boxes, cans and cartons', time = { 16, 0 },
    caption = 'Brown boxes, cardboard bales, recycled cans, military cartons and boxed TVs, each with fitting loot.',
    blocks = {
        P('palletBrownBoxesBase', -4, 0, 3), P('palletBrownBoxesTop', -4, 1, 3),
        P('palletCompressedCardboard', -2, 0, 3),
        P('palletCansBase', 0, 0, 3),
        P('palletCartonMilitaryBase', 2, 0, 3), P('palletCartonMilitaryCap', 2, 1, 3),
        P('cntStoreElectronicsPalletTvStanding', 4, 0, 3),
    },
    at = { 0, 0.9, 3 }, w = across(9, 1, 18), h = 2.2, fill = 0.85, yaw = -18, pitch = -14, fov = 34, depth = 3.8,
})

variant('feel-loot_pallets-tyres', LOOT, {
    shot = 'tyres', title = 'Tyres and firewood', time = { 16, 0 },
    caption = 'Tyre piles give polymer scrap, firewood stacks give wood.',
    blocks = {
        P('decoCarTirePile', -4, 0, 3), P('decoCarTireStack', -1, 0, 3), P('decoCarTirePile02', 2, 0, 3),
        P('decoCarTireStack02', 5, 0, 3),
        B('modularFireWoodStackA', -2, 0, 1), B('modularFireWoodStackB', 1, 0, 1), B('modularFireWoodStackC', 4, 0, 1),
    },
    at = { 0.5, 0.6, 2.2 }, w = across(11, 3, 18), h = 2, fill = 0.88, yaw = -18, pitch = -20, fov = 36, depth = 6.4,
})

detail('feel-loot_pallets-detail', LOOT, {
    shot = 'detail', title = 'Cement bags up close',
    caption = 'Up close: a pallet of cement bags; open it for 20 to 30 cement.',
    blocks = { P('palletBagConcreteBaseFull', 0, 0, 3), P('palletBagConcreteTile', 0, 1, 3) },
    at = { 0, 1.0, 2.55 }, dist = 1.9, yaw = -25, pitch = -8,
})

-- =====================================================================================================================
-- feel-chimneys (caps on brick stacks on a small roof)
-- =====================================================================================================================
local CHIM = 'feel-chimneys'
local BRICK = 'brickShapes:cube'

local function stack(x, z, height)
    local t = {}
    for y = 0, height - 1 do t[#t + 1] = S(BRICK, x, y, z) end
    return t
end

main('feel-chimneys', CHIM, {
    shot = 'caps', title = 'Chimneys',
    caption = 'Craftable chimney caps for your roofs, including a large one that smokes.',
    time = { 17, 15 },
    blocks = withPad(join(
        stack(-2, 3, 2), { B('capChimney', -2, 2, 3) },
        stack(0, 3, 3), { B('capChimneyLargeSmoke', 0, 3, 3) },
        stack(2, 3, 2), { B('capChimneyLarge', 2, 2, 3) }
    ), -3, 3, 1, 5),
    at = { 0, 2.4, 3 }, w = across(5, 1, 22), h = 4.8, depth = 3, yaw = -22, pitch = -6, fov = 36,
})

variant('feel-chimneys-smoke', CHIM, {
    title = 'Smoking chimney',
    caption = 'The large chimney cap that smokes: a lived-in look for your base from far away.',
    blocks = withPad(join(stack(0, 3, 2), { B('capChimneyLargeSmoke', 0, 2, 3) }), -1, 1, 2, 4),
    at = { 0, 2.8, 3 }, w = 1.6, h = 2.6, fill = 0.75, yaw = -25, pitch = -3,
    -- two moments of the smoke: keep the nicer plume
    shots = { { name = 'smoke', mode = 'clean' }, { name = 'smoke-2', mode = 'clean', before = { { wait = 1.5 } } } },
})

variant('feel-chimneys-small', CHIM, {
    shot = 'small', title = 'Chimney cap',
    caption = 'The small chimney cap, craftable at the workbench.',
    blocks = withPad(join(stack(0, 3, 1), { B('capChimney', 0, 1, 3) }), -1, 1, 2, 4),
    at = { 0, 1.3, 3 }, w = 1.4, h = 1.6, fill = 0.7, yaw = -30, pitch = -8,
})

variant('feel-chimneys-large', CHIM, {
    shot = 'large', title = 'Large chimney cap',
    caption = 'The large chimney cap, craftable at the workbench.',
    blocks = withPad(join(stack(0, 3, 1), { B('capChimneyLarge', 0, 1, 3) }), -1, 1, 2, 4),
    at = { 0, 1.4, 3 }, w = 1.6, h = 1.8, fill = 0.7, yaw = 30, pitch = -8,
})

-- =====================================================================================================================
-- feel-satellites (on a small roof; the wall dish on a wall)
-- =====================================================================================================================
local SAT = 'feel-satellites'
local CONCRETE = 'concreteShapes:cube'

local roofEdge = {}
for x = -2, 3 do roofEdge[#roofEdge + 1] = S(CONCRETE, x, 0, 5) end                 -- a low parapet at the back
for y = 0, 2 do roofEdge[#roofEdge + 1] = S(CONCRETE, -3, y, 5) end                  -- a taller wall at the corner
main('feel-satellites', SAT, {
    shot = 'dishes', title = 'Satellite dishes',
    caption = 'Craftable satellite dishes for roofs and walls: a large dish and two small ones.',
    time = { 17, 15 },
    blocks = withPad(join(roofEdge, {
        B('satelliteUnitSmallWall', -3, 1, 4),
        B('satelliteUnitLarge', 0, 0, 3),
        B('satelliteUnitSmallFloor', 2, 0, 2),
    }), -3, 3, 1, 5),
    at = { -0.3, 1.2, 3.3 }, w = across(7, 4, 20), h = 3.2, depth = 5, yaw = -20, pitch = -10, fov = 38,
})

variant('feel-satellites-large', SAT, {
    shot = 'large', title = 'Large satellite dish',
    caption = 'The large satellite dish, craftable for your roof.',
    blocks = withPad({ B('satelliteUnitLarge', 0, 0, 3) }, -2, 2, 1, 5),
    at = { 0, 1.2, 3 }, w = 2.4, h = 2.6, fill = 0.75, depth = 1.5, yaw = -30, pitch = -8,
})

variant('feel-satellites-floor', SAT, {
    shot = 'floor', title = 'Small satellite dish',
    caption = 'The small satellite dish on its own foot, for flat roofs.',
    blocks = withPad({ B('satelliteUnitSmallFloor', 0, 0, 3) }, -1, 1, 2, 4),
    at = { 0, 0.9, 3 }, w = 1.4, h = 1.8, fill = 0.7, yaw = 30, pitch = -8,
})

local wall = {}
for x = -1, 1 do for y = 0, 3 do wall[#wall + 1] = S(BRICK, x, y, 4) end end
variant('feel-satellites-wall', SAT, {
    shot = 'wall', title = 'Wall satellite dish',
    caption = 'The small satellite dish for walls.',
    blocks = join(wall, { B('satelliteUnitSmallWall', 0, 1, 3) }),
    at = { 0, 1.8, 3.2 }, w = 1.6, h = 1.9, fill = 0.7, yaw = -30, pitch = -4,
})

-- =====================================================================================================================
-- feel-sounds (every speaker has the same model: the sounds differ)
-- =====================================================================================================================
local SND = 'feel-sounds'

-- a siren mast: a concrete column with a speaker on each side near the top
local mast = {}
for y = -2, 3 do mast[#mast + 1] = S(CONCRETE, 0, y, 4) end
add('feel-sounds', SND, {
    title = 'Alarm speakers',
    caption = 'Speakers with sirens, alarms, bells, beeps and horde warnings: wire one up and your base sounds the alarm.',
    time = { 17, 30 },
    blocks = join(mast, {
        B('FeelSpeaker_siren_1', 0, 2, 3),                -- south face (measured)
        B('FeelSpeaker_HordeWarning', -1, 2, 4, 3),       -- west face (3 = facing west, see Notes)
        B('FeelSpeaker_fire_1', 1, 2, 4, 1),              -- east face
        B('FeelSpeaker_bell_1', 0, 2, 5, 0),              -- north face
    }),
    camera = shot({ 0, 2.5, 3.6 }, fit(2.8, 2.6, 34, 0.8), -38, 3, 34,
        { depth = 2, lens = 85, budget = 0.005, duration = 4, pull = 1.35, swing = 10 }),
    shots = { { name = 'speaker', mode = 'clean', main = true } },
})

detail('feel-sounds-close', SND, {
    shot = 'close', title = 'Speaker up close',
    caption = 'One speaker block per sound: 27 sounds that loop while powered or play once per signal.',
    blocks = { S(CONCRETE, 0, 0, 4), S(CONCRETE, 0, 1, 4), S(CONCRETE, 0, 2, 4), B('FeelSpeaker_siren_1', 0, 1, 3) },
    at = { 0.2, 1.5, 3.35 }, dist = 1.7, yaw = -28, pitch = -4, fov = 32,
})

-- =====================================================================================================================
-- Notes
-- =====================================================================================================================
local shots = 0
for _, id in ipairs(Order) do shots = shots + #Scenes[id].shots end

local Notes = {
    ('%d scenes, %d shots, all in the sky studio, one after another; each mod starts with its main scene (old id and shot name).')
        :format(#Order, shots),
    'Variant scenes use wait = 2 (the studio is loaded by then); main scenes keep ChunkWait.',
    'requires stays { "feel-<mod>" } as before.',
    'Cameras assume the afternoon sun in the west (negative yaw = sunny side). If the light falls on the wrong side, flip the sign of yaw in shot().',
    'Framing uses MultiBlockDim and guessed model sizes; check the detail close-ups once (massive generator, solar cells, bank, electrical box, switch board, vending front, bed head, cement bags, car headlight, speaker): their targets are guessed points on the model.',
    'feel-sounds: the mast speakers east and west assume rotation 1 = facing east and 3 = facing west; if they face into the mast, swap 1 and 3.',
    'feel-wirerelays: the small 1x3 pipes lie along z at rotation 0 (seen along their length) and along x at 1 (the conduits on the main shot and the valve line).',
    'feel-chimneys, feel-satellites: brick stacks and walls use brickShapes:cube, roofs and the mast concreteShapes:cube (withPad). If brickShapes does not place, use concreteShapes:cube.',
    'feel-vehicles: 78 base models (RoadWreckRanger_2_1 shares a model) in 2-3 per lineup; set PER_SCENE = 1 for one hero scene per model. Trailers and chassis have odd MultiBlockDim (x,4,1): if two overlap, raise BIG.gap.',
    'Skipped (gameplay only, nothing to place): feel-better_stacks, feel-more_loot_bags, feel-more_skill_points, feel-pokemon (cards are items; an inventory shot would need an action that opens the bag), feel-starterkit (class choice when joining), feel-remove_all and feel-remove_bears/boars/dogs/snakes/swarms/vultures/wolves.',
}
for _, mod in ipairs(guessedMods) do
    local g = guessed[mod]
    -- the fewest scenes whose blocks cover every guessed one
    local covered, check = {}, {}
    for _, id in ipairs(g.scenes) do
        local adds = false
        for _, b in ipairs(Scenes[id].blocks or {}) do
            if g.seen[b.name] and not covered[b.name] then covered[b.name] = true; adds = true end
        end
        if adds then check[#check + 1] = id end
    end
    local what = (#g.names > 14) and (#g.names .. ' models') or table.concat(g.names, ', ')
    local how = (#check > 4) and ('/showcase rotations feel (or per scene: ' .. table.concat(check, ', ') .. ')')
        or ('/showcase rotations ' .. table.concat(check, ', /showcase rotations '))
    Notes[#Notes + 1] = ('%s: rotation not measured yet for %s. Check: %s'):format(mod, what, how)
end

return { Scenes = Scenes, Order = Order, Notes = Notes }

end)()

Config = {
    -- Players with this ace may run the showcase (7DTD admins always may). The server console can start it too:
    --   showcase <player id or name> [scene id | all | stop]
    Ace = 'd8showcase.run',

    -- Key that stops a run at once (also: /showcase stop).
    StopKey = 'END',

    -- Every picture: 'auto' = 2x on a screen up to 1080 pixels high, else 1x. Cut to 16:9.
    SuperSize = 'auto',
    Aspect = '16:9',

    -- Timeouts (seconds): one server step, one screenshot, a whole scene.
    StepTimeout = 12,
    ShotTimeout = 15,
    SceneTimeout = 120,

    -- Seconds to wait after a teleport for the world around to load, and before every shot.
    ChunkWait = 6,
    ShotDelay = 0.8,

    -- Seconds the run waits for you to press Escape on a screen another resource can only close itself
    -- (casino, admin menu). After that the run releases the cursor and goes on.
    ManualCloseWait = 10,

    -- Weather presets for scenes (SetBiomeWeather on every biome; undone when the run ends).
    Biomes = { 'pine_forest', 'burnt_forest', 'desert', 'snow', 'wasteland' },
    Weather = {
        -- spectrum 'biome': the sky's own colours, so a storm colour from a weather resource cannot darken the shot
        -- temp: a mild day, so a player in light clothes gets no frost on the screen (the game's cold effect)
        clear = { rain = 0, snow = 0, cloud = 5, fog = 0, wind = 6, temp = 74, spectrum = 'biome' },
        soft = { rain = 0, snow = 0, cloud = 35, fog = 0, wind = 10, temp = 72, spectrum = 'biome' },
    },

    -- Named places in Navezgane (all pine forest, flat).
    -- The studio for the product scenes (place = 'studio'), 70 blocks above the stage (above the treetops), taken down when the run ends.
    -- style 'sky' (default): no floor or walls, the products float high above the land with the view behind them;
    -- style 'box': a concrete floor with three walls. Either way the studio is a zone without block gravity.
    Studio = { style = 'sky', place = 'stage', lift = 70, width = 31, depth = 21, height = 12, spot = { 0, 0, -18 },
        floor = 'concreteShapes:cube', wall = 'concreteShapes:cube' },

    -- Zombies, animals and loose items this close to a scene are removed before it starts.
    TidyRadius = 45,

    Places = {
        -- Diersville, the east-west main street between the old houses (road around z 692).
        diersville = { x = 1050, z = 692 },
        -- The same street further west: the background for screens shown with demo data.
        backdrop = { x = 990, z = 692 },
        -- Open ground south of Diersville by the water tower (player start): where props are placed.
        stage = { x = 1072, z = 336 },
    },

    -- The order of a full run. Scenes whose resource is not on the server are skipped.
    -- Scenes that keep the HUD come first: screens that only close themselves come later.
    -- The order of a full run: built below from the Day8 scenes, the Outpost Roleplay scenes and the Feel scenes.
    -- Scenes whose resource is not on the server are skipped.
    Order = {},

    Scenes = {
        -- Every scene is added below: DAY8_SCENES, EXTRA_SCENES (weather, rails, base screens), ORP_SCENES, FEEL_SCENES.
    },

    -- Demo data for the casino scene ({ casino = 'lobby' | 'blackjack' | 'slots' | ... } opens that tab).
    Casino = {
        casinoName = 'Outpost Grand Casino', currency = '$', chipRate = 1, cashoutFeePercent = 0,
        playerName = 'Mia Kowalski', balances = { chips = 12500, cash = 1240, bank = 48210 }, jackpot = 250000,
        recentWins = {
            { player = 'Daniel', game = 'slots', payout = 8000, bet = 100, label = 'Big Win', jackpot = false, time = '21:04' },
            { player = 'Mia', game = 'blackjack', payout = 500, bet = 250, label = 'Blackjack', jackpot = false, time = '20:58' },
        },
        limits = { minBet = 10, maxBet = 5000, maxBuyChips = 250000, maxCashoutChips = 250000 },
        games = {
            blackjack = { phase = 'player', minBet = 25, maxBet = 5000, message = 'Hit or stand?',
                hands = { { cards = { { r = '10', s = 'H' }, { r = '7', s = 'S' } }, bet = 250, total = 17 } },
                dealer = { { r = '9', s = 'D' }, { hidden = true } }, dealerTotal = 9 },
            roulette = { minBet = 10, maxBet = 2500, maxTotalBet = 10000, history = { { number = 17, color = 'black' }, { number = 32, color = 'red' }, { number = 0, color = 'green' } } },
            slots = { jackpot = 250000, minBet = 10, maxBet = 1000, jackpotFullMinBet = 50, freeSpins = 0, freeSpinBet = 0 },
            poker = {}, craps = {}, vault = {},
        },
    },
}

-- The scenes and the order of a full run: Day8 (addons, then weather, rails and base screens), Outpost Roleplay, Feel.
for _, set in ipairs({ DAY8_SCENES, EXTRA_SCENES, ORP_SCENES, FEEL_SCENES }) do
    for id, sc in pairs(set.Scenes) do Config.Scenes[id] = sc end
    for _, id in ipairs(set.Order) do Config.Order[#Config.Order + 1] = id end
end
-- scenes that stay out of a full run (start them by name): close-ups that added nothing in review
for _, id in ipairs({ 'feel-wirerelays-large-detail', 'feel-wirerelays-switchboard-detail' }) do
    if Config.Scenes[id] then Config.Scenes[id].manual = true end
    for i = #Config.Order, 1, -1 do if Config.Order[i] == id then table.remove(Config.Order, i) end end
end
-- weather presets the weather scenes need (storm, blizzard, fog, night), unless the server owner set their own
for name, preset in pairs(EXTRA_SCENES.WeatherPresets or {}) do
    if Config.Weather[name] == nil then Config.Weather[name] = preset end
end
