# d8-lootbags

<!-- links -->
**Page:** [d8-lootbags on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/30-d8-lootbags) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-lootbags/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-lootbags` from the download into your server folder, add `ensure d8-lootbags` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-lootbags/issues).
<!-- links -->

Zombies drop a loot bag more often: 25 % of the time instead of the game's 4 to 10 %, or the percentage you set.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-lootbags` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

## Config
On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
Every setting is explained in `config.default.lua`.

| Key | Default | Meaning |
| --- | --- | --- |
| `LootBagPercent` | `25` | chance in percent that a zombie drops a bag (0 - 100) |
| `NameContains` | `{ 'zombie', 'Radiated', 'Feral' }` | entity classes whose name contains one of these |
| `Extra` | `{ 'zombieWightFeral' }` | more classes by exact name |
| `SkipWhenOlderModRuns` | `true` | change nothing when the classic loot bag mod (any of its files) runs |

`day8.cfg` works too: `d8-lootbags.LootBagPercent 15`. Only classes that have a loot bag chance of their own change.
