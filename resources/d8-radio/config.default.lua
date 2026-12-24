-- d8-radio default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- Block names that act as radios. Case-insensitive substrings of the block
    -- name from blocks.xml. Use /radioblock while looking at a block to see its name.
    RadioBlockKeywords = {
        'radio',
        'boombox',
        'stereo',
        'jukebox',
    },

    -- Exact block names (case-insensitive) that also count as radios.
    RadioBlockNames = {},

    -- Substrings that exclude a block even if a keyword matches (e.g. 'radioactive' signs).
    ExcludeBlockKeywords = {
        'radioactive',
        'radiator',
    },

    -- Default key that opens the tuner for the radio you look at (or your car radio).
    DefaultKey = 'U',

    -- Open the tuner when a player uses (activates) a radio block with the game's use key.
    OpenOnBlockActivate = true,

    -- Cancel the vanilla action when a radio block is activated (true keeps only the tuner).
    CancelVanillaActivate = true,

    -- How far the client looks for a radio block (metres).
    AimDistance = 4.0,

    -- Server-side maximum distance between player and radio for any control action.
    MaxServerDistance = 6.0,

    -- Who may control a block radio:
    --   'owner'  = the block owner (lockable owner or land claim owner) only;
    --              unowned blocks follow AllowUnowned.
    --   'anyone' = every player.
    Permission = 'owner',

    -- With Permission = 'owner': allow anyone to use radios nobody owns.
    AllowUnowned = true,

    -- Players with this ace may control every radio (7DTD admins always may).
    AdminAce = 'd8radio.admin',

    -- Hearing distance of a block radio in metres.
    Range = 24,

    -- Volume range offered by the tuner (0..1).
    DefaultVolume = 0.6,
    MaxVolume = 1.0,

    -- Extra metres beyond Range in which the server already sends the radio
    -- state to a player, and the margin before it is forgotten again.
    StreamMargin = 16,
    ForgetMargin = 8,

    -- How often (ms) the server checks which players are near which radios.
    SyncIntervalMs = 2000,

    -- How often (seconds) block radios are checked for having been picked up or destroyed.
    BlockCheckSeconds = 10,

    -- Upper limit of radios playing at the same time on the server.
    MaxActiveRadios = 48,

    -- Save playing block radios and restore them after a restart.
    PersistState = true,

    -- Car radios: open with the same key (or /carradio) while sitting in a vehicle.
    CarRadio = {
        Enabled = true,
        -- 'driver'   = only the driver may tune.
        -- 'occupant' = anyone sitting in the vehicle may tune.
        -- 'owner'    = only the vehicle owner (while sitting in it).
        Who = 'driver',
        Range = 14,
    },

    -- Personal walkman: only you hear it. Toggle the tuner with /walkman.
    Walkman = {
        Enabled = true,
        Command = 'walkman',
        Range = 4,
    },

    -- Stations. id must be unique (letters, digits, - and _).
    -- url: an http/https audio stream, or a file path inside this resource
    --      (add the file to `files` in resource.lua as well).
    -- live: true for endless internet streams (no shared start time needed);
    --       false for files, which then play in sync from the shared start time.
    -- loop: repeat a file when it ends.
    --
    -- The entries below are EXAMPLES ONLY. They point to public listener-supported
    -- internet radio streams so you can test the resource. Check each station's
    -- terms for your server and replace them with your own stations.
    Stations = {
        { id = 'example-groove',  name = 'Example: Groove Salad (SomaFM)', url = 'https://ice1.somafm.com/groovesalad-128-mp3', live = true },
        { id = 'example-drone',   name = 'Example: Drone Zone (SomaFM)',   url = 'https://ice1.somafm.com/dronezone-128-mp3',   live = true },
        { id = 'example-country', name = 'Example: Boot Liquor (SomaFM)',  url = 'https://ice1.somafm.com/bootliquor-128-mp3',  live = true },
        { id = 'example-paradise', name = 'Example: Radio Paradise',       url = 'https://stream.radioparadise.com/mp3-128',     live = true },
        -- { id = 'wasteland', name = 'Wasteland FM', url = 'audio/wasteland.ogg', live = false, loop = true },
    },

    -- The game's own speaker blocks play shows: a playlist that other resources start with the export
    -- PlayOnSpeakers({ list, volume, shuffle, from, to, near }) (and stop with StopOnSpeakers(id)), or that plays
    -- from the start below. Everybody near a speaker hears the same at the same moment, louder close by; each player
    -- can turn them off for themselves with /speakers, and that stays so. Speakers are known once they are placed,
    -- used or looked at (and are kept); a Day8Core that can list blocks near a player finds them by itself.
    Speakers = {
        Enabled = true,
        Blocks = { 'speaker', 'loudspeaker' },
        Ranges = { speaker = 30, loudspeaker = 50 },   -- hearing distance in metres
        Volume = 0.6,
        FadeSeconds = 2,        -- quiet fade in and out
        MaxPlaying = 4,         -- speakers that play at once in one game (the nearest)
        MaxKnown = 500,
        Command = 'speakers',
        StreamSeconds = 900,    -- how long an internet radio plays in a list with other entries
        -- Named lists for PlayOnSpeakers({ list = 'name' }). 'carols' is always there: all our own carols.
        -- An entry: a file of d8-radio ('silent-night', 'audio/carol-silent-night.ogg'), an internet radio address,
        -- or { url = ..., seconds = ..., title = ... }. A video link cannot play (only as sound, which is not allowed):
        -- it is left out with one line in the log.
        Playlists = {
            christmas = { 'jingle-bells', 'silent-night', 'deck-the-halls', 'o-tannenbaum', 'we-wish-you', 'god-rest-ye', 'joy-to-the-world',
                'good-king-wenceslas', 'o-come-all-ye-faithful', 'first-noel', 'angels-we-have-heard' },
            newyear = { 'auld-lang-syne' },
        },
        -- Christmas radio: internet stations for PlayOnSpeakers({ list = 'radio' }). The first one that answers
        -- plays (for everybody the same station); one that does not answer is skipped, and when none does, our
        -- own carols play, so it is never silent. Name and address, nothing more.
        -- Checked 2026-12-24 (stations.md says where each one's terms are; these two publish the address for any
        -- player and state no limits): replace or add your own, name and address only. The station that plays is named
        -- in one short line to the players near it.
        Radio = {
            { name = 'Folk Alley Holiday', url = 'https://freshgrass.streamguys1.com/folkalley-holiday-128mp3' },
            { name = 'Maine Public Classical Holiday', url = 'https://playerservices.streamtheworld.com/api/livestream-redirect/MAINE_PUBLIC_CLASSICAL_HOLIDAY.mp3' },
            -- Ideastream allows personal, non-commercial use only: take these in only on a server that earns nothing.
            -- { name = 'Classical Christmas (Ideastream)', url = 'https://live.ideastream.org/wclvholiday-128' },
            -- { name = "Swingin' Sounds of the Season (Ideastream)", url = 'https://live.ideastream.org/jazzholiday-128' },
        },
        -- Shows that start with the resource, e.g. { list = 'christmas', shuffle = true, from = 17, to = 2 }.
        Autoplay = {},
    },
}
