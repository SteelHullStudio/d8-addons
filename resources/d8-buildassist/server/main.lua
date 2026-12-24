-- d8-buildassist server: every build action is planned and checked here
-- (claims and protected areas, reach, limits, rate), paid from the player's
-- inventory as vanilla charges it, carried out through the game, and can be
-- undone for a short while.

local players = {}    -- source -> { lastAction = ms, lastPreview = ms, busy = bool, undo = record }
local available = false
local warned = {}

local function cfg(key, default) return D8BA.Cfg(key, default) end

local function warnOnce(id, text)
    if warned[id] then return end
    warned[id] = true
    print('[d8-buildassist] ' .. text)
end

local function notify(source, text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(source, text, { type = kind or 'info', seconds = 5 })
    else
        SendChatMessage(source, '[d8-buildassist] ' .. text)
    end
end

local function checkNatives()
    for _, n in ipairs({ 'GetBlockState', 'SetBlock', 'RotateBlock', 'CanPlayerBuildAt' }) do
        if type(rawget(_G, n)) ~= 'function' then
            warnOnce('natives', 'Build assist needs the Wave 3B block natives (' .. n .. ' is missing; Day8Core newer than 0.7.161). It is off.')
            return false
        end
    end
    return true
end

local function pdata(source)
    local p = players[source]
    if not p then
        p = { lastAction = -1e9, lastPreview = -1e9 }
        players[source] = p
    end
    return p
end

-- A world of one's own: the Day8 Launcher makes its only player admin, so having every ace says nothing there.
local YES = { ['true'] = true, ['1'] = true, yes = true, on = true }
local function isSingleplayer()
    local ok, v = pcall(GetConvar, 'day8_singleplayer', '')
    return ok and type(v) == 'string' and YES[v:lower():match('^%s*(.-)%s*$')] == true
end

local function isCreative(source)
    if isSingleplayer() and cfg('CreativeInSingleplayer', false) ~= true then return false end
    local ace = cfg('CreativeAce', 'd8buildassist.creative')
    if type(ace) ~= 'string' or ace == '' then return false end
    local ok, allowed = pcall(IsPlayerAceAllowed, source, ace)
    return ok and allowed == true
end

local function playerPos(source)
    local p = GetPlayer(source)
    if p and p.position and (p.position.x ~= 0 or p.position.y ~= 0 or p.position.z ~= 0) then return p.position end
    return nil
end

local function makeCtx(source, creative)
    local pos = playerPos(source)
    local reach = tonumber(cfg('MaxReach', 10.0)) or 10.0
    local eyeX, eyeY, eyeZ = 0, 0, 0
    if pos then eyeX, eyeY, eyeZ = pos.x, pos.y + 1.6, pos.z end
    local cache = {}
    return {
        state = function(x, y, z)
            local k = D8BA.Key(x, y, z)
            if cache[k] == nil then
                local ok, st = pcall(GetBlockState, x, y, z)
                cache[k] = (ok and st) or false
            end
            return cache[k] or nil
        end,
        canBuild = function(x, y, z)
            local ok, allowed, why = pcall(CanPlayerBuildAt, source, x, y, z)
            if not ok then return false, 'not allowed' end
            return allowed == true, why
        end,
        inReach = function(x, y, z)
            if not pos then return false end
            local dx, dy, dz = x + 0.5 - eyeX, y + 0.5 - eyeY, z + 0.5 - eyeZ
            return dx * dx + dy * dy + dz * dz <= reach * reach
        end,
        maxBlocks = creative and (cfg('CreativeMaxBlocksPerAction', 256)) or cfg('MaxBlocksPerAction', 64),
        hasPos = pos ~= nil,
    }
end

--- Plans an action for a player. Returns plan, act or nil, why.
local function planFor(source, raw)
    if not available then return nil, 'build assist is not available on this server' end
    local act, err = D8BA.ParseAction(raw)
    if not act then return nil, err end
    local creative = isCreative(source)
    local ctx = makeCtx(source, creative)
    if not ctx.hasPos then return nil, 'your position is not known yet' end
    local plan, why = D8BAPlan.Make(act, ctx)
    if not plan then return nil, why end
    plan.creative = creative
    return plan, act
end

--- Lower-case item name -> count in toolbelt and bag.
local function countItems(items)
    local have = {}
    for _, it in ipairs(items or {}) do
        if type(it) == 'table' and type(it.name) == 'string' then
            local k = it.name:lower()
            have[k] = (have[k] or 0) + (tonumber(it.count) or 0)
        end
    end
    return have
end

local function summary(plan, have)
    local costs = {}
    for _, c in ipairs(D8BAPlan.CostList(plan.costs)) do
        costs[#costs + 1] = {
            item = c.item, label = D8BA.PrettyName(c.item), count = c.count,
            have = have and (have[c.item:lower()] or 0) or nil,
        }
    end
    return {
        ok = true,
        mode = plan.mode,
        count = #plan.ops,
        template = plan.template and D8BA.PrettyName(plan.template) or nil,
        skipped = D8BAPlan.SkipList(plan.skipped),
        costs = costs,
        creative = plan.creative == true,
    }
end

local function skippedText(plan)
    local parts = {}
    for _, s in ipairs(D8BAPlan.SkipList(plan.skipped)) do parts[#parts + 1] = s.count .. ' ' .. s.reason end
    return #parts > 0 and (' (skipped: ' .. table.concat(parts, ', ') .. ')') or ''
end

-- =============================================================================
-- Preview
-- =============================================================================
RegisterNetEvent('d8-buildassist:preview', {
    rate = 3,
    burst = 6,
    maxBytes = 512,
    args = { 'table' },
}, function(raw)
    local source = source
    local p = pdata(source)
    local nowMs = GetGameTimer()
    if nowMs - p.lastPreview < (tonumber(cfg('PreviewCooldownMs', 300)) or 300) then return end
    p.lastPreview = nowMs
    local plan, why = planFor(source, raw)
    if not plan then
        TriggerClientEvent('d8-buildassist:preview', source, { ok = false, reason = why })
        return
    end
    if plan.creative or next(plan.costs) == nil then
        TriggerClientEvent('d8-buildassist:preview', source, summary(plan, nil))
        return
    end
    local ok = pcall(GetInventory, source, function(items)
        TriggerClientEvent('d8-buildassist:preview', source, summary(plan, items and countItems(items) or nil))
    end)
    if not ok then TriggerClientEvent('d8-buildassist:preview', source, summary(plan, nil)) end
end)

-- =============================================================================
-- Apply
-- =============================================================================

--- Takes every cost item in turn; on a failure gives back what was taken.
-- =============================================================================
-- Material owed to a player who left before it could be given back: kept per account, given at the next join
-- =============================================================================
local function accountOf(source)
    local pl = GetPlayer(source)
    return pl and (pl.steamId or pl.name) or nil
end

local function owe(account, item, count)
    if not account or count <= 0 then return end
    local key = 'owed:' .. account
    local list = {}
    for it, n in tostring(GetResourceKvp(key) or ''):gmatch('([^\t\n]+)\t(%d+)') do list[it] = tonumber(n) end
    list[item] = (list[item] or 0) + count
    local parts = {}
    for it, n in pairs(list) do parts[#parts + 1] = it .. '\t' .. n end
    SetResourceKvp(key, table.concat(parts, '\n'))
end

--- Gives items back, or keeps them for the player's next join when they are not here any more.
local function giveItem(source, item, count, account)
    if count <= 0 then return end
    if GetPlayer(source) then
        local ok = pcall(GiveItem, source, item, count)
        if ok then return end
    end
    owe(account or (players[source] and players[source].account), item, count)
end

local function payOwed(source)
    local account = accountOf(source)
    if not account then return end
    local key = 'owed:' .. account
    local raw = GetResourceKvp(key)
    if not raw or raw == '' then return end
    DeleteResourceKvp(key)
    local n = 0
    for it, c in tostring(raw):gmatch('([^\t\n]+)\t(%d+)') do
        pcall(GiveItem, source, it, tonumber(c))
        n = n + tonumber(c)
    end
    if n > 0 then notify(source, ('Material from a build you left: %d item%s back.'):format(n, n == 1 and '' or 's'), 'success') end
end

-- =============================================================================
-- Work spread over ticks: a coroutine per job, all jobs together at most BudgetMs per tick
-- =============================================================================
-- os.clock where the sandbox has it (MoonSharp's first call can give nil), else the game timer (whole milliseconds)
local hasClock = type(os) == 'table' and type(os.clock) == 'function'
local function clock()
    local c = hasClock and os.clock() or nil
    if c then return c * 1000 end
    return GetGameTimer()
end
local jobs, jobOrder, pumping, sliceEnd, inJob = {}, {}, false, 0, false
local jobStats = { ticks = 0, maxMs = 0 }

--- Called inside long loops: yields when this tick's budget is spent.
local function pause()
    if inJob and clock() >= sliceEnd then coroutine.yield() end
end

local pump
pump = function()
    pumping = false
    local budget = tonumber(cfg('BudgetMs', 2)) or 2
    local maxJobs = math.max(1, math.floor(tonumber(cfg('MaxJobs', 3)) or 3))
    local start = clock()
    sliceEnd = start + budget
    local active = 0
    local i = 1
    while jobOrder[i] and active < maxJobs and clock() < sliceEnd do
        local id = jobOrder[i]
        local job = jobs[id]
        if not job then
            table.remove(jobOrder, i)
        else
            active = active + 1
            inJob = true
            local ok, err = coroutine.resume(job.co)
            inJob = false
            if coroutine.status(job.co) == 'dead' then
                jobs[id] = nil
                table.remove(jobOrder, i)
                if not ok then
                    print('[d8-buildassist] ' .. tostring(err))
                    if job.fail then job.fail(tostring(err)) end
                end
            else
                i = i + 1
            end
        end
    end
    local used = clock() - start
    jobStats.ticks = jobStats.ticks + 1
    if used > jobStats.maxMs then jobStats.maxMs = used end
    if #jobOrder > 0 then
        pumping = true
        SetTimeout(0, pump)
    end
end

--- Starts (or replaces: the same id) a job; fn runs in a coroutine and may call pause().
local function startJob(id, fn, fail)
    if jobs[id] then
        for i, v in ipairs(jobOrder) do if v == id then table.remove(jobOrder, i) break end end
    end
    jobs[id] = { co = coroutine.create(fn), fail = fail }
    jobOrder[#jobOrder + 1] = id
    if not pumping then
        pumping = true
        SetTimeout(0, pump)
    end
end

local function pay(source, list, i, taken, done)
    local c = list[i]
    if not c then
        done(true)
        return
    end
    local ok = pcall(TakeItem, source, c.item, c.count, function(took, why)
        if took then
            taken[#taken + 1] = c
            pay(source, list, i + 1, taken, done)
        else
            for _, t in ipairs(taken) do giveItem(source, t.item, t.count) end
            done(false, ('not enough %s (%s)'):format(D8BA.PrettyName(c.item), tostring(why or 'missing')))
        end
    end)
    if not ok then
        for _, t in ipairs(taken) do giveItem(source, t.item, t.count) end
        done(false, 'unknown item ' .. tostring(c.item))
    end
end

local function giveBack(source, refunds)
    for item, count in pairs(refunds) do giveItem(source, item, count) end
end

--- Is the block still what the plan saw?
local function stillAsPlanned(op, st)
    if not st then return false end
    if op.kind == 'place' then return st.isAir == true end
    return not st.isAir and type(st.name) == 'string' and st.name:lower() == op.before.name:lower()
end

local function applyOp(source, op)
    local okState, st = pcall(GetBlockState, op.x, op.y, op.z)
    if not (okState and stillAsPlanned(op, st)) then return false end
    -- a player who left in the middle: the claims were checked when it was planned, the building goes on
    local allowed = op.kind == 'rotate' or (op.planned and not GetPlayer(source))
        or select(2, pcall(CanPlayerBuildAt, source, op.x, op.y, op.z)) == true
    if not allowed then return false end
    local ok, res, extra = nil
    if op.kind == 'rotate' then
        ok, res, extra = pcall(RotateBlock, op.x, op.y, op.z, op.turns)
        if ok and res then op.after = extra end
    else
        ok, res = pcall(SetBlock, op.x, op.y, op.z, op.name, { rotation = op.rotation, by = source })
    end
    return ok and res == true
end

local function execute(source, plan, paid)
    local done, refunds, dn = {}, {}, 0
    for _, op in ipairs(plan.ops) do
        if applyOp(source, op) then
            dn = dn + 1; done[dn] = op
        elseif paid and op.item and (op.count or 0) > 0 then
            refunds[op.item] = (refunds[op.item] or 0) + op.count
        end
    end
    giveBack(source, refunds)
    return done
end

local function finishAction(source, p, plan, done, paid)
    p.busy = false
    local undoSeconds = tonumber(plan.undoSeconds or cfg('UndoSeconds', 60)) or 60
    if #done > 0 and undoSeconds > 0 then
        p.undo = { at = GetGameTimer(), mode = plan.mode, ops = done, paid = paid, seconds = undoSeconds, tag = plan.tag }
    end
    local verb = plan.verb or ({ line = 'Placed', fill = 'Filled', upgrade = 'Upgraded', rotate = 'Turned' })[plan.mode] or 'Changed'
    local skippedNow = #plan.ops - #done
    local text = ('%s %d block%s'):format(verb, #done, #done == 1 and '' or 's') .. skippedText(plan)
    if skippedNow > 0 then text = text .. (' %d changed meanwhile'):format(skippedNow) end
    if #done > 0 and undoSeconds > 0 then text = text .. (' - undo within %ds.'):format(undoSeconds) end
    notify(source, text, #done > 0 and 'success' or 'info')
    TriggerClientEvent('d8-buildassist:result', source, { ok = #done > 0, count = #done, canUndo = p.undo ~= nil })
    if plan.tag then
        TriggerEvent('d8-buildassist:cellsBuilt', source, plan.tag, { count = #done, planned = #plan.ops, skipped = D8BAPlan.SkipList(plan.skipped) })
    end
end

RegisterNetEvent('d8-buildassist:apply', {
    rate = 1,
    burst = 3,
    maxBytes = 512,
    args = { 'table' },
}, function(raw)
    local source = source
    local p = pdata(source)
    if p.busy then
        notify(source, 'Still working on your last action.', 'info')
        return
    end
    local nowMs = GetGameTimer()
    local cooldown = tonumber(cfg('CooldownMs', 1500)) or 1500
    if nowMs - p.lastAction < cooldown then
        notify(source, 'Slow down a little.', 'info')
        return
    end
    local plan, why = planFor(source, raw)
    if not plan then
        notify(source, 'Cannot build: ' .. tostring(why), 'error')
        return
    end
    if #plan.ops == 0 then
        notify(source, 'Nothing to do' .. skippedText(plan) .. '.', 'info')
        return
    end
    p.lastAction = nowMs
    p.busy = true

    if plan.creative or next(plan.costs) == nil then
        local done = execute(source, plan, false)
        finishAction(source, p, plan, done, false)
        return
    end

    local list = D8BAPlan.CostList(plan.costs)
    local okInv = pcall(GetInventory, source, function(items)
        if not items then
            p.busy = false
            notify(source, 'Your inventory could not be read; try again.', 'error')
            return
        end
        local missing = D8BAPlan.Missing(plan.costs, countItems(items))
        if #missing > 0 then
            p.busy = false
            local parts = {}
            for _, m in ipairs(missing) do parts[#parts + 1] = ('%d/%d %s'):format(m.have, m.need, D8BA.PrettyName(m.item)) end
            notify(source, 'Not enough materials: ' .. table.concat(parts, ', '), 'error')
            return
        end
        -- Kept on the player so a stop in the middle of paying can give it back.
        p.paying = {}
        pay(source, list, 1, p.paying, function(ok, err)
            p.paying = nil
            if not ok then
                p.busy = false
                notify(source, 'Cannot build: ' .. tostring(err), 'error')
                return
            end
            local done = execute(source, plan, true)
            finishAction(source, p, plan, done, true)
        end)
    end)
    if not okInv then
        p.busy = false
        notify(source, 'Your inventory could not be read.', 'error')
    end
end)

-- =============================================================================
-- Undo
-- =============================================================================
--- Undoes the player's last action (also a cell list of another resource). Returns the blocks undone, or nil.
local function undoFor(source)
    local p = pdata(source)
    local rec = p.undo
    if p.busy then return nil end
    local undoSeconds = tonumber(rec and rec.seconds or cfg('UndoSeconds', 60)) or 60
    if not rec or GetGameTimer() - rec.at > undoSeconds * 1000 then
        p.undo = nil
        notify(source, 'Nothing to undo.', 'info')
        TriggerClientEvent('d8-buildassist:result', source, { ok = false, canUndo = false })
        return nil
    end
    p.undo = nil
    local refunds, reverted, kept = {}, 0, 0
    for i = #rec.ops, 1, -1 do
        local op = rec.ops[i]
        local okState, st = pcall(GetBlockState, op.x, op.y, op.z)
        local ok, res = false, false
        if okState and st and not st.isAir and type(st.name) == 'string' and st.name:lower() == tostring(op.name):lower() then
            if op.kind == 'place' then
                ok, res = pcall(SetBlock, op.x, op.y, op.z, 'air', { by = source })
            elseif op.kind == 'upgrade' then
                ok, res = pcall(SetBlock, op.x, op.y, op.z, op.before.name, { rotation = op.before.rotation, damage = op.before.damage, by = source })
            elseif op.kind == 'rotate' and (op.after == nil or st.rotation == op.after) then
                ok, res = pcall(RotateBlock, op.x, op.y, op.z, -op.turns)
            end
        end
        if ok and res == true then
            reverted = reverted + 1
            if rec.paid and cfg('UndoRefund', true) ~= false and op.item and (op.count or 0) > 0 then
                refunds[op.item] = (refunds[op.item] or 0) + op.count
            end
        else
            kept = kept + 1
        end
    end
    giveBack(source, refunds)
    local text = ('Undone: %d block%s'):format(reverted, reverted == 1 and '' or 's')
    if kept > 0 then text = text .. (' (%d changed since, left as they are)'):format(kept) end
    if next(refunds) then text = text .. '; materials returned' end
    notify(source, text .. '.', 'success')
    TriggerClientEvent('d8-buildassist:result', source, { ok = true, count = reverted, canUndo = false, undone = true })
    if rec.tag then TriggerEvent('d8-buildassist:cellsUndone', source, rec.tag, { count = reverted, kept = kept }) end
    return reverted
end

RegisterNetEvent('d8-buildassist:undo', {
    rate = 1,
    burst = 2,
    maxBytes = 32,
    args = {},
}, function()
    undoFor(source)
end)

-- =============================================================================
-- Cell lists of other resources (d8-autoroof): checked, paid, built a few per tick, undone like an own action
-- =============================================================================

--- cells = { { x, y, z, name, rotation? } }; opts = { reach = false (no reach check), maxBlocks, mode, verb, tag,
--- undoSeconds, perTick, tickMs }. Returns plan or nil, why.
local function planCells(source, cells, opts, pausing)
    if not available then return nil, 'build assist is not available on this server' end
    if type(cells) ~= 'table' then return nil, 'no cells' end
    opts = type(opts) == 'table' and opts or {}
    local creative = isCreative(source)
    local ctx = makeCtx(source, creative)
    if not ctx.hasPos then return nil, 'your position is not known yet' end
    local plan = { mode = tostring(opts.mode or 'cells'), ops = {}, n = 0, skipped = {}, costs = {}, creative = creative,
        verb = opts.verb and tostring(opts.verb) or nil, tag = opts.tag and tostring(opts.tag) or nil,
        undoSeconds = tonumber(opts.undoSeconds) }
    local types, seen = {}, {}
    for i, c in ipairs(cells) do
        if pausing then pausing() end
        local name = type(c) == 'table' and tostring(c.name or '') or ''
        local x, y, z = tonumber(c.x), tonumber(c.y), tonumber(c.z)
        local t = types[name]
        if t == nil then
            local ok, info = pcall(GetBlockTypeInfo, name)
            t = (ok and type(info) == 'table') and info or false
            types[name] = t
        end
        if not (x and y and z) or name == '' then
            D8BAPlan.Skip(plan, 'bad cell')
        elseif not t then
            D8BAPlan.Skip(plan, 'unknown block')
        elseif t.multiBlock or t.tileEntity then
            D8BAPlan.Skip(plan, 'not supported')
        else
            x, y, z = math.floor(x), math.floor(y), math.floor(z)
            local k = D8BA.Key(x, y, z)
            local st = ctx.state(x, y, z)
            if seen[k] then
                D8BAPlan.Skip(plan, 'twice')
            elseif st == nil then
                D8BAPlan.Skip(plan, 'not loaded')
            elseif not st.isAir then
                D8BAPlan.Skip(plan, 'occupied')
            elseif opts.reach ~= false and not ctx.inReach(x, y, z) then
                D8BAPlan.Skip(plan, 'out of reach')
            else
                local ok, why = ctx.canBuild(x, y, z)
                if not ok then
                    D8BAPlan.Skip(plan, D8BAPlan.DenyReason(why))
                else
                    seen[k] = true
                    plan.n = plan.n + 1; plan.ops[plan.n] = { kind = 'place', index = i, planned = true, x = x, y = y, z = z, name = t.name or name,
                        rotation = math.floor(tonumber(c.rotation) or 0) % 28, before = { name = 'air' },
                        item = t.item, count = t.item and 1 or 0 }
                    D8BAPlan.AddCost(plan, t.item, 1)
                end
            end
        end
    end
    local max = math.max(1, math.floor(tonumber(opts.maxBlocks) or tonumber(cfg('MaxCellsPerCall', 2048)) or 2048))
    if #plan.ops > max then return nil, ('that places %d blocks; at most %d at once'):format(#plan.ops, max) end
    return plan
end

--- Builds plan.ops perTick at a time, every tickMs; then finishAction.
local function executeSlow(source, p, plan, paid, perTick, tickMs)
    local done, refunds, i, dn = {}, {}, 1, 0
    local nOps = #plan.ops
    local function step()
        local n = 0
        while i <= nOps and n < perTick do
            local op = plan.ops[i]
            if applyOp(source, op) then
                dn = dn + 1; done[dn] = op
            elseif paid and op.item and (op.count or 0) > 0 then
                refunds[op.item] = (refunds[op.item] or 0) + op.count
            end
            i, n = i + 1, n + 1
        end
        if i <= #plan.ops then
            p.building = { plan = plan, at = i }
            SetTimeout(tickMs, step)
            return
        end
        p.building = nil
        giveBack(source, refunds)
        finishAction(source, p, plan, done, paid)
    end
    step()
end

--- Plans over ticks, then pays the costs (all or nothing) and builds a few per tick. Returns true when started, or
--- nil and why at once; later failures are told to the player and raised as d8-buildassist:cellsFailed.
local function buildCells(source, cells, opts)
    local p = pdata(source)
    if p.busy then return nil, 'still working on the last action' end
    if not available then return nil, 'build assist is not available on this server' end
    opts = type(opts) == 'table' and opts or {}
    local perTick = math.max(1, math.floor(tonumber(opts.perTick) or tonumber(cfg('CellsPerTick', 8)) or 8))
    local tickMs = math.max(0, math.floor(tonumber(opts.tickMs) or tonumber(cfg('CellsTickMs', 100)) or 100))
    local tag = opts.tag and tostring(opts.tag) or nil
    p.busy = true
    p.lastAction = GetGameTimer()
    p.account = accountOf(source)
    local function fail(why)
        p.busy = false
        notify(source, 'Cannot build: ' .. tostring(why), 'error')
        if tag then TriggerEvent('d8-buildassist:cellsFailed', source, tag, tostring(why)) end
    end
    startJob('build:' .. source, function()
        local plan, why = planCells(source, cells, opts, pause)
        if not plan then return fail(why) end
        if #plan.ops == 0 then return fail('nothing to place' .. skippedText(plan)) end
        if plan.creative or next(plan.costs) == nil then
            executeSlow(source, p, plan, false, perTick, tickMs)
            return
        end
        local list = D8BAPlan.CostList(plan.costs)
        local okInv = pcall(GetInventory, source, function(items)
            if not items then return fail('your inventory could not be read; try again') end
            local missing = D8BAPlan.Missing(plan.costs, countItems(items))
            if #missing > 0 then
                local parts = {}
                for _, m in ipairs(missing) do parts[#parts + 1] = ('%d/%d %s'):format(m.have, m.need, D8BA.PrettyName(m.item)) end
                p.busy = false
                notify(source, 'Not enough materials: ' .. table.concat(parts, ', '), 'error')
                if tag then TriggerEvent('d8-buildassist:cellsFailed', source, tag, 'not enough materials') end
                return
            end
            p.paying = {}
            pay(source, list, 1, p.paying, function(ok, err)
                p.paying = nil
                if not ok then return fail(err) end
                executeSlow(source, p, plan, true, perTick, tickMs)
            end)
        end)
        if not okInv then fail('your inventory could not be read') end
    end, fail)
    return true
end

--- Plans a cell list over ticks; when done raises d8-buildassist:cellsPlanned (source, id, summary). A newer call
--- with the same owner and source replaces the one still running.
local function planCellsAsync(source, cells, opts, id, owner)
    opts = type(opts) == 'table' and opts or {}
    local function done(s) TriggerEvent('d8-buildassist:cellsPlanned', source, id, s) end
    startJob('plan:' .. tostring(owner or opts.tag or '?') .. ':' .. source, function()
        local plan, why = planCells(source, cells, opts, pause)
        if not plan then return done({ ok = false, reason = why }) end
        local s = summary(plan, nil)
        local placeable = {}
        for j, op in ipairs(plan.ops) do placeable[j] = op.index end
        s.placeable = placeable
        done(s)
    end, function(err) done({ ok = false, reason = err }) end)
    return true
end

-- =============================================================================
-- Lifecycle
-- =============================================================================
RegisterNetEvent('d8-buildassist:hello', {
    rate = 1,
    burst = 2,
    maxBytes = 16,
    args = {},
}, function()
    local source = source
    TriggerClientEvent('d8-buildassist:hello', source, { available = available, creative = isCreative(source) })
end)

AddEventHandler('playerJoined', function(player)
    local src = tonumber(type(player) == 'table' and player.source or player)
    if src then payOwed(src) end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then players[src] = nil end
end)

-- Materials already taken for an action that has not been built yet would be
-- lost with this resource's state: give them back before it stops.
AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for src, p in pairs(players) do
        if p.paying then
            for _, t in ipairs(p.paying) do pcall(GiveItem, src, t.item, t.count) end
            p.paying = nil
        end
    end
end)

CreateThread(function()
    Wait(500)
    available = checkNatives()
end)

exports('IsAvailable', function() return available end)

exports('GetUndo', function(source)
    local p = players[source]
    return p and p.undo and { mode = p.undo.mode, count = #p.undo.ops, at = p.undo.at, tag = p.undo.tag, seconds = p.undo.seconds } or nil
end)

-- PlanCells: what a cell list would do, at once, nothing changed. { ok, count, skipped = { { reason, count } },
-- costs = { { item, label, count } }, placeable = { index of each cell that would be placed }, creative }
exports('PlanCells', function(source, cells, opts)
    local max = tonumber(cfg('SyncMaxCells', 128)) or 128
    if type(cells) == 'table' and #cells > max then
        return { ok = false, reason = ('%d cells: more than %d at once, use PlanCellsAsync'):format(#cells, max) }
    end
    local plan, why = planCells(source, cells, opts)
    if not plan then return { ok = false, reason = why } end
    local s = summary(plan, nil)
    local placeable = {}
    for j, op in ipairs(plan.ops) do placeable[j] = op.index end
    s.placeable = placeable
    return s
end)
exports('PlanCellsAsync', function(source, cells, opts, id) return planCellsAsync(source, cells, opts, id, opts and opts.tag) end)
exports('BuildCells', function(source, cells, opts) return buildCells(source, cells, opts) end)
exports('GetJobStats', function() return { ticks = jobStats.ticks, maxMs = jobStats.maxMs, running = #jobOrder } end)
exports('Undo', function(source) return undoFor(source) end)
exports('IsBusy', function(source) local p = players[source]; return p ~= nil and p.busy == true end)
