-- d8-autosort server controller: scans nearby containers, matches bag items,
-- transfers items safely with refund-on-fail, and returns a crisp summary.

local warnedMissingApi = false
local playerCooldowns = {} -- source -> readyAtMs
local activeSorts = {}     -- source -> boolean

local function hasContainerNatives()
    local ok = type(rawget(_G, 'GetNearbyContainers')) == 'function'
        and type(rawget(_G, 'AddContainerItem')) == 'function'
    if not ok and not warnedMissingApi then
        warnedMissingApi = true
        print('[d8-autosort] Warning: GetNearbyContainers/AddContainerItem natives not found. Requires Day8Core 0.7.156+.')
    end
    return ok
end

local function notifyPlayer(source, text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then
        fn(source, text, { type = kind or 'info', seconds = 4 })
    else
        SendChatMessage(source, '[d8-autosort] ' .. text)
    end
end

-- GetPlayer's position, nil before the player has spawned (servers have no GetEntityCoords to ask instead).
local function getPlayerPos(source)
    local p = GetPlayer(source)
    if not p or type(p.position) ~= 'table' or (tonumber(p.entityId) or -1) < 0 then return nil end
    return p.position
end

local function isContainerAccessible(container, steamId)
    if type(container) ~= 'table' then return false end
    local locked = container.locked or container.isLocked
    local owner = container.owner
    if not owner then
        -- GetBlockOwner gives { steamId, isLandClaim, isDoorLock }: the owner of the box or of its lock. Standing in
        -- your own land claim does not open somebody else's locked box.
        local ownerFn = rawget(_G, 'GetBlockOwner')
        if type(ownerFn) == 'function' and container.x and container.y and container.z then
            local ok, res = pcall(ownerFn, container.x, container.y, container.z)
            if ok and type(res) == 'table' and res.isLandClaim ~= true then owner = res.steamId end
        end
    end

    if locked then
        if steamId and owner and owner == steamId then
            return true
        end
        return false
    end
    return true
end

local function containerPos(c)
    if c.pos and type(c.pos) == 'table' then
        return math.floor(c.pos.x or 0), math.floor(c.pos.y or 0), math.floor(c.pos.z or 0)
    end
    return math.floor(c.x or 0), math.floor(c.y or 0), math.floor(c.z or 0)
end

local function containerCoordKey(x, y, z)
    return string.format('%d:%d:%d', x, y, z)
end

local function getNearbySortable(source, radius)
    if not hasContainerNatives() then return {} end
    local ppos = getPlayerPos(source)
    if not ppos then return {} end

    local fn = rawget(_G, 'GetNearbyContainers')
    local r = math.max(2.0, math.min(25.0, tonumber(radius) or (Config and Config.ScanRadius) or 10.0))
    local ok, rawList = pcall(fn, ppos.x, ppos.y, ppos.z, r)
    if not ok or type(rawList) ~= 'table' then return {} end

    local steamId = GetPlayerSteamId(source)
    local result = {}
    for _, c in ipairs(rawList) do
        if isContainerAccessible(c, steamId) then
            local cx, cy, cz = containerPos(c)
            local items = c.items
            if type(items) ~= 'table' then
                local getItems = rawget(_G, 'GetLootContainerItems')
                if type(getItems) == 'function' then
                    -- one argument: the block position (a number would be read as an entity id)
                    local okI, list = pcall(getItems, { x = cx, y = cy, z = cz })
                    if okI and type(list) == 'table' then items = list end
                end
            end

            local itemSet = {}
            local catCounts = {}
            if type(items) == 'table' then
                for _, it in ipairs(items) do
                    local name = it and it.name
                    if type(name) == 'string' and name ~= '' then
                        itemSet[name:lower()] = true
                        local cat = D8AutoSort.GetItemCategory(name)
                        if cat then
                            catCounts[cat] = (catCounts[cat] or 0) + 1
                        end
                    end
                end
            end

            local dx = cx - ppos.x
            local dy = cy - ppos.y
            local dz = cz - ppos.z
            result[#result + 1] = {
                x = cx,
                y = cy,
                z = cz,
                key = containerCoordKey(cx, cy, cz),
                label = c.label or c.name or 'Storage',
                distance = math.sqrt(dx * dx + dy * dy + dz * dz),
                itemSet = itemSet,
                catCounts = catCounts,
            }
        end
    end

    table.sort(result, function(a, b) return a.distance < b.distance end)
    return result
end

local function findTargetContainer(itemName, containers, mode, enabledCats)
    local lower = itemName:lower()

    -- 1. Match existing item in closest container
    if mode == 'existing' or mode == 'both' then
        for _, c in ipairs(containers) do
            if c.itemSet[lower] then
                return c
            end
        end
    end

    -- 2. Match category rule against container with most items of that category (or matching label)
    if mode == 'category' or mode == 'both' then
        local cat = D8AutoSort.GetItemCategory(itemName)
        if cat and (enabledCats == nil or enabledCats[cat] ~= false) then
            local best = nil
            local bestScore = 0
            for _, c in ipairs(containers) do
                local score = c.catCounts[cat] or 0
                if type(c.label) == 'string' and c.label:lower():find(cat, 1, true) then
                    score = score + 10
                end
                if score > bestScore then
                    bestScore = score
                    best = c
                end
            end
            return best
        end
    end

    return nil
end

-- What was taken as { count, quality, wear } per stack; wear is nil or the options of GiveItem and AddContainerItem.
local function takenStacks(items, job)
    if type(items) ~= 'table' or #items == 0 then return { { count = job.count, quality = job.quality } } end
    local list = {}
    for _, it in ipairs(items) do
        local quality = tonumber(it.quality) or 0
        local wear = nil
        if it.durability or it.maxDurability then
            wear = { durability = it.durability, maxDurability = it.maxDurability }
        end
        local last = list[#list]
        if last and not wear and not last.wear and last.quality == math.max(1, quality) then
            last.count = last.count + it.count -- plain items: one go, not one per stack
        else
            list[#list + 1] = { count = it.count, quality = math.max(1, quality), wear = wear }
        end
    end
    return list
end

-- What the bag holds by Day8Core's GetInventory (checked against the server's own copy), by lower-case name:
-- { count = all of it in the bag, quality = the best quality of a stack }. The list the player's game sends only
-- says what to sort: never more, or better, than this.
local function bagSeen(items)
    local seen = {}
    for _, it in ipairs(type(items) == 'table' and items or {}) do
        if type(it) == 'table' and type(it.name) == 'string' and (it.where == nil or it.where == 'bag') then
            local key = it.name:lower()
            local e = seen[key] or { count = 0, quality = 0 }
            e.count = e.count + math.max(0, math.floor(tonumber(it.count) or 0))
            e.quality = math.max(e.quality, math.floor(tonumber(it.quality) or 0))
            seen[key] = e
        end
    end
    return seen
end

local sortWith

RegisterNetEvent('d8-autosort:executeSort', {
    rate = 2,
    burst = 3,
    maxBytes = 8192,
    args = { 'table', 'table?' },
}, function(bagItems, prefs)
    local source = source
    if not hasContainerNatives() then
        notifyPlayer(source, 'Auto-sort requires Day8Core 0.7.156+.', 'error')
        return
    end
    if activeSorts[source] then
        notifyPlayer(source, 'Sort already in progress.', 'info')
        return
    end

    local now = GetGameTimer()
    local readyAt = playerCooldowns[source] or 0
    if now < readyAt then return end

    local invFn = rawget(_G, 'GetInventory')
    if type(invFn) ~= 'function' then
        notifyPlayer(source, 'Auto-sort needs a newer Day8Core (GetInventory).', 'error')
        return
    end
    activeSorts[source] = true
    local asked = GetGameTimer()
    local ok = pcall(invFn, source, function(items)
        if activeSorts[source] ~= true then return end
        activeSorts[source] = nil
        if GetGameTimer() - asked > 10000 then return end
        sortWith(source, bagItems, prefs, bagSeen(items))
    end)
    if not ok then activeSorts[source] = nil end
end)

sortWith = function(source, bagItems, prefs, seen)

    local containers = getNearbySortable(source, Config and Config.ScanRadius)
    if #containers == 0 then
        TriggerClientEvent('d8-autosort:sortSummary', source, {
            totalItems = 0,
            containerCount = 0,
            message = 'No unlocked or owned storage containers nearby.',
        })
        return
    end

    prefs = type(prefs) == 'table' and prefs or {}
    local mode = prefs.mode
    if mode ~= 'existing' and mode ~= 'category' and mode ~= 'both' then
        mode = (Config and Config.DefaultMode) or 'both'
    end
    local enabledCats = type(prefs.categories) == 'table' and prefs.categories or nil
    local extraExcludes = type(prefs.excludes) == 'table' and prefs.excludes or nil

    -- Build transfer plan (capped at 64 stacks per sort for safety)
    local plan = {}
    local limit = math.min(#bagItems, 64)
    for i = 1, limit do
        local entry = bagItems[i]
        if type(entry) == 'table' and type(entry.name) == 'string' and entry.name ~= '' then
            local have = seen[entry.name:lower()]
            local count = math.min(math.floor(tonumber(entry.count) or 0), have and have.count or 0)
            local quality = math.min(math.floor(tonumber(entry.quality) or 1), have and have.quality or 1)
            if have then have.count = have.count - math.max(0, count) end
            if count > 0 and count <= 10000 and not D8AutoSort.IsExcluded(entry.name, extraExcludes) then
                local cat = D8AutoSort.GetItemCategory(entry.name)
                if not (cat and enabledCats and enabledCats[cat] == false) then
                    local target = findTargetContainer(entry.name, containers, mode, enabledCats)
                    if target then
                        plan[#plan + 1] = {
                            name = entry.name,
                            count = count,
                            quality = math.max(1, math.min(6, quality)),
                            container = target,
                        }
                    end
                end
            end
        end
    end

    if #plan == 0 then
        TriggerClientEvent('d8-autosort:sortSummary', source, {
            totalItems = 0,
            containerCount = 0,
            message = 'No matching bag items to sort.',
        })
        return
    end

    activeSorts[source] = true
    local addFn = rawget(_G, 'AddContainerItem')
    local totalMoved = 0
    local touchedContainers = {}
    local touchedCount = 0

    local function finishSort()
        activeSorts[source] = nil
        playerCooldowns[source] = GetGameTimer() + (((Config and Config.CooldownSeconds) or 2) * 1000)

        local msg
        if totalMoved > 0 then
            local cWord = touchedCount == 1 and 'container' or 'containers'
            msg = string.format('Sorted %d items into %d %s.', totalMoved, touchedCount, cWord)
        else
            msg = 'No items could be moved (containers may be full).'
        end

        TriggerClientEvent('d8-autosort:sortSummary', source, {
            totalItems = totalMoved,
            containerCount = touchedCount,
            message = msg,
        })
    end

    local function step(idx)
        if idx > #plan or not GetPlayer(source) then
            finishSort()
            return
        end

        local job = plan[idx]
        TakeItem(source, job.name, job.count, function(ok, _, items)
            if ok then
                local c = job.container
                local moved = 0
                -- Day8Core tells what it took (from 0.7.218): each stack goes in with its own quality and wear, so a
                -- sort repairs nothing. An older one does not: all of it with the quality the bag showed.
                for _, st in ipairs(takenStacks(items, job)) do
                    -- AddContainerItem answers how many went in (0 when the box is full); what did not fit goes back,
                    -- so nothing is ever lost
                    local callOk, added = pcall(addFn, c.x, c.y, c.z, job.name, st.count, st.quality, st.wear)
                    local n = 0
                    if callOk and added == true then
                        n = st.count
                    elseif callOk then
                        n = math.max(0, math.min(st.count, math.floor(tonumber(added) or 0)))
                    end
                    moved = moved + n
                    if n < st.count then
                        GiveItem(source, job.name, st.count - n, st.quality, st.wear)
                    end
                end
                if moved > 0 then
                    totalMoved = totalMoved + moved
                    if not touchedContainers[c.key] then
                        touchedContainers[c.key] = true
                        touchedCount = touchedCount + 1
                    end
                end
            end
            step(idx + 1)
        end)
    end

    step(1)
end

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        activeSorts[src] = nil
        playerCooldowns[src] = nil
    end
end)

exports('GetNearbySortableContainers', function(source, radius)
    return getNearbySortable(source, radius)
end)
