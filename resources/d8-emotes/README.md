# d8-emotes

Emote menu, `/e` commands, server-saved favourites with 6 quick-slot keybinds, and JSON emote packs for Day8 servers.

## What it does

- **Emote menu**: Minimal Dark HTML screen with category tabs, live search, starred favourites, and 6 quick-slot keybinds.
- **Per-player persistence**: Starred emotes and quick-slot bindings are stored on the server via `SetPlayerData` and synced when the player joins.
- **Movement and action cancel**: Active emotes stop automatically when the player walks (full-body emotes), jumps, or attacks.
- **Graceful fallback**: Playback uses the planned Day8 natives `PlayAnimation` and `StopAnimation`. On cores that do not have them yet, the resource shows `"Emotes need a newer Day8"` once and never errors.

## Planned Day8 Natives Required

The following natives are listed as `planned` in the Day8 API reference and are not yet implemented in Day8Core:

- `PlayAnimation(entityId, anim, options)` — plays a custom animation clip on the player rig.
- `StopAnimation(entityId, anim?)` — stops the active custom animation with blend-out.

Until these natives are added to Day8Core, the menu, `/e` commands, favourite persistence, keybinds, and exports load without errors and display `"Emotes need a newer Day8"` once when playback is requested.

## Installation

1. Copy `resources/d8-emotes` into your server's `resources/` folder.
2. Add `ensure d8-emotes` to `resources.cfg`.
3. On first start, Day8 copies `config.default.lua` to `config.lua`. Edit `config.lua` to customize settings.

## Commands & Keybinds

| Command / Keybind | Action |
|---|---|
| `/emotes` or `F2` | Toggle the emote menu (`F2` is unused in 7 Days to Die 3.5; `F4` is Fullscreen) |
| `/e <name>` | Play an emote by name (for example `/e wave`) |
| `/e c` or `/e cancel` or `X` | Stop the active emote (`X` is unused on foot in 7 Days to Die 3.5) |
| `NUMPAD1` – `NUMPAD6` | Play favourite slots 1–6 (free in normal gameplay; `NUMPAD1` is Debug Mode free-cam only; all keys are configurable) |

## Configuration (`config.lua`)

- `EmoteFiles` — List of JSON files inside this resource to load (default: `{ 'data/emotes.json' }`).
- `MenuKey` / `CancelKey` — Default keyboard bindings for opening the menu (`F2`) and cancelling (`X`).
- `FavouriteKeys` — Default keys for the 6 favourite slots (`NUMPAD1`..`NUMPAD6`).
- `MaxFavouriteSlots` — Number of quick-slots (1–6, default `6`).
- `CancelOnWalk`, `AllowUpperBodyWalk`, `CancelOnJump`, `CancelOnAttack`, `WalkCancelDistance`, `WalkCancelSpeed`, `JumpCancelHeight` — Automatic cancel rules driven by player position/speed (`GetEntityCoords`, `playerLocationChanged`) and `itemUsed`.
- `DefaultBlendIn`, `DefaultBlendOut` — Blend durations (seconds) passed to `PlayAnimation` / `StopAnimation`.

## Emote JSON Format

Each JSON file contains an array of emote objects (or `{ "emotes": [ ... ] }`):

```json
[
  {
    "name": "clipboard",
    "label": "Check Clipboard",
    "category": "Props",
    "file": "anims/placeholder/clipboard.anim",
    "length": 4.0,
    "loop": true,
    "upperBody": true,
    "prop": {
      "model": "primitive:cube",
      "bone": "LeftHand",
      "offset": [0.06, 0.02, 0.04],
      "rotation": [10, 0, -15]
    }
  }
]
```

| Field | Type | Required | Description |
|---|---|---|---|
| `name` | string | yes | Command identifier (lowercase letters, digits, `_`, `-`) |
| `label` | string | no | Display name shown in the menu (defaults to `name`) |
| `category` | string | no | Menu category tab (defaults to `"General"`) |
| `file` | string | yes | Animation clip path / dictionary passed to `PlayAnimation` |
| `length` | number | no | Clip length in seconds (`0` if unspecified) |
| `loop` | boolean | no | Whether the emote loops until cancelled |
| `upperBody` | boolean | no | Upper-body mask flag (allows walking when `AllowUpperBodyWalk` is true) |
| `prop` | object | no | Optional prop attached during the emote: `model`, `bone`, `offset` (`[x,y,z]`), `rotation` (`[x,y,z]`) |

The shipped `data/emotes.json` contains placeholder entries only (no animation files are included).

## Exports

- **Client**:
  - `exports['d8-emotes']:PlayEmote(name)` — Play an emote for the local player.
  - `exports['d8-emotes']:StopEmote()` — Stop the active emote.
  - `exports['d8-emotes']:GetEmotes()` — Return the loaded emote list.
  - `exports['d8-emotes']:GetActiveEmote()` — Return the active emote table or `nil`.
- **Server**:
  - `exports['d8-emotes']:PlayEmote(source, name)` — Trigger an emote on a player.
  - `exports['d8-emotes']:StopEmote(source)` — Stop a player's active emote.
  - `exports['d8-emotes']:GetEmotes()` — Return the loaded emote list.
  - `exports['d8-emotes']:GetEmote(name)` — Return one emote entry by name.
