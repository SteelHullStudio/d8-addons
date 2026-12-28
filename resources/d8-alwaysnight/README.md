# d8-alwaysnight

<!-- links -->
**Page:** [d8-alwaysnight on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/37-d8-alwaysnight) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-alwaysnight/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-alwaysnight` from the download into your server folder, add `ensure d8-alwaysnight` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-alwaysnight/issues).
<!-- links -->

The sun is gone. Zombies move, sense and spawn as they do at night, all day long, and the sky is as dark as you set
it: from dusk to pitch black. The world clock runs on, so days still count, traders open and close at their hours,
quests and timers go on, and the blood moon comes on its day and still shows red.

Server only: nothing runs on a timer. The sky is set once at the start, after a command or an export, and the core
sends it to every player, also to players who join later. Stopping the resource gives the sun back.

## What needs which core

| | Day8Core 0.7.206 to 0.7.240 | Day8Core 0.7.241 and later |
| --- | --- | --- |
| Darkness (fog, fog colour, clouds) | yes | yes |
| Zombies as at night: speed, senses, night spawns | no, they follow the clock | yes |
| Sun and moon held at midnight | no | yes |

On an older core the server log says once that only the darkness is shown.

## With d8-weather and d8-sleep

- **d8-weather**: both resources draw on the same sky. While d8-weather sets fog or clouds (a storm, horde fog) its
  look wins; when it lets them go this darkness is back. Its temperatures, rain and snow are left alone. The game's
  own temperature still follows the clock.
- **d8-sleep**: there is no morning to sleep towards, so d8-sleep says there is nothing to skip (`BlockSkip`), also
  when it starts later. `/alwaysnight off` lets people sleep again. `BlockSleep = false` leaves d8-sleep alone.

## Commands

`/alwaysnight on`, `/alwaysnight off`, `/alwaysnight <level>` (`dusk`, `night`, `black`): for admins and players
with the ace `d8alwaysnight.admin`. What an admin chooses is remembered after a restart.

```
add_ace group.admin d8alwaysnight.admin allow
```

## Config

Copy `config.default.lua` to `config.lua`; anything left out keeps its default.

| Key | Default | Meaning |
| --- | --- | --- |
| `Enabled` | `true` | on when the resource starts (until an admin switches it off) |
| `HoldNight` | `true` | zombies and sky as at night; `false`: only the darkness |
| `Level` | `'night'` | the darkness, one of `Darkness` |
| `Darkness` | `dusk`, `night`, `black` | per level `fogDensity` 0..1, `fogHeight` m, `fogColor` `{ r, g, b }` 0..1, `cloudCoverage` 0..1 or `false` |
| `BlockSleep`, `SleepResource` | `true`, `'d8-sleep'` | tell d8-sleep there is nothing to skip |
| `Command`, `Ace` | `'alwaysnight'`, `'d8alwaysnight.admin'` | the admin command; `false` switches it off |
| `Texts` | English | every text players and the log see |

A level of your own:

```lua
Config.Darkness.storm = { fogDensity = 0.35, fogHeight = 70, fogColor = { 0.10, 0.12, 0.16 }, cloudCoverage = 0.9 }
Config.Level = 'storm'
```

## For other scripts

Server exports:

| Export | Returns |
| --- | --- |
| `IsActive()` | `true` while always night is on |
| `IsNightHeld()` | `true` while zombies and sky are held at night (on, and the core can) |
| `Enable(on)` | switches it on (`true`) or off (`false`); `true` when that changed something |
| `SetLevel(name)` | `true` when the level exists |
| `GetLevel()`, `GetLevels()` | the current level, all level names |

Server event `d8-alwaysnight:changed(on, level, held)` after every change.

```lua
-- a quest that brings the sun back for a while
local night = exports['d8-alwaysnight']
night:Enable(false)
SetTimeout(10 * 60 * 1000, function() night:Enable(true) end)

AddEventHandler('d8-alwaysnight:changed', function(on, level, held)
    print(('always night %s (%s), zombies held: %s'):format(on and 'on' or 'off', level, tostring(held)))
end)
```

Without this resource the same night is one line for any server script on Day8Core 0.7.241 and later:

```lua
SetAtmosphereOverrides({ allTime = 'night' })
```
