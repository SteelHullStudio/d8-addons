# d8-lootbag-timer

Extends how long the loot bags of zombies stay on the ground before despawning.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `StaySeconds` (default `10800`, 3 hours; range `60` to `86400`): seconds before a zombie loot bag despawns (the game itself: `3600`).
- `Classes`: entity classes whose `TimeStayAfterDeath` property is updated.
