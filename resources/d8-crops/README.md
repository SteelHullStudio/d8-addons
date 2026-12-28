# d8-crops

<!-- links -->
**Page:** [d8-crops on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/11-d8-crops) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-crops/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.156 or newer. Install: copy `resources/d8-crops` from the download into your server folder, add `ensure d8-crops` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-crops/issues).
<!-- links -->

![A card with the growth of the crop you look at](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-crops.jpg)

How far a crop has grown, its stage and the time left, for the game's crops and modded ones, in a small card when you look at a plant.

## What you get

- Look at a plant from close by to see its stage, how far it has grown and the time left.
- Works with the game's crops and with modded ones.
- `/crophud` hides the card or shows it again.

## Install

1. Download the Day8 Addons pack from [Nexus Mods](https://www.nexusmods.com/7daystodie/mods/3126), or only `d8-crops-<version>.zip` from the [releases](https://github.com/SteelHullStudio/d8-crops/releases).
2. Unzip into the server folder (with the pack, you only need `resources/d8-crops`).
3. Add `ensure d8-crops` to `day8.cfg` and restart the server.

Needs Day8Core 0.7.156 or newer. To change settings, copy `config.default.lua` to `config.lua`.

## For developers: SetSpotlight (films and showcases)

Client export, the same in every d8 screen the showcase film shows (d8-minimap, d8-radar, d8-weight, d8-crops, d8-map,
d8-buildassist, d8-autosort, d8-doors):

```lua
local e = exports['d8-crops']
e.SetSpotlight(e, { place = 'center', scale = 2, safe = { top = 0.12, bottom = 0.12, side = 0.04 },
    by = GetCurrentResourceName() })
-- ... film the screen ...
e.SetSpotlight(e, nil)   -- back to the player's own place and size
```

- `place`: `center` (the middle of the safe frame, at most `scale` times larger, never past it), `lift` (where it is,
  raised above the frame's bottom edge) or `frame` (a full-screen page inside the frame). Without `place`, this
  resource uses `center`.
- `safe`: the part of the screen kept free at the top, the bottom and the sides (the film's bars are 9.5% high).
- Nothing is saved: the player's own position and size stay as they set them. When the resource named in `by` stops
  or restarts, the screen goes back by itself.
- d8-tour uses it for every stop whose subject is a screen (`spotlight = { resource = 'd8-crops' }`); see its README.
