# d8-wildlife

<!-- links -->
**Page:** [d8-wildlife on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/29-d8-wildlife) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-wildlife/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-wildlife` from the download into your server folder, add `ensure d8-wildlife` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-wildlife/issues).
<!-- links -->

Choose which animals your world has. One switch each in `config.lua`:

| Switch | What goes |
| --- | --- |
| `Bears` | bear, small bear, zombie bear |
| `Boars` | boar, zombie boar, Grace |
| `Dogs` | zombie dogs |
| `Snakes` | snakes |
| `Vultures` | zombie vultures; with `RadiatedVulturesOnly = true` only the radiated ones |
| `Wolves` | wolves, dire wolves, coyotes |
| `InsectSwarms` | the fly swarms Rancher zombies spit |
| `BeeSwarms` | the bees from honey in tree stumps and apiaries |

All are on by default: that is the classic all-in-one remove mod. Switch off what your world should keep.
Only the server needs it; players get it through Day8 and install nothing.

Requires Day8Core 0.7.206 or newer (stable 0.7.214 is fine).

## What happens to an animal that is switched off
- World spawns die the moment they spawn, unseen and unheard.
- Sleepers in POIs and Twitch events spawn a hostile chicken instead.
- The challenges for that animal ("kill 5 bears") also count hostile chickens, so they can still be finished.

It changes the same blocks, events and challenges as the classic remove mods, under the same names, so a world
keeps everything when it switches from those mods to d8-wildlife.

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-wildlife` to `resources.cfg`.
2. Restart the server. The animals are game data, built once at server start.

## Config

On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
A switch can also be set in `day8.cfg`: `d8-wildlife.Bears false`.

`SkipWhenOlderModRuns` (default `true`): when an older remove mod runs on the same server (in its `Mods` folder or as a
resource), d8-wildlife leaves its animals to it and patches nothing twice. With the all-in-one mod it does nothing at all.

## How it works

`content/wildlife.lua` reads the switches and has two helpers the other files use:
`D8Wildlife.On('Bears')` (switched on, and no older mod does it) and `D8Wildlife.Hide('animalBear')` (the entity class
change). Each animal has its own file in `content/` with its sleeper blocks, Twitch events and challenges as
`PatchXml` calls. To remove an animal from another mod, copy one of those files and add it to `content_scripts`.
