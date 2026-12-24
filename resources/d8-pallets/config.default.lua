-- d8-pallets settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-pallets.AmountScale 0.5
-- The pallets are built when the server starts: restart the server after a change.

Config = {
    -- How much a pallet gives, times the amounts in content/pallet_data.lua (a full cement pallet: 20 - 30 cement).
    -- 0.5 = half, 2 = double. Never less than 1 of an item.
    AmountScale = 1,

    -- Kinds that stay plain decoration, by the middle part of their loot group name (feelPallets_<kind>_full):
    -- for example KindsOff = { 'laundry', 'tires' }. The kinds are listed in content/pallet_data.lua.
    KindsOff = {},

    -- Single blocks that stay plain decoration, by the game's block name: Keep = { 'palletBagBlankTileWhite' }
    Keep = {},

    -- true = a looted pallet disappears once it is empty. false = it stays and can be broken for the normal harvest.
    DestroyWhenEmpty = false,

    -- When the older lootable pallets mod already runs on this server (in its Mods folder or as a resource),
    -- d8-pallets changes nothing. false = d8-pallets always makes the pallets lootable.
    SkipWhenOlderModRuns = true,
}
