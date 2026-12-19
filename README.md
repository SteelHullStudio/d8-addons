# d8-addons

Standalone Wave 1 Day8 resources for **7 Days to Die 3.5** running on **Day8Core 0.7.156+**.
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

## Installation

1. Ensure your server is running **Day8Core 0.7.156** or newer.
2. Copy any resource folder from `resources/` into your server's `resources/` directory.
3. Add `ensure d8-sit` (and any other desired resources) to your `server.cfg`.
4. Optionally copy `config.default.lua` to `config.lua` inside a resource to customize settings.

## License

MIT License — Copyright (c) 2026 Steel Hull Studio. See [LICENSE](LICENSE).
