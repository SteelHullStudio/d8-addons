# d8-sit

Sit or lie down on the game's chairs, sofas, benches, booths, toilets, bathtubs and beds, and on modded ones. Standalone:
no framework, no DLL mod, only Day8Core **0.7.189** or newer.

## What it does

- **Measured furniture**: every seat of the game's own furniture has its own height, place, direction and lean
  (`shared/furniture.lua`), in every rotation and also when the game draws it higher or lower on terrain.
- **More than chairs**: diner and fast food booths (both sides), picnic tables (six seats), bleachers, swings, toilets,
  bathtubs (sit or lie in them), the two places of a car seat, mattresses, beds without a frame and bedrolls.
- **Lying down** on beds and along sofas and long benches; sitting on the edge of a bed.
- **Another seat**: `/seat` moves to the next free seat of the same furniture, `/seat 3` to that one. When the seat you
  aim at is taken you get the nearest free one.
- **Standing up** with the same key, `/stand`, by walking or by jumping. You stand where you stood before sitting, not on
  top of the furniture. When the furniture is picked up or destroyed you stand up too.
- **Resting** heals slowly and lets a sprained or broken leg or arm heal faster. Healing costs food and water, as always
  in the game (about 1 food for each point of health), and stops below `MinFood` / `MinWater`.
- Items, the backpack and upper-body emotes (d8-emotes) work while seated.
- With `orp-target` 0.3.3 or newer running, Sit, Lie down and Stand up are in its look-at menu. It is not needed.

Broken chairs, folded chairs, loose sofa arms, bed frames and the like are no seats.

## Commands & keybind

| Command / key | Action |
|---|---|
| `G` | Sit or lie down on what you look at; stand up |
| `/sit`, `/lie` | Sit or lie down on what you look at |
| `/seat`, `/seat <n>` | Next free seat, or seat n, of the same furniture |
| `/stand` | Stand up |

## Configuration (`config.lua`)

- `MaxDistance`, `MaxServerDistance`, `DefaultKey`, `AutoStandMoveDistance`, `ShowNotifications`.
- `StandOnMove` — walking or jumping stands you up (default `true`).
- `StandBack`, `StandBackDistance` — stand where you stood before sitting (default `true`, within 4.5 m).
- `PreventDoubleOccupancy`, `UseNextFreeSeat`.
- `Rest` — `Enabled`, `Delay` (seconds), `HealthSit` / `HealthLie` (health per second), `InjurySit` / `InjuryLie` (extra
  seconds off an injury per second of rest), `FoodPerMinute` / `WaterPerMinute` (on top of what the game takes),
  `MinFood` / `MinWater`.
- `SitKeywords`, `LieKeywords`, `ExcludeKeywords` — words in the names of modded blocks.

## Exports

- **Client**: `TrySit(mode)`, `SitAt(x, y, z, mode)`, `ChangeSeat(number)`, `StandUp()`, `IsSitting()`.
- **Server**: `GetPlayerSeat(source)`, `IsPlayerSitting(source)`, `ChangeSeat(source, number)`, `ForceStand(source)`.
