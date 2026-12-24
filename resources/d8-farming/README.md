# d8-farming

Indoor farming for Day8. A seed planted in a farm plot under a roof becomes a grow tray's plant: it grows from
light, water, food and warmth instead of the sun. Good care gives a better harvest; neglect slows it down, makes it
sick and in the end kills it. A dew collector with power waters the trays around it by itself.

Pure Lua on Day8Core 0.7.214 or newer. No game files change: the trays, seeds, stages, lamps and the tank are the
game's own blocks.

## For the player

1. **A tray**: place a farm plot inside a building (a roof above it) and plant a seed on it the game's way.
2. **Look at it**: the prompt says what it needs most ("Corn: thirsty"). Press the use key for the tray page.
3. **The page** shows each need as a word and a tip: water, food, light, warmth, health; when it will be ripe; how
   good the harvest will be; whether a pump waters it. Buttons: water, feed, treat, pull up.
4. **Light**: a lit lamp at most 3 blocks above it (or next to it). A spotlight is a full grow lamp (and has a
   cheaper workbench recipe); a ceiling light gives three quarters. Lamps need power and give some warmth.
5. **Care**: water with jars or buckets of water (the empty one comes back), food with rotting flesh or nitrate powder.
   A thirsty, hungry, cold or hot plant grows slower and can get leaf rot; aloe cream or herbal antibiotics cure it.
   Too long without care and it dies (the game's dead plant).
6. **Harvest** with the game's use key as always. Good care adds crops: Great gives one and a half times, Perfect
   twice the game's yield.
7. **Automatic**: a dew collector within 6 m of a tray is its water tank. With power it pumps: it takes water jars
   from the collector, puts the empty jars back and keeps the trays wet. On servers with a Day8 power grid (for
   example orp-power) the pump links itself to the nearest relay, generator, battery or switch within 12 m.

## How it works

- The server decides everything. A plant is computed from the time that passed only when it is due (its next
  stage, when it runs dry, when it could die, at the latest every 6 in-game hours) or when somebody looks at it.
  There is no loop over all trays.
- 1000 trays (the bench in `tests/stub_test.lua`): 0.06 ms a server tick on average, 15 kB garbage a tick, saving
  all 1.3 ms, 137 kB of KVP, start 13 ms.
- Plants are saved in KVP per square of 64 m and survive restarts and `ensure`. A plant whose block is gone (broken
  while the resource was stopped) is dropped at its first look; a plant in an unloaded chunk waits and catches up.
- The game would grow the plant blocks by itself in sunlight; the computed stage wins and is set back.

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
