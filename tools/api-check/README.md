# api-check: check resources against the Day8 API before a release

A static check of Lua resources against `api/day8-api.json` in day8-core. It finds calls that cannot work before
players do. Run it before every release of d8-addons, and of any other resource repo (Outpost Roleplay, d8-rails,
d8-weather, day8-default-resources).

## Run it

```bash
tools/api-check/run.sh <path to a day8-core checkout> [resources dir] [other resources dirs...]
```

- With no resources dir, it checks this repo's `resources/`.
- Only the first resources dir is reported. Give the other repos' resources dirs after it, so that their exports
  and events count: an `exports['orp-target']` call is only checked when orp-target is among them.
- Take those repos from their `origin/main` (`git archive origin/main resources | tar -x -C <dir>`), not from a
  local checkout that may be behind.
- The spec comes from day8-core: `D8_SPEC_REF` (default `origin/main`) for what exists now, and `D8_STABLE_REF`
  (default `v0.7.214`) for the Day8Core the resources must still run on. Raise `D8_STABLE_REF` when the minimum
  Day8Core goes up. Fetch day8-core first.
- The run exits 1 when there is a fault. Fix every fault before the release.
- `python3 tools/api-check/selftest.py` tests the checker itself on made-up resources.

Example, Outpost Roleplay with d8-addons and the other repos as context:

```bash
tools/api-check/run.sh ../day8-core /tmp/orp/resources resources /tmp/rails/resources /tmp/weather/resources
```

## What it checks

Per resource and per side (client or server, from the manifest's script globs, including `[folder]` groups):

- every global call, and every native looked up with `rawget(_G, 'X')` or `_G.X`:
  - it exists in the spec;
  - it is on the right side;
  - its status is not `planned` (never there) or `in-progress` (not there yet on that side);
  - it is not newer than the stable Day8Core without being looked up first;
  - the number of arguments fits, also through `local f = rawget(...)` and `pcall(f, ...)`;
- core events handled on the wrong side;
- `TriggerServerEvent` and `TriggerClientEvent` names that nobody registers, and handlers nobody triggers (hints);
- `exports['res']:Fn` (also through `local a, b = exports['x'], exports['y']`) exists on that side;
- `RegisterKeyMapping`:
  - it needs a `RegisterCommand` of the same name in the resource's client scripts. A key runs client commands
    only; a server command bound to a key does nothing;
  - its key must not be one Day8 reserves (F1, F8, Escape). The call throws, and the rest of that file never runs.
    The key is read as a literal, or as `Config.X` from `config.default.lua` / `config.lua`;
- NUI pages: every `post`/`postNui` name has a `RegisterNUICallback`.
- `local x` without a value inside a `for ... in` loop (also deeper in it, not in a function defined in it), when the
  resource may run on a Day8Core before 0.7.229: its `min_core_version`, or else the stable Day8Core. Those cores give
  such a local the list being walked (a second name gets the key), not nil. Write `local x = nil`.

## Reading the report

| Line | Meaning |
|---|---|
| ends in `(info)` | A hint: an event only a showcase or orp-target option fires, for example. Not repeated in the summary. |
| `client ... GetEntityCoords (in-progress)` | Fine: implemented on clients; "in-progress" is about the server side. |
| `detects X` | Warning: the code looks X up first and does without it. Check that the feature it guards still works, or drop the dead branch. |
| `local x without a value in a for ... in loop` | Warning: on the stable Day8Core x is not nil there. Write `local x = nil`, or raise `min_core_version` to 0.7.229. |
| anything else | Fault: fix it before the release. |

## What it does not check

Argument types and how answers are used. For those, `d8dump.py <spec> <stable spec> <resources dir>` lists every
native call with its arguments next to the spec signature, to read by hand. Known traps:

- `GetBlockOwner` answers a table (`.steamId`);
- `AddContainerItem` answers how many items went in;
- `GetLootContainerItems` takes one `{x,y,z}` or an entity id;
- `doorToggled` gives no block name;
- blip colours are `[r,g,b]` from 0 to 1;
- `GetPlayer(src).position` is all zero before spawning;
- `TakeItem`, `GetItemCount` and `GetInventory` answer through their callback only.
