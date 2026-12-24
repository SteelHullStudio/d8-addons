# d8-autoroof

A roof over your building in one go. Look at one of its walls and press **L** (or type `/roof`): the walls are
followed by themselves, also around an L, a T or a courtyard, and a menu opens:

- **Kind**: flat, shed, gable, hip or pyramid (or kinds of your own, see below)
- **Pitch**: 45 degrees, steep, or low (stepped)
- **Overhang**: 0 to 3 blocks past the walls
- **Material** (wood, cobblestone, concrete, steel, brick, corrugated metal, frame) and **shapes** (ramps, or plain blocks)
- **Gable ends closed** or open, **supports under the slopes**, **courtyards open** or roofed, the **ridge**
  direction and the **low side** of a shed (by default the wall you point at)

Every change shows the roof in the world before anything is built: green is built, red is left out (a land claim,
a protected area, a block already standing there), orange would probably fall. The menu says how many blocks it
takes, what that costs, what you have and what you lack. **Build** pays at once and builds a few blocks per tick;
**Undo** takes the roof down again (for 10 minutes) and gives the material back.

The game's rules stay: d8-buildassist does the building, with its land claim and protection checks and its
payment. Nothing that stands is overwritten. Admins with `d8buildassist.creative` build for free, as with
d8-buildassist itself.

Needs **d8-buildassist 0.1.7** or newer, and Day8Core 0.7.206 or newer (stable 0.7.214 is fine).

## What it does, step by step

1. From the block you point at, up to the top of that wall; then along all wall tops at that height (inner walls
   and the ring around a courtyard too).
2. What the walls enclose is roofed. An open area behind two walls (a yard inside the building) of at least
   `CourtyardMinCells` cells stays open; a small closed room in the middle is roofed. Switch courtyards off in the
   menu to roof everything.
3. Per column the kind of roof says how many layers up the roof is; the shape of each block follows from its
   neighbours: a slope towards the higher side, an outer corner at a hip, an inner corner where two wings meet, a cap
   on the ridge, fills below (gable ends, steep steps, the supports).
4. Stability is estimated the way the game counts it: what rests on a wall top holds, each block sideways holds one
   less (15 steps by default). Without the supports under the slopes a pitched roof mostly floats; a very wide flat
   roof sags in the middle. The preview shows it in orange; `Stability.Refuse = true` does not build such a roof.

All of this is in `shared/roof.lua`: plain functions without natives, for other scripts to use.

## Config

Copy `config.default.lua` to `config.lua`; anything left out keeps its default.

| Key | Default | Meaning |
| --- | --- | --- |
| `Key`, `Command` | `'L'`, `'roof'` | the default key (players change it in the game's Controls, Day8 tab) and the chat command; `false` switches either off |
| `Ace` | `false` | only players with this permission may roof |
| `MaxDistance` | `8` | how far the wall you point at may be |
| `MaxWallHeight`, `MaxSize`, `MaxWallCells` | `32`, `48`, `2000` | how far the walls are followed |
| `MaxRoofBlocks`, `MaxLayers`, `MaxOverhang` | `1500`, `24`, `3` | how big a roof may be |
| `PerTick`, `TickMs`, `UndoSeconds` | `8`, `100`, `600` | building speed and how long undo works |
| `CourtyardMinCells` | `16` | the smallest courtyard left open |
| `Stability` | `{ Warn = true, Max = 15, Step = 1, Refuse = false }` | the estimate |
| `Kinds`, `Pitches`, `Materials`, `ShapeSets` | see the file | what the menu offers |
| `Facing`, `CornerFacing` | `n=0 e=1 s=2 w=3`, `ne=0 ...` | the block rotation of a slope or corner per side |
| `Defaults` | gable, 45 degrees, overhang 1, wood, ramps | what the menu starts with |
| `Colors`, `Texts` | | the preview colours and every text |

## A kind of roof of your own

In `config.lua`, a kind with a height function: per column the number of layers. `ctx.edge["x,z"]` is the steps
from the eaves, `ctx.run(x, z, 'x' | 'z')` the cells before and after along an axis, `ctx.info` the menu's choices.

```lua
-- A mansard: steep for two layers from the eaves, then flat.
table.insert(Config.Kinds, { id = 'mansard', label = 'Mansard', height = function(x, z, ctx)
    local d = ctx.edge[x .. ',' .. z] or 0
    return math.min(d, 2) * 2
end })
```

Or from another resource, with one of the built-in measures (`none`, `side`, `ridge`, `edge`, `center`):

```lua
local roof = exports['d8-autoroof']
roof:AddKind({ id = 'tent', label = 'Tent', distance = 'center' })
```

## For other scripts

Server exports:

| Export | |
| --- | --- |
| `GetKinds()` | `{ { id, label } }` |
| `AddKind(kind)`, `RemoveKind(id)` | a kind from another resource (`id`, `label`, `distance` or `height`, `flat`) |
| `Build(source, req)` | builds for a player: `req = { x, y, z (the wall), kind, pitch, overhang, material, shapes, fillEnds, underlay, courtyards, ridge, low }`; `true` or `nil, why` |
| `Undo(source)` | takes that player's last roof down |

Server events: `d8-autoroof:started (source, { blocks, kind, material })`, `d8-autoroof:built (source, { count,
planned, skipped })`, `d8-autoroof:undone (source, { count, kept })`.

```lua
AddEventHandler('d8-autoroof:built', function(source, info)
    print(('player %d roofed a house with %d blocks'):format(source, info.count))
end)
```

d8-buildassist's exports `PlanCells`, `BuildCells` and `Undo` do the checking, paying and building; any resource
can use them for blocks of its own (see its README).

## Not yet seen in the game

The rotations of slopes and corners (`Facing`, `CornerFacing`) and which corner shape fits a hip best are set from
the game's shape list, not checked on screen; if a roof faces the wrong way, turn them in the config.
