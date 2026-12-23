-- What the add-ons cost when nobody uses them, measured with tools/addon-bench (a minute of simulated game time).
-- Run from the repository root: luajit tests/addon_cost_test.lua [resources folder]
local root = arg[1] or 'resources'
local failed, passed = 0, 0
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL ' .. what, '\n') end
end
local function bench(res, players, layout, seconds)
    local cmd = ("BENCH_FLAT=1 luajit tools/addon-bench/bench.lua '%s' %s %d %d %s"):format(root, res, players, seconds or 40, layout)
    local p = assert(io.popen(cmd))
    local r = {}
    for line in p:lines() do local k, v = line:match('^([%w%.]+)=(.+)$'); if k then r[k] = tonumber(v) end end
    p:close()
    assert(r['client.nui'], 'the bench gave no numbers for ' .. res)
    return r
end

-- d8-minimap: a player who stands still sends the page next to nothing (it keeps what it was sent), and players
-- far from each other get no player lists from the server.
local still = bench('d8-minimap', 1, 'still')
check(still['client.nui'] <= 0.2, ('d8-minimap: standing still, at most one page message in 5 s (%.2f a second)'):format(still['client.nui']))
check(still['client.nuiBytes'] <= 1000, ('d8-minimap: standing still, under 1 KB a second to the page (%.0f B)'):format(still['client.nuiBytes']))
local apart = bench('d8-minimap', 20, 'spread')
check(apart['server.events'] <= 0.5, ('d8-minimap: 20 players far apart get no player lists (%.2f a second)'):format(apart['server.events']))
local walking = bench('d8-minimap', 1, 'spread')
check(walking['client.nui'] >= 4, ('d8-minimap: a walking player still gets 5 frames a second (%.2f)'):format(walking['client.nui']))

io.write(('addon_cost_test: %d passed, %d failed\n'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
