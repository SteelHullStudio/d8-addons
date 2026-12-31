# d8-custom-hud-v1

<!-- links -->
**Page:** [d8-custom-hud-v1 on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/39-d8-custom-hud-v1) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-custom-hud-v1/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-custom-hud-v1` from the download into your server folder, add `ensure d8-custom-hud-v1` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-custom-hud-v1/issues).
<!-- links -->

![d8-custom-hud-v1 Tactical Ring HUD preview](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v1.jpg)

![d8-custom-hud-v1 six built-in colour presets and layouts](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v1-themes.jpg)

**Tactical Ring HUD (v1)** and matching menu theme for vanilla 7 Days to Die servers on Day8. Pick one of six built-in colour presets or set your own hex colours, layout, scale, units and visible widgets straight in `config.lua`. Standalone, with zero framework dependencies.

> **Important: run only one HUD version at a time.**
> `d8-custom-hud-v1` (Tactical Ring), `d8-custom-hud-v2` (Glass-Tech Dock), `d8-custom-hud-v3` (Military Field Ops) and `d8-custom-hud-v4` (Apex Horizon) are four completely separate HUD styles. Enable only **one** in `day8.cfg` (`ensure d8-custom-hud-v1`, **or** `v2`, **or** `v3`, **or** `v4`). If more than one is started by mistake, the built-in conflict guard detects it and steps aside automatically.

## Other HUD styles in this series

- **v1 — Tactical Ring** (this resource): circular dual-ring Health & Stamina gauge in the bottom-left with gritty bordered survival panels.
- **v2 — Glass-Tech Dock** (`d8-custom-hud-v2`): frosted dark-glass floating dock centred above the toolbelt with minimalist pill telemetry.
- **v3 — Military Field Ops** (`d8-custom-hud-v3`): chamfered bunker-monitor panels with segmented LED bars, bearing readout and magazine pip counter.
- **v4 — Apex Horizon** (`d8-custom-hud-v4`): integrated bottom-centre split Health/Stamina bridge with twin Food/Water semi-arcs docked directly above a quality-glow 10-slot toolbelt, day-cycle compass bar and circular vehicle speedometer.

## Full Screen Replacement & GPU Animations (v0.2.0)

Replaces every available vanilla Day8 HUD screen out of the box — vitals, 10-slot toolbelt, compass, location badge, active weapon & ammo, buffs, timed action bar, hitmarker + damage pop, combat target banner, circular vehicle speedometer, themed `[E]` hold interaction prompts, animated toast notifications, loot pickup feed, voice indicator, custom chat overlay (auto-yields to `d8-chat`) and vanilla menu recolouring — with GPU-optimised `transform`/`opacity` animations (`Config.Animations = true`).

## What you get

- **Six built-in colour presets**: `amber`, `steel`, `blood_red`, `verdigris`, `ice_blue` and `violet`, plus per-element hex colour overrides (`#RRGGBB` or `R,G,B`).
- **Matching menu theme**: recolours vanilla Crafting, Inventory, Skills, Map, Quests, Looting, Traders and top navigation panels to match your HUD colours at server start.
- **Two vitals layouts**: circular dual-ring Health & Stamina gauge (with compact Food/Water pills or vertical side bars) or compact horizontal bars.
- **All vanilla HUD elements supported**: cardinal compass strip with Day / Time / Temperature, Biome & POI badge, Stealth meter, Loot Stage & Kills strip, Active Weapon & Ammo card with game item icons, XP bar, Active Buffs with live countdowns, Hitmarker, Action Timer, optional custom 10-slot Toolbelt and optional coordinates.
- **Per-player pause-menu settings**: when enabled (`AllowPlayerOverrides = true`), players can pick their own preset, layout, scale, opacity, 12/24h clock, °C/°F and widgets in the Day8 pause menu under **Resource settings**, or switch presets with `/hudv1 <preset|#RRGGBB|reset>`.
- **Zero conflict & d8-map sync**: leaves the top-left corner clear for `d8-minimap` and `d8-radar`, automatically syncs its theme colours to `d8-map` and steps aside while the full-screen map is open, and pauses cleanly if another HUD resource (`d8-hud`, `orp-hud`, `d8-custom-hud-v2`, `d8-custom-hud-v3`) is running.

## Built-in presets

| Preset | Look | Accent |
|---|---|---|
| `amber` | Warm burnt amber & gold highlights (default) | `#d98a2b` |
| `steel` | Cool brushed gunmetal & silver | `#8fa3b8` |
| `blood_red` | Deep crimson & dark iron | `#c82829` |
| `verdigris` | Oxidized copper & teal-emerald | `#2fa88f` |
| `ice_blue` | Frost cyan & tactical blue | `#3c99e6` |
| `violet` | Dark amethyst & royal violet | `#934cd9` |

## Configuration

Edit `config.lua` (created automatically from `config.default.lua` on first start):

```lua
Config = {
    Mode = 'hud',               -- 'hud' or 'vanilla'
    Theme = 'amber',            -- amber | steel | blood_red | verdigris | ice_blue | violet
    Colors = {
        Accent = '#ff6b1a',     -- override any colour, or leave nil to keep the preset
        Health = '#e03535',
    },
    ThemeMenus = true,          -- apply the palette to vanilla menus as well
    VitalsStyle = 'ring',       -- 'ring' or 'bars'
    FoodWaterStyle = 'compact', -- 'compact' or 'bars' (in ring mode)
    Scale = 1.0,                -- 0.75 to 1.40
    Opacity = 0.92,             -- 0.40 to 1.00
    ClockFormat = 24,           -- 24 or 12
    TemperatureUnit = 'C',      -- 'C' or 'F'
    AllowPlayerOverrides = true,
    ToggleKey = 'F6',
    ToggleCommand = 'hudv1',
}
```

## Commands and keys

- **F6** (rebindable under Controls → Day8): hide or show the HUD.
- `/hudv1`: toggle the HUD.
- `/hudv1 <preset>`: switch to `amber`, `steel`, `blood_red`, `verdigris`, `ice_blue` or `violet` (when `AllowPlayerOverrides = true`).
- `/hudv1 #RRGGBB`: try a custom accent colour live.
- `/hudv1 reset`: return to the server's `config.lua` theme.

## Install

1. Ensure your server runs **Day8Core 0.7.214** or newer (tested on 7 Days to Die 3.5).
2. Make sure no other HUD version (`d8-custom-hud-v2`, `d8-custom-hud-v3`, `d8-hud`, `orp-hud`) is ensured in `day8.cfg`.
3. Copy `resources/d8-custom-hud-v1` into your server's `resources/` folder.
4. Add `ensure d8-custom-hud-v1` to `day8.cfg` and restart the server.
5. Edit `resources/d8-custom-hud-v1/config.lua` to pick your theme, colours and layout.

## Exports

- Server: `exports['d8-custom-hud-v1']:GetTheme()`, `exports['d8-custom-hud-v1']:IsActive()`
- Client: `exports['d8-custom-hud-v1']:SetHudVisible(bool)`, `exports['d8-custom-hud-v1']:GetActiveTheme()`, `exports['d8-custom-hud-v1']:SetSpotlight(opts)`
