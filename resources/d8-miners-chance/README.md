# d8-miners-chance

<!-- links -->
**Page:** [d8-miners-chance on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-miners-chance` from the download into your server folder, add `ensure d8-miners-chance` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Gives players a configurable chance (default 5%) to find extra Duke's Casino Tokens while mining stone and ore blocks.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `ChancePercent` (default `5`): percentage chance per mined block.
- `RewardItem` (default `'casinoCoin'`): item name granted.
- `MinAmount` / `MaxAmount` (default `5` to `25`): amount range per proc.
- `BlockPrefixes`: list of block name prefixes that trigger the roll.
- `ShowNotification` (default `true`): displays a short notice when triggered.
