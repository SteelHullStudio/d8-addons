-- d8-miners-chance settings.
-- Day8 copies this file to config.lua on first start: edit config.lua, not this file.

Config = {
    -- Chance in percent (0 - 100) on each qualifying mined block.
    ChancePercent = 5,

    -- Item to award (casinoCoin = Duke's Casino Token).
    RewardItem = 'casinoCoin',

    -- Random inclusive reward amount when triggered.
    MinAmount = 5,
    MaxAmount = 25,

    -- Block name prefixes (case-insensitive) that count as mining.
    BlockPrefixes = {
        'terrStone',
        'terrOre',
        'ore',
        'rockResource',
        'terrDesertGround',
    },

    -- Show a short notification when a player hits a bonus find.
    ShowNotification = true,
}
