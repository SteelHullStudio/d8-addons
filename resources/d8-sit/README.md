# d8-sit

<!-- links -->
**Page:** [d8-sit on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/9-d8-sit) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-sit/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.189 or newer. Install: copy `resources/d8-sit` from the download into your server folder, add `ensure d8-sit` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-sit/issues).
<!-- links -->

Sit or lie down on any vanilla or modded chair, bench, stool, sofa or bed.

- The furniture is measured in the game: the height of the seat, which way it faces, each seat of a sofa, the length of
  a bed and the end with the pillow.
- Real sitting and lying poses that everybody around you sees (Day8Core 0.7.188 or newer; an older one seats you crouched).
- The server decides who sits where, so two players never share a seat.

## Commands

| Command | What it does |
| --- | --- |
| `G` | sit on what you look at, or stand up (players can change the key) |
| `/sit`, `/lie`, `/stand` | the same as commands |

## Install

1. Put the folder in `resources/` on the server and add `ensure d8-sit` to `day8.cfg`.
2. Restart the server, or type `ensure d8-sit` in its console.

## Settings

On the first start Day8 makes `config.lua` from `config.default.lua`. Every setting is explained there. Change
`config.lua` and type `ensure d8-sit` again; an update never touches it.
