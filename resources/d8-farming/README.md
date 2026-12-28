# d8-farming

<!-- links -->
**Page:** [d8-farming on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-farming` from the download into your server folder, add `ensure d8-farming` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Indoor farming for Day8. A seed planted in a farm plot under a roof becomes a grow tray's plant: it grows from
light, water, food and warmth instead of the sun. Good care gives a better harvest; neglect slows it down, makes it
sick and in the end kills it. A dew collector with power waters the trays around it by itself.

Pure Lua on Day8Core 0.7.214 or newer; the pump reaches the water in a dew collector with Day8Core 0.7.243 or newer
(on an older core the tray page says so, and everything else works). The trays, seeds, stages, lamps and the tank
are the game's own blocks. One content script changes the game data: see "Planting in the dark" below.

## For the player

1. **A tray**: place a farm plot inside a building (a roof above it) and plant a seed on it the game's way, also in a
   room without windows.
2. **Look at it**: the prompt says what it needs most ("Corn: thirsty"). Press the use key for the tray page.
3. **The page** shows each need as a word and a tip: water, food, light, warmth, health; when it will be ripe; how
   good the harvest will be; whether a pump waters it. Buttons: water, feed, treat, pull up.
4. **Light**: a lit lamp at most 3 blocks above it (or next to it). A spotlight is a full grow lamp (and has a
   cheaper workbench recipe); a ceiling light gives three quarters. Lamps need power and give some warmth.
5. **Care**: water with jars or buckets of water (the empty one comes back), food with rotting flesh or nitrate powder.
   A thirsty, hungry, cold or hot plant grows slower and can get leaf rot; aloe cream or herbal antibiotics cure it.
   Too long without care and it dies (the game's dead plant).
6. **Harvest** the game's way: hit the ripe plant. Good care adds crops: Great gives one and a half times, Perfect
   twice the game's yield. Only the player who harvests gets that; a zombie or an explosion that breaks a ripe plant
   gives nobody a bonus.
7. **Automatic**: a dew collector within 6 m of a tray is its water tank. With power it pumps: it takes water jars
   from the collector (it makes them itself; empty jars do not go back in, `Pump.EmptiesBack`) and keeps the trays wet. On servers with a Day8 power grid (for
   example orp-power) the pump links itself to the nearest relay, generator, battery or switch within 12 m.

## How it works

- The server decides everything. A plant is computed from the time that passed only when it is due (its next
  stage, when it runs dry, when it could die, at the latest every 6 in-game hours) or when somebody looks at it.
  There is no loop over all trays.
- 1000 trays (the bench in `tests/stub_test.lua`, with the game growing the blocks by itself and being set back):
  0.11 ms a server tick on average (the stub world included), 39 kB garbage a tick, saving
  all 1.3 ms, 137 kB of KVP, start 13 ms.
- Plants are saved in KVP per square of 64 m and survive restarts and `ensure`. A plant whose block is gone (broken
  while the resource was stopped) is dropped at its first look; a plant in an unloaded chunk waits and catches up.
- The game would grow the plant blocks by itself (one stage every 63 minutes of its own crop time); the computed stage
  wins and is set back. With poor care that happens about once per stage interval of the game per plant: one block
  change, no loop.

## Planting in the dark

The game only lets a seed be planted where the sun light above it is at least 8 (except mushrooms), and only grows
it there. `content/indoor.lua` sets that limit to 0 for the growing stages of every crop in `Config.Crops` (crops of
block packs included; a block the game does not have only gives a line in the server log). What that means:

- Every seed of those crops on a farm plot under a roof is a tray plant of d8-farming, with its needs and care.
- A seed a player plants under a roof that is not on a tray would grow in the dark by the game's own rules. With
  `RefuseOtherIndoorSeeds = true` (default) it is taken away and goes back to the player.
- Outside, the game's own farming stays as it was, except that those crops also grow at night: the game no longer
  waits for daylight between stages.
- `PlantInDark = false` leaves the game data as it is: then trays only work where sun comes in (a window or an open
  door), as in the game. A change needs a server restart.

## Configuration

Copy `config.default.lua` to `config.lua` and change what you like. Every number, crop, lamp, item, recipe and text
is there: growth speed, how fast water and food run out, damage and sickness, quality tiers and yields, lamps and
their light and heat, indoor temperature, the pump's reach and power, the prompts and the page's words.

### Example: add a crop

Any plant that has stage blocks works, also one from a modded block pack. Add it to `Config.Crops`:

```lua
Config.Crops.tomato = {
    label   = 'Tomato',
    stages  = { 'plantedTomato1', 'plantedTomato2', 'plantedTomato3HarvestPlayer' },  -- seed, growing, ripe
    dead    = 'plantShrubDead',      -- shown when it dies
    harvest = 'foodCropTomato',      -- what the game drops; the bonus for good care is given in this item
    yield   = 2,                     -- what the game gives on harvest
    days    = 2,                     -- in-game days from seed to ripe with perfect care
    water   = 2,                     -- water units a day
    food    = 0.3,                   -- food used a day (0..1)
    light   = 0.8,                   -- light it wants (0..1); low for mushrooms
    temp    = { 14, 30 },            -- grows best between these °C
}
```

## For other scripts

Exports (`local f = exports['d8-farming']`): `GetPlant(key)`, `GetPlants(center, radius)`, `Water(key, units)`,
`Feed(key, amount)`, `Cure(key)`, `Plant(x, y, z, cropId, source)`, `Count()`, `GetTanks()`. A key is the plant's
block position `'x_y_z'`.

```lua
local f = exports['d8-farming']
local plant = f.GetPlant(f, '120_61_-40')
if plant and not plant.ripe then f.Water(f, '120_61_-40', 2) end
```

Server events: `d8-farming:planted (key, crop, source)`, `d8-farming:stage (key, crop, stage)`,
`d8-farming:sick (key, crop)`, `d8-farming:died (key, crop, cause)`,
`d8-farming:harvested (key, crop, source, quality, yield, bonus)`, `d8-farming:watered (key, units, 'pump'|'hand', source)`,
`d8-farming:fed (key, item, source)`, `d8-farming:cured (key, source)`, `d8-farming:pulled (key, source)`,
`d8-farming:tank (key, added)`. A job script can pay per harvest from `d8-farming:harvested`.

## Tests

```bash
luajit resources/d8-farming/tests/stub_test.lua
FARM_BENCH=1 luajit resources/d8-farming/tests/stub_test.lua
```

The page has a preview: open `html/index.html?preview` through a local web server.

## Later (0.2.0)

Seed breeding, trays and lamps of our own, heaters and coolers, humidity, pests, sprinklers, an overview of a whole
farm, harvest from the page, rain tanks.
