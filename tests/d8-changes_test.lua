-- d8-radar and d8-minimap with GetRadarChanges: what the page is sent, and when it gets everything (stub natives).
-- Run from the repository root: luajit tests/d8-changes_test.lua
local failed, passed = 0, 0
local out = print
local function check(ok, what)
    if ok then passed = passed + 1 else failed = failed + 1; out('FAIL ' .. what) end
end

for _, name in ipairs({ 'd8-radar', 'd8-minimap' }) do
    local R = 'resources/' .. name .. '/'
    local nui, thread, now, cbs, asked, wholeScans = {}, nil, 0, {}, {}, 0
    local pos, zombie, blockChanged, given = { x = 10.5, y = 60, z = 20.5 }, 5, false, nil
    local S = setmetatable({ rawget = rawget, print = function() end }, { __index = _G })
    S._G = S
    S.RegisterNetEvent = function() end; S.AddEventHandler = S.RegisterNetEvent; S.RegisterCommand = S.RegisterNetEvent
    S.RegisterKeyMapping = S.RegisterNetEvent; S.exports = S.RegisterNetEvent; S.SetNuiFocus = S.RegisterNetEvent
    S.TriggerServerEvent = S.RegisterNetEvent
    S.RegisterNUICallback = function(n, fn) cbs[n] = fn end
    S.GetCurrentResourceName = function() return name end
    S.IsNuiFocused = function() return false end
    S.SendNUIMessage = function(m) nui[#nui + 1] = m end
    S.CreateThread = function(fn) thread = coroutine.create(fn) end
    S.Wait = function(ms) now = now + ms; coroutine.yield() end
    S.GetGameTimer = function() return now end
    S.PlayerPedId = function() return 7 end
    S.GetEntityCoords = function() return { x = pos.x, y = pos.y, z = pos.z } end
    S.GetEntityHeading = function() return 90 end
    S.GetMapBlips = function() return {} end
    S.GetRadarVoxels = function() wholeScans = wholeScans + 1 end
    -- as Day8Core: false when nothing changed, entities only when one of them did
    S.GetRadarChanges = function(radius, levels, full)
        asked[#asked + 1] = { radius = radius, levels = levels, full = full }
        local cx = math.floor(pos.x)
        local whole = full or not given
        if not whole and given.cx == cx and given.zombie == zombie and not blockChanged then return false end
        local d = { cx = cx, cy = 60, cz = 20, radius = radius, size = radius * 2 + 1, heightLevels = levels, full = whole or nil }
        if whole or blockChanged or given.cx ~= cx then d.changes = '0:1' end
        if whole or given.zombie ~= zombie then d.entities = { { id = 1, type = 'zombie', x = zombie, y = 60, z = 20, yaw = 0 } } end
        given, blockChanged = { cx = cx, zombie = zombie }, false
        return d
    end
    for _, f in ipairs({ 'config.default.lua', 'client/main.lua' }) do local fn = assert(loadfile(R .. f)); setfenv(fn, S); fn() end
    if cbs.updatePrefs then cbs.updatePrefs({ visible = true }, function() end) end
    local function ticks(n)
        local from = #nui
        for _ = 1, n do assert(coroutine.resume(thread)) end
        local t = {}
        for i = from + 1, #nui do if nui[i].type == 'radarTick' or nui[i].type == 'minimapTick' then t[#t + 1] = nui[i] end end
        return t
    end
    local function count(list, f) local n = 0 for _, m in ipairs(list) do if m.blocks and f(m.blocks) then n = n + 1 end end return n end
    local any = function() return true end
    local isFull = function(b) return b.full end
    local part = function(b) return not b.full end   -- everything goes out again every 10 s; not counted

    local t = ticks(4)
    check(#t >= 1 and t[1].blocks and t[1].blocks.full and t[1].number == 1, name .. ': the first message has everything')
    check(asked[1].levels == (name == 'd8-radar' and 3 or 1), name .. ': the levels it draws')
    t = ticks(12)
    check(#t == 0, name .. ': standing still, nothing is sent (' .. #t .. ')')
    pos.x = pos.x + 1
    t = ticks(3)
    check(count(t, any) == 1 and count(t, isFull) == 0 and t[#t].number == 2, name .. ': a step sends what changed')
    pos.x = pos.x + 0.2
    t = ticks(2)
    check(#t == 1 and not t[1].blocks and t[1].number == 2, name .. ': a move inside a block sends the place only, with the count')
    zombie = zombie + 0.01
    t = ticks(12)
    check(#t == 0, name .. ': a zombie that hardly moves is no news (' .. #t .. ')')
    zombie = zombie + 2
    t = ticks(12)
    check(count(t, part) == (name == 'd8-radar' and 1 or 0), name .. ': a zombie that walks: only the radar draws it')
    blockChanged = true
    t = ticks(12)
    check(count(t, part) == 1, name .. ': a block changes while standing still')
    cbs.blocks({}, function() end)
    t = ticks(2)
    check(count(t, isFull) == 1, name .. ': the page missed a message: everything with the next tick')
    cbs.ready({}, function() end)
    t = ticks(2)
    check(count(t, isFull) == 1, name .. ': the page opened again: everything with the next tick')
    check(wholeScans == 0, name .. ': the whole area is never read (' .. wholeScans .. ')')
end
out(('d8-changes_test: %d passed, %d failed'):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
