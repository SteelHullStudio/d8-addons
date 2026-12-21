# Nexus page draft: Day8 Showcase (d8-showcase 0.4.1)

Not uploaded. Texts, pictures to take and the page settings for a Nexus page of its own, next to Day8 (8998) and
Day8 Addons (14618). The description is BBCode, in the style of the Day8 Addons page.

## Page settings

- **Name:** Day8 Showcase
- **Version:** 0.4.1 (file `d8-showcase_0.4.1.zip`: the `d8-showcase` folder, `README.md` inside; leave this
  `NEXUS.md` out of the zip)
- **Category:** Utilities (check the list; Modders Resources fits the scene writing too)
- **Tags:** Multiplayer, Server Side, Tools, Quality of Life (take the ones the tag search offers)
- **Language:** English
- **Requirements:** Day8 (mod 8998), Day8Core 0.7.176 or newer. Optional: d8-weather (its skies for the weather
  scenes) and d8-rails (the railway scenes).
- **Permissions:** MIT, like Day8 Addons (source on GitHub, SteelHullStudio/d8-addons).

**Summary (short description):**

> Pictures of your Day8 server, taken by the game. Stand somewhere, type /showcase here, and get golden hour, aerial,
> weather, night and studio shots of that spot. Resource makers script scenes with their own screens and demo data.

## Description (BBCode)

```
[size=5][b]Day8 Showcase[/b][/size]
Pictures of your [url=https://www.nexusmods.com/7daystodie/mods/8998]Day8[/url] server, taken by the game itself. Stand somewhere that looks good, look the way the pictures should look and type [b]/showcase here[/b]. The camera takes over for a few minutes and saves clean, high-resolution screenshots of that spot: no HUD, no crosshair, no hands. When it is done, everything is back as it was.

[size=4][b]What you get from /showcase here[/b][/size]
[list]
[*][b]Golden hour[/b]: the view from your spot as the sun goes down, with and without your HUD.
[*][b]A clear day[/b] and [b]dusk[/b].
[*][b]From above[/b]: a drone rises behind you and looks out over the land ahead.
[*][b]Storm, snow and fog[/b]: real weather, set for the shot and taken away again.
[*][b]Night[/b]: a clear night sky; with d8-weather, its northern lights.
[*][b]The sky studio[/b]: a floating set 70 blocks above your spot, with your own land as the backdrop. This is where product shots are made.
[/list]
It works on every world, Navezgane or generated, and needs nothing but Day8. Pictures are 16:9 at twice the size of a 1080p screen (3840 x 2160), or any size and shape you set.

[size=4][b]For resource makers[/b][/size]
A scene is a small Lua table: where (your spot, a named place or the sky studio), the time of day and the weather, the props to place, the screen to open with which demo data, the camera move and the shots. Run it again after every change and get the same pictures for your resource page, your README or your changelog.
[list]
[*]Three kinds of shots: [i]clean[/i] (the raw picture), [i]ui[/i] (your resource's page stays in the picture, and the same view without it is saved too) and [i]full[/i] (exactly as the player sees it).
[*]Open your page with the same event or export your server uses, with demo data shaped like the real payload. Give demo items; they are taken back afterwards.
[*]A cinematic camera with a glide, field of view and depth of field.
[*]/showcase rotations shows each block of a scene at all four rotations, so you know which one faces the camera.
[*]A manifest.json lists every picture with its title and caption, ready for a card or page maker.
[/list]
The default config comes with the scene packs of our own servers (the Day8 addons, Outpost Roleplay and the Feel mods): close to two hundred working examples, from HUD readouts to a railway with a train.

[size=4][b]Everything goes back[/b][/size]
A run teleports you, sets the time of day and the weather, places props and opens screens. When it ends (or you press End, leave, or the resource stops) you are back where you started, the clock goes back to the time the run started, the weather and the camera are yours again and every block is put back. Where you stand, the showcase never replaces a block of the world: props only go where there is air.
On a server where people play: the time and the weather are everyone's. Tell your players, or keep both as they are with two settings (SetTime, SetWeather).

[size=4][b]Install[/b][/size]
[list=1]
[*]Run a Day8 server (Day8Core 0.7.176 or newer).
[*]Copy the d8-showcase folder into your server's resources folder and add ensure d8-showcase to resources.cfg.
[*]Game admins can use it right away. Others need the ace: add_ace group.admin d8showcase.run allow in day8.cfg.
[*]Optional: your settings in d8-showcase/config.lua (picture size and shape, time and weather, your own places and scenes). Updates never overwrite it.
[/list]

[size=4][b]Commands[/b][/size]
[list]
[*][b]/showcase here[/b]: the scenes above, where you stand and look.
[*][b]/showcase here <scene>[/b]: any scene where you stand.
[*][b]/showcase <scene or family>[/b]: scenes at their own places; several in one run.
[*][b]/showcase list[/b], [b]/showcase rotations <scene>[/b], [b]/showcase pos[/b], [b]/showcase stop[/b] (or End).
[*]Server console: showcase <player> here, to start a run in an admin's game.
[/list]
Pictures are saved in your game's data folder, under Day8/screenshots/d8-showcase (on Windows: AppData\LocalLow\The Fun Pimps\7 Days To Die).

[size=4][b]Alpha[/b][/size]
d8-showcase is how the pictures on our own Day8 pages are made. Tell us what works and what does not. Source on [url=https://github.com/SteelHullStudio/d8-addons]GitHub[/url] (MIT); the README there explains every setting and how to write a scene. More resources in the [url=https://day8.steelhullstudio.nl/resources/]Day8 resource directory[/url].
```

## Pictures to take

All from a d8-showcase run on our Navezgane test server, with `Config.SetTime` and `Config.SetWeather` on and a dressed
character. Stand at the spot named, look the way given, then run the command.

| # | Picture | How | Use |
|---|---|---|---|
| 1 | One spot in six looks: a 3 x 2 contact sheet of `here-world-golden`, `-day`, `-dusk`, `-storm`, `-snow`, `-night` | `/showcase here` on Diersville's main street at x 1080, z 689 (where d8-world-town stands), looking west along the street | Main picture and thumbnail; the card says "/showcase here" |
| 2 | `here-world-golden.png` | the same run | Gallery: golden hour |
| 3 | `here-world-high.png` | the same run | Gallery: the aerial view |
| 4 | `here-studio-workshop.png` | the same run | Gallery: the sky studio with the game's workstations |
| 5 | `here-world-night.png` with the aurora | the same run, d8-weather running | Gallery: night and northern lights |
| 6 | `d8-doors-lockpick.png` and `d8-doors-lockpick-bg.png` side by side | `/showcase d8-doors` | Gallery: a resource's screen with demo data (ui shot, and the same view without the page) |
| 7 | `d8-minimap-map-hud.png` | `/showcase d8-minimap` | Gallery: a full shot, as the player sees it |
| 8 | A rotation check of a semi truck, rotations 0 to 3 | `/showcase rotations feel-vehicles-semi-1` | Gallery, for makers: which rotation faces the camera (long models get room since 0.4.0) |
| 9 | The F1 console after `/showcase list`, and `manifest.json` open next to the pictures folder | screenshot of the game and the folder | Gallery, for makers: what a run leaves behind |

Captions for the gallery: one line each, what the picture shows and the command that made it.

Before upload, check every picture: it shows what its caption says, no half-loaded terrain, no quest tracker, and the
weather pictures really show their weather (the game blends a new sky in over about 20 seconds).

## Changelog 0.4.1

- The railway of the d8-rails scenes (and of d8-tour's rail stop) stays out of d8-rails' save: a crash during a run
  no longer brings it back after a restart (track pieces and the train are laid with persist = false; d8-rails 0.1.12).
- When d8-rails restarts during a run, the showcase forgets the ids of its railway (they begin at 1 again, so an old id
  could have taken up a player's track); the gravel bed still goes back and the next rail scene lays the track again.
- Each run and each d8-tour key has a locomotive wreck of its own.

## Changelog 0.4.0

- `/showcase here`: the new family `here` (golden hour, a clear day, from above, dusk, storm, snow, fog, night and the
  sky studio) runs where you stand and faces the way you look, on every world and with any resources.
- `/showcase here <scene>` runs any scene there: the sky studio above you, the rest on your spot. Props only go where
  there is air, and the studio above you sweeps nothing away.
- Places know their world: scenes made for Navezgane are left out on another world (with the reason), studio scenes
  float above where the run started.
- New settings: `SetTime` and `SetWeather` (keep the server's clock and weather), `TidyKinds` (by default only zombies
  and animals are cleared from a scene; dropped items, loot bags and backpacks are no longer removed).
- `/showcase rotations`: long models (wreck lineups) get room for their length, so turned copies no longer overlap.
- `/showcase` alone shows how to use it; `/showcase list` lists the families; the console takes several words.
- README with every setting and how to write a scene.
