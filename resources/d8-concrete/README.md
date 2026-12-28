# d8-concrete

<!-- links -->
**Page:** [d8-concrete on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/24-d8-concrete) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-concrete/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.156 or newer. Install: copy `resources/d8-concrete` from the download into your server folder, add `ensure d8-concrete` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-concrete/issues).
<!-- links -->

Concrete that has to dry, as it used to: poured concrete starts wet, dark and weak, and cures stage by stage.

- Placed, upgraded or built with d8-buildassist: it starts wet and dries over in-game time you choose.
- Rain slows it down, a finishing tool speeds it up. Hits it takes while it dries stay.
- You see it: wet concrete is dark and glossy with puddles, drying concrete has damp patches, cured concrete shows the
  block's own texture (Day8Core 0.7.181 or newer; an older one uses a paint of the game).
- A small text shows the stage, the percentage and the time left.
- The server keeps the queue: it survives restarts and holds thousands of blocks.

Needs Day8Core 0.7.163 or newer.

## Commands

| Command | What it does |
| --- | --- |
| `/finish` | finish the concrete you look at with a finishing tool |
| `/concrete` | what the block you look at is, and how far it has cured |

## Install

1. Put the folder in `resources/` on the server and add `ensure d8-concrete` to `day8.cfg`.
2. Restart the server, or type `ensure d8-concrete` in its console.

## Settings

On the first start Day8 makes `config.lua` from `config.default.lua`. Every setting is explained there. Change
`config.lua` and type `ensure d8-concrete` again; an update never touches it.
