-- d8-tv default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Which blocks are TVs. Every vanilla TV is known by name (shared/models.lua) and gets its screen exactly on its
    -- glass; the keywords below find modded TVs. A keyword of up to three letters ('tv') must be a whole word of the
    -- block name (tvSmallStand, decoRetroTV, but not cntVendingMachine or heatVent); a longer one may be any part of it.
    -- Not case-sensitive. Use /tvblock while looking at a block to see its name.
    TvBlockKeywords = {
        'television',
        'tv',
    },

    -- Exact block names (not case-sensitive) that always count as TVs. The computer monitors and laptops of the game
    -- are measured too: add for example 'decoComputerMonitor' or 'decoLaptop' to show channels on them.
    TvBlockNames = {},

    -- Keywords (same rule as above) that keep a block from being a TV even if a keyword matches: loot containers
    -- ('cnt...', like the store pallets of boxed TVs) keep their own use.
    ExcludeBlockKeywords = { 'cnt' },

    -- Modded TVs whose glass you measured: same format as shared/models.lua (TvModels: the glass in the model's own
    -- space; TvBlocks: the model a block shows and its ModelOffset / MultiBlockDim from blocks.xml). Added to the
    -- vanilla table, and a TvBlocks entry with the name of a vanilla block replaces that one.
    TvModels = {},
    TvBlocks = {},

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

    -- The screen drawn on the TV. On a TV of the model table (every vanilla TV) it covers exactly the TV's glass,
    -- whichever way the TV was placed; the page gets the glass's own aspect (the vanilla flat TVs are wider than
    -- 16:9, the tube TV is 4:3). On another (modded) TV the face (north/south/east/west) is chosen from where the
    -- player stands when switching the TV on, can be turned with the remote, and the sizes below are used.
    Screen = {
        Width = 1.4,              -- metres, on a TV the table does not know
        Height = 0.8,             -- metres, on a TV the table does not know
        GlassWidth = 0.955,       -- unknown TVs: the glass as a part of the model's width (16:9)
        GlassTop = 0.036,         -- unknown TVs: the top bezel, as a part of the model's width
        Offset = 0.003,           -- metres in front of the glass (in front of the model on an unknown TV)
        Resolution = { w = 1280, h = 720 },   -- page pixels; on a known TV the height, the width follows the glass
        MaxDistance = 32,         -- metres; the core stops drawing beyond this
    },

    -- Size overrides for TVs the table does not know: the first entry whose
    -- keyword is part of the block name wins.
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
