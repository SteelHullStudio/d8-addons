# d8-vending

The vending machines in towns sell their own kind of goods: juices and teas from the drinks machine, energy drinks from the energy machine, water from the water machine. They restock every day. The snack machines keep the game's own food, and machines players place are never touched.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-vending` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

## Config
On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
Every setting is explained in `config.default.lua`.

| Key | Default | Meaning |
| --- | --- | --- |
| `RestockDays` | `1` | in-game days until a machine is filled again |
| `PriceMarkup` | `3` | price as a multiple of the item's value |
| `Machines` | JuiceTea, Energy, Water | per kind: trader `id`, the machine `blocks`, how many items at once (`stock`), and the `items` |
| `SkipWhenOlderModRuns` | `true` | change nothing when the classic themed vending mod runs |

Add a kind by adding a table to `Machines` with a free id (0 - 255) and the blocks that should sell it. Keep an id once
a world runs: placed machines remember it. The stock groups are called `feelVending<Kind>`, the names of the classic
mod, so a world that ran it keeps them.
