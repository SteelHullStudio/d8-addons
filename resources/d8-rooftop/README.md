# d8-rooftop

<!-- links -->
**Page:** [d8-rooftop on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/32-d8-rooftop) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-rooftop/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-rooftop` from the download into your server folder, add `ensure d8-rooftop` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-rooftop/issues).
<!-- links -->

Craft the game's chimneys (cap, large, large with smoke) and satellite dishes (large, small on a wall, small on a floor) at the workbench, to finish a roof. They are the game's own blocks, which it never lets you craft.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-rooftop` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

## Config
On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
Every setting is explained in `config.default.lua`.

| Key | Default | Meaning |
| --- | --- | --- |
| `Chimneys` | `true` | the three chimneys can be crafted |
| `Satellites` | `true` | the three satellite dishes can be crafted |
| `CraftArea` | `'workbench'` | where; `''` = the backpack |
| `Recipes` | electrical parts, forged iron, glue | the cost of each block, `{ item, count }` pairs |
| `SkipWhenOlderModRuns` | `true` | leave a part to the classic chimney or satellite mod when it runs |
