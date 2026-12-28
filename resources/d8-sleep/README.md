# d8-sleep

<!-- links -->
**Page:** [d8-sleep on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/36-d8-sleep) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-sleep/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.206 or newer. Install: copy `resources/d8-sleep` from the download into your server folder, add `ensure d8-sleep` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-sleep/issues).
<!-- links -->

Sleep through the night. At night, look at a bed or bedroll and press **Z** (or type `/sleep`): you lie down on it.
Press it again to get up. Z is only the default: each player can change it on the Day8 tab of the game's Controls
settings. It is not the use key on purpose: on a bed that key belongs to the game's own prompt (spawn point, pick up),
so sleeping never sets a spawn point or picks a bed up.

- **Alone** (single player, or the only one online) the night passes at once: a short fade to black, and it is morning.
- **On a server** a share of the players must sleep (half by default). Everyone sees how many sleep and how many are
  needed; when enough do, everyone gets the fade and wakes up in the morning.
- **/skipnight** skips the night for everyone: for admins and players with the permission `d8sleep.skipnight`
  (`add_ace group.admin d8sleep.skipnight allow` in day8.cfg).
- **Blocked by default**: during a blood moon and on the evening of a blood moon day, and with a zombie within 12 m
  (you cannot lie down, and a sleeper is woken). Both are switchable.
- **Your own bed**: a bed or bedroll someone placed while d8-sleep runs is theirs, whichever part of a large bed
  you look at. Older beds and the beds of POIs are everyone's.
- **Woken** when you walk off the bed, when a zombie comes close, and when you die.

Requires Day8Core 0.7.206 or newer (stable 0.7.214 is fine). No page work and no script runs by day; at night a
player's game looks at the block under the crosshair 2.5 times a second while they are awake.

## What the skipped hours do

The clock jumps, as the game's own `settime` command does:

| | |
| --- | --- |
| Food, water, stamina | unchanged: the game runs them on real time, so a skipped night costs nothing |
| Crafting queues, forges, campfires | unchanged: they run on real time too, so they are not further either |
| Air drops, crop growth, anything counting world hours | sees the hours as passed |
| Blood moon | never skipped while `BlockOnBloodMoon` is on |

A server that wants sleep to cost something listens to `d8-sleep:nightSkipped` (below) and applies it.

## Config

On the first start Day8 makes `config.lua` from `config.default.lua`; every setting is explained there.

| Key | Default | Meaning |
| --- | --- | --- |
| `SleepFrom`, `SleepUntil` | `21`, `4` | the hours you may lie down |
| `WakeHour`, `WakeMinute` | `6`, `0` | the morning everyone wakes up at |
| `SleepShare` | `0.5` | the share of the players that must sleep (rounded up) |
| `IgnoreJoinedSeconds` | `30` | players who just joined are not counted yet |
| `BlockOnBloodMoon` | `true` | no sleep during a blood moon and on its evening |
| `EnemyRadius`, `EnemyKinds` | `12`, `{ 'zombie' }` | no sleep with enemies this close |
| `OwnBedOnly` | `true` | a bed placed by someone else is theirs |
| `BedPrefixes`, `ExtraBeds` | the game's beds and bedrolls | which blocks are beds |
| `Key`, `Command` | `'Z'`, `'sleep'` | the default key and the chat command; `false` switches either off |
| `MaxDistance` | `3` | how far the bed may be |
| `LieDown` | `true` | lie on the bed while asleep, seen by everyone |
| `FadeOutMs`, `FadeInMs` | `1500`, `1500` | the fade |
| `SkipCommand`, `SkipAce` | `'skipnight'`, `'d8sleep.skipnight'` | the admin command; `false` switches it off |
| `Texts` | English | every text players see |

## For other scripts

Exports (server):
```lua
local s = exports['d8-sleep']
s:IsNight()                 -- true in the sleeping hours
s:IsSleeping(source)
s:GetSleepers()             -- { source, ... }
s:GetNeeded()               -- how many must sleep now
s:CanSleep()                -- true, or false and why
s:SkipNight('my reason')    -- the fade and the morning, now
s:WakePlayer(source)
s:BlockSkip('my-resource', 'it is always night')   -- nobody can sleep until UnblockSkip or your resource stops
s:UnblockSkip('my-resource')
```
Events (server, `AddEventHandler`):
```lua
AddEventHandler('d8-sleep:started', function(source, bed) end)          -- bed = { x, y, z, bed }
AddEventHandler('d8-sleep:stopped', function(source, why) end)          -- 'up', 'left', 'woken', 'morning', 'day', 'bloodmoon', 'blocked', 'died'
AddEventHandler('d8-sleep:nightSkipped', function(info) end)            -- fromDay, fromHour, fromMinute, toDay, toHour, toMinute, reason, by
```
For example a cost per night: `AddEventHandler('d8-sleep:nightSkipped', function(i) for _, s in ipairs(GetPlayers()) do AddPlayerBuff(s, 'buffHungry') end end)`.
