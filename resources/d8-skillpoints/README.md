# d8-skillpoints

More skill points per level: 3 instead of the game's 1, or the number you set.

Only the server needs it; players get it through Day8 and install nothing. Requires Day8Core 0.7.206 or newer
(stable 0.7.214 is fine).

## Install
1. Put the folder in `resources/` on the server and add `ensure d8-skillpoints` to `resources.cfg`.
2. Restart the server: this is game data, built once at server start.

## Config
On the first start Day8 makes `config.lua` from `config.default.lua`. Change `config.lua` and restart the server.
Every setting is explained in `config.default.lua`.

| Key | Default | Meaning |
| --- | --- | --- |
| `SkillPointsPerLevel` | `3` | skill points per level-up (the game gives 1) |
| `MaxLevel` | `nil` | the highest level; `nil` = the game's own |
| `SkipWhenOlderModRuns` | `true` | change nothing when the classic skill point mod (any of its files) runs |

`day8.cfg` works too: `d8-skillpoints.SkillPointsPerLevel 5`.
