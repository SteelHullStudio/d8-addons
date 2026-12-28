# d8-buildassist

<!-- links -->
**Page:** [d8-buildassist on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/25-d8-buildassist) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.156 or newer. Install: copy `resources/d8-buildassist` from the download into your server folder, add `ensure d8-buildassist` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Server-checked build helpers: repeat a block along a line, fill an area, upgrade or rotate a selection and undo, paid like the game does.

Settings are in `config.default.lua`; copy it to `config.lua` to change them.

## For films and showcases: SetSpotlight

Client export, the same in every d8 screen the showcase film shows (d8-minimap, d8-radar, d8-weight, d8-crops, d8-map,
d8-buildassist, d8-autosort, d8-doors):

```lua
local e = exports['d8-buildassist']
e.SetSpotlight(e, { place = 'lift', scale = 2, safe = { top = 0.12, bottom = 0.12, side = 0.04 },
    by = GetCurrentResourceName() })
-- ... film the screen ...
e.SetSpotlight(e, nil)   -- back to the player's own place and size
```

- `place`: `center` (the middle of the safe frame, at most `scale` times larger, never past it), `lift` (where it is,
  raised above the frame's bottom edge) or `frame` (a full-screen page inside the frame). Without `place`, this
  resource uses `lift`.
- `safe`: the part of the screen kept free at the top, the bottom and the sides (the film's bars are 9.5% high).
- Nothing is saved: the player's own position and size stay as they set them. When the resource named in `by` stops
  or restarts, the screen goes back by itself.
- d8-tour uses it for every stop whose subject is a screen (`spotlight = { resource = 'd8-buildassist' }`); see its README.

## For other resources: placing a list of blocks

Server exports, used by d8-autoroof. A list of cells `{ x, y, z, name, rotation }` is checked like an own action
(nothing standing is overwritten, land claims and protected areas, unknown blocks and blocks with storage left out),
paid all or nothing, built a few per tick and undone with the material back.

```lua
local ba = exports['d8-buildassist']
local cells = { { x = 10, y = 64, z = 20, name = 'woodShapes:cube' }, { x = 11, y = 64, z = 20, name = 'woodShapes:ramp', rotation = 1 } }
-- up to 128 cells: the answer at once
local plan = ba:PlanCells(source, cells, { reach = false })      -- { ok, count, skipped, costs, placeable }
-- longer lists: checked over several ticks; the answer comes as an event. A newer call with the same tag and
-- player replaces the one still running.
ba:PlanCellsAsync(source, cells, { reach = false, tag = 'my-resource' }, 'request-7')
AddEventHandler('d8-buildassist:cellsPlanned', function(src, id, plan) if id == 'request-7' then print(plan.count) end end)
-- building: planned over ticks, paid all or nothing, then a few blocks per tick
local ok, why = ba:BuildCells(source, cells, { reach = false, tag = 'my-resource', verb = 'Built', undoSeconds = 300, perTick = 8, tickMs = 100 })
-- later: ba:Undo(source); events d8-buildassist:cellsBuilt / cellsUndone / cellsFailed (source, tag, info)
```

A player who leaves while their blocks are being built: the rest is built to the end, and material for blocks that
could not be placed any more is kept and given back when they join again.

`MaxCellsPerCall`, `CellsPerTick` and `CellsTickMs` set the limits and the speed; `SyncMaxCells` (128) the longest
list `PlanCells` answers at once, `BudgetMs` (2) the planning time per server tick for all players together and
`MaxJobs` (3) how many players are planned in the same tick.
