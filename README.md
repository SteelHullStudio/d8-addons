# d8-addons

Standalone Day8 resources (Wave 1 and Wave 2) for **7 Days to Die 3.5** running on **Day8Core 0.7.156+**.
Every resource is MIT-licensed, 100% original Lua + HTML5/JS, styled in **DAY8 Minimal Dark**, and works independently with zero framework dependencies.

## Resources

| Resource | Purpose | Commands / Keybinds |
|---|---|---|
| `d8-sit` | Sit or lie down on any vanilla or modded chair, bench, stool, sofa, or bed. Optional `orp-target` integration. | `G`, `/sit`, `/lie`, `/stand` |
| `d8-doors` | Auto-closing doors with owner awareness, per-player toggle, and a skill-based lockpicking NUI minigame with dispatch event hook. | `/autoclose`, `/lockpick`, `H` |
| `d8-crops` | Live crop growth stage, percentage, and time-remaining HUD tooltip (plus optional world block label) when aiming at any growing crop. | `/crophud` |
| `d8-autosort` | Quick-sort matching items from your bag into nearby unlocked/owned containers with configurable rules and Minimal Dark filter UI. | `Shift+R`, `/sort`, `/sortui` |
| `d8-minimap` | Configurable HTML5 Canvas HUD minimap with voxel terrain footprint, player arrow, teammates, blips, custom waypoints, compass strip, and settings drawer. | `/minimap`, `M`, `=`, `-` |
| `d8-radar` | Procedural holographic Lidar 3-level voxel floorplan radar with live entity pings, sweep animation, and selectable themes. | `/radar`, `N` |
| `d8-radio` | Synced 3D radios: tune radio blocks and car radios from a Minimal Dark tuner (configurable stations, power, volume) that everyone nearby hears from the same start time; optional personal walkman. Owner or anyone, per config. Playback needs Day8Core 0.7.159+. | `U`, `/radio`, `/carradio`, `/walkman`, `/radioblock` |
| `d8-tv` | In-world TV screens on TV blocks with a remote: clock and news ticker, synced slideshow, and server info channels (each a page in the resource) plus optional channel audio; every viewer sees the same channel and slide. Screens need Day8Core 0.7.159+. | `J`, `/tv`, `/tvscreens`, `/tvblock` |
| `d8-showcase` | Admin screenshot runner for resource and mod pages: walks through scripted scenes (place, time of day, clear weather, placed props and vehicles, other resources' screens opened with demo data, a cinematic camera) and saves clean 16:9 PNGs plus a `manifest.json` in the admin's own game. Ace `d8showcase.run`; everything is put back when the run ends. Needs the Day8Core showcase natives (`TakeScreenshot`, `SetCinematicCamera`, `SetWorldTimeOfDay`). | `/showcase [scene\|all\|list\|pos\|stop]`, `End` (stop), console `showcase <player> [scene\|all\|stop]` |

## Installation

1. Ensure your server is running **Day8Core 0.7.156** or newer (`d8-radio` and `d8-tv` need **0.7.159** for audio and screens; on older cores they load and tell the player once that playback is unavailable).
2. Copy any resource folder from `resources/` into your server's `resources/` directory.
3. Add `ensure d8-sit` (and any other desired resources) to your `server.cfg`.
4. Optionally copy `config.default.lua` to `config.lua` inside a resource to customize settings.

## License

MIT License — Copyright (c) 2026 Steel Hull Studio. See [LICENSE](LICENSE).
