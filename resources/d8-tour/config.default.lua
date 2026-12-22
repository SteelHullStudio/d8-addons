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

Config.ShotSeconds = 6                                -- how long the camera rests on each view of a stop
Config.FlightSeconds = 4                              -- a camera move without a duration of its own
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
    { scene = 'd8-world-town', title = 'A Day8 server',
      text = 'This is 7 Days to Die as you know it: Navezgane, Diersville at golden hour. Day8 adds resources to it, and '
          .. 'players join with the Day8 Launcher, which brings everything the server uses.' },
    { scene = 'd8-minimap', title = 'A minimap',
      text = 'd8-minimap draws the terrain around you in the corner of the screen, with teammates, waypoints and three '
          .. 'zoom levels. A canvas in an HTML page, fed by a few lines of Lua.' },
    { scene = 'd8-radar', title = 'Lidar radar',
      text = 'd8-radar scans the buildings around you into a holographic floorplan, with live pings and four colour '
          .. 'themes. Every Day8 screen is a web page that comes with its resource.' },
    { scene = 'd8-map', title = 'The world map',
      text = 'd8-map shows the whole world with roads, water and relief, every POI, blips and your waypoint, built only '
          .. 'on the public Day8 API.' },
    { scene = 'd8-weight', title = 'Carry weight',
      text = 'd8-weight gives everything a weight: carry too much and you slow down. The rules are in a config file, '
          .. 'not in the game\'s XML.' },
    { scene = 'd8-rails', title = 'Railways',
      text = 'd8-rails: lay your own track, then drive a diesel shunter with mine carts through Navezgane. All of it '
          .. 'is one Day8 resource.' },
    { scene = 'd8-rails-close', title = 'Close the loop',
      text = 'New in d8-rails: a loop that comes back a metre beside itself is closed with one piece made to measure, and '
          .. 'auto-complete shows the way and what it costs before it lays anything.' },
    { scene = 'd8-tv', title = 'Live TV screens',
      text = 'd8-tv turns the game\'s TVs into screens that everyone sees alike: a clock with news, a slideshow, your '
          .. 'server\'s info.' },
    { scene = 'd8-radio', title = 'Radio',
      text = 'd8-radio tunes radios on blocks, in cars and on a walkman to live stations, and everyone nearby hears the '
          .. 'same song.' },
    { scene = 'd8-autosort', title = 'Quick sort',
      text = 'd8-autosort empties your bag into the crates around you with one key, by matching stacks or by category.' },
    { scene = 'd8-buildassist', title = 'Build assist',
      text = 'd8-buildassist repeats a block in a line, fills, upgrades or rotates whole areas, with a ghost preview '
          .. 'and the cost shown first. The server checks every block.' },
    { scene = 'd8-crops-harvest', title = 'Crops you can read',
      text = 'd8-crops shows how far a plant has grown and when it is ready to harvest.' },
    { scene = 'd8-concrete-stages', title = 'Concrete that cures',
      text = 'd8-concrete: poured concrete starts dark and wet, dries to grey and cures into finished concrete over a '
          .. 'day.' },
    { scene = 'd8-doors', title = 'Lockpicking',
      text = 'd8-doors: pick a locked door pin by pin, where every mistake can break your pick, and doors close behind '
          .. 'you.' },
    { scene = 'd8-weather-panel', title = 'Weather you control',
      text = 'd8-weather brings storms, blizzards, horde fog and the northern lights, and admins steer it per biome '
          .. 'from a panel.' },
    { scene = 'd8-admin', title = 'An admin menu',
      text = 'd8-admin: staff find any player and go to them, bring, heal, freeze, spectate, kick or ban, from a menu in '
          .. 'the game.' },
    { scene = 'd8-example-client', title = 'Your own page',
      text = 'The example for makers: a key opens an HTML page, and its button asks the server through client Lua. '
          .. 'Copy it and you have your first resource.' },
}
