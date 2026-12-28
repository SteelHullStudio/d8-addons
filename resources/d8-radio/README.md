# d8-radio

<!-- links -->
**Page:** [d8-radio on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/21-d8-radio) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-radio/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.156 or newer. Install: copy `resources/d8-radio` from the download into your server folder, add `ensure d8-radio` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-radio/issues).
<!-- links -->

Radios that everyone nearby hears, in 3D and from the same moment.

- **Radio blocks:** look at a radio and press `U` for the tuner: station, on and off, volume.
- **Car radios** that ride along with the vehicle.
- **A walkman** for yourself, if the server allows it.
- **Shows on the game's speakers:** another resource can play a show on the game's speaker and loudspeaker blocks with
  `PlayOnSpeakers`; everybody hears the same moment, with a fade. Twelve carols and eight jingles of our own are included.
- Stations come from your settings: internet radio, or sound files in the resource. Playing radios survive a restart.
- Owner only or open to anyone, in the settings.

Needs Day8Core 0.7.159 or newer.

## Commands

| Command | What it does |
| --- | --- |
| `U`, `/radio` | open the tuner of the radio you look at, or of your car (players can change the key) |
| `/carradio` | the radio of the vehicle you are in |
| `/walkman` | your own stream |
| `/speakers` | shows on speakers on or off, for yourself |
| `/radioblock` | the name of the block you look at, for the settings |

## Install

1. Put the folder in `resources/` on the server and add `ensure d8-radio` to `day8.cfg`.
2. Restart the server, or type `ensure d8-radio` in its console.

## Settings

On the first start Day8 makes `config.lua` from `config.default.lua`. Every setting is explained there. Change
`config.lua` and type `ensure d8-radio` again; an update never touches it.
