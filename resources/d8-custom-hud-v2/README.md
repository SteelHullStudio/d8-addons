# d8-custom-hud-v2

<!-- links -->
**Page:** [d8-custom-hud-v2 on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/40-d8-custom-hud-v2) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-custom-hud-v2/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-custom-hud-v2` from the download into your server folder, add `ensure d8-custom-hud-v2` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-custom-hud-v2/issues).
<!-- links -->

![d8-custom-hud-v2 Glass-Tech Dock HUD preview](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v2.jpg)

![d8-custom-hud-v2 six built-in colour presets and dock layouts](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v2-themes.jpg)

**Glass-Tech Floating Dock HUD (v2)** and matching menu theme for vanilla 7 Days to Die servers on Day8. A minimalist frosted-glass floating dock centred above the toolbelt with a circular Level/XP halo medallion, pill compass, vertical glass buff chips and full colour control in `config.lua`. Standalone, with zero framework dependencies.

> **Important: run only one HUD version at a time.**
> `d8-custom-hud-v1` (Tactical Ring), `d8-custom-hud-v2` (Glass-Tech Dock), `d8-custom-hud-v3` (Military Field Ops) and `d8-custom-hud-v4` (Apex Horizon) are four completely separate HUD styles. Enable only **one** in `day8.cfg` (`ensure d8-custom-hud-v2`, **or** `v1`, **or** `v3`, **or** `v4`). If more than one is started by mistake, the built-in conflict guard detects it and steps aside automatically.

## Other HUD styles in this series

- **v1 — Tactical Ring** (`d8-custom-hud-v1`): circular dual-ring Health & Stamina gauge in the bottom-left with gritty bordered survival panels.
- **v2 — Glass-Tech Dock** (this resource): frosted dark-glass floating dock centred above the toolbelt with minimalist pill telemetry.
- **v3 — Military Field Ops** (`d8-custom-hud-v3`): chamfered bunker-monitor panels with segmented LED bars, bearing readout and magazine pip counter.
- **v4 — Apex Horizon** (`d8-custom-hud-v4`): integrated bottom-centre split Health/Stamina bridge with twin Food/Water semi-arcs docked directly above a quality-glow 10-slot toolbelt, day-cycle compass bar and circular vehicle speedometer.

## Full Screen Replacement & GPU Animations (v0.2.0)

Replaces every available vanilla Day8 HUD screen out of the box — vitals, 10-slot toolbelt, compass pill, location badge, active weapon capsule, buffs, timed action bar, hitmarker + damage pop, combat target capsule, frosted vehicle speedometer, themed `[E]` hold interaction prompts, animated toast notifications, loot pickup pills, voice indicator, frosted chat overlay (auto-yields to `d8-chat`) and vanilla menu recolouring — with GPU-optimised `transform`/`opacity` animations (`Config.Animations = true`).

## What you get

- **Six modern colour presets**: `arctic`, `emerald`, `ember`, `cobalt`, `rose` and `monochrome`, plus per-element hex colour overrides (`Config.Colors`).
- **Frosted floating vitals dock**: wide Health & Stamina wings flanking a central Level medallion with an animated XP halo ring, Food/Water micro-bars and Stealth pill. Switch between `DockPosition = 'center'` or `'left'`, adjust `CornerRadius` (`0`–`20px`) and toggle `GlassGlow`.
- **Matching vanilla menu theme**: recolours Crafting, Inventory, Skills, Map, Quests, Looting, Traders and top navigation panels to match your chosen preset at server start.
- **All vanilla HUD screens & `d8-map` supported**: pill compass with live degree badge, Day / Time / Temperature chip, POI & Biome pill, Loot Stage & Kills, glass Buff chips with live countdowns, Weapon & Ammo capsule with game item icons, diamond Hitmarker, Action Timer, optional rounded Toolbelt, automatic `d8-map` theme sync and top-left clearance for `d8-minimap` / `d8-radar`.
- **Per-player pause-menu settings**: players can customise preset, dock position, corner radius, glow, scale, units and widgets in the Day8 pause menu under **Resource settings**, or switch live with `/hudv2 <preset|#RRGGBB|reset>`.

## Built-in presets

| Preset | Look | Accent |
|---|---|---|
| `arctic` | Crisp frost cyan & dark slate glass (default) | `#38bdf8` |
| `emerald` | Biotech mint-emerald & deep pine glass | `#10b981` |
| `ember` | Warm solar coral-orange & obsidian glass | `#f97316` |
| `cobalt` | Deep electric blue & midnight glass | `#3b82f6` |
| `rose` | Modern crimson-rose & smoked charcoal glass | `#f43f5e` |
| `monochrome` | Pure titanium white & matte black glass | `#d4d4d8` |

## Configuration

Edit `config.lua` (created automatically from `config.default.lua` on first start):

```lua
Config = {
    Mode = 'hud',             -- 'hud' or 'vanilla'
    Theme = 'arctic',         -- arctic | emerald | ember | cobalt | rose | monochrome
    DockPosition = 'center',  -- 'center' or 'left'
    CornerRadius = 12,        -- 0 to 20 px
    GlassGlow = true,
    ThemeMenus = true,
    Scale = 1.0,
    Opacity = 0.90,
    ClockFormat = 24,
    TemperatureUnit = 'C',
    AllowPlayerOverrides = true,
    ToggleKey = 'F6',
    ToggleCommand = 'hudv2',
}
```

## Install

1. Ensure your server runs **Day8Core 0.7.214** or newer (tested on 7 Days to Die 3.5).
2. Make sure no other HUD version (`d8-custom-hud-v1`, `d8-custom-hud-v3`, `d8-hud`, `orp-hud`) is ensured in `day8.cfg`.
3. Copy `resources/d8-custom-hud-v2` into your server's `resources/` folder.
4. Add `ensure d8-custom-hud-v2` to `day8.cfg` and restart the server.
