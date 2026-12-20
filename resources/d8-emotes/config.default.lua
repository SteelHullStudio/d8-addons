-- d8-emotes default configuration.
-- Copy to config.lua in this folder to customize without editing defaults.

Config = {
    -- JSON files inside this resource that define available emotes.
    -- Add extra pack files here and list them in resource.lua under files {}.
    EmoteFiles = {
        'data/emotes.json',
    },

    -- Key that toggles the emote menu (players can rebind it in key settings).
    MenuKey = 'F4',

    -- Key that cancels the currently playing emote.
    CancelKey = 'X',

    -- Default keybinds for the 6 favourite emote slots (players can rebind them).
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

    -- Cancel the active emote when the player walks (W/A/S/D or position shift).
    CancelOnWalk = true,

    -- Keep upper-body emotes playing while the player walks.
    AllowUpperBodyWalk = true,

    -- Cancel the active emote when the player jumps (Space).
    CancelOnJump = true,

    -- Cancel the active emote when the player attacks (mouse left/right).
    CancelOnAttack = true,

    -- Movement distance (metres) before a full-body emote cancels automatically.
    WalkCancelDistance = 0.4,

    -- Default animation blend times (seconds) passed to PlayAnimation / StopAnimation.
    DefaultBlendIn = 0.2,
    DefaultBlendOut = 0.2,
}
