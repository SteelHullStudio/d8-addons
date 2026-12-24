-- d8-crops and d8-concrete: with GetAimBlock the page and the server hear exactly what they hear with GetAimTarget, over a
-- made-up hour of looking around. Run from the repository root: luajit tests/d8-aim_test.lua
local passed, failed = 0, 0
local function check(ok, what) if ok then passed = passed + 1 else failed = failed + 1 io.write('FAIL ' .. what, '\n') end end

local function start(resource, new, at)
    local E = { log = {}, threads = {}, now = 0, on = {}, aims = 0, reads = 0, focus = false }
    local env = setmetatable({}, { __index = _G }) env._G = env
    local function say(...) local t = { ... } for i = 1, select('#', ...) do t[i] = tostring(t[i]) end E.log[#E.log + 1] = E.now .. ' ' .. table.concat(t, ' ') end
    env.print = function() end
    env.RegisterNetEvent = function(n, fn) E.on[n] = fn end env.AddEventHandler = env.RegisterNetEvent
    env.RegisterCommand, env.RegisterKeyMapping, env.exports, env.RegisterNUICallback = function() end, function() end, function() end, function() end
    env.GetCurrentResourceName = function() return resource end
    env.SetHudComponentVisible, env.SetPromptHidden = function() end, function() end
    env.IsNuiFocused = function() return E.focus end
    env.GetGameTimer = function() return E.now end
    env.SendNUIMessage = function(m) local k = {} for a, b in pairs(m) do k[#k + 1] = a .. '=' .. tostring(b) end table.sort(k) say('page', table.concat(k, ',')) end
    env.TriggerServerEvent = function(...) say('server', ...) end
    env.CreateThread = function(fn) E.threads[#E.threads + 1] = { co = coroutine.create(fn), at = 0 } end
    env.Wait = function(ms) coroutine.yield(ms) end
    env.GetCropGrowthInfo = function(x, y, z) E.reads = E.reads + 1 local b = at.block if b.crop then return { isCrop = true, blockName = b.name, stage = 2, nextBlock = b.ripe and '' or 'next' } end return { isCrop = false } end
    env.GetAimTarget, env.GetAimBlock = nil, nil
    if new then env.GetAimBlock = function() local b = at.block if not b or b.entity then return false end return b.x, b.y, b.z, b.name end
    else env.GetAimTarget = function() local b = at.block if not b then return nil end if b.entity then return { kind = 'entity', pos = { x = 1, y = 2, z = 3 } } end
        return { kind = 'block', block = b.name, name = b.name, pos = { x = b.x + 0.4, y = b.y + 1, z = b.z + 0.2 }, blockPos = { x = b.x, y = b.y, z = b.z } } end end
    local R = 'resources/' .. resource .. '/'
    local files = resource == 'd8-crops' and { 'config.default.lua', 'shared/*', 'client/main.lua' } or { 'config.default.lua', 'shared/*', 'client/main.lua' }
    for _, f in ipairs(files) do
        if f == 'shared/*' then
            local list = io.popen('ls ' .. R .. 'shared/*.lua')
            for path in list:lines() do local c = assert(loadfile(path)) setfenv(c, env) c() end
            list:close()
        else local c = assert(loadfile(R .. f)) setfenv(c, env) c() end
    end
    function E.run(ms) for _ = 50, ms, 50 do E.now = E.now + 50 for _, t in ipairs(E.threads) do if t.at <= E.now and coroutine.status(t.co) ~= 'dead' then local ok, w = coroutine.resume(t.co) assert(ok, w) t.at = E.now + (w or 0) end end end end
    return E
end

local blocks = { false, { name = 'terrDirt' }, { name = 'concreteShapes:cube' }, { name = 'concreteBlock' }, { name = 'plantedCorn2', crop = true }, { name = 'plantedCorn3Harvest', crop = true, ripe = true }, { entity = true }, { name = 'woodShapes:cube' } }
for _, resource in ipairs({ 'd8-crops', 'd8-concrete' }) do
    math.randomseed(8)
    local at = {}
    local a, b = start(resource, true, at), start(resource, false, at)
    local both = { a, b }
    for _ = 1, 3000 do
        local r = math.random(12)
        if r <= 6 then
            local k = blocks[math.random(#blocks)]
            at.block = k and { name = k.name, crop = k.crop, ripe = k.ripe, entity = k.entity, x = math.random(3), y = 60, z = 5 } or nil
        elseif r == 7 and at.block and at.block.name then   -- something else stands there now: planted, dug away
            local k = blocks[math.random(2, 6)] at.block.name, at.block.crop, at.block.ripe = k.name, k.crop, k.ripe
        elseif r == 8 then local on = math.random(4) == 1 a.focus, b.focus = on, on
        elseif r == 9 then for _, e in ipairs(both) do e.on[resource .. ':preview']({ label = 'Corn', percent = 40, seconds = 1 }) end end
        local ms = math.random(1, 30) * 50
        a.run(ms) b.run(ms)
    end
    local same = #a.log == #b.log local first
    for i = 1, math.max(#a.log, #b.log) do if a.log[i] ~= b.log[i] then same = false first = first or (tostring(a.log[i]) .. ' <> ' .. tostring(b.log[i])) end end
    check(same and #a.log > 300, resource .. ': the page and the server hear the same (' .. #a.log .. ' things; first other: ' .. tostring(first) .. ')')
    if resource == 'd8-crops' then check(a.reads < b.reads, resource .. ': and looks up fewer blocks (' .. a.reads .. ' of ' .. b.reads .. ')') end
end
io.write(('d8-aim_test: %d passed, %d failed'):format(passed, failed), '\n') os.exit(failed == 0 and 0 or 1)
