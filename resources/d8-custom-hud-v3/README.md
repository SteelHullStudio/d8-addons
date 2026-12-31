# d8-custom-hud-v3

<!-- links -->
**Page:** [d8-custom-hud-v3 on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/41-d8-custom-hud-v3) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-custom-hud-v3/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-custom-hud-v3` from the download into your server folder, add `ensure d8-custom-hud-v3` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-custom-hud-v3/issues).
<!-- links -->

![d8-custom-hud-v3 Military Field Ops HUD preview](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v3.jpg)

![d8-custom-hud-v3 six field colour presets](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v3-themes.jpg)

**Military Field Ops HUD (v3)** and matching menu theme for vanilla 7 Days to Die servers on Day8. Chamfered armour-plate panels, segmented LED vital bars, a live magazine bullet-pip counter, military bearing tape with degree box and optional CRT monitor scanlines — all configurable in `config.lua`. Standalone, with zero framework dependencies.

> **Important: run only one HUD version at a time.**
> `d8-custom-hud-v1` (Tactical Ring), `d8-custom-hud-v2` (Glass-Tech Dock), `d8-custom-hud-v3` (Military Field Ops) and `d8-custom-hud-v4` (Apex Horizon) are four completely separate HUD styles. Enable only **one** in `day8.cfg` (`ensure d8-custom-hud-v3`, **or** `v1`, **or** `v2`, **or** `v4`). If more than one is started by mistake, the built-in conflict guard detects it and steps aside automatically.

## Other HUD styles in this series

- **v1 — Tactical Ring** (`d8-custom-hud-v1`): circular dual-ring Health & Stamina gauge in the bottom-left with gritty bordered survival panels.
- **v2 — Glass-Tech Dock** (`d8-custom-hud-v2`): frosted dark-glass floating dock centred above the toolbelt with minimalist pill telemetry.
- **v3 — Military Field Ops** (this resource): chamfered bunker-monitor panels with segmented LED bars, bearing readout and magazine pip counter.
- **v4 — Apex Horizon** (`d8-custom-hud-v4`): integrated bottom-centre split Health/Stamina bridge with twin Food/Water semi-arcs docked directly above a quality-glow 10-slot toolbelt, day-cycle compass bar and circular vehicle speedometer.

## Full Screen Replacement & GPU Animations (v0.2.0)

Replaces every available vanilla Day8 HUD screen out of the box — segmented LED vitals, 10-slot toolbelt, bearing tape, sector intel plate, ordnance & bullet pips, buffs, timed action bar, tactical hitmarker + damage pop, target lock banner, military vehicle telemetry console, bracket `[E]` hold interaction prompts, ops alert toasts, supply pickup feed, radio voice badge, comms chat overlay (auto-yields to `d8-chat`) and vanilla menu recolouring — with GPU-optimised `transform`/`opacity` animations (`Config.Animations = true`).

## What you get

- **Six field colour presets**: `phosphor`, `amber_ops`, `hazard`, `crimson_ops`, `cobalt_tac` and `sandstorm`, plus per-element hex overrides (`Config.Colors`).
- **Segmented LED bio-telemetry**: discrete LED blocks for Health, Stamina, Ration (Food), Hydro (Water) and XP (`Segments = 8..20`), plus a Stealth threat-state tag (`SAFE` / `CAUTION` / `ALERT`) and optional CRT scanlines (`Scanlines = true`).
- **Ordnance panel with magazine pips**: live bullet-pip display (`ShowBulletPips = true`) alongside large stencil ammo readouts, weapon quality and durability bar.
- **Matching vanilla menu theme**: recolours Crafting, Inventory, Skills, Map, Quests, Looting, Traders and top navigation panels to match your field preset at server start.
- **All vanilla HUD screens & `d8-map` supported**: angled bearing tape with live degree box (`90° E`), tactical grid coordinates, Sector & POI intel plate, bracketed Buff tags, bracket Hitmarker, Action Timer, optional chamfered Toolbelt, automatic `d8-map` theme sync and top-left clearance for `d8-minimap` / `d8-radar`.
- **Per-player pause-menu settings**: players can customise preset, LED segments, scanlines, bullet pips, scale, units and widgets in the Day8 pause menu under **Resource settings**, or switch live with `/hudv3 <preset|#RRGGBB|reset>`.

## Built-in presets

| Preset | Look | Accent |
|---|---|---|
| `phosphor` | Tactical phosphor green & bunker olive (default) | `#4ade80` |
| `amber_ops` | Warm radar amber & dark gunmetal | `#f59e0b` |
| `hazard` | Industrial caution yellow & blackened steel | `#eab308` |
| `crimson_ops` | Night-ops red & matte carbon | `#ef4444` |
| `cobalt_tac` | Naval radar cyan-blue & dark slate | `#38bdf8` |
| `sandstorm` | Desert khaki-tan & dark earth | `#d6b078` |

## Configuration

Edit `config.lua` (created automatically from `config.default.lua` on first start):

```lua
Config = {
    Mode = 'hud',          -- 'hud' or 'vanilla'
    Theme = 'phosphor',    -- phosphor | amber_ops | hazard | crimson_ops | cobalt_tac | sandstorm
    Scanlines = true,
    Segments = 12,         -- 8 to 20 LED segments
    ShowBulletPips = true,
    ThemeMenus = true,
    Scale = 1.0,
    Opacity = 0.94,
    ClockFormat = 24,
    TemperatureUnit = 'C',
    AllowPlayerOverrides = true,
    ToggleKey = 'F6',
    ToggleCommand = 'hudv3',
}
```

## Install

1. Ensure your server runs **Day8Core 0.7.214** or newer (tested on 7 Days to Die 3.5).
2. Make sure no other HUD version (`d8-custom-hud-v1`, `d8-custom-hud-v2`, `d8-hud`, `orp-hud`) is ensured in `day8.cfg`.
3. Copy `resources/d8-custom-hud-v3` into your server's `resources/` folder.
4. Add `ensure d8-custom-hud-v3` to `day8.cfg` and restart the server.
