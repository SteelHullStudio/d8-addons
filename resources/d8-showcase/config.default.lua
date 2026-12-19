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
        clear = { rain = 0, snow = 0, cloud = 5, fog = 0, wind = 6 },
        soft = { rain = 0, snow = 0, cloud = 35, fog = 0, wind = 10 },
    },

    -- Named places in Navezgane (all pine forest, flat).
    -- The studio for the product scenes (place = 'studio'), 40 blocks above the stage, taken down when the run ends.
    -- style 'sky' (default): no floor or walls, the products float high above the land with the view behind them;
    -- style 'box': a concrete floor with three walls. Either way the studio is a zone without block gravity.
    Studio = { style = 'sky', place = 'stage', lift = 40, width = 31, depth = 21, height = 12, spot = { 0, 0, -18 },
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
    Order = {
        'd8-world-town', 'orp-hud', 'd8-weight', 'orp-weather', 'd8-minimap', 'orp-minimap', 'orp-map', 'd8-map', 'd8-radar',
        'd8-radio', 'd8-tv', 'd8-crops', 'd8-concrete', 'd8-doors', 'd8-autosort', 'd8-buildassist',
        'orp-inventory', 'orp-identity', 'orp-casino', 'orp-admin',
        'feel-generators', 'feel-solarpanels', 'feel-batterybanks', 'feel-wirerelays', 'feel-vendingmachines',
        'feel-themed_vending', 'feel-vehicles', 'feel-beds', 'feel-loot_pallets', 'feel-chimneys', 'feel-satellites',
        'feel-sounds',
    },

    Scenes = {
        -- =====================================================================================================
        -- Day8 / ORP
        -- =====================================================================================================
        ['d8-world-town'] = {
            family = 'd8', resource = 'world',
            title = 'Diersville at golden hour',
            caption = 'A Day8 server in Navezgane: the main street of Diersville as the sun goes down.',
            place = 'diersville', time = { 18, 40 }, weather = 'clear',
            player = { at = { 30, 0, -3 }, heading = 270 },
            vehicles = { { item = 'vehicleTruck4x4Placeable', at = { -6, 0.5, 4 }, heading = 80 } },
            camera = {
                from = { pos = { 40, 4.5, -4 }, lookAt = { -40, 2, 3 } },
                pos = { 24, 2.4, -3 }, lookAt = { -40, 1.6, 3 }, fov = 55, duration = 4,
            },
            shots = { { name = 'golden', mode = 'clean' }, { name = 'golden-hud', mode = 'full' } },
        },

        ['orp-hud'] = {
            family = 'orp', resource = 'orp-hud', requires = { 'orp-hud' },
            title = 'Outpost RP HUD',
            caption = 'Health, food, water, job and money at a glance: the Day8 HUD of Outpost RP.',
            place = 'diersville', time = { 16, 30 }, weather = 'clear',
            player = { at = { 10, 0, 0 }, heading = 275 },
            setup = {
                { event = 'orp-hud:update', args = { { job = 'Police', grade = 'Sergeant', duty = true, cash = 1240, bank = 48210, black = 0 } } },
                { event = 'playerStatsChanged', args = { { health = 84, maxHealth = 100, stamina = 61, maxStamina = 100, food = 72, maxFood = 100, water = 58, maxWater = 100, temperature = 71 } } },
            },
            -- 'hud' shows orp-hud alone (the minimap, weather line and chat are resources of their own); 'hud-full'
            -- is the screen as a player sees it with everything on
            shots = { { name = 'hud', mode = 'ui' }, { name = 'hud-full', mode = 'full' } },
        },

        ['d8-weight'] = {
            family = 'd8', resource = 'd8-weight', requires = { 'd8-weight' },
            title = 'Carry weight readout',
            caption = 'Your load in kilograms, turning amber when heavy and red when overloaded.',
            place = 'backdrop', time = { 16, 30 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = { { event = 'd8-weight:update', args = { { kg = 31.4, cap = 40, tier = 'heavy' } } } },
            shots = { { name = 'readout', mode = 'ui' }, { name = 'readout-hud', mode = 'full' } },
        },

        ['orp-weather'] = {
            family = 'orp', resource = 'orp-weather', requires = { 'orp-weather' },
            title = 'Weather line',
            caption = 'Temperature, precipitation and incoming weather fronts in one line on the HUD.',
            place = 'backdrop', time = { 15, 0 }, weather = 'soft',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                { event = 'd8-weather:syncState', args = { { biomes = { pine_forest = { precip = 'none', temp = 18, phenomena = {} } },
                    events = { { biome = 'pine_forest', kind = 'blizzard_front', remainingSec = 340 } }, ui = { showHudBadge = false } } } },
            },
            shots = { { name = 'line', mode = 'ui' }, { name = 'line-hud', mode = 'full' } },
        },

        ['d8-minimap'] = {
            family = 'd8', resource = 'd8-minimap', requires = { 'd8-minimap' },
            title = 'Minimap',
            caption = 'A live minimap drawn from the terrain around you, with teammates and waypoints.',
            place = 'diersville', time = { 16, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                { export = 'd8-minimap', fn = 'SetMinimapVisible', args = { true } },
                { export = 'd8-minimap', fn = 'AddWaypoint', args = { 940, 700, 'Hardware store' } },
            },
            shots = { { name = 'map', mode = 'ui' }, { name = 'map-hud', mode = 'full' } },
            cleanup = { { export = 'd8-minimap', fn = 'ClearWaypoints' } },
        },

        ['orp-minimap'] = {
            family = 'orp', resource = 'orp-minimap', requires = { 'orp-minimap' },
            title = 'Outpost RP minimap',
            caption = 'The Outpost RP minimap with a waypoint set from the map.',
            place = 'diersville', time = { 16, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                { export = 'orp-minimap', fn = 'SetMinimapVisible', args = { true } },
                { event = 'orp-map:waypoint', args = { { x = 940, z = 700 } } },
            },
            shots = { { name = 'map', mode = 'ui' }, { name = 'map-hud', mode = 'full' } },
        },

        ['orp-map'] = {
            family = 'orp', resource = 'orp-map', requires = { 'orp-map' },
            title = 'Outpost RP map',
            caption = 'The real world map with roads, water and relief, every POI by tier, blips and your waypoint.',
            place = 'diersville', time = { 16, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                { event = 'orp-map:waypoint', args = { { x = 940, z = 700, label = 'Waypoint' } } },
                { command = '+orp_map' },
                -- the image is made from the world's files the first time: give it time
                { wait = 6 },
            },
            shots = { { name = 'map', mode = 'ui' } },
            cleanup = { { command = '+orp_map' } },
        },

        ['d8-map'] = {
            family = 'd8', resource = 'd8-map', requires = { 'd8-map' },
            title = 'World map',
            caption = 'A full world map with roads, water and relief, every POI, blips and waypoints: built only on public natives.',
            place = 'diersville', time = { 16, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            setup = {
                { event = 'd8-map:open', args = { { zoom = 3 } } },
                { wait = 6 },
            },
            shots = { { name = 'map', mode = 'ui' } },
            cleanup = { { event = 'd8-map:close' } },
        },

        ['d8-radar'] = {
            family = 'd8', resource = 'd8-radar', requires = { 'd8-radar' },
            title = 'Lidar radar',
            caption = 'A holographic floorplan radar of the buildings around you, with live pings.',
            place = 'diersville', time = { 20, 30 }, weather = 'clear',
            player = { at = { -20, 0, 8 }, heading = 0 },
            setup = {
                { export = 'd8-radar', fn = 'SetRadarTheme', args = { 'ice' } },
                { export = 'd8-radar', fn = 'SetRadarVisible', args = { true } },
                { wait = 1.5 },
            },
            shots = { { name = 'radar', mode = 'ui' }, { name = 'radar-hud', mode = 'full' } },
            cleanup = { { export = 'd8-radar', fn = 'SetRadarVisible', args = { false } } },
        },

        ['d8-radio'] = {
            family = 'd8', resource = 'd8-radio', requires = { 'd8-radio' },
            title = 'Radio tuner',
            caption = 'Tune radios on blocks, in cars or on your walkman; everyone nearby hears the same song.',
            place = 'backdrop', time = { 17, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 1.7, 0 }, lookAt = { -30, 1.4, 3 }, fov = 60 },
            setup = {
                { event = 'd8-radio:openPanel', args = { { key = 'showcase', mode = 'walkman', title = 'Walkman',
                    state = { on = true, station = 'example-groove', volume = 0.6 },
                    stations = { { id = 'example-groove', name = 'Groove Salad' }, { id = 'example-drone', name = 'Drone Zone' } },
                    maxVolume = 1.0 } } },
            },
            shots = { { name = 'tuner', mode = 'ui' }, { name = 'tuner-hud', mode = 'full' } },
            cleanup = { { event = 'd8-radio:closePanel' } },
        },

        ['d8-tv'] = {
            family = 'd8', resource = 'd8-tv', requires = { 'd8-tv' },
            title = 'TV screens',
            caption = 'TV blocks show live channels in the world: clock and news, slides and server info.',
            place = 'studio', time = { 19, 30 }, weather = 'clear',
            player = { at = { 0, 0, -4 }, heading = 0 },
            -- the TV stands at (0, 0, 2) and shows its screen on the south face, towards the camera
            blocks = { { name = 'tvLargeStand2x2', at = { 0, 0, 2 }, rotation = 2 } },
            camera = {
                from = { pos = { -2.5, 2.2, -2.5 }, lookAt = { 0, 1, 2 } },
                pos = { -1.2, 1.5, -1.2 }, lookAt = { 0.2, 1, 2 }, fov = 50, duration = 3,
            },
            setup = {
                { event = 'd8-tv:state', args = { 'showcase-tv', { channel = 'news', block = { at = { 0, 0, 2 } }, face = 'south', width = 2.2, height = 1.25, elapsed = 0, volume = 0 } } },
                { wait = 3 },
            },
            shots = {
                { name = 'screen', mode = 'clean' },
                { name = 'remote', mode = 'ui', before = {
                    { event = 'd8-tv:openRemote', args = { { key = 'showcase-tv', title = 'Flatscreen TV', state = { on = true, channel = 'news', volume = 0.6, face = 'south' },
                        channels = { { id = 'news', name = 'Clock & News', type = 'clock', hasAudio = false },
                                     { id = 'slides', name = 'Slideshow', type = 'slides', hasAudio = false },
                                     { id = 'info', name = 'Server Info', type = 'info', hasAudio = false } },
                        maxVolume = 1.0 } } },
                } },
            },
            cleanup = { { event = 'd8-tv:closeRemote' }, { event = 'd8-tv:state', args = { 'showcase-tv' } } },
        },

        ['d8-doors'] = {
            family = 'd8', resource = 'd8-doors', requires = { 'd8-doors' },
            title = 'Lockpicking',
            caption = 'Pick a locked door pin by pin; every mistake can break your pick.',
            place = 'diersville', time = { 21, 30 }, weather = 'clear',
            player = { at = { -40, 0, 6 }, heading = 0 },
            setup = { { event = 'd8-doors:openLockpick', args = { { token = 'showcase', pins = 3, sweetWidth = 0.16, speed = 0.78, maxBreaks = 2, owned = true } } } },
            shots = { { name = 'lockpick', mode = 'ui' }, { name = 'lockpick-hud', mode = 'full' } },
            cleanup = { { event = 'd8-doors:closeLockpick' } },
        },

        ['d8-crops'] = {
            family = 'd8', resource = 'd8-crops', requires = { 'd8-crops' },
            title = 'Crop growth tooltip',
            caption = 'Aim at a crop to see its stage and how long until harvest.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            -- in the sky studio on a small floor: the player looks at a corn plant on a farm plot; the tooltip needs
            -- the player's own aim, so this scene has no camera
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            blocks = withPad({
                { name = 'farmPlotBlock', at = { -1, 0, 2 } }, { name = 'plantedCorn2', at = { -1, 1, 2 } },
                { name = 'farmPlotBlock', at = { 0, 0, 2 } }, { name = 'plantedCorn2', at = { 0, 1, 2 } },
                { name = 'farmPlotBlock', at = { 1, 0, 2 } }, { name = 'plantedCorn2', at = { 1, 1, 2 } },
            }, -2, 2, -1, 3),
            setup = { { wait = 2 } },
            shots = { { name = 'tooltip', mode = 'ui' }, { name = 'tooltip-hud', mode = 'full' } },
        },

        ['d8-concrete'] = {
            family = 'd8', resource = 'd8-concrete', requires = { 'd8-concrete' },
            title = 'Curing concrete',
            caption = 'Fresh concrete cures over time; aim at it to see how strong it is yet.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { 0.5, 0, 0.5 }, heading = 0 },
            -- placed for the player (by = them), so d8-concrete starts curing it; the floor under it is not
            blocks = withPad({ { name = 'concreteShapes:cube', at = { 0, 0, 2 }, asPlayer = true }, { name = 'concreteShapes:cube', at = { 0, 1, 2 }, asPlayer = true } }, -1, 1, -1, 1),
            setup = { { wait = 2.5 } },
            shots = { { name = 'tooltip', mode = 'ui' }, { name = 'tooltip-hud', mode = 'full' } },
        },

        ['d8-autosort'] = {
            family = 'd8', resource = 'd8-autosort', requires = { 'd8-autosort' },
            title = 'Quick sort',
            caption = 'Sort your bag into nearby crates with one key, using your own filter rules.',
            place = 'backdrop', time = { 14, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 1.7, 0 }, lookAt = { -30, 1.4, 3 }, fov = 60 },
            setup = {
                { export = 'd8-autosort', fn = 'OpenFilterPanel' },
                { event = 'd8-autosort:sortSummary', args = { { message = 'Sorted 42 items into 3 crates.', totalItems = 42 } } },
            },
            shots = { { name = 'panel', mode = 'ui' }, { name = 'panel-hud', mode = 'full' } },
            cleanup = { { command = 'sortui' } },
        },

        ['d8-buildassist'] = {
            family = 'd8', resource = 'd8-buildassist', requires = { 'd8-buildassist' },
            title = 'Build assist',
            caption = 'Lines, walls and floors in one go, with the material cost before you build.',
            place = 'backdrop', time = { 13, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 1.7, 0 }, lookAt = { -30, 0.8, -4 }, fov = 60 },
            setup = {
                { event = 'd8-buildassist:hello', args = { { available = true, creative = false } } },
                { command = 'build' },
                { event = 'd8-buildassist:preview', args = { { ok = true, mode = 'line', count = 8, template = 'Concrete Block',
                    skipped = { { count = 1, reason = 'occupied' } },
                    costs = { { item = 'concreteMix', label = 'Concrete Mix', count = 8, have = 20 } }, creative = false } } },
            },
            shots = { { name = 'panel', mode = 'ui' }, { name = 'panel-hud', mode = 'full' } },
            cleanup = { { command = 'build off' } },
        },

        ['orp-inventory'] = {
            family = 'orp', resource = 'orp-inventory', requires = { 'orp-inventory' },
            title = 'Inventory',
            caption = 'The Outpost RP inventory with toolbelt, bag and a container side by side.',
            place = 'backdrop', time = { 15, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 1.7, 0 }, lookAt = { -30, 1.4, 3 }, fov = 60 },
            setup = {
                -- a believable roleplay bag; everything given is taken back when the scene ends
                { give = 'drinkJarBoiledWater', count = 3 }, { give = 'drinkJarCoffee', count = 2 }, { give = 'drinkCanMegaCrush', count = 1 },
                { give = 'foodCanChili', count = 2 }, { give = 'foodCanBeef', count = 1 }, { give = 'foodCornBread', count = 2 },
                { give = 'medicalFirstAidBandage', count = 3 }, { give = 'medicalBandage', count = 5 }, { give = 'drugPainkillers', count = 2 },
                { give = 'medicalSplint', count = 1 }, { give = 'drugAntibiotics', count = 1 },
                { give = 'meleeToolFlashlight02', count = 1 }, { give = 'resourceLockPick', count = 4 }, { give = 'resourceRepairKit', count = 2 },
                { give = 'resourceDuctTape', count = 3 }, { give = 'casinoCoin', count = 850 },
                { event = 'containerOpened', args = { { target = 'showcase', label = 'Weapon Crate', kind = 'crate', slots = 24, size = { x = 6 },
                    items = { { slot = 1, name = 'ammo9mmBulletBall', count = 120 }, { slot = 2, name = 'gunHandgunT1Pistol', count = 1 },
                              { slot = 3, name = 'medicalFirstAidBandage', count = 2 } } } } },
                { command = '+orp_inventory' },
            },
            shots = { { name = 'inventory', mode = 'ui' }, { name = 'inventory-hud', mode = 'full' } },
            cleanup = { { command = '+orp_inventory' }, { event = 'containerClosed' } },
        },

        ['orp-identity'] = {
            family = 'orp', resource = 'orp-identity', requires = { 'orp-identity' },
            title = 'Character selection',
            caption = 'Up to three characters per player, each with their own job, money and look.',
            place = 'backdrop', time = { 18, 20 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 2.2, 0 }, lookAt = { -30, 3, 3 }, fov = 55 },
            setup = {
                { event = 'orp-identity:open', args = { {
                    server = 'Day8 showcase', maxSlots = 3, mustChoose = false, selected = 1,
                    slots = {
                        -- each with a look, so the live model shows the selected character as on joining
                        { slot = 1, name = 'Mia Kowalski', job = 'Police', grade = 'Sergeant', cash = 1240, bank = 48210, lastPlayedAgo = 7200, playtime = 2860,
                          look = { male = false, appearance = { race = 'White', variant = 2, eyeColor = 'Green05', hair = 'ponytail', hairColor = '04 Brown', mustache = 0, chops = 0, beard = 0 },
                                   body = { weight = -10, height = 0, muscle = 10 }, clothing = { body = 'LumberJack', hands = 'LumberJack', feet = 'LumberJack' } } },
                        { slot = 2, name = 'Daniel Reyes', job = 'Mechanic', grade = 'Owner', cash = 312, bank = 9875, lastPlayedAgo = 345600, playtime = 640,
                          look = { male = true, appearance = { race = 'Native', variant = 1, eyeColor = 'Brown05', hair = 'buzzcut', hairColor = '06 Black', mustache = 1, chops = 1, beard = 2 },
                                   body = { weight = 20, height = 10, muscle = 30 }, clothing = { body = 'LumberJack', hands = 'LumberJack', feet = 'LumberJack' } } },
                        { slot = 3, name = 'Lena Okafor', job = 'EMS', grade = 'Paramedic', cash = 86, bank = 15430, lastPlayedAgo = 1209600, playtime = 215,
                          look = { male = false, appearance = { race = 'Black', variant = 3, eyeColor = 'Brown05', hair = 'midpart_long', hairColor = '06 Black', mustache = 0, chops = 0, beard = 0 },
                                   body = { weight = 0, height = -10, muscle = 0 }, clothing = { body = 'LumberJack', hands = 'LumberJack', feet = 'LumberJack' } } },
                    },
                    options = {
                        races = { { id = 'White', label = 'Light', color = '#e8c4a8' }, { id = 'Asian', label = 'Warm', color = '#d9ad7c' },
                                  { id = 'Native', label = 'Tan', color = '#a86e48' }, { id = 'Black', label = 'Deep', color = '#5b3a29' } },
                        variants = { 1, 2, 3, 4 },
                        eyeColors = { { id = 'Blue05', label = 'Blue', color = '#4a7fbd' }, { id = 'Green05', label = 'Green', color = '#5f8a5a' },
                                      { id = 'Brown05', label = 'Brown', color = '#5e3b23' } },
                        hair = { { id = 'buzzcut', label = 'Buzz cut' }, { id = 'ponytail', label = 'Ponytail' }, { id = 'midpart_long', label = 'Long' } },
                        hairColors = { { id = '04 Brown', label = 'Brown', color = '#5b3d24' }, { id = '06 Black', label = 'Black', color = '#17130f' } },
                        mustache = { 0, 1, 2 }, chops = { 0, 1 }, beard = { 0, 1, 2 },
                        outfits = { body = { { id = 'LumberJack', label = 'Lumberjack' } }, hands = { { id = 'LumberJack', label = 'Work gloves' } }, feet = { { id = 'LumberJack', label = 'Work boots' } } },
                    },
                    rules = { nameMin = 2, nameMax = 16, minAge = 18, maxAge = 90, year = 2026 },
                } } },
                { wait = 3 },
            },
            shots = { { name = 'characters', mode = 'ui' } },
            -- closes the screen the way a chosen character does (an in-game player gets no spawn picker from it)
            cleanup = { { event = 'orp-identity:reply', args = { 'play', { ok = true } } } },
        },

        ['orp-casino'] = {
            family = 'orp', resource = 'orp-casino', requires = { 'orp-casino' },
            title = 'Casino',
            caption = 'Blackjack, roulette, slots, poker and craps with chips, a jackpot and a cashier.',
            place = 'backdrop', time = { 21, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 1.7, 0 }, lookAt = { -30, 1.4, 3 }, fov = 60 },
            setup = { { casino = 'lobby' } },
            shots = {
                { name = 'lobby', mode = 'ui' },
                { name = 'blackjack', mode = 'ui', before = { { casino = 'blackjack' }, { wait = 1 } } },
                { name = 'slots', mode = 'ui', before = { { casino = 'slots' }, { wait = 1 } } },
            },
            -- closed by the run itself; only an older orp-casino without closeUi needs Escape (the run waits a moment)
            cleanup = { { event = 'orp-casino:closeUi' }, { wait = 0.5 }, { manualClose = true } },
        },

        ['orp-admin'] = {
            family = 'orp', resource = 'orp-admin', requires = { 'orp-admin' },
            title = 'Admin creative menu',
            caption = 'Every item and block of the game, searchable, to spawn for staff.',
            place = 'backdrop', time = { 14, 0 }, weather = 'clear',
            player = { at = { 0, 0, 0 }, heading = 270 },
            camera = { pos = { 0, 1.7, 0 }, lookAt = { -30, 1.4, 3 }, fov = 60 },
            setup = {
                { event = 'orp-admin:open', args = { { tab = 'creative', selfId = 1, perms = { staff = true, admin = true, spawn = true },
                    players = {}, reports = {}, jobs = {}, weather = {}, selfSafe = false,
                    config = { pageSize = 72, maxSpawnCount = 10000, defaultBanDuration = '7d' } } } },
                { wait = 2 },
            },
            shots = { { name = 'creative', mode = 'ui' } },
            cleanup = { { event = 'orp-admin:closeUi' }, { wait = 0.5 }, { manualClose = true } },
        },

        -- =====================================================================================================
        -- Feel (Lua ports of the Feel mods): the new blocks placed at the stage
        -- =====================================================================================================
        ['feel-generators'] = {
            family = 'feel', resource = 'feel-generators', requires = { 'feel-generators' },
            title = 'Generators',
            caption = 'Generator banks in new colours, a mid-sized generator and a massive one for big bases.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'FeelMassiveGenerator', at = { 1, 0, 3 }, rotation = 0 },
                { name = 'FeelMidsizedGenerator', at = { -2, 0, 2 }, rotation = 2 },
                { name = 'FeelGenerator_Yellow', at = { -4, 0, 2 }, rotation = 2 },
                { name = 'FeelGenerator_Red', at = { -5, 0, 2 }, rotation = 2 },
            },
            camera = { orbit = { target = { -1, 0.7, 2.5 }, radius = 6.5, height = 2, from = 200, to = 160, fov = 50, duration = 5 }, focus = { aperture = 2 } },
            shots = { { name = 'yard', mode = 'clean' } },
        },

        ['feel-solarpanels'] = {
            family = 'feel', resource = 'feel-solarpanels', requires = { 'feel-solarpanels' },
            title = 'Solar panels',
            caption = 'Solar arrays from a single panel to a 5x4 field, plus portable panels on wheels.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'FeelSolarpanel_16', at = { 0, 0, 2 }, rotation = 1 },
                { name = 'FeelSolarpanel_12', at = { -5, 0, -1 }, rotation = 2 },
                { name = 'FeelSolarpanel_3', at = { 6, 0, -1 }, rotation = 2 },
            },
            camera = { orbit = { target = { 0.5, 1.5, 2 }, radius = 11, height = 4, from = 215, to = 170, fov = 50, duration = 5 }, focus = { aperture = 2 } },
            shots = { { name = 'array', mode = 'clean' } },
        },

        ['feel-batterybanks'] = {
            family = 'feel', resource = 'feel-batterybanks', requires = { 'feel-batterybanks' },
            title = 'Battery banks',
            caption = 'Battery banks and battery boxes in large, medium and small.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'FeelBatterybank_1', at = { -2, 0, 2 }, rotation = 0 }, { name = 'FeelBatterybank_2', at = { -1, 0, 2 }, rotation = 0 },
                { name = 'FeelBatterybox_1', at = { 1, 0, 2 }, rotation = 2 }, { name = 'FeelBatterybox_4', at = { 2, 0, 2 }, rotation = 2 }, { name = 'FeelBatterybox_7', at = { 3, 0, 2 }, rotation = 2 },
            },
            camera = { pos = { 0.5, 1.6, -2.5 }, lookAt = { 0.5, 0.6, 2 }, fov = 50, from = { pos = { 3, 2.5, -4 }, lookAt = { 0.5, 0.6, 2 } }, duration = 3, focus = { aperture = 2 } },
            shots = { { name = 'row', mode = 'clean' } },
        },

        ['feel-wirerelays'] = {
            family = 'feel', resource = 'feel-wirerelays', requires = { 'feel-wirerelays' },
            title = 'Wire relays',
            caption = 'Switchboards, electrical boxes and pipes that work as wire relays.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'FeelWireRelayOther_1', at = { -2, 0, 2 }, rotation = 2 },
                { name = 'FeelWireRelay_ElectricalBoxLarge_1', at = { 0, 0, 2 }, rotation = 2 },
                { name = 'FeelWireRelay_ElectricalBoxMedium_1', at = { 1, 0, 2 }, rotation = 2 },
                { name = 'FeelWireRelay_ElectricalBoxSmall_1', at = { 2, 0, 2 }, rotation = 2 },
                { name = 'FeelWireRelay_metalPipeStraight', at = { 3, 0, 2 }, rotation = 1 },
            },
            camera = { pos = { 0, 1.5, -2.5 }, lookAt = { 0.3, 0.8, 2 }, fov = 50, focus = { aperture = 2 } },
            shots = { { name = 'boards', mode = 'clean' } },
        },

        ['feel-vendingmachines'] = {
            family = 'feel', resource = 'feel-vendingmachines', requires = { 'feel-vendingmachines' },
            title = 'Vending machines',
            caption = 'Vending machines in ten colours, and player versions of the town machines.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'VendingMachine_Pink', at = { -3, 0, 2 }, rotation = 2 }, { name = 'VendingMachine_Cyan', at = { -2, 0, 2 }, rotation = 2 },
                { name = 'VendingMachine_Yellow', at = { -1, 0, 2 }, rotation = 2 }, { name = 'VendingMachine_Green', at = { 0, 0, 2 }, rotation = 2 },
                { name = 'VendingMachine_Orange', at = { 1, 0, 2 }, rotation = 2 }, { name = 'VendingMachine_Purple', at = { 2, 0, 2 }, rotation = 2 },
            },
            camera = { pos = { 2.5, 1.6, -2 }, lookAt = { -0.5, 1, 2 }, fov = 50, from = { pos = { 4, 2, -4 }, lookAt = { -0.5, 1, 2 } }, duration = 3, focus = { aperture = 2 } },
            shots = { { name = 'row', mode = 'clean' } },
        },

        ['feel-themed_vending'] = {
            family = 'feel', resource = 'feel-themed_vending', requires = { 'feel-themed_vending' },
            title = 'Themed vending',
            caption = 'Town vending machines with their own stock: juice and tea, energy drinks, water.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'cntVendingMachine2', at = { -1, 0, 2 }, rotation = 2 }, { name = 'cntVendingMachineEnergy', at = { 0, 0, 2 }, rotation = 2 }, { name = 'cntVendingMachineWater', at = { 1, 0, 2 }, rotation = 2 },
            },
            camera = { pos = { 0, 1.6, -1.8 }, lookAt = { 0, 1, 2 }, fov = 50, focus = { aperture = 2 } },
            shots = { { name = 'machines', mode = 'clean' } },
        },

        ['feel-vehicles'] = {
            family = 'feel', resource = 'feel-vehicles', requires = { 'feel-vehicles' },
            title = 'Vehicle wrecks',
            caption = 'More than a hundred lootable wrecks: cars, vans, semis and trailers, in snow, dust and burnt versions.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'CarWreck1Prefab', at = { -4, 0, 1 }, rotation = 2 },
                { name = 'feelVehicle_pickup_a', at = { 1, 0, 0 }, rotation = 2 },
                { name = 'feelVehicle_van_a', at = { 6, 0, 2 }, rotation = 2 },
            },
            camera = { orbit = { target = { 1, 1, 3 }, radius = 13, height = 3, from = 220, to = 175, fov = 50, duration = 5 }, focus = { aperture = 2 } },
            shots = { { name = 'wrecks', mode = 'clean' } },
        },

        ['feel-beds'] = {
            family = 'feel', resource = 'feel-beds', requires = { 'feel-beds' },
            title = 'Beds',
            caption = 'A large bed and a hospital bed that rest and heal you, plus bunk bed and mattress shapes.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = { { name = 'FeelLargeBed01', at = { -2, 0, 2 }, rotation = 2 }, { name = 'FeelHospitalBed01', at = { 2, 0, 2 }, rotation = 1 } },
            camera = { pos = { 0, 2, -2.5 }, lookAt = { 0, 0.4, 2.5 }, fov = 55, focus = { aperture = 2 } },
            shots = { { name = 'beds', mode = 'clean' } },
        },

        ['feel-loot_pallets'] = {
            family = 'feel', resource = 'feel-loot_pallets', requires = { 'feel-loot_pallets' },
            title = 'Lootable pallets',
            caption = 'Pallets, crates and stacks you used to walk past can now be searched.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = {
                { name = 'palletCartonMilitaryBase', at = { -2, 0, 2 } }, { name = 'palletBagConcreteBaseFull', at = { 0, 0, 2 } },
                { name = 'woodPlanksStack', at = { 2, 0, 2 } }, { name = 'decoCarTirePile', at = { 3, 0, 1 } },
            },
            camera = { pos = { 0.5, 1.8, -2.5 }, lookAt = { 0.3, 0.5, 2 }, fov = 55, focus = { aperture = 2 } },
            shots = { { name = 'pallets', mode = 'clean' } },
        },

        ['feel-chimneys'] = {
            family = 'feel', resource = 'feel-chimneys', requires = { 'feel-chimneys' },
            title = 'Chimneys',
            caption = 'Craftable chimney caps, including one that smokes.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = { { name = 'capChimneyLargeSmoke', at = { -1, 0, 2 } }, { name = 'capChimney', at = { 1, 0, 2 } } },
            camera = { pos = { 0, 1.0, -0.6 }, lookAt = { 0, 0.45, 2 }, fov = 45, focus = { aperture = 2 } },
            shots = { { name = 'caps', mode = 'clean' } },
        },

        ['feel-satellites'] = {
            family = 'feel', resource = 'feel-satellites', requires = { 'feel-satellites' },
            title = 'Satellite dishes',
            caption = 'Craftable satellite dishes for roofs and walls.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
            blocks = { { name = 'satelliteUnitLarge', at = { -1, 0, 2 }, rotation = 2 }, { name = 'satelliteUnitSmallFloor', at = { 2, 0, 1 }, rotation = 2 } },
            camera = { pos = { 0.6, 1.5, -3.6 }, lookAt = { 0.5, 1.0, 1.8 }, fov = 50, focus = { aperture = 2 } },
            shots = { { name = 'dishes', mode = 'clean' } },
        },

        ['feel-sounds'] = {
            family = 'feel', resource = 'feel-sounds', requires = { 'feel-sounds' },
            title = 'Alarm speakers',
            caption = 'Speakers with sirens, alarms, bells and horde warnings for your base.',
            place = 'studio', time = { 16, 30 }, weather = 'clear',
            player = { at = { -6, 0, -6 }, heading = 0 },
                        blocks = { { name = 'FeelSpeaker_siren_1', at = { 0, 1, 3 }, rotation = 2 } },
            camera = { pos = { 0.6, 1.5, 1.6 }, lookAt = { 0.5, 1.5, 3.5 }, fov = 40, focus = { aperture = 2 } },
            shots = { { name = 'speaker', mode = 'clean' } },
        },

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
