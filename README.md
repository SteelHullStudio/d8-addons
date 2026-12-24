# d8-addons

Free add-ons for 7 Days to Die servers that run [Day8](https://day8.steelhullstudio.nl/): a world map, minimap and radar, sitting, doors with lockpicking, radios and TVs, carry weight, concrete curing, build helpers and more.

**More about it:** https://day8.steelhullstudio.nl/resources/r/8-day8-addons · **Download:** [Nexus Mods](https://www.nexusmods.com/7daystodie/mods/14618) or the [releases](https://github.com/SteelHullStudio/d8-addons/releases) here.

Each resource has its own page on the Day8 site: [d8-map](https://day8.steelhullstudio.nl/resources/r/26-d8-map-world-map) · [d8-minimap](https://day8.steelhullstudio.nl/resources/r/13-d8-minimap) · [d8-radar](https://day8.steelhullstudio.nl/resources/r/14-d8-radar) · [d8-sit](https://day8.steelhullstudio.nl/resources/r/9-d8-sit) · [d8-doors](https://day8.steelhullstudio.nl/resources/r/10-d8-doors) · [d8-crops](https://day8.steelhullstudio.nl/resources/r/11-d8-crops) · [d8-autosort](https://day8.steelhullstudio.nl/resources/r/12-d8-autosort) · [d8-radio](https://day8.steelhullstudio.nl/resources/r/21-d8-radio) · [d8-tv](https://day8.steelhullstudio.nl/resources/r/22-d8-tv) · [d8-weight](https://day8.steelhullstudio.nl/resources/r/23-d8-weight) · [d8-concrete](https://day8.steelhullstudio.nl/resources/r/24-d8-concrete) · [d8-buildassist](https://day8.steelhullstudio.nl/resources/r/25-d8-buildassist).

Standalone Day8 resources for **7 Days to Die 3.5**, on the stable **Day8Core 0.7.214** or newer. What a resource does more with a newer Day8Core is in its own line below.
Every resource is MIT-licensed, 100% original Lua + HTML5/JS, styled in **DAY8 Minimal Dark**, and works independently with zero framework dependencies.

## Resources

| Resource | Purpose | Commands / Keybinds |
|---|---|---|
| `d8-sit` | Sit or lie down on any vanilla or modded chair, bench, stool, sofa, or bed. The game's own furniture is measured: the seat height, which way it faces, each seat of a sofa, the length and pillow end of a bed. Real seated and lying poses need Day8Core 0.7.188 or newer (an older core still seats players, crouched). With `orp-target` 0.3.3 or newer running, Sit, Lie down and Stand up are in its look-at menu (Left Alt) too. | `G`, `/sit`, `/lie`, `/stand` |
| `d8-emotes` | Twelve emotes made for the player's body, that everyone around sees: wave, salute, sit on the ground, lean, cheer, dance and more. A menu with search and favourites, six quick keys, and an emote stops when you walk, jump or use something. | `F2`, `/e <name>`, `X` |
| `d8-doors` | Auto-closing doors with owner awareness, per-player toggle, and a skill-based lockpicking NUI minigame (needs a lockpick; the server judges every strike) with dispatch event hook. | `/autoclose`, `/lockpick`, `H` |
| `d8-crops` | Crop growth HUD tooltip when aiming at any vanilla or modded crop: its stage, how far the whole crop has grown and the time until it can be harvested, from the server's own growth timer (also on a dedicated server). | `/crophud` |
| `d8-autosort` | Quick-sort matching items from your bag into nearby unlocked/owned containers with configurable rules and Minimal Dark filter UI. | `Shift+R`, `/sort`, `/sortui` |
| `d8-minimap` | Configurable HTML5 Canvas HUD minimap with voxel terrain footprint (walls, doors, water, plants, containers), player arrow, the players within 180 m, the server's blips, custom waypoints, compass strip, and settings drawer. | `/minimap`, `/waypoint`, `N`, `=`, `-` |
| `d8-map` | Full-screen world map: the world image, every POI by tier, the server's blips, your position and a personal waypoint that is kept for you. Switches the game's own map window off while it runs (`ReplaceGameMap`), so `M` opens one map. Needs Day8Core 0.7.174 or newer. | `M` (configurable) |
| `d8-radar` | Procedural holographic Lidar 3-level voxel floorplan radar with live entity pings, sweep animation, and selectable themes. | `/radar`, `N` |
| `d8-radio` | Synced 3D radios: tune radio blocks and car radios from a Minimal Dark tuner (configurable stations, power, volume) that everyone nearby hears from the same start time; optional personal walkman. The game's own speaker and loudspeaker blocks play shows that other resources start (`PlayOnSpeakers`): everybody hears the same moment, with a fade, and `/speakers` turns them off for one player; twelve carols and eight jingles of our own are included, and Christmas internet radio that falls back to them. Owner or anyone, per config. Playback needs Day8Core 0.7.159+. | `U`, `/radio`, `/carradio`, `/walkman`, `/radioblock`, `/speakers` |
| `d8-tv` | In-world TV screens on TV blocks with a remote: clock and news ticker, synced slideshow, and server info channels (each a page in the resource) plus optional channel audio; every viewer sees the same channel and slide. The screen covers exactly the glass of every vanilla TV, however it was placed (measured per model in `shared/models.lua`; modded TVs can be added in config). Screens need Day8Core 0.7.159+, the exact fit 0.7.167+. | `J`, `/tv`, `/tvscreens`, `/tvblock` |
| `d8-weight` | Encumbrance: carried weight of the bag, toolbelt and worn gear (game item weights, per-item, per-group and per-class overrides), with heavy and overloaded buffs that slow walking, running and jumping and cost stamina; capacity raised by backpacks, buffs and the game's own carry slots; a small kg / capacity readout other resources can hide; exports `GetCarriedWeight` and `GetCapacity`. Uses orp-inventory's weights when that runs. Game carry slots need Day8Core with `GetLocalPlayerCVar`. | `/weight`, `/weighthud` |
| `d8-concrete` | Classic concrete curing: poured concrete (placed, upgraded or built with d8-buildassist) starts wet and weak and cures stage by stage over configurable in-game time; rain slows it, a finishing tool speeds it up, a small tooltip shows the progress. Server-side queue that survives restarts. Wet concrete is dark and glossy with puddles, drying concrete mid grey with damp patches, cured concrete shows the block's own texture again (the wet and drying textures need Day8Core 0.7.181; on older cores those stages use a game paint). Needs Day8Core 0.7.163 or newer. | `/finish`, `/concrete` |
| `d8-buildassist` | Server-checked build helpers: repeat a block along a line (one or both sides), fill an area, bulk upgrade and rotate a selection, undo your last action. Keeps vanilla rules: claims and protected areas, reach, limits and the same materials vanilla charges; ghost preview with outline boxes; creative ace for free building. Needs Day8Core 0.7.163 or newer. | `O`, `[`, `]`, `P`, `/build`, `/buildapply`, `/buildundo` |
| `d8-showcase` | Screenshots of your server and your resources, taken by the game. `/showcase here` shoots the spot where you stand, the way you look, on any world: golden hour, a clear day, an aerial view, dusk, storm, snow, fog, night and a product shot from the sky studio above it. Resource makers write scenes (place, time, weather, props, their screens opened with demo data, a cinematic camera) and get clean 16:9 PNGs plus a `manifest.json` in their own game. Ace `d8showcase.run`; everything is put back when the run ends, and where you stand nothing of the world is replaced. Settings and how to write a scene: its `README.md`. Needs Day8Core 0.7.176 or newer. Exports the building blocks for `d8-tour` (scenes, a studio per key, props and railway kept under a key). | `/showcase here [scenes]`, `/showcase [scene\|family\|all\|list\|rotations\|pos\|stop]`, `End` (stop), console `showcase <player> [here\|scene\|all\|stop]` |
| `d8-tour` | Guided tour for a showcase server: every visitor is held from the moment they join and sees the d8-showcase scenes through a cinematic camera with a short story per stop, one after the other or picked from a menu; studio scenes are built per visitor, ground scenes shared; ends with how to run your own server. Off by default: when on it holds **every** joining player, so only a showroom server turns it on (`Config.Enabled = true` in its `config.lua`). Needs Day8Core 0.7.205 and d8-showcase 0.3.38 or newer. | `/tour leave`, `/tour join` (admins); Space, ←/→, M, Esc on the tour page |
| `d8-stacks` | Bigger stacks: every item and block stacks to the game's own size times your number (default 30000), up to 65535; exact sizes and exceptions per item. Game data, set at server start; skips itself when the classic stack mod runs. Day8Core 0.7.206+. | config.lua |
| `d8-wildlife` | One switch per animal: bears, boars, zombie dogs, snakes, zombie vultures (or only the radiated ones), wolves and coyotes, insect and bee swarms. Sleepers, Twitch events and challenges get a hostile chicken. Skips what a classic remove mod already does. Day8Core 0.7.206+. | config.lua |
| `d8-lootbags` | Zombies drop a loot bag more often: the percentage in config.lua (default 25). Day8Core 0.7.206+. | config.lua |
| `d8-skillpoints` | More skill points per level (default 3) and an optional highest level. Day8Core 0.7.206+. | config.lua |
| `d8-rooftop` | The game's chimneys and satellite dishes can be crafted at the workbench; every recipe cost in config.lua. Day8Core 0.7.206+. | config.lua |
| `d8-vending` | Town vending machines sell juices and teas, energy drinks or water, restocked daily; stock, price and machines per kind in config.lua. Day8Core 0.7.206+. | config.lua |
| `d8-pallets` | 212 pallets, bags, brick stacks, lumber, pipes and tyre stacks can be looted for what they show; amounts and kinds in config.lua. Day8Core 0.7.206+. | config.lua |
| `d8-starterkit` | New characters pick one of 15 class packs of equal value on top of the game's start items, in 14 languages; packs, texts and own classes in config.lua. Day8Core 0.7.206+. | crafting menu |

## Installation

1. Ensure your server runs **Day8Core 0.7.214** (the stable version) or newer.
2. Copy any resource folder from `resources/` into your server's `resources/` directory.
3. Add `ensure d8-sit` (and any other desired resources) to your `day8.cfg`.
4. Optionally copy `config.default.lua` to `config.lua` inside a resource to customize settings.

## Before a release

`tools/api-check/run.sh <day8-core checkout>` checks every resource against the Day8 API: natives that do not exist or sit on the other side, argument counts, exports, events, key mappings that cannot fire. Its `README.md` explains how to read the report and how to check other repos with it. The Lua tests are in `tests/` (run them from the repo root with `luajit tests/<name>.lua`).

## Textures

The d8-concrete textures in `resources/d8-concrete/textures/` (wet and drying, each a colour, normal and specular map of 512x512) are our own. `tools/concrete-textures/make.js` makes them from noise, with no picture as input. Run `node tools/concrete-textures/make.js --preview preview.png` to make them again: the same seed gives the same files. `tools/concrete-textures/preview.png` shows wet, drying and cured side by side (colour above, lit below; in the game cured concrete shows the block's own texture). The textures fall under the MIT License of this repository, like the rest of it.

## License

MIT License — Copyright (c) 2026 Steel Hull Studio. See [LICENSE](LICENSE).
