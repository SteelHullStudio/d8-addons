# d8-pallets

Pallets, bags, brick stacks, lumber, pipes, tyre stacks and other piles of goods in towns and on building sites become loot containers: open one and you get what it shows. Cement from cement bags, wood from lumber, pipes from a pipe stack. You can still break the block afterwards for the normal harvest. 212 of the game's blocks, with their own models, so nothing looks different until you open one.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-pallets` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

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
