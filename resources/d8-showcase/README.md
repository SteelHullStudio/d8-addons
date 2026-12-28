# d8-showcase

<!-- links -->
**Page:** [d8-showcase on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.176 or newer. Install: copy `resources/d8-showcase` from the download into your server folder, add `ensure d8-showcase` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Pictures of your Day8 server, taken by the game itself. d8-showcase runs scripted scenes: a place, the time of day,
the weather, props and vehicles, other resources' screens filled with demo data, and a cinematic camera that glides
in. Then it saves clean screenshots and a `manifest.json` in the admin's own game. Everything a run changes is put back
when it ends.

- **Server owners:** stand somewhere that looks good, look the way the pictures should look, type `/showcase here`.
  A few minutes later you have golden hour, a clear day, an aerial view, dusk, storm, snow, fog and night of that spot,
  and a product shot from the sky studio above it.
- **Resource makers:** describe a scene for your resource (where, when, which screen with which demo data, which
  shots) and get the same pictures every time you change something: for your resource page, your README, a changelog.

Needs **Day8Core 0.7.176** or newer and 7 Days to Die 3.5. Works on every world and with any resources; d8-weather
(its skies for the weather scenes) and d8-rails (the railway scenes) are used when they run.

## Install

1. Copy the `d8-showcase` folder into your server's `resources` folder.
2. Add `ensure d8-showcase` to `resources/resources.cfg` (or `day8.cfg`).
3. Game admins (serveradmin.xml) may run it. To let other players run it, give them the ace in `day8.cfg`:
   ```
   add_ace group.admin d8showcase.run allow
   add_principal identifier.steam:76561198000000000 group.admin
   ```
4. Optional: put your settings in `d8-showcase/config.lua` (Day8 creates it on the first start; see Settings).

## Your first pictures

1. Go somewhere you like: your base, the town square, a view over the valley. Stand on the ground.
2. Look the way the pictures should look. The `here` scenes face where you look.
3. Type `/showcase here` and let go of mouse and keys. The run takes about four minutes; **End** stops it at once.
4. The pictures are in your game's data folder, under `Day8/screenshots/d8-showcase/`:
   - Windows: `%USERPROFILE%\AppData\LocalLow\The Fun Pimps\7 Days To Die\Day8\screenshots\d8-showcase\`
   - Linux (Proton): `steamapps/compatdata/251570/pfx/drive_c/users/steamuser/AppData/LocalLow/The Fun Pimps/7 Days To Die/Day8/screenshots/d8-showcase/`

   File names are `<family>-<resource>-<shot>.png`, for example `here-world-golden.png` or `here-studio-workshop.png`.
   `manifest.json` lists every picture of the game session with its title and caption.

The run reports in the game console (F1) and with a short message on screen when it starts and ends.

**On a server where people play:** the time of day and the weather are the whole server's. Everyone sees what a scene
sets until the run ends, and the clock then goes back to the time the run started. Tell your players first, or set
`Config.SetTime = false` and `Config.SetWeather = false`: the scenes then keep the time and the weather as they are.

## Commands

| Command | What it does |
|---|---|
| `/showcase here` | The scenes of the family `here`, where you stand and look. |
| `/showcase here <scene or family> ...` | Any scenes where you stand: the sky studio above you, every other scene on your spot. |
| `/showcase <scene or family> ...` | Scenes at their own places, several in one run (`/showcase d8-tv feel-beds`). |
| `/showcase all` | Every scene of the run order that fits this server. |
| `/showcase list` | The families and their scenes, in the F1 console. |
| `/showcase rotations <scene or family>` | Every block of those studio scenes four times, at rotation 0, 1, 2 and 3 from left to right: which one faces the camera? |
| `/showcase pos` | Prints where you stand and look, for writing a scene. |
| `/showcase photos [word]` | The photo round: the pictures the Day8 site still needs, one at a time (with a word: only those whose file name or page has it, such as `d8-rails` or `docs/lua`). |
| `/showcase next` or **Page Down** | In the photo round: takes the picture that waits. |
| `/showcase skip` or **Page Up** | In the photo round: leaves this picture out. |
| `/showcase stop` or **End** | Stops the run and puts everything back at once. |
| `/showcase` | How to use it. |
| Server console: `showcase <player id or name> [here ... \| scene \| family \| all \| stop]` | Starts (or stops) a run in that player's game. |

A `/showcase` while a run is going adds its scenes to the end of that run.

A scene is left out of a run (with the reason in the console) when a resource it requires is not started, or when its
place is in another world than the server's: then `/showcase here <scene>` runs it where you stand.

## The photo round

`/showcase photos` goes through `Config.Photos` (at the end of `config.default.lua`): the pictures that pages of the
Day8 site still miss. For each it builds the scene, sets time, weather and camera and hides the HUD where the picture
needs it, then waits. The message at the top left says which file it will be, for which page, and what you do first
(take a track piece into your hand, walk up to the marker). **Page Down** takes the picture under that file name,
**Page Up** leaves it out. A photo the game itself must show (the F1 console, the options, the pause menu) is yours:
take it with your own screenshot key and save it under the file name the message gives; Page Down then goes on.

After every photo the round takes away what it built. At the end the F1 console lists every picture with its file,
its page and what happened (taken, yours, skipped, not made); the manifest in `Day8/screenshots/d8-showcase` has the
same list. Each picture waits `PhotoWait` seconds (900) for you; the run's End key stops the round at any time.

## What a run changes, and puts back

| What | Who sees it | Put back |
|---|---|---|
| Your position: you are teleported from scene to scene | everyone | You end where you started. |
| You cannot be hurt during the run | you | Normal again at the end. |
| Your camera, HUD and cursor | you | At the end; at once on **End** or `/showcase stop`, when you leave and when the resource stops. A run that stops answering is ended after `SceneTimeout` + 30 seconds. |
| The time of day (`SetTime`) | everyone | The clock goes back to the time the run started. |
| The weather (`SetWeather`) | everyone | Cleared at the end; a weather resource on the server takes over again. |
| Props: blocks and vehicles a scene places | everyone near | Taken away after each scene. A block that cannot be put back right then (its area unloaded, a crash) is remembered and put back at the next run. |
| The railway of the d8-rails scenes: track, a train, a locomotive wreck and a gravel bed under the track | everyone near | Taken up when the run ends. It never goes into d8-rails' save, so a crash during a run cannot bring it back. When d8-rails restarts during a run, its track goes with it: the showcase forgets it (it never takes up anything of the new d8-rails) and the next rail scene lays it again on the same bed. |
| The open loop of `d8-rails-close` (d8-rails 0.1.15), in the studio | everyone near | Laid with `persist = false` like the line and taken up when the scene ends. Build mode and auto-complete are d8-rails' own: the preview with its cost is real, and nothing is laid because the player never confirms it. |
| The sky studio, 70 blocks above the ground | everyone near | Taken down at the end. No block gravity in its box during the run. |
| Zombies and animals within `TidyRadius` of a scene | everyone near | Removed; they come back by themselves. |
| Demo items a scene gives you | you | Taken back after the scene. |
| Other resources' screens a scene opens with demo data | you | Closed by the scene's cleanup; a screen that still has the cursor is released. |

Where you stand (`/showcase here`) a run never replaces a block of the world: props only go where there is air, the
studio above you sweeps nothing away, and scenes that lay a railway (they dig a bed for the track) do not run there.

Not put back: removed zombies and animals, and, only if you add them to `TidyKinds`, removed dropped items, loot bags
and backpacks (those are gone for good, so they are not tidied by default).

## Settings

Put your changes in `d8-showcase/config.lua`. Day8 runs it after `config.default.lua`, so you only write what you
change, and an update never touches it:

```lua
-- a server where people play: keep the time and the weather
Config.SetTime = false
Config.SetWeather = false

-- bigger pictures in another shape
Config.SuperSize = 4
Config.Aspect = '4:3'

-- golden hour earlier on a server with shorter days
Config.Scenes['here-golden'].time = { 17, 0 }

-- a place of your own for your scenes
Config.Places.market = { x = 812, z = -1340, world = 'My World' }
```

| Setting | Default | What it does |
|---|---|---|
| `Ace` | `'d8showcase.run'` | Who may run the showcase (game admins always may). |
| `StopKey` | `'END'` | The key that stops a run. |
| `SuperSize` | `'auto'` | Picture size: `'auto'` is twice the screen on a screen up to 1080 pixels high, else the screen's own size; or a whole number from 1 to 4. |
| `Aspect` | `'16:9'` | The middle of the picture is cut to this shape: `'4:3'`, `'21:9'`, a width / height ratio from 0.25 to 4, or `false` for the screen's own shape. |
| `StepTimeout`, `ShotTimeout`, `SceneTimeout` | `12`, `15`, `120` | Seconds for one server step, one screenshot, one scene (a scene may set its own `timeout`). |
| `ChunkWait`, `ShotDelay` | `6`, `0.8` | Seconds to wait after a teleport for the world to load, and before every shot. |
| `ManualCloseWait` | `10` | Seconds a run waits for you to press Escape on a screen only its resource can close. |
| `SetTime`, `SetWeather` | `true` | `false`: scenes keep the server's time of day / weather. |
| `Biomes` | five biomes | The biomes a weather preset is set on. |
| `Weather` | `clear`, `soft`, `storm`, `blizzard`, `fog`, `night` | Weather presets by name: `rain`, `snow`, `fog` 0 to 1, `cloud`, `wind` 0 to 100, `temp` in °F. With d8-weather running, its own preset sets the sky (`WeatherD8Presets` maps the names, default clear, clear, storm, blizzard, fog, aurora). |
| `Studio` | sky studio | `style` (`'sky'`: products float, the player stands on one block at `spot`; `'box'`: a `floor` and three `wall`s), `place` or `x`/`z`, `lift` (blocks above the ground), `width`, `depth`, `height`. On another world than its place's, the studio floats above where the run started. |
| `TidyRadius` | `45` | Metres around a scene in which `TidyKinds` are removed before it starts. |
| `TidyKinds` | `{ 'zombie', 'animal' }` | Add `'item'`, `'lootbag'`, `'backpack'` only on a server used for pictures alone: they are gone for good. Players, traders and vehicles are never removed. |
| `RotationGap` | `3` | Metres between the copies in `/showcase rotations`. Blocks shorter than this keep it. |
| `RotationAir` | `3` | A model as long as `RotationGap` or longer gets its own length plus this between its copies, so even turned sideways it keeps air to its neighbour. |
| `BlockSizes` | the Feel wrecks | Sizes of models that take more than one block: `{ w = across, l = along, h = high }` in blocks at rotation 0 (MultiBlockDim in blocks.xml). `/showcase rotations` spaces them by their own length. Add your own in `config.lua`: `Config.BlockSizes.myTrailer = { w = 3, l = 12, h = 4 }`. |
| `UiBackground` | `true` | A `ui` shot also saves `<name>-bg.png`: the same view without any page. |
| `Places` | three in Navezgane | Named places: `{ x, z, world }`. A scene at a place of another world runs only with `/showcase here`. |
| `Order` | the `here` scenes, then the packs | The order of `/showcase all`. |
| `Scenes` | all scenes | Every scene by id (see below). |

## Writing a scene

A scene is a table in `Config.Scenes`. Put yours in `config.lua`; add its id to `Config.Order` to make it part of
`/showcase all`, or leave it out and start it by name. Here is one for a resource called `my-shop`, which opens its
page with the event `my-shop:open`:

```lua
Config.Scenes['my-shop'] = {
    family = 'my', resource = 'my-shop', requires = { 'my-shop' },
    title = 'The shop', caption = 'Buy and sell at the counter, with prices from the server.',
    -- where: in the sky studio, high above the land (or place = 'market', or here = true for where you stand)
    place = 'studio', time = { 15, 0 }, weather = 'clear',
    -- a counter: offsets in metres from the studio's middle, y up; rotation 2 turns the front to the south (the camera)
    blocks = {
        { name = 'cntWoodWritableCrate', at = { -1, 0, 2 }, rotation = 2 },
        { name = 'cntWoodWritableCrate', at = { 0, 0, 2 }, rotation = 2 },
    },
    -- with a camera of its own the player waits on the studio's spot, out of the picture
    camera = { pos = { 2, 1.7, -2 }, lookAt = { -0.5, 0.8, 2 }, fov = 50, focus = { aperture = 4 } },
    -- open the page as your resource's server would, with demo data shaped like its real payload
    setup = {
        { event = 'my-shop:open', args = { { cash = 340, items = { { name = 'Water', price = 12 }, { name = 'Beer', price = 25 } } } } },
        { wait = 1 },
    },
    shots = {
        { name = 'counter', mode = 'clean' },
        { name = 'menu', mode = 'ui', main = true },   -- keeps my-shop's page in the picture
        { name = 'menu-hud', mode = 'full' },           -- everything as the player sees it
    },
    cleanup = { { event = 'my-shop:close' } },
}
table.insert(Config.Order, 'my-shop')
```

`/showcase my-shop` runs it and saves `my-shop-counter.png`, `my-shop-menu.png` (and `my-shop-menu-bg.png`) and
`my-shop-menu-hud.png`. The file name is `<family>-<resource>-<shot>`; a resource name that starts with its family is
not repeated.

### Scene fields

| Field | What it is |
|---|---|
| `family` | A group of scenes run together (`/showcase <family>`); the first part of the file names. |
| `resource` | The resource the scene shows: the file names, and the page a `ui` shot keeps. |
| `requires` | Resources that must be started, or the scene is left out. |
| `title`, `caption`, `kicker` | Texts for the manifest (and for d8-tour). |
| `place` | `'studio'`, or a name from `Places`. |
| `origin` | `{ x, z }` (and `y`, `world`) instead of a place. Without `y` the ground there is found after the teleport. |
| `here` | `true`: the scene always runs where you stand (the sky studio above you). |
| `facing` | `true`, in a `here` scene: z is straight ahead of where you looked and x to your right. Positions, headings and cameras turn with you; block rotations do not, so keep blocks out of facing scenes. |
| `world` | The world the scene was made for, when its place does not say so. |
| `time`, `weather` | `{ hour, minute }` and a name from `Weather`. |
| `wait` | Seconds after the teleport before the camera moves (default `ChunkWait`). |
| `timeout` | Seconds the whole scene may take (default `SceneTimeout`). |
| `manual` | `true`: runs only by its own name, never with `/showcase all` or its family. |
| `player` | `{ at = { x, y, z }, heading }`: where you stand (offsets from the place). |
| `keepPlayer` | In the studio with a camera: stay at `player.at` (you are in the picture) instead of on the spot behind the cameras. The sky studio has no floor: give such a scene, and a studio scene without a camera, blocks to stand on at y = -1 (the d8 scenes use concrete). |
| `blocks` | `{ name, at = { x, y, z }, rotation, paint, asPlayer }`: placed before the shots, taken away after the scene. `paint` is a paint name or a list (the first that exists); `asPlayer` places it as you, so resources that react to player-placed blocks see it. |
| `vehicles` | `{ item, at = { x, y, z }, heading }`: a vehicle item (`vehicleTruck4x4Placeable`). |
| `camera` | `{ pos, lookAt, fov }` or `{ pos, rot = { pitch, yaw }, fov }`, optionally `from = { pos, lookAt }` and `duration` (a glide), `ease`, `focus = { aperture, focalLength, distance }` (depth of field), `showPlayer` (draws your own body). Or `{ orbit = { target, radius, height, from, to, duration } }`. Without a camera the picture is your own view. |
| `setup` | Actions before the shots. |
| `shots` | The pictures, in order (below). |
| `cleanup` | Actions after the shots, also when the scene failed: close every screen you opened. |
| `rotationGap` | Metres between the copies of this scene's blocks in `/showcase rotations`, where that is more than their own size gives (the older way; prefer `BlockSizes`). |
| `room` | Blocks around the studio's middle kept free of block gravity, when the props reach further than the studio. |

Actions (in `setup`, `cleanup` and a shot's `before`), run in your own game:

| Action | What it does |
|---|---|
| `{ event = 'name', args = { ... } }` | A client event, as if the resource's server had sent it. |
| `{ export = 'resource', fn = 'Name', args = { ... } }` | Calls a client export of another resource. |
| `{ command = 'text' }` | Runs a command, as if you typed it. |
| `{ give = 'item', count = n }` | Puts an item in your inventory; taken back after the scene. |
| `{ wait = seconds }` | Waits. |
| `{ manualClose = true }` | Waits for you to press Escape on a page only its resource can close (`ManualCloseWait`). |

In `args`, `{ at = { x, y, z } }` becomes the block position of that offset in the scene (for a block a page is about),
and a field `somethingAgo = seconds` becomes `something = now - seconds` (a timestamp that is always recent).

Shots: `{ name, mode, main, before, delay, camera, page, zoom }`.

- `mode`: `'clean'` (no HUD, pages, crosshair or hands: the raw picture), `'ui'` (like clean, but the scene's
  resource page stays, or the resource named in `page`) or `'full'` (everything as the player sees it, without the
  crosshair and hands).
- `before`: actions just before this shot; `delay`: seconds before it is taken (default `ShotDelay`).
- `camera`: a camera of its own for this shot (a close-up after the wide view); the shots after it keep it.
- `main = true` marks the scene's main picture in the manifest; `zoom` is passed on to the manifest for card makers.

Tips:

- `/showcase pos` prints where you stand and look as `origin = { x = ..., y = ..., z = ... }, heading = ...`.
- `/showcase rotations my-shop` shows every block of the scene at rotation 0 to 3, left to right: use the one that
  faces the camera.
- `/showcase list` shows whether your scene is in the run order; the console says why a scene was left out.
- The scene packs below are full of working examples: HUD readouts, screens with demo data, sitting, crops, weather,
  a railway with a train.

### The manifest

`manifest.json` (next to the pictures) lists every picture of the game session:
`{ generator = 'd8-showcase', shots = [ { family, resource, scene, shot, mode, title, caption, file, path, bg, zoom,
kicker, main, here } ] }`. A card or page maker can read titles and captions from it; `bg` is the same view without
pages for a `ui` shot, so the screen can be found by comparing the two.

## For other resources (exports)

Server exports, the building blocks d8-tour uses for its guided tour. Everything is kept under a key the caller picks;
nothing in them moves a player or touches the clock or the weather:

| Export | What it does |
|---|---|
| `GetScene(id)`, `GetPlaces()`, `GetStudio()` | The scene definitions, places and studio settings as data. |
| `GroundAt(x, z)` | The y a player's feet stand on there, or nil while that ground is not loaded. |
| `StudioOrigin(dx, dz)` | Where a studio dx, dz beside the usual one would float. |
| `BuildStudio(key, dx, dz)` | Builds a studio for key (once): `{ x, y, z, spot }` or nil and why. |
| `PlaceProps(key, blocks, vehicles)` | Blocks and vehicles at world positions, kept under key: `{ placed, failed }`. |
| `LayRailway(key, def)` | The showcase railway (d8-rails) under key: the straight line with its train, or with `shape = 'loop'` the open loop of `d8-rails-close` (from `x, y, z` along `heading`); the answer carries the loop's open ends, gap, middle and a spot beside its open end (`geo`). |
| `TakeUpRailway(key)` | Takes up the railway of key (track, train, wreck, bed); the rest of the key stays. |
| `ClearProps(key)` | Takes the blocks and vehicles of key away (its studio and railway stay). |
| `EndKey(key)` | Everything of key goes: props, studio, railway and the studio's no-gravity zone. |

Client export: `GetSceneJson(id)`, a whole scene as JSON text (a scene is nested deeper than export data may be).

## The scene packs

Besides `here`, the default config carries the scene packs of Steel Hull Studio's own servers. They show how scenes for
resources are written, and they run on your server too where their resources run:

- `d8`: the Day8 addons (d8-minimap, d8-radar, d8-map, d8-radio, d8-doors, d8-autosort, d8-sit, d8-tv, d8-buildassist,
  d8-crops, d8-concrete, d8-weight), d8-weather, d8-rails, d8-admin, d8-pausemenu and the example resource. The
  scenes on the ground are made for places in Navezgane; on another world `/showcase here <scene>` runs them where you
  stand (except the railway scenes). The studio scenes run on every world.
- `orp`: Outpost Roleplay, its HUD, menus and screens, at places in Navezgane.
- `feel`: the Feel mods, product shots in the sky studio.

## Tests

```
luajit tests/stub_run.lua <path to resources/d8-showcase>
```

runs the client and the server against stub natives with a simulated clock: every shipped scene, `/showcase here`,
places of another world, putting everything back, a d8-rails restart during a run, timeouts, stops and the exports
d8-tour uses.
