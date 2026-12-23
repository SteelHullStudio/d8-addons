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
            for _, t in ipairs(taken) do pcall(GiveItem, source, t.item, t.count) end
            done(false, ('not enough %s (%s)'):format(D8BA.PrettyName(c.item), tostring(why or 'missing')))
        end
    end)
    if not ok then
        for _, t in ipairs(taken) do pcall(GiveItem, source, t.item, t.count) end
        done(false, 'unknown item ' .. tostring(c.item))
    end
end

local function giveBack(source, refunds)
    for item, count in pairs(refunds) do
        if count > 0 then pcall(GiveItem, source, item, count) end
    end
end

--- Is the block still what the plan saw?
local function stillAsPlanned(op, st)
    if not st then return false end
    if op.kind == 'place' then return st.isAir == true end
    return not st.isAir and type(st.name) == 'string' and st.name:lower() == op.before.name:lower()
end

local function execute(source, plan, paid)
    local done, refunds = {}, {}
    for _, op in ipairs(plan.ops) do
        local okState, st = pcall(GetBlockState, op.x, op.y, op.z)
        local applied = false
        if okState and stillAsPlanned(op, st) then
            local allowed = op.kind == 'rotate' or select(2, pcall(CanPlayerBuildAt, source, op.x, op.y, op.z)) == true
            if allowed then
                local ok, res, extra = nil
                if op.kind == 'rotate' then
                    ok, res, extra = pcall(RotateBlock, op.x, op.y, op.z, op.turns)
                    if ok and res then op.after = extra end
                else
                    ok, res = pcall(SetBlock, op.x, op.y, op.z, op.name, { rotation = op.rotation, by = source })
                end
                applied = ok and res == true
            end
        end
        if applied then
            done[#done + 1] = op
        elseif paid and op.item and (op.count or 0) > 0 then
            refunds[op.item] = (refunds[op.item] or 0) + op.count
        end
    end
    giveBack(source, refunds)
    return done
end

local function finishAction(source, p, plan, done, paid)
    p.busy = false
    local undoSeconds = tonumber(cfg('UndoSeconds', 60)) or 60
    if #done > 0 and undoSeconds > 0 then
        p.undo = { at = GetGameTimer(), mode = plan.mode, ops = done, paid = paid }
    end
    local verb = ({ line = 'Placed', fill = 'Filled', upgrade = 'Upgraded', rotate = 'Turned' })[plan.mode] or 'Changed'
    local skippedNow = #plan.ops - #done
    local text = ('%s %d block%s'):format(verb, #done, #done == 1 and '' or 's') .. skippedText(plan)
    if skippedNow > 0 then text = text .. (' %d changed meanwhile'):format(skippedNow) end
    if #done > 0 and undoSeconds > 0 then text = text .. (' - undo within %ds.'):format(undoSeconds) end
    notify(source, text, #done > 0 and 'success' or 'info')
    TriggerClientEvent('d8-buildassist:result', source, { ok = #done > 0, count = #done, canUndo = p.undo ~= nil })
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
RegisterNetEvent('d8-buildassist:undo', {
    rate = 1,
    burst = 2,
    maxBytes = 32,
    args = {},
}, function()
    local source = source
    local p = pdata(source)
    local rec = p.undo
    local undoSeconds = tonumber(cfg('UndoSeconds', 60)) or 60
    if p.busy then return end
    if not rec or GetGameTimer() - rec.at > undoSeconds * 1000 then
        p.undo = nil
        notify(source, 'Nothing to undo.', 'info')
        TriggerClientEvent('d8-buildassist:result', source, { ok = false, canUndo = false })
        return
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
end)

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
    return p and p.undo and { mode = p.undo.mode, count = #p.undo.ops, at = p.undo.at } or nil
end)
