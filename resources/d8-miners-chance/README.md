# d8-miners-chance

Gives players a configurable chance (default 5%) to find extra Duke's Casino Tokens while mining stone and ore blocks.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `ChancePercent` (default `5`): percentage chance per mined block.
- `RewardItem` (default `'casinoCoin'`): item name granted.
- `MinAmount` / `MaxAmount` (default `5` to `25`): amount range per proc.
- `BlockPrefixes`: list of block name prefixes that trigger the roll.
- `ShowNotification` (default `true`): displays a short notice when triggered.
