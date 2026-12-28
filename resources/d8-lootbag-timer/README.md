# d8-lootbag-timer

<!-- links -->
**Page:** [d8-lootbag-timer on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-lootbag-timer` from the download into your server folder, add `ensure d8-lootbag-timer` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Extends how long the loot bags of zombies stay on the ground before despawning.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `StaySeconds` (default `10800`, 3 hours; range `60` to `86400`): seconds before a zombie loot bag despawns (the game itself: `3600`).
- `Classes`: entity classes whose `TimeStayAfterDeath` property is updated.
