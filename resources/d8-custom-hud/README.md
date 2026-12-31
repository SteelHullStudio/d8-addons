# d8-custom-hud

<!-- links -->
**Page:** [d8-custom-hud on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/39-d8-custom-hud) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-custom-hud/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-custom-hud` from the download into your server folder, add `ensure d8-custom-hud` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-custom-hud/issues).
<!-- links -->

![d8-custom-hud Amber HUD preview](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud.jpg)

![d8-custom-hud six built-in colour presets and layouts](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-themes.jpg)

A customizable HUD and matching menu theme for vanilla 7 Days to Die servers on Day8. Pick one of six built-in colour presets or set your own hex colours, layout, scale, units and visible widgets straight in `config.lua`. Standalone, with zero framework dependencies.

## What you get

- **Six built-in colour presets**: `amber`, `steel`, `blood_red`, `verdigris`, `ice_blue` and `violet`, plus per-element hex colour overrides (`#RRGGBB` or `R,G,B`).
- **Matching menu theme**: optionally recolours vanilla Crafting, Inventory, Skills, Map, Quests, Looting, Traders and top navigation panels to match your HUD colours at server start.
- **Two vitals layouts**: a circular dual-ring Health & Stamina gauge (with compact Food/Water pills or vertical side bars) or compact horizontal bars.
- **Modular HUD widgets**: cardinal compass strip with Day / Time / Temperature, Biome & POI badge, Stealth meter, Loot Stage & Kills strip, Active Weapon & Ammo card with game item icons, XP bar, Active Buffs with live countdowns, Hitmarker, Action Timer, optional custom 10-slot Toolbelt and optional coordinates.
- **Two modes**: `'hud'` (themed HUD overlay + matching vanilla menus) or `'vanilla'` (keeps the vanilla HUD and applies your colours to the vanilla bars and menus).
- **Per-player pause-menu settings**: when enabled (`AllowPlayerOverrides = true`), players can pick their own preset, layout, scale, opacity, 12/24h clock, °C/°F and widgets in the Day8 pause menu under **Resource settings**, or switch presets with `/customhud <preset|#RRGGBB|reset>`.
- **Zero conflict & d8-map sync**: leaves the top-left corner clear for `d8-minimap` and `d8-radar`, automatically syncs its theme colours to `d8-map` and steps aside while the full-screen map is open, and pauses cleanly if another HUD resource (`d8-hud` or `orp-hud`) is already running.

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
    Mode = 'hud',             -- 'hud' or 'vanilla'
    Theme = 'blood_red',      -- amber | steel | blood_red | verdigris | ice_blue | violet
    Colors = {
        Accent = '#ff6b1a',   -- override any colour, or leave nil to keep the preset
        Health = '#e03535',
    },
    ThemeMenus = true,        -- apply the palette to vanilla menus as well
    VitalsStyle = 'ring',     -- 'ring' or 'bars'
    FoodWaterStyle = 'compact', -- 'compact' or 'bars' (in ring mode)
    Scale = 1.0,              -- 0.75 to 1.40
    Opacity = 0.92,           -- 0.40 to 1.00
    ClockFormat = 24,         -- 24 or 12
    TemperatureUnit = 'C',    -- 'C' or 'F'
    AllowPlayerOverrides = true,
    ToggleKey = 'F6',
    ToggleCommand = 'customhud',
}
```

Top-level settings can also be set in `day8.cfg`, for example:

```cfg
d8-custom-hud.Theme verdigris
d8-custom-hud.TemperatureUnit F
```

## Commands and keys

- **F6** (rebindable under Controls → Day8): hide or show the custom HUD.
- `/customhud`: toggle the HUD.
- `/customhud <preset>`: switch to `amber`, `steel`, `blood_red`, `verdigris`, `ice_blue` or `violet` (when `AllowPlayerOverrides = true`).
- `/customhud #RRGGBB`: try a custom accent colour live.
- `/customhud reset`: return to the server's `config.lua` theme.

## Install

1. Ensure your server runs **Day8Core 0.7.214** or newer (tested on 7 Days to Die 3.5).
2. Copy `resources/d8-custom-hud` into your server's `resources/` folder.
3. Add `ensure d8-custom-hud` to `day8.cfg` and restart the server.
4. Edit `resources/d8-custom-hud/config.lua` to pick your theme, colours and layout.

## Exports

- Server: `exports['d8-custom-hud']:GetTheme()`, `exports['d8-custom-hud']:IsActive()`
- Client: `exports['d8-custom-hud']:SetHudVisible(bool)`, `exports['d8-custom-hud']:GetActiveTheme()`, `exports['d8-custom-hud']:SetSpotlight(opts)`
