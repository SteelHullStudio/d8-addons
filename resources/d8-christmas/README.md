# d8-christmas

<!-- links -->
**Page:** [d8-christmas on day8.steelhullstudio.nl](https://day8.steelhullstudio.nl/resources/r/27-d8-christmas) · **Download:** [Nexus Mods, in the Day8 Addons pack](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge](https://www.curseforge.com/sdtd/mods/day8-christmas) · [GitHub releases](https://github.com/SteelHullStudio/d8-christmas/releases)

A free resource for servers of 7 Days to Die 3.5 that run [Day8](https://day8.steelhullstudio.nl/), Day8Core 0.7.214 or newer. Install: copy `resources/d8-christmas` from the download into your server folder, add `ensure d8-christmas` to `day8.cfg` and restart the server; players get it through the Day8 Launcher. Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-christmas/issues).
<!-- links -->

![Models of the sleigh, presents, tree, snowman and decorations](https://raw.githubusercontent.com/SteelHullStudio/d8-addons/main/docs/pictures/d8-christmas.jpg)

Christmas for everybody on your server. One line in `day8.cfg` is enough:

```
ensure d8-christmas
```

It starts by itself on 1 December, ends by itself after 6 January, and comes back every year. Players need nothing but
Day8: no mod to install, no texture pack.

## What your players get

- **Santa's sleigh brings the air drop.** At the game's own times, with the game's own loot: only the plane is now a sleigh
  with eight reindeer and bells, and the crate is a big present on the parachute.
- **Presents to find.** They lie in the open, near where players are. Small bells tell you that one is close.
- **Presents between the loot.** Now and then a mailbox, a coffin or a safe holds a present. An air drop always holds three.
- **A present is a surprise:** gingerbread, hot chocolate, candy canes, casino coins, ammo, bandages, a Santa hat... or coal.
- **Santa flies over on Christmas Eve**, low over every group of players, and drops presents with their name on it.
- **Lights in the streets.** In the towns garlands hang between the lamp posts, with stars, bells and snowflakes, one kind per
  street. At dusk they go on one after the other, and from 18 December there are more.
- **Christmas Decorations** to put down: stars and bells of light, strings between hooks, and real models: two Christmas
  trees, a snowman, a candy cane, a wreath, a stocking, a pile of presents and a lantern. Hold it, hold R, choose. The lamps
  in the trees and the candle go on at dusk. The large tree needs 3 by 3 blocks and 5 high.
- **A tall lit tree beside every trader and in the parks**, with a snowman, presents and candy canes. They are not part of the
  world: take the resource out and they are gone.
- **Some zombies wear a Santa hat.** Only a picture in each player's game: nothing about the zombie changes.
- **A welcome** on the screen, **friendly lines** in the chat now and then (never during a fight or a blood moon) and **short
  tunes** of our own. A player who wants none of it types `/christmas quiet`.
- **Hot chocolate and gingerbread** to cook at a campfire, and candy canes from the presents. They keep the cold out for a while.

With [d8-weather](https://github.com/SteelHullStudio/d8-weather) there is snow as well, and with d8-radio 0.2.0 the
speakers in the world play carols. Without them everything else just works.

## For admins

`/christmas` opens a page where every part can be switched on or off, and tried at once: put a present next to you, call
Santa, see the welcome. It counts immediately and is kept after a restart. Admins of the game may open it, and players
with the ace `d8christmas.admin`.

Everything else is in `config.lua` (made from `config.default.lua` at the first start): the dates, the texts, how many
presents, the chance per kind of container, and what is in a present.

| Setting | What it does |
|---|---|
| `Season` | First and last day as month-day, and `Hours` for a server in another time zone |
| `Force` | `auto` by date, `on` always, `off` never |
| `Parts` | Every part on or off |
| `Welcome`, `Chat`, `Jingles` | The texts, how often, and the tunes |
| `Presents` | How often, how many, how near, and how long they stay |
| `Loot` | The chance in percent for each kind of container |
| `Gifts` | What can be in a present |
| `Music` | Which list d8-radio plays: our carols, Christmas radio, or a list of your own |
| `Snow` | How much snow lies, and how fast it comes |
| `Lights` | The street lights: from what hour to what hour, how far you see them, and the most around one player |
| `Santa` | From what hour on Christmas Eve, how often, how high and how fast |

## Lamp posts

These are the lamp posts of the game that take part. A figure hangs on an iron arm with hooks, close to the pole; how
large it is and how high it hangs is measured per post (`shared/streets.lua`, `D8Xmas.StreetPosts`).

| Block | What it is | Garland tied at | Figure |
|---|---|---|---|
| `streetLight01` to `streetLight04` | Tall pole with one to four arms | Head of the pole | Full size, 2 metres under the lamp |
| `streetLightBroken`, `streetLightBrokenDestroyed` | The same, broken | Head of the pole | Some of its lamps are dead or flicker |
| `streetLightClassic` | Old lantern post, 5 metres | Just under the lantern | About half the size, under the lantern |

Lamps that are mounted lying down on a wall are left alone, and so are lamps on houses and ceilings and traffic lights.

## Good to know

- **It works together with loot resources.** It only adds a present to a container that was just filled, whoever filled it.
- **The sleigh for the air drop** is set when the server starts. After the season the plane is back at the first restart.
- **It builds nothing by itself.** Santa's sleigh, the presents to find and the lights in the streets are never part of your
  world. Only the Christmas Decorations are real blocks, and only where a player puts them down.
- **Before you take it out for good:** decorations that still stand, and presents, mugs and gingerbread that players kept,
  become unknown blocks and items. Rather keep the resource and set `Force = 'off'`. With `AfterSeason = 'gone'` under
  `Decorations` the ones near players are taken away after the season.
- **It is light.** The server looks at the date once a minute and at presents every 15 seconds. A player's game
  looks every few seconds which lamp posts and decorations are around, and spreads that work over many frames.
- Needs Day8Core 0.7.214 or newer. Santa's own flight and presents that fall from his sleigh need 0.7.226.

Another resource can ask: `exports['d8-christmas']:IsChristmas()` and `:GetPhase()` (`advent`, `eve`, `christmas`,
`holidays`, `lastday`, `newyear`, `after`), and hears `d8-christmas:presentFound (source, x, y, z)`.

## Made by us

The models, icons and tunes are our own, made in `tools/christmas`. MIT, like all our add-ons. Fonts: Saira Stencil One and Barlow Condensed (SIL Open Font License).
