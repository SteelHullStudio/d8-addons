-- d8-showcase server: who may run the showcase, and everything a scene changes in the shared world (teleport,
-- clock, weather, placed blocks, parked vehicles, the player kept safe). All of it is put back when the run ends,
-- when the player leaves and when this resource stops.

local sessions = {}   -- source -> session
local RES = GetCurrentResourceName()

local function cfg(name, default)
    local v = Config and Config[name]
    if v == nil then return default end
    return v
end

local function log(msg) print('[d8-showcase] ' .. msg) end

local function native(name)
    local f = rawget(_G, name)
    return type(f) == 'function' and f or nil
end

local function allowed(source)
    if source == 0 then return true end
    local p = GetPlayer(source)
    if p and p.isAdmin then return true end
    local ok, res = pcall(IsPlayerAceAllowed, source, cfg('Ace', 'd8showcase.run'))
    return ok and res == true
end

local function present(name)
    if type(name) ~= 'string' or name == '' then return false end
    local ok, text = pcall(LoadResourceFile, name, 'resource.lua')
    return ok and text ~= nil
end

local function playerPos(source)
    local p = GetPlayer(source)
    if p and p.position and (p.position.x ~= 0 or p.position.z ~= 0) then return p.position end
    if p and p.entityId and p.entityId >= 0 then
        local ok, v = pcall(GetEntityCoords, p.entityId)
        if ok then return v end
    end
    return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- Ground: the first free block above solid ground at (x, z) (the y a player's feet stand on)
-- ---------------------------------------------------------------------------------------------------------------
local function isAir(name)
    return name == nil or name == 'air' or name == 'Air'
end

local function groundAt(x, z)
    x, z = math.floor(x), math.floor(z)
    local th = 0
    local tf = native('GetTerrainHeight')
    if tf then
        local ok, h = pcall(tf, x + 0.5, z + 0.5)
        if ok and type(h) == 'number' then th = h end
    end
    local gb = native('GetBlock')
    if gb and th > 2 then
        local start = math.floor(th) - 3
        local below = nil
        for y = start, start + 12 do
            local ok, b = pcall(gb, x, y, z)
            if not ok or b == nil then break end      -- chunk not loaded
            local air = isAir(b.name)
            if air and below == false then return y end
            below = air
        end
    end
    if th > 2 then return math.floor(th + 0.5) end
    return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- Restore
-- ---------------------------------------------------------------------------------------------------------------
local function clearScene(s)
    local setBlock = native('SetBlock')
    for i = #s.blocks, 1, -1 do
        local b = s.blocks[i]
        if setBlock then
            local ok, done, why = pcall(setBlock, b.x, b.y, b.z, b.old or 'air', { force = true })
            if not ok or done == false then log(('could not put back the block at %d %d %d: %s'):format(b.x, b.y, b.z, tostring(why or done))) end
        end
    end
    s.blocks = {}
    for _, id in ipairs(s.vehicles) do pcall(DeleteVehicle, id) end
    s.vehicles = {}
end

local function finish(source, why)
    local s = sessions[source]
    if not s then return end
    sessions[source] = nil
    clearScene(s)
    if s.weather then
        local clear = native('ClearBiomeWeather')
        if clear then pcall(clear) end
    end
    if s.time then
        local set = native('SetWorldTimeOfDay')
        if set then
            -- back to the time of day the run started at (the same day)
            local day, hour, minute = s.time.day, s.time.hour, s.time.minute
            pcall(set, hour, minute, day)
        end
    end
    if s.safe then pcall(SetPlayerSafe, source, false) end
    if s.startPos and GetPlayer(source) then
        pcall(SetPlayerPosition, source, { x = s.startPos.x, y = s.startPos.y + 0.5, z = s.startPos.z })
    end
    log(('run of %s ended (%s)'):format(GetPlayerName(source) or tostring(source), why or 'done'))
end

-- ---------------------------------------------------------------------------------------------------------------
-- Steps a scene asks for
-- ---------------------------------------------------------------------------------------------------------------
local ops = {}

function ops.prepare(source, s, d)
    if type(d.pos) == 'table' then
        local ok, done, why = pcall(SetPlayerPosition, source, { x = d.pos.x, y = d.pos.y, z = d.pos.z }, tonumber(d.heading))
        if not ok or done == false then return false, 'teleport: ' .. tostring(why or done) end
    end
    if type(d.time) == 'table' then
        local set = native('SetWorldTimeOfDay')
        if not set then return false, 'this Day8Core has no SetWorldTimeOfDay' end
        if not s.time then
            local day, hour, minute = GetWorldTime()
            s.time = { day = day, hour = hour, minute = minute }
        end
        local ok, done, why = pcall(set, tonumber(d.time[1]) or 12, tonumber(d.time[2]) or 0)
        if not ok or done == false then return false, 'time: ' .. tostring(why or done) end
    end
    if type(d.weather) == 'string' then
        local preset = (cfg('Weather', {}) or {})[d.weather]
        local set = native('SetBiomeWeather')
        if preset and set then
            for _, biome in ipairs(cfg('Biomes', { 'pine_forest' })) do pcall(set, biome, preset) end
            s.weather = true
        end
    end
    return true
end

function ops.ground(source, s, d)
    local y = groundAt(tonumber(d.x) or 0, tonumber(d.z) or 0)
    if not y then return false, 'the ground there is not loaded yet' end
    return true, nil, { y = y }
end

function ops.place(source, s, d)
    local placed, failed = 0, {}
    local setBlock = native('SetBlock')
    for _, b in ipairs(d.blocks or {}) do
        if not setBlock then failed[#failed + 1] = (b.name or '?') .. ' (no SetBlock in this Day8Core)' break end
        local x, y, z = math.floor(b.x), math.floor(b.y), math.floor(b.z)
        local old = nil
        local gb = native('GetBlock')
        if gb then
            local ok, cur = pcall(gb, x, y, z)
            if ok and cur then old = cur.name end
        end
        local opts = { rotation = tonumber(b.rotation) or 0, force = true }
        if b.asPlayer then opts.by = source end
        local ok, done, why = pcall(setBlock, x, y, z, b.name, opts)
        if ok and done ~= false then
            s.blocks[#s.blocks + 1] = { x = x, y = y, z = z, old = (old and not isAir(old)) and old or 'air' }
            placed = placed + 1
        else
            failed[#failed + 1] = tostring(b.name) .. ': ' .. tostring(why or done)
        end
    end
    for _, v in ipairs(d.vehicles or {}) do
        local spawn = native('SpawnVehicle')
        if spawn then
            local ok, id, why = pcall(spawn, v.item, { x = v.x, y = v.y, z = v.z }, tonumber(v.heading) or 0)
            if ok and id then s.vehicles[#s.vehicles + 1] = id; placed = placed + 1
            else failed[#failed + 1] = tostring(v.item) .. ': ' .. tostring(why or id) end
        end
    end
    if #failed > 0 then log('could not place: ' .. table.concat(failed, '; ')) end
    return true, nil, { placed = placed, failed = failed }
end

function ops.clear(source, s, d)
    clearScene(s)
    return true
end

-- ---------------------------------------------------------------------------------------------------------------
-- Starting, stopping, requests from the runner
-- ---------------------------------------------------------------------------------------------------------------
local function startFor(source, what, by)
    if sessions[source] then finish(source, 'restarted') end
    local scenes = cfg('Scenes', {})
    local list = {}
    if what == nil or what == '' or what == 'all' then
        for _, id in ipairs(cfg('Order', {})) do if scenes[id] then list[#list + 1] = id end end
    elseif scenes[what] then
        list[1] = what
    else
        return false, 'no scene "' .. tostring(what) .. '" (see /showcase list)'
    end
    local have, skipped = {}, {}
    local run = {}
    for _, id in ipairs(list) do
        local ok = true
        for _, r in ipairs(scenes[id].requires or {}) do
            if have[r] == nil then have[r] = present(r) end
            if not have[r] then ok = false end
        end
        if ok then run[#run + 1] = id else skipped[#skipped + 1] = id end
    end
    if #run == 0 then return false, 'none of these scenes has its resource on this server' end
    local s = { blocks = {}, vehicles = {}, startedMs = GetGameTimer(), startPos = playerPos(source) }
    sessions[source] = s
    local safe = native('SetPlayerSafe')
    if safe then
        local ok, done = pcall(safe, source, true)
        s.safe = ok and done ~= false
    end
    log(('%s starts a run of %d scene(s)%s'):format(by or GetPlayerName(source) or tostring(source), #run,
        #skipped > 0 and (' (skipped, resource not here: ' .. table.concat(skipped, ', ') .. ')') or ''))
    TriggerClientEvent('d8-showcase:begin', source, run, skipped)
    return true
end

RegisterNetEvent('d8-showcase:request', function(what)
    local source = source
    if not allowed(source) then
        SendChatMessage(source, '[d8-showcase] you may not run the showcase')
        return
    end
    if what == 'stop' then
        finish(source, 'stopped')
        TriggerClientEvent('d8-showcase:halt', source)
        return
    end
    local ok, why = startFor(source, type(what) == 'string' and what or 'all')
    if not ok then TriggerClientEvent('d8-showcase:refused', source, why) end
end)

RegisterNetEvent('d8-showcase:op', function(id, op, data)
    local source = source
    local s = sessions[source]
    if not s then
        TriggerClientEvent('d8-showcase:opDone', source, id, false, 'no run is going on')
        return
    end
    local fn = ops[op]
    local ok, done, why, result
    if fn then
        ok, done, why, result = pcall(fn, source, s, type(data) == 'table' and data or {})
        if not ok then done, why = false, tostring(done) end
    else
        done, why = false, 'unknown step ' .. tostring(op)
    end
    TriggerClientEvent('d8-showcase:opDone', source, id, done == true, why, result)
end)

RegisterNetEvent('d8-showcase:finish', function(why)
    finish(source, type(why) == 'string' and why:sub(1, 80) or 'done')
end)

-- Console: showcase <player> [scene|all|stop]   (from chat, the client's own /showcase runs instead)
RegisterCommand('showcase', function(source, args)
    if source ~= 0 then
        -- only reached when the client side is not running
        if not allowed(source) then return end
        local ok, why = startFor(source, args[1] or 'all')
        if not ok then SendChatMessage(source, '[d8-showcase] ' .. why) end
        return
    end
    local who, what = args[1], args[2]
    if not who then
        print('usage: showcase <player id or name> [scene id | all | stop]')
        local ids = {}
        for _, id in ipairs(cfg('Order', {})) do ids[#ids + 1] = id end
        print('scenes: ' .. table.concat(ids, ', '))
        return
    end
    local target = tonumber(who)
    if not target or not GetPlayer(target) then
        target = nil
        for _, src in ipairs(GetPlayers()) do
            local n = GetPlayerName(src)
            if n and n:lower() == who:lower() then target = src end
        end
    end
    if not target then print('no player ' .. who) return end
    if what == 'stop' then
        finish(target, 'stopped from the console')
        TriggerClientEvent('d8-showcase:halt', target)
        return
    end
    local ok, why = startFor(target, what or 'all', 'the console')
    if not ok then print(why) end
end, { help = 'Runs the screenshot showcase in a player\'s game: showcase <player> [scene|all|stop]' })

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if sessions[src] then
        local s = sessions[src]
        s.startPos = nil
        s.safe = false
        finish(src, 'the player left')
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= RES then return end
    for src in pairs(sessions) do finish(src, 'the resource stopped') end
end)
