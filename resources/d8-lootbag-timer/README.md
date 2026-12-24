# d8-lootbag-timer

Extends how long zombie loot bags (`EntityLootContainerRegular`, `EntityLootContainerStrong`, `EntityLootContainerBoss`) stay on the ground before despawning.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `StaySeconds` (default `3600`, range `60`–`86400`): seconds before a zombie loot bag despawns (vanilla is `1200`).
- `Classes`: entity classes whose `TimeStayAfterDeath` property is updated.
