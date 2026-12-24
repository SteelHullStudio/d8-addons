-- d8-sleep settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-sleep.SleepShare 0.5
-- Changes take effect after `day8 restart d8-sleep`.

Config = {
    -- When a player may lie down to sleep: from SleepFrom (hour, 0-23) until SleepUntil (the night wraps
    -- past midnight). The game's own night with the default 18 hours of daylight is 22:00 to 04:00.
    SleepFrom = 21,
    SleepUntil = 4,

    -- The time everyone wakes up at, on the next morning.
    WakeHour = 6,
    WakeMinute = 0,

    -- The share of the players in the world that must sleep: 0.5 = half of them (rounded up), 1 = everyone.
    -- Alone you are always the whole share, so the night passes at once.
    SleepShare = 0.5,

    -- Players who are not counted: held players (a character screen), and players who joined less than this many
    -- seconds ago (they are still loading in).
    IgnoreJoinedSeconds = 30,

    -- Blocks: true = nobody can skip while a blood moon runs or on the evening of a blood moon day.
    BlockOnBloodMoon = true,

    -- Blocks: a player cannot lie down, and is woken, with an enemy this close (metres; 0 = never).
    EnemyRadius = 12,
    -- Which kinds count as enemies: 'zombie', 'animal' (also deer and chickens), 'npc'.
    EnemyKinds = { 'zombie' },

    -- Only your own bed: a bed or bedroll placed by someone else (since d8-sleep runs) is theirs. Beds placed
    -- before d8-sleep ran, and beds of the world (POIs), belong to everyone.
    OwnBedOnly = true,

    -- Which blocks are beds: the game's beds and bedrolls start with these names (any colour); add your own.
    BedPrefixes = { 'bedroll', 'bed02', 'bunkBed' },
    ExtraBeds = {},

    -- How long the use key is held to lie down (milliseconds), and how far a bed may be (metres).
    HoldMs = 1200,
    MaxDistance = 3,

    -- Lie down on the bed while asleep (shown to everyone around).
    LieDown = true,

    -- The fade when the night passes (milliseconds): to black, and back to the morning.
    FadeOutMs = 1500,
    FadeInMs = 1500,

    -- Admins and players with this permission may use /skipnight (any time at night, nobody needs to sleep).
    -- false = /skipnight is switched off.
    SkipCommand = 'skipnight',
    SkipAce = 'd8sleep.skipnight',

    -- The texts players see. {sleeping}, {needed}, {players}, {reason} and {time} are filled in.
    Texts = {
        Prompt = 'Hold {key} to sleep',
        GetUp = 'Hold {key} to get up',
        Counter = '{sleeping} of {needed} asleep',
        Alone = 'Sleeping...',
        NotNight = 'You can only sleep at night.',
        BloodMoon = 'The blood moon is coming: no sleep tonight.',
        Enemies = 'You cannot sleep with enemies nearby.',
        NotYourBed = 'This is not your bed.',
        TooFar = 'Get closer to the bed.',
        Blocked = 'You cannot sleep now: {reason}',
        Woken = 'You were woken up.',
        Skipped = 'Good morning. It is {time}.',
        SkippedBy = 'An admin skipped the night.',
    },
}
