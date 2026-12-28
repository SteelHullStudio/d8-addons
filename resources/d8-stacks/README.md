# d8-stacks

<!-- links -->
**Page:** [d8-stacks on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/28-d8-stacks) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-stacks/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-stacks` from the download into your server folder, add `ensure d8-stacks` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-stacks/issues).
<!-- links -->

Bigger stacks for every item and block: the game's own stack size times a number you choose, up to 65535,
the most the game can save. Only the server needs it; players get it through Day8 and install nothing.

The defaults do what the classic x30000 stack mod did: ammo, resources and blocks stack to 65535, and single
items such as tools stack to 30000. It uses the same item and block names as the game, so a world keeps
everything when it switches from that mod to d8-stacks.

Requires Day8Core 0.7.206 or newer (stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-stacks` to `resources.cfg`.
2. Restart the server. Stack sizes are game data, built once at server start.

## Config

On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.

| Key | Default | Meaning |
| --- | --- | --- |
| `Multiplier` | `30000` | every stack is the game's own size times this; `1` = the game's own |
| `Max` | `65535` | the largest stack, whatever the multiplier gives (at most 65535) |
| `Items` | `{}` | exact sizes for single items: `{ resourceWood = 5000 }`; they win over `Multiplier` and `Max` |
| `Blocks` | `{}` | the same for blocks: `{ cobblestoneShapes = 1000 }` |
| `Keep` | `{}` | items and blocks that keep the game's own size: `{ 'meleeToolRepairT3Nailgun' }` |
| `SkipWhenOlderModRuns` | `true` | leave the stacks to an older stack mod when one runs on the same server |

A top-level number or switch can also be set in `day8.cfg`: `d8-stacks.Multiplier 100`.

The game's world option "Stack Size" caps stacks at 30000 when it is not 100 %. On such a world set `Max = 30000`,
or the forge can stop with a bigger stack in it.

## With an older stack mod

When the classic stack mod is in the server's `Mods` folder (any multiplier) or its Day8 resource runs,
d8-stacks changes nothing, so no stack is set twice. Remove one of the two.

## How it works

`content/game_stacks.lua` lists the game's own size of every item and block that sets one (game 3.5).
`content/stacks.lua` reads `Config` and calls `EditItem` / `EditBlock` with the new `Stacknumber`; an item at its own
size is left alone, so `Multiplier = 1` patches nothing. Items from other mods can be given a size in `Items`.
