-- d8-buildassist plans: turns a checked action into the block changes and the
-- items they cost, with the vanilla rules (empty cells only, the claim and
-- protection check, reach, the block's own upgrade path and cost). Pure Lua:
-- the world is read through the ctx functions, so it runs against stubs too.
--
-- ctx = {
--   state(x, y, z)    -> GetBlockState table or nil (chunk not loaded)
--   canBuild(x, y, z) -> true | false, reason
--   inReach(x, y, z)  -> boolean
--   maxBlocks         -> number
-- }

D8BAPlan = {}

local function lower(s) return type(s) == 'string' and s:lower() or '' end

--- Why a block cannot be repeated or used to fill, or nil when it can.
function D8BAPlan.TemplateProblem(st)
    if not st or st.isAir then return 'there is no block to copy there' end
    if st.isChild or st.multiBlock then return 'multi-blocks cannot be copied' end
    if st.tileEntity then return 'blocks with storage or a function (' .. tostring(st.name) .. ') cannot be copied' end
    if st.terrain and D8BA.Cfg('AllowTerrain', false) ~= true then return 'terrain cannot be copied' end
    if type(st.item) ~= 'string' or st.item == '' then return tostring(st.name) .. ' has no item to place it with' end
    local deny = D8BA.Cfg('DeniedBlocks', {})
    if type(deny) == 'table' then
        local n = lower(st.name)
        for _, k in ipairs(deny) do
            if type(k) == 'string' and k ~= '' and n:find(k:lower(), 1, true) then
                return tostring(st.name) .. ' may not be copied on this server'
            end
        end
    end
    return nil
end

local function skip(plan, reason)
    plan.skipped[reason] = (plan.skipped[reason] or 0) + 1
end

local function addCost(plan, item, count)
    if not item or (count or 0) <= 0 then return end
    plan.costs[item] = (plan.costs[item] or 0) + count
end

--- Short reason groups for the summary.
local function denyReason(why)
    why = tostring(why or 'not allowed')
    if why:find('protected area', 1, true) then return 'protected area' end
    if why:find('land claim', 1, true) then return 'land claim' end
    if why:find('trader', 1, true) then return 'trader area' end
    if why:find('not loaded', 1, true) then return 'not loaded' end
    return why
end

--- Builds the plan. Returns plan or nil, why.
--- plan = { mode, ops = { { kind, x, y, z, name, rotation, turns, before, item, count } },
---          skipped = { reason = n }, costs = { item = n }, template = name }
function D8BAPlan.Make(act, ctx)
    local plan = { mode = act.mode, ops = {}, n = 0, skipped = {}, costs = {} }
    local template
    if act.mode == 'line' or act.mode == 'fill' then
        local at = act.mode == 'line' and act.origin or act.template
        template = ctx.state(at.x, at.y, at.z)
        local problem = D8BAPlan.TemplateProblem(template)
        if problem then return nil, problem end
        if not ctx.inReach(at.x, at.y, at.z) then return nil, 'the block to copy is out of reach' end
        plan.template = template.name
    end

    for _, c in ipairs(D8BA.ActionCells(act)) do
        local st = ctx.state(c.x, c.y, c.z)
        if st == nil then
            skip(plan, 'not loaded')
        elseif act.mode == 'line' or act.mode == 'fill' then
            if not st.isAir then
                skip(plan, 'occupied')
            elseif not ctx.inReach(c.x, c.y, c.z) then
                skip(plan, 'out of reach')
            else
                local ok, why = ctx.canBuild(c.x, c.y, c.z)
                if not ok then
                    skip(plan, denyReason(why))
                else
                    plan.n = plan.n + 1; plan.ops[plan.n] = {
                        kind = 'place', x = c.x, y = c.y, z = c.z,
                        name = template.name, rotation = template.rotation or 0,
                        before = { name = 'air' }, item = template.item, count = 1,
                    }
                    addCost(plan, template.item, 1)
                end
            end
        elseif st.isAir then
            -- nothing to upgrade or turn
        elseif st.isChild or st.multiBlock or st.tileEntity then
            skip(plan, 'not supported')
        elseif act.mode == 'upgrade' and not st.upgradeTo then
            skip(plan, 'no upgrade')
        elseif act.mode == 'rotate' and st.terrain then
            skip(plan, 'terrain')
        elseif not ctx.inReach(c.x, c.y, c.z) then
            skip(plan, 'out of reach')
        else
            local ok, why = ctx.canBuild(c.x, c.y, c.z)
            if not ok then
                skip(plan, denyReason(why))
            elseif act.mode == 'upgrade' then
                local count = math.max(0, math.floor(tonumber(st.upgradeCount) or 0))
                local item = st.upgradeItem
                if not item then count = 0 end
                plan.n = plan.n + 1; plan.ops[plan.n] = {
                    kind = 'upgrade', x = c.x, y = c.y, z = c.z,
                    name = st.upgradeTo, rotation = st.rotation or 0,
                    before = { name = st.name, rotation = st.rotation or 0, damage = st.damage or 0 },
                    item = item, count = count,
                }
                addCost(plan, item, count)
            else
                plan.n = plan.n + 1; plan.ops[plan.n] = {
                    kind = 'rotate', x = c.x, y = c.y, z = c.z,
                    name = st.name, turns = act.turns,
                    before = { name = st.name, rotation = st.rotation or 0 },
                }
            end
        end
    end

    local max = math.max(1, math.floor(tonumber(ctx.maxBlocks) or 64))
    if #plan.ops > max then
        return nil, ('that changes %d blocks; at most %d at once'):format(#plan.ops, max)
    end
    return plan
end

--- Sorted list of { item, count } for messages and the panel.
function D8BAPlan.CostList(costs)
    local list = {}
    for item, count in pairs(costs or {}) do list[#list + 1] = { item = item, count = count } end
    table.sort(list, function(a, b) return a.item < b.item end)
    return list
end

--- Sorted list of { reason, count }.
function D8BAPlan.SkipList(skipped)
    local list = {}
    for reason, count in pairs(skipped or {}) do list[#list + 1] = { reason = reason, count = count } end
    table.sort(list, function(a, b) return a.count > b.count end)
    return list
end

--- What is missing: list of { item, need, have } from costs and an inventory count map (lower-case names).
function D8BAPlan.Missing(costs, have)
    local out = {}
    for _, c in ipairs(D8BAPlan.CostList(costs)) do
        local h = have[c.item:lower()] or 0
        if h < c.count then out[#out + 1] = { item = c.item, need = c.count, have = h } end
    end
    return out
end

-- For PlanCells (other resources' cell lists): the same skip counting and reason groups.
D8BAPlan.Skip = skip
D8BAPlan.AddCost = addCost
D8BAPlan.DenyReason = denyReason
