# d8-no-demolishers

Removes Demolisher zombies (`zombieDemolition`) from entity spawn groups, or optionally keeps them in horde nights while turning off their block-destroying explosion.

## Configuration

Edit `config.lua` (created from `config.default.lua` on first start):

- `Mode = 'remove'` (default): removes `zombieDemolition` from every entity group; the one group that holds nothing else gets a soldier instead.
- `Mode = 'no_blast'`: keeps Demolishers spawning, sets the block damage of their explosion to `0`.
- `ZeroEntityDamage = false`: when using `'no_blast'`, set `true` to also zero explosion entity damage.
