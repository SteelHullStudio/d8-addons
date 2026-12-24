-- d8-autoroof server: works out the roof (shared/roof.lua), shows what it costs, and has d8-buildassist build it:
-- its claim and protection checks, its payment, a few blocks per tick, and its undo with the material back.
-- Nothing runs on a timer: only a preview, a build or an undo a player asks for.

local T = Config.Texts or {}
local BA = 'd8-buildassist'
local TAG = 'd8-autoroof'
local lastPreview = {}   -- source -> GetGameTimer()
local extraKinds = {}    -- id -> kind, from AddKind

local function text(key, values) return D8Roof.Fill(T[key] or key, values) end
local function tell(src, key, kind, values) Notify(src, text(key, values), { type = kind or 'info', seconds = 5 }) end

local function ba()
    if GetResourceState(BA) ~= 'started' then return nil end
    return exports[BA]
end

local function call(e, fn, ...)
    local ok, a, b = pcall(e[fn], e, ...)
    if not ok then return nil, a end
    return a, b
end

-- ---- the menu's choices, checked against the config --------------------------------------------------------

local function byId(list, id)
    for _, v in ipairs(list or {}) do if v.id == id then return v end end
    return nil
end

local function kinds()
    local list = {}
    for _, k in ipairs(Config.Kinds or {}) do list[#list + 1] = k end
    for _, k in pairs(extraKinds) do list[#list + 1] = k end
    return list
end

local function choose(req)
    local d = Config.Defaults or {}
    req = type(req) == 'table' and req or {}
    local o = {}
    o.kind = byId(kinds(), req.kind) or byId(kinds(), d.kind) or kinds()[1]
    o.pitch = byId(Config.Pitches, req.pitch) or byId(Config.Pitches, d.pitch) or Config.Pitches[1]
    o.material = byId(Config.Materials, req.material) or byId(Config.Materials, d.material) or Config.Materials[1]
    o.shapes = byId(Config.ShapeSets, req.shapes) or byId(Config.ShapeSets, d.shapes) or Config.ShapeSets[1]
    local over = tonumber(req.overhang)
    if over == nil then over = tonumber(d.overhang) or 0 end
    o.overhang = math.max(0, math.min(tonumber(Config.MaxOverhang) or 3, math.floor(over)))
    local function flag(k) if req[k] == nil then return d[k] ~= false end return req[k] == true end
    o.fillEnds, o.underlay = flag('fillEnds'), flag('underlay')
    o.courtyards = (req.courtyards or d.courtyards) == 'roof' and 'roof' or 'auto'
    local ridge = req.ridge or d.ridge
    o.ridge = (ridge == 'x' or ridge == 'z') and ridge or 'auto'
    local low = req.low or d.low
    o.low = (low == 'n' or low == 'e' or low == 's' or low == 'w') and low or 'aimed'
    return o
end

-- ---- the world, through the block natives ------------------------------------------------------------------

local function reader()
    local cache = {}
    local function state(x, y, z)
        local k = x .. ',' .. y .. ',' .. z
        local v = cache[k]
        if v == nil then
            local ok, st = pcall(GetBlockState, x, y, z)
            v = (ok and st) or false
            cache[k] = v
        end
        return v or nil
    end
    -- a block a roof rests on: not air, not terrain
    local function solid(x, y, z)
        local st = state(x, y, z)
        if st == nil then return nil end
        return not st.isAir and not st.terrain
    end
    return solid
end

--- The low side of a shed: the side of the building the aimed wall is on.
local function aimedSide(o, x, z)
    local cx, cz = (o.minX + o.maxX) / 2, (o.minZ + o.maxZ) / 2
    local dx, dz = x - cx, z - cz
    if math.abs(dx) * (o.maxZ - o.minZ + 1) > math.abs(dz) * (o.maxX - o.minX + 1) then return dx > 0 and 'e' or 'w' end
    return dz > 0 and 'n' or 's'
end

--- The whole roof for a request. Returns roof or nil, reason key, values.
local function compute(src, req)
    local x, y, z = tonumber(req.x), tonumber(req.y), tonumber(req.z)
    if not (x and y and z) then return nil, 'LookAtWall' end
    x, y, z = math.floor(x), math.floor(y), math.floor(z)
    local p = GetPlayer(src)
    local pos = p and p.position
    local reach = (tonumber(Config.MaxDistance) or 8) + 2
    if not pos then return nil, 'TooFar' end
    local dx, dy, dz = pos.x - x - 0.5, pos.y - y, pos.z - z - 0.5
    if dx * dx + dy * dy + dz * dz > reach * reach then return nil, 'TooFar' end
    local o = choose(req)
    local solid = reader()
    local outline, why = D8Roof.Outline(solid, x, y, z, { maxWallHeight = Config.MaxWallHeight, maxSize = Config.MaxSize,
        maxWallCells = Config.MaxWallCells })
    if not outline then return nil, why end
    local f = D8Roof.Footprint(outline, { overhang = o.overhang, courtyards = o.courtyards, courtyardMinCells = Config.CourtyardMinCells })
    local max = tonumber(Config.MaxRoofBlocks) or 1500
    if #f.list > max then return nil, 'TooMany', { count = #f.list, max = max } end
    local low = o.low == 'aimed' and aimedSide(outline, x, z) or o.low
    local H, top = D8Roof.Heights(f, o.kind, { pitch = o.pitch.value, maxHeight = Config.MaxLayers, ridge = o.ridge, low = low })
    local y0 = outline.topY + 1
    local pieces = D8Roof.Pieces(f, H, y0, { flat = o.kind.flat == true, fillEnds = o.fillEnds, underlay = o.underlay })
    if #pieces > max then return nil, 'TooMany', { count = #pieces, max = max } end
    local facing, corner = Config.Facing or {}, Config.CornerFacing or {}
    local cells = {}
    for i, c in ipairs(pieces) do
        local shape = o.shapes.pieces[c.piece] or 'cube'
        local rot = 0
        if c.piece == 'slope' then rot = facing[c.face] or 0
        elseif c.piece == 'outer' or c.piece == 'inner' then rot = corner[c.face] or 0 end
        cells[i] = { x = c.x, y = c.y, z = c.z, name = o.material.family .. ':' .. shape, rotation = rot, piece = c.piece }
    end
    local stab, falls = nil, 0
    local S = Config.Stability or {}
    if S.Warn ~= false or S.Refuse then
        -- resting on a wall top (known from the outline, no block read); higher cells only on what the plan holds
        local walls = outline.walls
        stab, falls = D8Roof.Stability(pieces, function(px, py, pz) return py == y0 and walls[px .. ',' .. pz] == true end, S.Max, S.Step)
    end
    return { cells = cells, stab = stab, falls = falls, layers = top, options = o, outline = outline, footprint = f, low = low }
end

local function boxesOf(roof, placeable)
    local okSet = {}
    for _, i in ipairs(placeable or {}) do okSet[i] = true end
    local good, blocked, falls = {}, {}, {}
    for i, c in ipairs(roof.cells) do
        if not okSet[i] then blocked[#blocked + 1] = c
        elseif roof.stab and not roof.stab[c.x .. ',' .. c.y .. ',' .. c.z] then falls[#falls + 1] = c
        else good[#good + 1] = c end
    end
    local max = tonumber(Config.MaxBoxes) or 120
    local b = D8Roof.Boxes(blocked, math.floor(max / 4))
    local fb = D8Roof.Boxes(falls, math.floor(max / 4))
    local g = D8Roof.Boxes(good, max - #b - #fb)
    return { build = g, blocked = b, falls = fb }
end

local function allowed(src)
    if not Config.Ace then return true end
    local ok, yes = pcall(IsPlayerAceAllowed, src, Config.Ace)
    return ok and yes == true
end

-- ---- preview, build, undo ----------------------------------------------------------------------------------

local function summary(src, req, cb)
    local e = ba()
    if not e then return cb(nil, 'NoBuildAssist') end
    local roof, why, values = compute(src, req)
    if not roof then return cb(nil, why, values) end
    local plan = call(e, 'PlanCells', src, roof.cells, { reach = false, maxBlocks = Config.MaxRoofBlocks, mode = 'roof' })
    if type(plan) ~= 'table' or plan.ok == false then return cb(nil, 'NoBuildAssist') end
    local s = {
        ok = true, count = plan.count or 0, total = #roof.cells, layers = roof.layers, falls = roof.falls or 0,
        courtyards = roof.footprint.courtyards, skipped = plan.skipped or {}, costs = plan.costs or {},
        creative = plan.creative == true, kind = roof.options.kind.id, low = roof.low,
        boxes = boxesOf(roof, plan.placeable),
    }
    if s.creative or #s.costs == 0 then return cb(s) end
    local ok = pcall(GetInventory, src, function(items)
        local have = {}
        for _, it in ipairs(items or {}) do
            if type(it) == 'table' and type(it.name) == 'string' then
                have[it.name:lower()] = (have[it.name:lower()] or 0) + (tonumber(it.count) or 0)
            end
        end
        for _, c in ipairs(s.costs) do
            c.have = have[tostring(c.item):lower()] or 0
            c.lack = math.max(0, c.count - c.have)
        end
        cb(s)
    end)
    if not ok then cb(s) end
end

RegisterNetEvent('d8-autoroof:preview', { rate = 4, burst = 8, maxBytes = 512, args = { 'table' } }, function(req)
    local src = source
    if not allowed(src) then return tell(src, 'NoAce', 'error') end
    local now = GetGameTimer()
    if now - (lastPreview[src] or -1e9) < (tonumber(Config.PreviewCooldownMs) or 300) then return end
    lastPreview[src] = now
    summary(src, req, function(s, why, values)
        if not s then
            TriggerClientEvent('d8-autoroof:preview', src, { ok = false, reason = text(why or 'Nothing', values) })
            return
        end
        if s.falls > 0 and (Config.Stability or {}).Warn ~= false then s.warning = text('Falls', { count = s.falls }) end
        TriggerClientEvent('d8-autoroof:preview', src, s)
    end)
end)

local function build(src, req)
    local e = ba()
    if not e then return nil, text('NoBuildAssist') end
    if not allowed(src) then return nil, text('NoAce') end
    local roof, why, values = compute(src, req)
    if not roof then return nil, text(why, values) end
    if (roof.falls or 0) > 0 and (Config.Stability or {}).Refuse then return nil, text('Refused') end
    local ok, err = call(e, 'BuildCells', src, roof.cells, {
        reach = false, maxBlocks = Config.MaxRoofBlocks, mode = 'roof', verb = 'Roofed', tag = TAG,
        undoSeconds = Config.UndoSeconds, perTick = Config.PerTick, tickMs = Config.TickMs,
    })
    if not ok then return nil, tostring(err or text('Nothing')) end
    TriggerEvent('d8-autoroof:started', src, { blocks = #roof.cells, kind = roof.options.kind.id, material = roof.options.material.id })
    return true
end

RegisterNetEvent('d8-autoroof:build', { rate = 1, burst = 3, maxBytes = 512, args = { 'table' } }, function(req)
    local src = source
    local ok, why = build(src, req)
    if not ok then Notify(src, why, { type = 'error', seconds = 5 }) end
    TriggerClientEvent('d8-autoroof:done', src, ok == true)
end)

local function undo(src)
    local e = ba()
    if not e then return nil end
    local u = call(e, 'GetUndo', src)
    if type(u) ~= 'table' or u.tag ~= TAG then tell(src, 'NothingToUndo'); return nil end
    return call(e, 'Undo', src)
end

RegisterNetEvent('d8-autoroof:undo', { rate = 1, burst = 2, maxBytes = 32, args = {} }, function()
    undo(source)
end)

-- d8-buildassist tells when a roof is up or down again.
AddEventHandler('d8-buildassist:cellsBuilt', function(src, tag, info)
    if tag ~= TAG then return end
    TriggerEvent('d8-autoroof:built', src, info)
    TriggerClientEvent('d8-autoroof:built', src, info and info.count or 0)
end)
AddEventHandler('d8-buildassist:cellsUndone', function(src, tag, info)
    if tag ~= TAG then return end
    TriggerEvent('d8-autoroof:undone', src, info)
end)

-- What the menu offers (labels and ids only).
RegisterNetEvent('d8-autoroof:hello', { rate = 1, burst = 3, maxBytes = 32, args = {} }, function()
    local src = source
    local function list(l) local out = {} for _, v in ipairs(l or {}) do out[#out + 1] = { id = v.id, label = v.label or v.id } end return out end
    TriggerClientEvent('d8-autoroof:menu', src, {
        kinds = list(kinds()), pitches = list(Config.Pitches), materials = list(Config.Materials),
        shapes = list(Config.ShapeSets), maxOverhang = Config.MaxOverhang or 3, defaults = Config.Defaults or {},
        texts = T, colors = Config.Colors or {}, available = ba() ~= nil, allowed = allowed(src),
    })
end)

AddEventHandler('playerDropped', function(player)
    local src = tonumber(type(player) == 'table' and player.source or player)
    if src then lastPreview[src] = nil end
end)

-- ---- for other scripts --------------------------------------------------------------------------------------

exports('GetKinds', function() local l = {} for _, k in ipairs(kinds()) do l[#l + 1] = { id = k.id, label = k.label } end return l end)
--- A kind from another resource: { id, label, distance = 'none'|'side'|'ridge'|'edge'|'center', flat }.
exports('AddKind', function(kind)
    if type(kind) ~= 'table' or type(kind.id) ~= 'string' or byId(Config.Kinds, kind.id) then return false end
    if kind.height == nil and not D8Roof.Distance[kind.distance or ''] then return false end
    extraKinds[kind.id] = { id = kind.id, label = kind.label or kind.id, distance = kind.distance, flat = kind.flat == true, height = kind.height }
    return true
end)
exports('RemoveKind', function(id) local had = extraKinds[id] ~= nil; extraKinds[id] = nil; return had end)
exports('Build', function(src, req) return build(src, req) end)
exports('Undo', function(src) return undo(src) end)
