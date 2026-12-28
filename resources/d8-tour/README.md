# d8-tour

<!-- links -->
**Page:** [d8-tour on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/8-day8-addons) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge, in the pack](https://www.curseforge.com/sdtd/mods/day8-addons) · [GitHub releases](https://github.com/SteelHullStudio/d8-addons/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.205 or newer. Install: copy `resources/d8-tour` from the download into your server folder, add `ensure d8-tour` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-addons/issues).
<!-- links -->

A guided tour for a showcase server. Every visitor is held from the moment they join (unseen, frozen and safe) and sees
the server's scenes through a cinematic camera, with a short story per stop: one after the other, or picked from a
menu. Nobody walks around; the tour ends with how to run your own Day8 server.

Needs Day8Core 0.7.205 or newer and **d8-showcase 0.4.2** or newer (the stops are its scenes).

## Install

```
ensure d8-showcase
ensure d8-tour
```

and the resources the stops show (the d8 addons, d8-weather, d8-rails, d8-admin). A stop whose scene or resource is not
on the server is left out.

**It is off until you turn it on**, because it holds **every** joining player: use it only on a server that is a
showroom, with `Config.Enabled = true` in `d8-tour/config.lua`. A server that ensures every Day8 addon at once keeps
playing as normal.

## How it works

- At start d8-tour holds joining players (`SetJoinHold`) at a waiting spot high above Diersville, so the town loads
  below while they read the welcome.
- A visitor's game asks for a stop by its number, nothing else. The server builds the stop and puts the visitor there:
  - **studio scenes** (d8-showcase's sky studio) are built per visitor, in a studio of their own beside d8-showcase's
    (`Studios` at once, `StudioSpacing` apart); a visitor beyond that skips the studio stops;
  - **scenes on the ground** are shared: the first visitor who comes places the props, vehicles or railway, the last
    one who leaves takes them away. d8-showcase puts every block back as it was.
  - **the loop stop** (`d8-rails-close`, d8-rails 0.1.15) lays an open loop in the visitor's own studio and puts
    them beside its open end; build mode and auto-complete show the piece made to measure that closes it, with its
    cost. The loop goes when the visitor moves on. A shared railway on the ground is laid again by the next visitor
    after d8-rails restarted.
- The visitor's game flies the scene's camera (or a slow push-in at eye height), opens the demo screens of the scene and
  shows the story, the progress and the controls.
- The clock is kept at golden hour (`Clock`, set back only when it is more than `ClockSlack` minutes off, while a
  visitor changes stops) and the sky clear (`ClearWeather`, d8-weather's clear preset).

## The film: safe frame, spotlight, chapters

The tour is cut as a film. Nothing it explains lies under the black bars:

- **Safe frame** (`SafeFrame`, parts of the screen): the bars are 9.5% high, the frame starts at 12% from the top and
  the bottom. The story card stays in the left third.
- **Spotlight**: when a stop's subject is a screen of another resource, that resource shows it in the middle of the
  frame and larger, and the tour dims the picture around it. The card moves beside it.
- **Bars off**: a stop with `bars = false` (a full-screen page of a resource that has no spotlight yet) lets the bars
  glide away; the story becomes a caption at the bottom.
- **Chapters**: the first stop of a chapter shows the chapter's card on the black screen for `ChapterSeconds`.
- **Pace**: `ShotSeconds` per view, `FlightSeconds` per camera move, a `FadeSeconds` dip to black between stops.

```lua
Config.Stops = {
    { scene = 'd8-minimap', chapter = 'On your screen', chapterText = 'Every screen is a web page',
      title = 'A minimap', text = '...',
      spotlight = { resource = 'd8-minimap', scale = 2, hole = { w = 0.3, h = 0.6 } } },   -- in the middle, 2x
    { scene = 'd8-map', title = 'The world map', text = '...',
      spotlight = { resource = 'd8-map', place = 'frame' } },        -- a full-screen page inside the safe frame
    { scene = 'd8-autosort', title = 'Quick sort', text = '...',
      spotlight = { resource = 'd8-autosort', place = 'lift' } },    -- where it is, raised above the bottom bar
    { scene = 'd8-admin', title = 'An admin menu', text = '...', bars = false },
}
```

`hole` is the size of the subject on screen (width and height, parts of the screen): the dim stays clear over it.

### SetSpotlight: the same export on every screen the film shows

d8-minimap, d8-radar, d8-weight, d8-crops, d8-map, d8-buildassist, d8-autosort and d8-doors have it (client):

```lua
local e = exports['d8-minimap']
e.SetSpotlight(e, { place = 'center', scale = 2, safe = { top = 0.12, bottom = 0.12, side = 0.04 },
    by = GetCurrentResourceName() })
-- ...
e.SetSpotlight(e, nil)   -- back to the player's own place and size
```

- `place`: `center` (the middle of the safe frame, `scale` times larger at most, never past the frame), `lift` (where
  it is, raised above the bottom of the frame) or `frame` (a full-screen page inside the frame).
- Nothing is saved. When the resource named in `by` stops, the screen goes back by itself.
- A new screen (a menu style, your own HUD) that wants to be in the film gives the same export: the page takes the
  message `{ type = 'spotlight', opts = <the table, or false> }` and moves its root element. Then the film needs only
  a stop with `spotlight = { resource = '<your resource>' }`.

### The opening: beats

The first stop tells, in about 20 seconds, what Day8 does for a plain game and for a modded one, before any single
feature. A stop with `beats` shows them instead of the scene's views: one caption after another (`BeatSeconds` each),
each with its own camera move (offsets from the scene's place, like a d8-showcase camera).

```lua
{ scene = 'd8-world-town', title = 'A Day8 server', text = '...', beats = {
    { kicker = 'Plain game', title = 'The game as it is', text = '...',
      camera = { from = { pos = { 22, 1.9, -3.5 }, lookAt = { -40, 2.2, 2 } }, pos = { 28, 14, -3.5 }, lookAt = { -40, 0, 2 } } },
    { kicker = 'Modded game', title = 'Your mods, and more', text = '...', seconds = 5 },
} }
```

### The menu styles: Config.StyleChapter

Off until the style resources exist (`Enabled = false`). On, every started resource in `StyleChapter.Stops` becomes a
stop where `Stops` has `{ styles = true }`, the first with the chapter card, all in front of `StyleChapter.Scene`. A
style gives two client exports: `SetSpotlight(opts)` (above) and

```lua
exports('ShowcaseDemo', function(step)
    -- step 1, 2, ...: show demo state `step` with fixed demo data (never the player's own state);
    -- nil: back to the real game data. Returns how many steps there are.
    return 3
end)
```

The film shows each step for `StyleChapter.StepSeconds`, then calls `ShowcaseDemo(nil)` and `SetSpotlight(nil)`. It
also does so when the tour ends.

## Keys and controls

Space pause · ← → previous / next · M or Tab all stops · Esc the stop menu. The exit button gives the cursor back to the
game for 10 seconds so Esc opens the game menu (Quit is there).

## Commands

| Command | Who | What |
|---|---|---|
| `/tour leave` | admins (`d8tour.admin` or game admin) | step out of the tour, back on the ground at `ReleaseSpot` |
| `/tour join` | admins | back into the tour |

## Config

See `config.default.lua`: the stops with their titles, texts, chapters and spotlights, the safe frame and the dim, the waiting and release spots, clock, weather, studios,
timing, the tour's look (`SetPostProcess`), the intro and the last screen. Copy it to `config.lua` to change it.

## Tests

```
luajit tests/stub_run.lua <path to resources/d8-tour>
```

runs the server director and the visitor's game against stub natives and d8-showcase's real scenes.

`tests/page_check.html` checks the page itself: it stacks the tour page over the minimap, map and quick-sort pages
the way Day8 stacks resource pages, plays a spotlight, a framed page, a raised strip and the cold open, and says
whether anything lies under the bars. Serve the resources folder over http and open it at 1920x1080 and 1280x800:

```
python3 -m http.server 8000 --directory resources   # then http://localhost:8000/d8-tour/tests/page_check.html
```

## Credits

Fonts: Saira Stencil One and Barlow Condensed, SIL Open Font License (see `html/fonts/`).
