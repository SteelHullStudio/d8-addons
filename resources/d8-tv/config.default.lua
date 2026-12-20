-- d8-tv default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Block names that act as TVs. Case-insensitive substrings of the block
    -- name from blocks.xml. Use /tvblock while looking at a block to see its name.
    TvBlockKeywords = {
        'television',
        'tv',
    },

    -- Exact block names (case-insensitive) that also count as TVs.
    TvBlockNames = {},

    -- Substrings that exclude a block even if a keyword matches.
    ExcludeBlockKeywords = {},

    -- Default key that opens the remote for the TV you look at.
    DefaultKey = 'J',

    -- Open the remote when a player uses (activates) a TV block with the game's use key.
    OpenOnBlockActivate = true,

    -- Cancel the vanilla action when a TV block is activated.
    CancelVanillaActivate = true,

    -- How far the client looks for a TV block (metres).
    AimDistance = 5.0,

    -- Server-side maximum distance between player and TV for any remote action.
    MaxServerDistance = 7.0,

    -- Who may use the remote:
    --   'owner'  = the block owner (lockable owner or land claim owner) only;
    --              unowned blocks follow AllowUnowned.
    --   'anyone' = every player.
    Permission = 'owner',
    AllowUnowned = true,

    -- Players with this ace may control every TV (7DTD admins always may).
    AdminAce = 'd8tv.admin',

    -- The screen drawn on the TV block. The face (north/south/east/west) is
    -- chosen from where the player stands when switching the TV on, and can be
    -- turned with the remote.
    Screen = {
        Width = 1.4,              -- metres (on a TV whose model the game can measure, the glass size is used)
        Height = 0.8,             -- metres
        GlassWidth = 0.955,       -- the glass as a part of the TV model's width (16:9)
        GlassTop = 0.036,         -- the top bezel, as a part of the model's width
        Offset = 0.004,           -- metres in front of the model
        Resolution = { w = 1280, h = 720 },
        MaxDistance = 32,         -- metres; the core stops drawing beyond this
    },

    -- Per-block size overrides: the first entry whose keyword is part of the
    -- block name wins.
    ScreenOverrides = {
        { keyword = 'large', width = 2.2, height = 1.25 },
        { keyword = 'small', width = 0.9, height = 0.5 },
    },

    -- Default and maximum volume of channel audio (0..1).
    DefaultVolume = 0.6,
    MaxVolume = 1.0,

    -- Distance (metres) within which the server sends a TV's state to a player,
    -- and the extra margin before it is forgotten again.
    StreamDistance = 40,
    ForgetMargin = 8,

    -- How often (ms) the server checks which players are near which TVs.
    SyncIntervalMs = 2000,

    -- How often (seconds) the server info snapshot (players, world time) is
    -- refreshed for players near a TV.
    InfoRefreshSeconds = 60,

    -- How often (seconds) TV blocks are checked for having been picked up or destroyed.
    BlockCheckSeconds = 10,

    -- Upper limit of TVs switched on at the same time on the server.
    MaxActiveTvs = 32,

    -- Save switched-on TVs and restore them after a restart.
    PersistState = true,

    -- Channels. id must be unique (letters, digits, - and _).
    -- page: a page inside this resource (also listed in `files` in resource.lua).
    -- type: 'clock', 'slides', 'info' or 'custom' (the remote shows slide buttons for 'slides').
    -- data: anything the page needs; it is passed to the page as-is.
    -- audio (optional): { url, volume, range, live, loop } played from the TV in 3D.
    Channels = {
        {
            id = 'news',
            name = 'Clock & News',
            type = 'clock',
            page = 'html/channels/clock.html',
            data = {
                station = 'DAY8 NEWS',
                -- Example headlines: replace with your own.
                headlines = {
                    'Welcome to the server. Read the rules on channel 3.',
                    'Horde night every 7th day. Reinforce your base.',
                    'Trader opens at 06:00 and closes at 22:00.',
                    'Report bugs and griefing to the admins.',
                },
                tickerSeconds = 28,  -- time one full pass of the ticker takes
            },
        },
        {
            id = 'slides',
            name = 'Slideshow',
            type = 'slides',
            page = 'html/channels/slides.html',
            data = {
                intervalSeconds = 10,
                -- Example slides shipped with d8-tv (no internet needed). Replace them with your own: a path
                -- next to this page (img/...) or a full https:// link to an image.
                images = {
                    { url = 'img/slide-1.jpg', caption = 'Welcome to Diersville - read the rules on channel 3' },
                    { url = 'img/slide-2.jpg', caption = 'Power for the whole town: the generator yard is open' },
                    { url = 'img/slide-3.jpg', caption = 'Scrap yard: wrecks wanted, paid by the kilo' },
                },
            },
            -- Example background music: a public listener-supported internet
            -- radio stream. Check its terms for your server or replace it.
            audio = {
                url = 'https://ice1.somafm.com/groovesalad-128-mp3',
                volume = 0.5,
                range = 12,
                live = true,
            },
        },
        {
            id = 'info',
            name = 'Server Info',
            type = 'info',
            page = 'html/channels/info.html',
            data = {
                -- Leave title empty to show the server name (sv_hostname).
                title = '',
                -- Example lines: replace with your own rules and links.
                lines = {
                    'No griefing of other players\' bases.',
                    'No cheating or exploiting bugs.',
                    'Be respectful in chat.',
                },
                footer = 'Have fun and stay alive.',
            },
        },
    },
}
