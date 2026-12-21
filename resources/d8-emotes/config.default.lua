-- d8-emotes default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- JSON files inside this resource that define available emotes.
    -- Add extra pack files here and list them in resource.lua under files {}.
    EmoteFiles = {
        'data/emotes.json',
    },

    -- Key that toggles the emote menu (players can rebind it in key settings).
    -- F2 is unused by 7 Days to Die 3.5 defaults (F4 is bound to Fullscreen).
    MenuKey = 'F2',

    -- Key that cancels the currently playing emote (unused on foot in 7DTD 3.5).
    CancelKey = 'X',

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

    -- Cancel the active emote when the player jumps (detected via vertical lift).
    CancelOnJump = true,

    -- Cancel the active emote when the player uses an item or triggers cancel.
    CancelOnAttack = true,

    -- Horizontal movement distance (metres) before a full-body emote cancels.
    WalkCancelDistance = 0.4,

    -- Horizontal movement speed (metres/sec) before a full-body emote cancels.
    WalkCancelSpeed = 0.8,

    -- Vertical displacement (metres) before an emote cancels on jump.
    JumpCancelHeight = 0.35,

    -- Blend times (seconds) into and out of an emote; nil uses each clip's own (0.25 to 0.6 s).
    DefaultBlendIn = nil,
    DefaultBlendOut = nil,
}
