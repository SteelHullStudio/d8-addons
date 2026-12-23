-- d8-emotes default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- JSON files inside this resource that define available emotes.
    -- Add extra pack files here and list them in resource.lua under files {}.
    EmoteFiles = {
        'data/emotes.json',
        'data/custom.json',
    },

    -- Key that toggles the emote menu (players can rebind it in key settings).
    -- F2 is unused by 7 Days to Die 3.5 defaults (F4 is bound to Fullscreen).
    MenuKey = 'F2',

    -- Key that cancels the currently playing emote (unused on foot in 7DTD 3.5).
    CancelKey = 'X',

    -- Emotes for two players (category Together): the nearest player within TogetherRange metres is asked and has
    -- TogetherAskSeconds to accept with AcceptKey (CancelKey says no).
    Together = true,
    TogetherRange = 3,
    TogetherAskSeconds = 12,
    AcceptKey = 'L',

    -- Zombies can do the emotes too: /zombies <emote> [metres] for admins and the ace d8-emotes.zombies, and exports for
    -- other resources. ZombieSeconds = how long a looping emote goes on.
    Zombies = true,
    ZombieSeconds = 30,

    -- Default keybinds for the 6 favourite emote slots (players can rebind them).
    -- NUMPAD1-6 are free in normal gameplay (NUMPAD1 is only used by Debug Mode free-cam).
    FavouriteKeys = {
        'NUMPAD1',
        'NUMPAD2',
        'NUMPAD3',
        'NUMPAD4',
        'NUMPAD5',
        'NUMPAD6',
    },

    -- Maximum number of favourite quick-slots per player (1..6).
    MaxFavouriteSlots = 6,

    -- Cancel the active emote when the player walks (detected via position/speed).
    CancelOnWalk = true,

    -- Keep upper-body emotes playing while the player walks.
    AllowUpperBodyWalk = true,

    -- Cancel the active emote when the player jumps (the jump key, a fall, or for a full-body emote any lift).
    CancelOnJump = true,

    -- Cancel the active emote when the player attacks, shoots, aims or uses an item.
    CancelOnAttack = true,

    -- Horizontal movement distance (metres) before a full-body emote cancels.
    WalkCancelDistance = 0.4,

    -- Horizontal movement speed (metres/sec) before a full-body emote cancels.
    WalkCancelSpeed = 0.8,

    -- Vertical displacement (metres) before a full-body emote cancels.
    JumpCancelHeight = 0.35,

    -- Third person while an emote plays, and back to first person after it.
    -- 'auto' = only for full-body emotes and emotes with a prop, true = every emote, false = never.
    ThirdPerson = 'auto',

    -- Put the held item away (to an empty toolbelt slot) while a full-body emote or one with a prop plays.
    PutItemAway = true,

    -- Sounds of the emotes (fart, burp, a slap, ...), how loud (0 to 1) and how far players hear them (metres).
    Sounds = true,
    SoundVolume = 0.7,
    SoundRange = 18,

    -- The drunk emotes blur and sway the screen of the player who does them (nobody else's).
    ScreenEffects = true,

    -- Allow emotes for players in a vehicle.
    AllowInVehicle = false,

    -- Blend times (seconds) into and out of an emote; nil uses each clip's own (0.25 to 0.6 s).
    DefaultBlendIn = nil,
    DefaultBlendOut = nil,
}
