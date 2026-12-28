# d8-tv

<!-- links -->
**Page:** [d8-tv on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/22-d8-tv) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-tv/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.156 or newer. Install: copy `resources/d8-tv` from the download into your server folder, add `ensure d8-tv` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-tv/issues).
<!-- links -->

TVs that work. Every TV block of the game shows a live screen in the world, fitted exactly to the glass, and everybody
who looks at it sees the same channel and the same slide.

- A remote with on and off, channels, slides and volume: look at a TV and press `J`.
- Channels: a clock with a news ticker, a slideshow of pictures, and server information. A channel is a page in this
  resource, so you can add your own; a channel can have sound.
- All vanilla TVs are measured per model, however they are placed. Modded TVs are found by name, and you can add their
  measures. The game's monitors and laptops can show channels too.
- Owner only or open to anyone, in the settings.

Needs Day8Core 0.7.159 or newer; the exact fit on the glass needs 0.7.167.

## Commands

| Command | What it does |
| --- | --- |
| `J` | open the remote of the TV you look at (players can change the key) |
| `/tv` | the same |
| `/tvscreens` | TV screens on or off, for yourself |
| `/tvblock` | the name of the block you look at, for the settings |

## Install

1. Put the folder in `resources/` on the server and add `ensure d8-tv` to `day8.cfg`.
2. Restart the server, or type `ensure d8-tv` in its console.

## Settings

On the first start Day8 makes `config.lua` from `config.default.lua`. Every setting is explained there. Change
`config.lua` and type `ensure d8-tv` again; an update never touches it.
