# d8-starterkit

<!-- links -->
**Page:** [d8-starterkit on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/35-d8-starterkit) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-starterkit/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-starterkit` from the download into your server folder, add `ensure d8-starterkit` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-starterkit/issues).
<!-- links -->

New characters pick a class. Next to the game's own start items they get **Choose Your Class**; in the crafting menu it becomes one of 15 class packs (Hunter, Builder, Rifleman, Veteran, Thief, Gunslinger, Miner, Survivor, Medic, Mechanic, Engineer, Farmer, Demolitionist, Machine Gunner, Assassin). Every pack has the basics (land claim block, bedroll, stone axe, water, food, bandages, 30 wood) and a kit worth about 5000 Dukes, so no class starts ahead. Names and descriptions are in the game's 14 languages.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-starterkit` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

## Config
On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
Every setting is explained in `config.default.lua`.

| Key | Default | Meaning |
| --- | --- | --- |
| `GiveOnNewCharacter` | `true` | new characters get Choose Your Class (every survival mode) |
| `Texts` | `{}` | any text by its key, e.g. the chooser's description after removing classes |
| `ChooserIcon`, `ChooserTint` | `'bookArmoredUp'`, `''` | its icon: a game item icon and a tint |
| `Classes` | the 15 packs | per class: `key`, `icon`, `tint`, `items`; for a class you add also `name` and `description` |
| `SkipWhenOlderModRuns` | `true` | change nothing when the classic starter kit mod runs |

Remove a class from `Classes` to leave it out, change its `items`, or add your own:
```lua
{ key = 'Cook', icon = 'foodBaconAndEggs', tint = 'aa8844', name = 'Starter Pack: Cook',
  description = 'A pan, bacon and eggs.', items = { { 'foodBaconAndEggs', 5 }, { 'toolCookingPot', 1 } } },
```
The items keep the classic mod's names (`FeelChooseCharacter`, `FeelCharacter<key>`), so a world that ran it keeps its
packs. The icons are the game's own item icons, tinted per class: the resource ships no images.
