# d8-emotes

Emote menu, `/e` commands, server-saved favourites with 6 quick-slot keybinds, and 131 emotes made for the 7 Days to
Die player body. Everyone around sees them, also players who join while an emote is playing.

Needs Day8Core **0.7.194** or newer (the animation natives `PlayAnimation` / `StopAnimation`).

## What it does

- **Emotes everyone sees**: the server plays each emote's Day8 animation clip on the player (`PlayAnimation`). Day8Core
  writes it onto the third-person body after the game's own animation and blends in and out of it. Upper-body emotes
  leave the legs to the game (you can walk while waving); full-body ones (sit on the ground, kneel, lean, cheer, dance)
  move the whole body. On a chair or bed (d8-sit) only the upper body moves.
- **Emotes for two**: a high five, handshake, fist bump, hug, slap, frisk, dance or rock paper scissors asks the nearest player. When they accept, both are
  put in front of each other and their clips start together. When one stops, the other stops too.
  With rock paper scissors the server draws a hand for each of the two. One question at a time: after a no that player is
  left alone for 20 seconds, without an answer for 10.
- **Emotes for zombies**: zombies have the same skeleton, so `/zombies zombiedance` makes the zombies near you dance. A
  full-body emote holds them where they are, an upper-body one (`zombiearms`) lets them walk on. A killed zombie falls
  as usual. For admins and the ace `d8-emotes.zombies`, and for other resources through exports.
- **Props**: the journal, the jars, the box, the bucket, the laptop and the other props are the game's own models, attached to the hand on the server so everyone
  sees them, and removed when the emote ends.
- **Emote menu**: Minimal Dark screen with category tabs, live search, starred favourites and 6 quick-slot keybinds.
- **Per-player favourites**: stored on the server with `SetPlayerData` and synced when the player joins.
- **Third person**: a full-body emote or one with a prop switches to third person, and back to first person after it
  (`ThirdPerson`).
- **Holding an item**: for a full-body emote or one with a prop the held item goes away (an empty toolbelt slot is
  selected) and comes back after it (`PutItemAway`). With a full toolbelt it stays in the hand.
- **Cancel rules**: an emote stops when the player walks (full-body emotes), jumps, attacks, aims, uses an item, dies or
  presses the cancel key. No emotes while dead, downed, crawling or in a vehicle; on a seat only upper-body ones.
- **Look-at keys keep working**: at the end of an emote the player stands up straight for a moment. Without it the
  unseen first-person body can stay in front of the camera, and `GetAimTarget` finds nothing any more.

## The emotes

131 emotes in eleven categories. Upper-body ones can be done while walking and on a seat.

### Actions

| Name | Menu | Kind |
|---|---|---|
| `clap` | Clap | upper body, loops |
| `cheer` | Cheer | full body, once |
| `warmhands` | Warm Hands | upper body, loops |
| `photo` | Take a Photo | upper body, once |

### Dances

| Name | Menu | Kind |
|---|---|---|
| `dance1` | Campfire Dance | full body, loops |
| `dance2` | Robot | full body, loops |
| `dance3` | Disco | full body, loops |
| `dance4` | Twist | full body, loops |
| `dance5` | Two-Step | full body, loops |
| `headbang` | Headbang | full body, loops |
| `airguitar` | Air Guitar | full body, loops |
| `airdrums` | Air Drums | full body, loops |

### Exercise

| Name | Menu | Kind |
|---|---|---|
| `pushups` | Push-ups | full body, loops |
| `situps` | Sit-ups | full body, loops |
| `jumpingjacks` | Jumping Jacks | full body, loops |
| `squats` | Squats | full body, loops |
| `boxing` | Shadow Boxing | full body, loops |
| `backflip` | Backflip | full body, once |

### Feelings

| Name | Menu | Kind |
|---|---|---|
| `shrug` | Shrug | upper body, once |
| `facepalm` | Facepalm | upper body, once |
| `think` | Think | upper body, loops |
| `laugh` | Laugh | upper body, loops |
| `cry` | Cry | upper body, loops |
| `cold` | Shiver | upper body, loops |
| `hurt` | Hold Stomach | upper body, loops |
| `yawn` | Yawn and Stretch | upper body, once |
| `headscratch` | Scratch Head | upper body, loops |
| `listen` | Listen | upper body, loops |
| `celebrate` | Celebrate | upper body, loops |
| `angry` | Shake Fist | upper body, loops |

### Funny

Rude and silly ones. Leave them out by taking them from `data/custom.json`.

| Name | Menu | Kind |
|---|---|---|
| `middlefinger` | Middle Finger | upper body, once |
| `doublefinger` | Double Middle Finger | upper body, once |
| `crankfinger` | Crank Up the Finger | upper body, once |
| `upyours` | Up Yours | upper body, once |
| `burp` | Burp | upper body, once, sound |
| `nosepick` | Pick Nose | upper body, once |
| `armpit` | Smell Armpit | upper body, once, sound |
| `spit` | Spit | upper body, once, sound |
| `loser` | Loser | upper body, once |
| `nahnah` | Nyah Nyah | upper body, loops |
| `blahblah` | Blah Blah Blah | upper body, loops |
| `fart` | Fart | full body, once, sound |
| `buttscratch` | Scratch and Sniff | full body, once, sound |
| `wedgie` | Pick Wedgie | full body, once |
| `vomit` | Throw Up | full body, once, sound |
| `drunk` | Drunk | full body, loops, drunk screen |
| `tipsy` | Tipsy | upper body, loops, drunk screen |
| `needtoilet` | Need the Toilet | full body, loops |
| `squatpush` | Squat and Push | full body, loops |
| `chicken` | Chicken | full body, loops |
| `pointlaugh` | Point and Laugh | upper body, loops |
| `sneeze` | Sneeze | upper body, once, sound |
| `hiccup` | Hiccups | upper body, once, sound |
| `slowclap` | Slow Clap | upper body, loops |
| `mindblown` | Mind Blown | upper body, once |
| `dab` | Dab | upper body, once |
| `slowmo` | Slow Motion Run | full body, loops |
| `slip` | Slip and Fall | full body, once |
| `faint` | Faint | full body, once |
| `doorbump` | Walk into a Door | full body, once |

### Greetings

| Name | Menu | Kind |
|---|---|---|
| `wave` | Wave | upper body, once |
| `salute` | Salute | upper body, once |
| `thumbsup` | Thumbs Up | upper body, once |
| `wave2` | Wave Both Arms | upper body, loops |
| `bow` | Bow | upper body, once |
| `blowkiss` | Blow a Kiss | upper body, once |
| `beckon` | Come Here | upper body, once |
| `handshake` | Shake Hands | upper body, once |
| `highfive` | High Five | upper body, once |
| `fistbump` | Fist Bump | upper body, once |
| `hug` | Hug | upper body, loops |
| `point` | Point | upper body, once |
| `thumbsdown` | Thumbs Down | upper body, once |
| `stop` | Stop | upper body, once |
| `shhh` | Be Quiet | upper body, once |
| `peace` | Peace | upper body, once |
| `fingerguns` | Finger Guns | upper body, loops |
| `hitchhike` | Hitchhike | upper body, loops |
| `knock` | Knock | upper body, loops |
| `nod` | Nod Yes | upper body, once |
| `shakehead` | Shake No | upper body, once |
| `callme` | Call Me | upper body, once |

### Postures

| Name | Menu | Kind |
|---|---|---|
| `crossarms` | Cross Arms | upper body, loops |
| `lean` | Lean Back | full body, loops |
| `sitground` | Sit on Ground | full body, loops |
| `kneel` | Kneel | full body, loops |
| `handsonhips` | Hands on Hips | upper body, loops |
| `bouncer` | Hands Folded in Front | upper body, loops |
| `atease` | Hands Behind Back | upper body, loops |
| `surrender` | Hands Up | upper body, loops |
| `handsbehindhead` | Hands Behind Head | upper body, loops |
| `pray` | Pray | upper body, loops |
| `flex` | Flex Muscles | upper body, loops |
| `checkwatch` | Check Watch | upper body, once |
| `laydown` | Lie Down | full body, loops |
| `sleep` | Sleep | full body, loops |
| `squat` | Squat | full body, loops |
| `sitrelax` | Sit Back | full body, loops |
| `meditate` | Meditate | full body, loops |
| `hugknees` | Hug Knees | full body, loops |
| `kneelsurrender` | Kneel, Hands on Head | full body, loops |
| `leanbar` | Lean on Counter | full body, loops |
| `leanside` | Lean Sideways | full body, loops |

### Props

| Name | Menu | Kind |
|---|---|---|
| `clipboard` | Read Notes | upper body, loops, prop |
| `coffee` | Hold Coffee | upper body, loops, prop |
| `beer` | Drink Beer | upper body, loops, prop |
| `water` | Drink Water | upper body, loops, prop |
| `book` | Read a Book | upper body, loops, prop |
| `candle` | Hold Candle | upper body, loops, prop |
| `flashlight` | Search with Flashlight | upper body, loops, prop |
| `box` | Carry Box | upper body, loops, prop |
| `bucket` | Carry Bucket | upper body, loops, prop |
| `laptop` | Work on Laptop | full body, loops, prop |

### Together

For two players. The nearest player gets a question and accepts with `L` or `/e yes`.

| Name | Menu | Kind |
|---|---|---|
| `highfive2` | High Five | full body, once, sound |
| `handshake2` | Shake Hands | full body, once |
| `fistbump2` | Fist Bump | full body, once, sound |
| `hug2` | Hug | full body, once, sound |
| `slap2` | Slap | full body, once, sound |
| `frisk2` | Frisk | full body, once |
| `rps2` | Rock Paper Scissors | full body, once, sound |
| `dancepair2` | Dance Together | full body, once |

### Work

| Name | Menu | Kind |
|---|---|---|
| `inspect` | Inspect Ground | full body, loops |
| `repair` | Work on Engine | full body, loops |
| `undercar` | Work under Car | full body, loops |
| `cpr` | CPR | full body, loops |
| `dig` | Dig | full body, loops |

### Zombie

| Name | Menu | Kind |
|---|---|---|
| `zombie` | Zombie | full body, loops |
| `zombiearms` | Zombie Arms | upper body, loops |
| `zombieeat` | Zombie Feast | full body, loops |
| `zombierise` | Rise from the Grave | full body, once |
| `zombiedance` | Zombie Dance | full body, loops |

The clips are in `anims/`, authored for this resource against the player skeleton. Each has a file of its own: the server
reads a whole file the first time a clip in it is played, and a file with many clips makes it pause for a moment.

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
| `L` or `/e yes` | Accept an emote for two (only while a question is open) |
| `X` or `/e no` | Refuse an emote for two while a question is open |
| `/zombies <name> [metres]` | The zombies within so many metres (default 20) do an emote; `/zombies c` stops them (admins and the ace `d8-emotes.zombies`) |
| `NUMPAD1` – `NUMPAD6` | Play favourite slots 1–6 (NumLock on; free in normal gameplay; `NUMPAD1` is Debug Mode free-cam only; all keys are configurable) |

In first person (upper-body emotes without a prop, or `ThirdPerson = false`) you see the world as usual; others see the emote.

## Configuration (`config.lua`)

- `EmoteFiles` — JSON emote lists inside this resource (default: `{ 'data/emotes.json', 'data/custom.json' }`).
- `MenuKey` / `CancelKey` — Default keyboard bindings for opening the menu (`F2`) and cancelling (`X`).
- `FavouriteKeys` — Default keys for the 6 favourite slots (`NUMPAD1`..`NUMPAD6`).
- `MaxFavouriteSlots` — Number of quick-slots (1–6, default `6`).
- `CancelOnWalk`, `AllowUpperBodyWalk`, `CancelOnJump`, `CancelOnAttack`, `WalkCancelDistance`, `WalkCancelSpeed`, `JumpCancelHeight` — automatic cancel rules (position and speed from `GetEntityCoords` / `playerLocationChanged`, and `itemUsed`).
- `Together`, `TogetherRange`, `TogetherAskSeconds` — emotes for two: on or off, how near the other player must be (metres, default `3`), and how long they can answer (seconds, default `12`).
- `AcceptKey` — default key to accept an emote for two (`L`); `CancelKey` refuses it.
- `Zombies`, `ZombieSeconds` — emotes for zombies: on or off, and how long a looping one goes on (seconds, default `30`).
- `ThirdPerson` — `'auto'` (default: full-body emotes and emotes with a prop), `true` (every emote) or `false` (never).
- `PutItemAway` — put the held item away while such an emote plays (default `true`).
- `Sounds`, `SoundVolume`, `SoundRange` — sounds of the emotes: on or off, how loud (0 to 1), and how far players hear them (metres).
- `ScreenEffects` — the drunk emotes give the player doing them double vision (default `true`; nobody else sees it).
- `AllowInVehicle` — allow emotes in a vehicle (default `false`).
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
| `prop` | object | no | A model in hand while the emote plays: `model` (any `CreateObject` model), `bone`, `offset` (`[x,y,z]` in the bone's frame), `rotation` (`[x,y,z]` Euler degrees), `scale` (default 1) |
| `sounds` | array | no | Sounds at a moment in the emote: `{ "at": seconds, "files": ["audio/a.wav"] }` (one is picked at random; files of this resource) or `{ "at": seconds, "game": "vomit" }` (the game's own `player1…` / `player2…` voice) |
| `screen` | object | no | A game screen effect only the player doing the emote sees: `{ "effect": "Drunk", "strength": 0.6 }` |
| `partner` | object | no | Makes it an emote for two: `{ "anim": "<file>.json#<clip>", "distance": 1 }`, the clip the other player does and how far apart they stand (metres). `"random": [clips]` draws one for each of the two instead |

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
  - `exports['d8-emotes']:PlayEmoteTogether(source, other, name)` — Start an emote for two at once, without asking; returns `true` or `false, reason`.
  - `exports['d8-emotes']:PlayZombieEmote(entityId, name, options)` — A zombie does an emote; `options`: `seconds` (a looping emote), `hold = false` (let it walk on). Returns `true` or `false, reason`.
  - `exports['d8-emotes']:PlayZombieEmotes(pos, metres, name, options)` — Every zombie around a place (at most 40); returns how many.
  - `exports['d8-emotes']:StopZombieEmote(entityId)` — Stop it and let the zombie go.
  - `exports['d8-emotes']:StopEmote(source)` — Stop a player's active emote.
  - `exports['d8-emotes']:GetActiveEmote(source)` — The name of the emote a player is playing, or `nil`.
  - `exports['d8-emotes']:GetEmotes()` — Return the loaded emote list.
  - `exports['d8-emotes']:GetEmote(name)` — Return one emote entry by name.
