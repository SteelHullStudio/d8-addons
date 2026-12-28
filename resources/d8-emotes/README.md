# d8-emotes

<!-- links -->
**Page:** [d8-emotes on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-emotes/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.194 or newer. Install: copy `resources/d8-emotes` from the download into your server folder, add `ensure d8-emotes` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-emotes/issues).
<!-- links -->

Emote menu, `/e` commands, server-saved favourites with 6 quick-slot keybinds, and twelve emotes made for the 7 Days to
Die player body. Everyone around sees them, also players who join while an emote is playing.

Needs Day8Core **0.7.194** or newer (the animation natives `PlayAnimation` / `StopAnimation`).

## What it does

- **Emotes everyone sees**: the server plays each emote's Day8 animation clip on the player (`PlayAnimation`). Day8Core
  writes it onto the third-person body after the game's own animation and blends in and out of it. Upper-body emotes
  leave the legs to the game (you can walk while waving); full-body ones (sit on the ground, kneel, lean, cheer, dance)
  move the whole body. On a chair or bed (d8-sit) only the upper body moves.
- **Props**: the journal and the coffee jar are the game's own models, attached to the hand on the server so everyone
  sees them, and removed when the emote ends.
- **Emote menu**: Minimal Dark screen with category tabs, live search, starred favourites and 6 quick-slot keybinds.
- **Per-player favourites**: stored on the server with `SetPlayerData` and synced when the player joins.
- **Holding an item**: the item stays in the hand and the emote still plays in full (full-body emotes set the whole
  body, so the game's pose for the held item does not show through).
- **Cancel rules**: an emote stops when the player walks (full-body emotes), jumps, uses an item, dies or presses the
  cancel key. A downed player cannot emote (they stay lying on the ground).

## The emotes

| Name | Menu | Kind |
|---|---|---|
| `wave` | Wave | upper body, once |
| `salute` | Salute | upper body, once |
| `thumbsup` | Thumbs Up | upper body, once |
| `crossarms` | Cross Arms | upper body, loops |
| `clap` | Clap | upper body, loops |
| `clipboard` | Read Notes (journal in the left hand) | upper body, loops |
| `coffee` | Hold Coffee (jar in the right hand, a sip now and then) | upper body, loops |
| `lean` | Lean Back (stand with your back to a wall) | full body, loops |
| `sitground` | Sit on Ground | full body, loops |
| `kneel` | Kneel | full body, loops |
| `cheer` | Cheer | full body, once |
| `dance1` | Campfire Dance | full body, loops |

The clips are in `anims/emotes.json`, authored for this resource against the player skeleton.

## Installation

1. Copy the folder `d8-emotes` into your server's `resources/` folder.
2. Add `ensure d8-emotes` to `resources.cfg`.
3. On first start, Day8 copies `config.default.lua` to `config.lua`. Edit `config.lua` to customize settings.

## Commands & Keybinds

| Command / Keybind | Action |
|---|---|
| `/emotes` or `F2` | Toggle the emote menu (`F2` is unused in 7 Days to Die 3.5; `F4` is Fullscreen) |
| `/e <name>` | Play an emote by name (for example `/e wave`) |
| `/e c` or `/e cancel` or `X` | Stop the active emote (`X` is unused on foot in 7 Days to Die 3.5) |
| `NUMPAD1` – `NUMPAD6` | Play favourite slots 1–6 (free in normal gameplay; `NUMPAD1` is Debug Mode free-cam only; all keys are configurable) |

Emotes show on your body in third person and to other players; in first person you see the world as usual.

## Configuration (`config.lua`)

- `EmoteFiles` — JSON emote lists inside this resource (default: `{ 'data/emotes.json' }`).
- `MenuKey` / `CancelKey` — Default keyboard bindings for opening the menu (`F2`) and cancelling (`X`).
- `FavouriteKeys` — Default keys for the 6 favourite slots (`NUMPAD1`..`NUMPAD6`).
- `MaxFavouriteSlots` — Number of quick-slots (1–6, default `6`).
- `CancelOnWalk`, `AllowUpperBodyWalk`, `CancelOnJump`, `CancelOnAttack`, `WalkCancelDistance`, `WalkCancelSpeed`, `JumpCancelHeight` — automatic cancel rules (position and speed from `GetEntityCoords`, and `itemUsed`).
- `DefaultBlendIn`, `DefaultBlendOut` — blend seconds into and out of an emote; `nil` uses each clip's own.

## Emote list format

Each JSON file in `EmoteFiles` holds an array of emotes (or `{ "emotes": [ ... ] }`):

```json
[
  {
    "name": "coffee",
    "label": "Hold Coffee",
    "category": "Props",
    "anim": "anims/emotes.json#coffee",
    "length": 3.5,
    "loop": true,
    "upperBody": true,
    "prop": {
      "model": "game:Other/Items/Food/masonJarCoffeePrefab.prefab",
      "bone": "RightHand",
      "offset": [0.055, 0.064, 0.058],
      "rotation": [30.9, 90.1, -103.8]
    }
  }
]
```

| Field | Type | Required | Description |
|---|---|---|---|
| `name` | string | yes | Command identifier (lowercase letters, digits, `_`, `-`) |
| `label` | string | no | Display name shown in the menu (defaults to `name`) |
| `category` | string | no | Menu category tab (defaults to `"General"`) |
| `anim` | string | yes | A Day8 clip in this resource: `'<file>.json#<clip>'` |
| `length` | number | no | Seconds a single (not looping) emote plays |
| `loop` | boolean | no | Whether the emote loops until cancelled |
| `upperBody` | boolean | no | Only the upper body moves (the player can walk when `AllowUpperBodyWalk` is true) |
| `prop` | object | no | A model in hand while the emote plays: `model` (any `CreateObject` model), `bone`, `offset` (`[x,y,z]` in the bone's frame), `rotation` (`[x,y,z]` Euler degrees) |

New clips use Day8's clip format (Day8Core `docs/ANIMATIONS.md`): bone names of the player skeleton with keyed local
rotations, an upper or full body mask, loop and blend times.

## Exports

- **Client**:
  - `exports['d8-emotes']:PlayEmote(name)` — Play an emote on the local player (for everyone).
  - `exports['d8-emotes']:StopEmote()` — Stop the active emote.
  - `exports['d8-emotes']:GetEmotes()` — Return the loaded emote list.
  - `exports['d8-emotes']:GetActiveEmote()` — Return the active emote table or `nil`.
- **Server**:
  - `exports['d8-emotes']:PlayEmote(source, name)` — Play an emote on a player; returns `true` or `false, reason`.
  - `exports['d8-emotes']:StopEmote(source)` — Stop a player's active emote.
  - `exports['d8-emotes']:GetActiveEmote(source)` — The name of the emote a player is playing, or `nil`.
  - `exports['d8-emotes']:GetEmotes()` — Return the loaded emote list.
  - `exports['d8-emotes']:GetEmote(name)` — Return one emote entry by name.
