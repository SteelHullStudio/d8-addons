-- d8-tour default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.
--
-- A showcase server with d8-tour holds every visitor from the moment they join (unseen, frozen and safe) and shows them
-- the stops below through a cinematic camera, with a short story per stop. They let it play or pick a stop; nobody
-- walks around. Admins step out with /tour leave and back in with /tour join.
--
-- Every stop is a d8-showcase scene: its place, the props it puts there, the screens it opens with demo data and its
-- camera moves. Scenes in d8-showcase's sky studio are built per visitor in a studio of their own (Studios at once);
-- scenes on the ground are shared by the visitors who watch them at the same time. A stop whose scene or resource is
-- not on the server is left out.

Config = Config or {}

-- Off until a server turns it on: when it runs, it holds EVERY joining player (nobody plays freely). Only for a server
-- that is a showroom; set Config.Enabled = true in this resource's config.lua there.
Config.Enabled = false

-- Where a visitor waits until their first stop: high above Diersville, so the town below loads while they read.
Config.WaitingSpot = { x = 1050, y = 240, z = 692 }
-- Where an admin lands after /tour leave (on the ground there).
Config.ReleaseSpot = { x = 1050, z = 692 }

-- The tour's time of day. The world's clock is put back when it is more than ClockSlack game minutes off, only when a
-- visitor changes stops (their screen is black then). nil: the clock is left alone.
Config.Clock = { 17, 30 }
Config.ClockSlack = 20
-- Keep the sky clear: d8-weather's clear preset, and its weather events stopped at every stop change.
Config.ClearWeather = true

Config.Studios = 16                                   -- private studios at once; more visitors skip the studio stops
Config.StudioSpacing = 80                             -- blocks between two studios (d8-showcase's studio is 31 wide)
Config.LoadHeight = 200                               -- a visitor waits this high while the ground under a stop loads
Config.LoadSeconds = 20                               -- how long the server waits for that ground before it skips

Config.ShotSeconds = 3.5                              -- how long the camera rests on each view of a stop
Config.FlightSeconds = 2.5                            -- a camera move without a duration of its own
Config.FadeSeconds = 0.35                             -- the dip to black between two stops
Config.ChapterSeconds = 2                             -- how long a chapter's card stays on the black screen
-- The film's safe frame, in parts of the screen: nothing the tour explains lies outside it (the bars are 9.5% high).
Config.SafeFrame = { top = 0.12, bottom = 0.12, side = 0.04 }
Config.SpotlightScale = 2                             -- how much larger a screen in the spotlight is, at most
Config.SpotlightDim = 0.55                            -- how dark the picture around it gets (0 to 1)
Config.EyeHeight = 1.62                               -- the view of a stop without a camera of its own
Config.AutoAdvance = true                             -- go on to the next stop by itself
Config.HideChat = true                                -- the game's chat is hidden during the tour

-- The tour's look over the game's own (SetPostProcess): a little warmth and contrast, soft bloom and a vignette.
Config.Look = {
    colorGrading = { temperature = 6, contrast = 10, saturation = 8 },
    bloom = { intensity = 0.8, threshold = 1.1 },
    vignette = 0.3,
    blend = 2,
}

Config.AdminAce = 'd8tour.admin'                      -- may use /tour leave and /tour join (game admins always may)

Config.Intro = {
    kicker = 'Day8 showcase server',
    title = 'Welcome to Day8',
    text = 'A guided tour of what a Day8 server can do. Sit back: the camera takes you round the stops and tells you '
        .. 'what you see. Let it play, or pick a stop yourself.',
    keys = 'Space pause   ·   ← →  previous / next   ·   M  all stops',
}

Config.Outro = {
    kicker = 'Your turn',
    title = 'Run your own Day8 server',
    text = 'Everything on this tour is a Day8 resource: a folder with a resource.lua, some Lua and an HTML page, started '
        .. 'with one line in day8.cfg. Install Day8 on your own 7 Days to Die server, pick the resources you like and '
        .. 'write your own.',
    lines = {
        { label = 'Linux', code = 'curl -fsSL https://day8.steelhullstudio.nl/downloads/server/install.sh | bash' },
        { label = 'Windows', code = 'irm https://day8.steelhullstudio.nl/downloads/server/install.ps1 | iex' },
        { label = 'Pterodactyl egg', code = 'day8.steelhullstudio.nl/downloads/pterodactyl/egg-day8-7dtd.json' },
    },
    url = 'day8.steelhullstudio.nl/host',
}

-- The stops, in order. scene = a d8-showcase scene; title and text are what the visitor reads (the scene's own title
-- and caption when left out).
Config.Stops = {
    -- 1. Your game, more
    { scene = 'd8-world-town', chapter = 'Your game, more', chapterText = 'For the game as it is, and for modded games',
      title = 'A Day8 server',
      text = 'Navezgane as you know it, at golden hour. Day8 adds resources on top, and the Day8 Launcher brings '
          .. 'players everything the server uses.' },
    -- 2. On your screen: every subject is that resource's own screen, in the middle of the picture (its SetSpotlight)
    { scene = 'd8-minimap', chapter = 'On your screen', chapterText = 'Every screen is a web page that comes with its resource',
      title = 'A minimap', spotlight = { resource = 'd8-minimap', scale = 2 },
      text = 'Terrain around you, teammates, waypoints and three zoom levels: a canvas in an HTML page, fed by Lua.' },
    { scene = 'd8-radar', title = 'Lidar radar', spotlight = { resource = 'd8-radar', scale = 1.8 },
      text = 'The buildings around you as a holographic floorplan, with live pings and four colour themes.' },
    { scene = 'd8-weight', title = 'Carry weight', spotlight = { resource = 'd8-weight', scale = 2.2 },
      text = 'Everything weighs something; carry too much and you slow down. The rules are in a config file.' },
    { scene = 'd8-crops-harvest', title = 'Crops you can read', spotlight = { resource = 'd8-crops', scale = 1.8 },
      text = 'How far a plant has grown, and when it is ready to harvest.' },
    { scene = 'd8-map', title = 'The world map', spotlight = { resource = 'd8-map', place = 'frame' },
      text = 'The whole world: roads, water, relief, every POI, blips and your waypoint, on the public API only.' },
    -- 3. Menus in your style: room for the style resources (one stop each, with spotlight = { resource = <style> })
    -- 4. In the world
    { scene = 'd8-rails', chapter = 'In the world', chapterText = 'Lua can change the world itself',
      title = 'Railways',
      text = 'Lay your own track, then drive a shunter with mine carts through Navezgane: one resource.' },
    { scene = 'd8-rails-close', title = 'Close the loop',
      text = 'A loop that comes back beside itself is closed with one piece made to measure, its cost shown first.' },
    { scene = 'd8-tv', title = 'Live TV screens',
      text = 'The game\'s TVs as screens everyone sees alike: a clock with news, a slideshow, your server\'s info.' },
    { scene = 'd8-radio', title = 'Radio',
      text = 'Radios on blocks, in cars and on a walkman, tuned to live stations; everyone nearby hears the same song.' },
    { scene = 'd8-concrete-stages', title = 'Concrete that cures',
      text = 'Poured concrete starts dark and wet, dries to grey and cures over a day.' },
    { scene = 'd8-buildassist', title = 'Build assist', spotlight = { resource = 'd8-buildassist', place = 'lift' },
      text = 'Repeat a block in a line, fill, upgrade or rotate whole areas, with a ghost preview and the cost first.' },
    { scene = 'd8-autosort', title = 'Quick sort', spotlight = { resource = 'd8-autosort', place = 'lift' },
      text = 'One key empties your bag into the crates around you, by matching stacks or by category.' },
    { scene = 'd8-doors', title = 'Lockpicking', spotlight = { resource = 'd8-doors', place = 'frame' },
      text = 'Pick a locked door pin by pin; every mistake can break your pick.' },
    -- 5. For the people who run it (pages of other repositories: the bars make way for them)
    { scene = 'd8-weather-panel', chapter = 'For the people who run it', chapterText = 'Tools for admins',
      title = 'Weather you control', bars = false,
      text = 'Storms, blizzards, horde fog and the northern lights, steered per biome from a panel.' },
    { scene = 'd8-admin', title = 'An admin menu', bars = false,
      text = 'Find any player and go to them; bring, heal, freeze, spectate, kick or ban, from a menu in the game.' },
    { scene = 'd8-example-client', title = 'Your own page', bars = false,
      text = 'A key opens an HTML page, its button asks the server through client Lua: copy it, and you have your '
          .. 'first resource.' },
}
