# d8-no-demolishers

<!-- links -->
**Page:** [d8-no-demolishers on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-no-demolishers` from the download into your server folder, add `ensure d8-no-demolishers` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Removes Demolisher zombies (`zombieDemolition`) from entity spawn groups, or optionally keeps them in horde nights while turning off their block-destroying explosion.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `Mode = 'remove'` (default): removes `zombieDemolition` from every entity group; the one group that holds nothing else gets a soldier instead.
- `Mode = 'no_blast'`: keeps Demolishers spawning, sets the block damage of their explosion to `0`.
- `ZeroEntityDamage = false`: when using `'no_blast'`, set `true` to also zero explosion entity damage.
