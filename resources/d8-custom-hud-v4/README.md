# d8-custom-hud-v4

<!-- links -->
**Page:** [d8-custom-hud-v4 on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/42-d8-custom-hud-v4) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-custom-hud-v4/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-custom-hud-v4` from the download into your server folder, add `ensure d8-custom-hud-v4` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-custom-hud-v4/issues).
<!-- links -->

![d8-custom-hud-v4 Apex Horizon HUD in-game preview](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v4.jpg)

![d8-custom-hud-v4 vehicle speedometer, target bar, prompts and toasts](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v4-action.jpg)

![d8-custom-hud-v4 six built-in colour presets](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-custom-hud-v4-themes.jpg)

A standalone, modern combat & survival HUD overhaul for **vanilla 7 Days to Die** powered by Day8 Lua. Designed around an integrated bottom-centre vitals bridge directly above a 10-slot quality-glow toolbelt, a day/night cycle compass bar, a circular vehicle speedometer dashboard, and GPU-optimised animations across every replaceable HUD screen. Tested on 7 Days to Die 3.5 with zero framework or roleplay dependencies.

> **Important — Only run ONE Custom HUD version at a time:**
> `d8-custom-hud-v1`, `d8-custom-hud-v2`, `d8-custom-hud-v3` and `d8-custom-hud-v4` are four completely different HUD layouts. Only add **one** of them to `day8.cfg`. If more than one HUD resource (or `d8-hud`) is active at the same time, `d8-custom-hud-v4` automatically steps aside so nothing overlaps.

## What Makes v4 Different

- **Integrated Bottom-Centre Vitals Bridge + Quality-Glow Toolbelt**: Split Health (left) and Stamina (right) bars flank twin semi-circle Food & Water arcs with a central Level/Shield badge, docked directly above a 10-slot toolbelt with tier-coloured quality glow frames, durability strips and slot tabs.
- **Day/Night Cycle Compass & Combat Target Bar**: Top-centre chamfered `[DAY]` | Compass | `[CLOCK]` pill with a live sun/moon day-cycle timeline bar and an automatic combat target banner when hitting enemies.
- **Circular Vehicle Speedometer Remake**: Automatically switches into the bottom-right corner when driving any vehicle, showing a segmented speed arc (`km/h` or `mph`), fuel gauge, vehicle health column, headlights state and elevation.
- **Replaces All Available Vanilla HUD Screens**: Vitals, 10-slot toolbelt, compass, day/time, location pin, active weapon & giant ammo readout, buffs & debuffs, timed actions, hitmarker + damage pop, interaction prompts (`[E]` hold progress), animated toast notifications, loot pickup feed, voice badge, custom chat overlay (auto-yields to `d8-chat`) and vanilla menu + quality tier recolouring (`qualityinfo.xml`).
- **GPU-Optimised Animations**: Smooth `transform` / `opacity` transitions, damage edge vignette, low-vital pulse, toolbelt active-slot lift, weapon swap slide and toast transitions — with a one-line `Animations = false` toggle for low-spec PCs.

## Quick Setup

1. Drop `d8-custom-hud-v4` into your server's `resources/` folder.
2. Add `ensure d8-custom-hud-v4` to `day8.cfg` (make sure `d8-hud`, `d8-custom-hud-v1`, `v2` and `v3` are **not** started).
3. Start the server once so Day8 creates `config.lua`, then pick a preset or custom hex colours:

```lua
Config.Theme = 'horizon' -- 'horizon' | 'amber' | 'crimson' | 'emerald' | 'cobalt' | 'violet'
Config.Colors.Accent = '#3b96f5'
Config.Animations = true
Config.ThemeQualityColors = true
```

## Built-in Presets

- `horizon` — Signature dark charcoal, crisp white, crimson health & emerald stamina
- `amber` — Warm obsidian & burnt amber
- `crimson` — Blood moon dark iron & crimson glow
- `emerald` — Biohazard slate & neon emerald
- `cobalt` — Frost steel & cyber cobalt blue
- `violet` — Gunmetal & ultraviolet

## Player Controls & World Map Sync

- **`F6`** — Toggle the HUD on/off (rebindable under Controls → Day8).
- **`T`** — Open the themed chat input (automatically disabled if `d8-chat` is running).
- **`/hudv4 <preset|#RRGGBB|reset>`** — Switch colour theme live when `AllowPlayerOverrides = true`.
- **Pause Menu → Resource settings → Custom HUD v4** — Personalise theme, animations, scale, opacity, units and widgets.
- **`d8-map` integration** — Automatically syncs your active theme colours with `d8-map` and hides the HUD while the full-screen world map is open.
