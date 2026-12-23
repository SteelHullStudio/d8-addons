# Add-on bench

Runs one resource's real shared, server and client scripts in sandboxes (one server, one client per player) on a
simulated clock, and prints what it costs per second of game time: Lua time and garbage made inside its own code,
events between server and players (count and bytes; "to all" counts once per player), page messages (and how many
repeat the last one of their type unchanged), storage writes, exports and natives called.

```bash
luajit tools/addon-bench/bench.lua resources d8-minimap 20 60 crowd
luajit tools/addon-bench/bench.lua resources d8-radar 1 60 still tools/addon-bench/scenarios/radar-on.lua
```

Arguments: resources folder, resource, players (1), seconds (60), layout, scenario file. Layouts: `spread` (players
0.7 to 3 km apart, walking), `crowd` (all within 30 m, walking), `still` (spread, standing). A scenario is Lua
returning `function(B)`: `B.at(ms, fn)`, `B.press(i, command)`, `B.nuiCallback(i, name, data)`,
`B.clientEvent(i, name, ...)`, `B.serverEvent(i, name, ...)`. `BENCH_FLAT=1` prints `side.key=value` lines (used by
`tests/addon_cost_test.lua`).

Lua time is luajit on this machine; Day8 runs its scripts several times slower, so compare add-ons with each other
and before with after. Natives that are not modelled answer nil and are listed under `missing`.
