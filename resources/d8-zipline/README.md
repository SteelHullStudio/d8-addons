# d8-zipline

<!-- links -->
**Page:** [d8-zipline on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-zipline` from the download into your server folder, add `ensure d8-zipline` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

Cables between two points that you ride hanging from a trolley. Build two anchors, run a cable between them, hang on and
slide down. Back up goes by hand, or with a powered winch.

## Building one

1. Craft two **Zipline Anchors** at a workbench and place them, at most 100 metres apart. A rider hangs a little over
   2 metres under the cable, so an anchor belongs above a high floor: on a wall, a post or a roof edge.
2. Look at the first anchor, press the use key (**E**): the cable is fastened there. Go to the other anchor and press it again.
3. The cable hangs through by its length, and costs iron for every metre.

A cable is refused, with the reason, when it is too long, too short or too steep, when something is in the way, when an anchor
is too close to its floor, when one of the ends is on land where you may not build, or when an anchor is full.
Break an anchor and its cables are gone. Something built under a cable later does not break it: riders stop before it.

| Command | |
| --- | --- |
| `/zipline start` | run a cable from the anchor next to you (the same as the use key) |
| `/zipline stop` | drop the cable you are running |
| `/zipline remove` | take your cable down; half of the iron comes back |
| `/zipline list` | every cable, for admins |

Admins, and players with the permission `d8-zipline.admin`, may take down every cable
(`add_ace group.admin d8-zipline.admin allow` in day8.cfg).

## Riding

Press the use key at an anchor, or anywhere along the cable that your hands reach.

| Key | |
| --- | --- |
| **W** | pull yourself along: uphill slowly and for stamina, or quickly when a winch with power is at that end |
| **S** | brake; standing still: turn round |
| **Space** | let go, wherever you are. The fall and its damage are the game's own |

Players change the keys on the Day8 tab of the game's Controls settings.

- The slope, your weight (a full backpack is heavier), the wheels and the wind make the speed. A nearly flat cable does not
  start by itself.
- The trolley brakes before the end and before another rider, and you step off by yourself where there is a floor.
- A hard hit, dying, a broken anchor or leaving the game ends the ride.
- Your own game moves you, so a slow line does not make the ride stutter. The server checks every place and speed that a game
  reports, and ends a ride that gravity, arms or the winch cannot explain.

The **Zipline Winch** is an anchor with a motor. Connect it to a generator with the game's wire tool (20 watts).

## Settings

Copy `config.default.lua` to `config.lua` and keep only what you change. Every number, key and text is in there. Example:

```lua
Config = {
    Link  = { MaxLength = 120, Items = {} },       -- longer, and a cable costs nothing
    Ride  = { MaxSpeed = 14, LetGoWhenHit = false },
    Winch = { NeedsPower = false },
    Look  = { View = 'third' },
}
```

## For other scripts

Server:

```lua
local zip = exports['d8-zipline']

-- Two anchors that are already placed. The owner (a player's steamId) may be left out.
local id, why = zip:LinkAnchors({ x = 100, y = 72, z = -40 }, { x = 100, y = 60, z = 20 })
if not id then print('no cable: ' .. why) end

zip:GetZiplines()        -- { { id, a, b, length, owner, ownerName, power, riders }, ... }
zip:RemoveZipline(id)
zip:IsRiding(source)     -- the id of the cable, or false
zip:LetGo(source)

AddEventHandler('d8-zipline:linked',  function(id, owner) end)
AddEventHandler('d8-zipline:removed', function(id, why) end)
AddEventHandler('d8-zipline:started', function(source, id) end)
AddEventHandler('d8-zipline:ended',   function(source, id, why) end)
```

Client: the exports `IsRiding()`, `LetGo()` and `GetRide()` (`{ id, speed, metres, length }` or nil, for a speed bar of your
own), and the events `d8-zipline:started (id)` and `d8-zipline:ended (id, why)`.

## What it needs

Building and riding work from Day8Core **0.7.214**. Some parts need a newer one, and are simply different without it:

| Part | From | On an older one |
| --- | --- | --- |
| Other players hang on the trolley | 0.7.216 | you see their trolley; their body follows as the game shows it |
| The cable is one thin line, the trolley has a shape | the version with `AddLightFigure` | a row of small beads and a small block |
| Your speed goes along when you let go | newer than 0.7.237 | you drop straight down |
| Exact time between two frames | newer than 0.7.237 | evened out from whole milliseconds |
| The game itself tells which blocks are in the way | newer than 0.7.237 | a list of names in the settings (`Way.Pass`) |

In first person you see the trolley above you, not your own arms.
