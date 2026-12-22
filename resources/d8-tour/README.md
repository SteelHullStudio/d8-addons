# d8-tour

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

## Keys and controls

Space pause · ← → previous / next · M or Tab all stops · Esc the stop menu. The exit button gives the cursor back to the
game for 10 seconds so Esc opens the game menu (Quit is there).

## Commands

| Command | Who | What |
|---|---|---|
| `/tour leave` | admins (`d8tour.admin` or game admin) | step out of the tour, back on the ground at `ReleaseSpot` |
| `/tour join` | admins | back into the tour |

## Config

See `config.default.lua`: the stops with their titles and texts, the waiting and release spots, clock, weather, studios,
timing, the tour's look (`SetPostProcess`), the intro and the last screen. Copy it to `config.lua` to change it.

## Tests

```
luajit tests/stub_run.lua <path to resources/d8-tour>
```

runs the server director and the visitor's game against stub natives and d8-showcase's real scenes.

## Credits

Fonts: Saira Stencil One and Barlow Condensed, SIL Open Font License (see `html/fonts/`).
