# d8-pallets

<!-- links -->
**Page:** [d8-pallets on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/34-d8-pallets) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-pallets/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-pallets` from the download into your server folder, add `ensure d8-pallets` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-pallets/issues).
<!-- links -->

Pallets, bags, brick stacks, lumber, pipes, tyre stacks and other piles of goods in towns and on building sites become loot containers: open one and you get what it shows. Cement from cement bags, wood from lumber, pipes from a pipe stack. You can still break the block afterwards for the normal harvest. 212 of the game's blocks, with their own models, so nothing looks different until you open one.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-pallets` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

## Before you take it off a server
**Do not take this resource off a world you want to keep.** The game cannot handle a world in which looted pallets are
suddenly ordinary blocks again: it damages that world when it saves, and putting the resource back does not repair it. The
same goes for kinds or blocks you switch off later with `KindsOff` or `Keep`: choose those before the first start. The
classic Feel - Lootable Pallets mod may take its place at any time, it uses the same blocks.

## Config
On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
Every setting is explained in `config.default.lua`.

| Key | Default | Meaning |
| --- | --- | --- |
| `AmountScale` | `1` | how much a pallet gives, times the amounts in `content/pallet_data.lua` |
| `KindsOff` | `{}` | kinds that stay decoration, e.g. `{ 'laundry', 'tires' }` |
| `Keep` | `{}` | single blocks that stay decoration, by block name |
| `DestroyWhenEmpty` | `false` | a looted pallet disappears once it is empty |
| `SkipWhenOlderModRuns` | `true` | change nothing when the classic lootable pallets mod runs |

The blocks keep their names and the loot groups the names of the classic mod (`feelPallets_<kind>_<size>`), so a world
that ran it keeps its containers. `content/pallet_data.lua` lists every block with its groups: change amounts there.
