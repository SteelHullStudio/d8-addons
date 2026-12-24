-- d8-pallets: every block in D8PalletsBlocks becomes a loot container named after the block, which rolls its groups.

local OLDER = { 'feel-lootables', 'feel-loot_pallets' }
if Config.SkipWhenOlderModRuns ~= false then
    for _, name in ipairs(OLDER) do
        if ResourceStarted(name) then
            print('[d8-pallets] ' .. name .. ' runs on this server: it makes the pallets lootable, d8-pallets changes nothing. Remove one of the two.')
            return
        end
    end
end

local scale = tonumber(Config.AmountScale)
if scale == nil or scale <= 0 then error('d8-pallets: Config.AmountScale must be a number above 0') end

local off, keep = {}, {}
for _, k in ipairs(Config.KindsOff or {}) do off[k] = true end
for _, b in ipairs(Config.Keep or {}) do keep[b] = true end

local function kindOf(group) return group:match('^feelPallets_(.-)_[a-z]+$') end

local function scaled(count)
    if scale == 1 then return count end
    local a, b = count:match('^(%d+),(%d+)$')
    if a == nil then a = count:match('^(%d+)$'); b = a end
    if a == nil then return count end
    local lo = math.max(1, math.floor(tonumber(a) * scale + 0.5))
    local hi = math.max(lo, math.floor(tonumber(b) * scale + 0.5))
    if lo == hi then return tostring(lo) end
    return lo .. ',' .. hi
end

local function copy(e)
    local c = {}
    for k, v in pairs(e) do
        if type(v) == 'table' then c[k] = copy(v)
        elseif k == 'count' and e[1] == 'item' and e.name ~= nil then c[k] = scaled(v)
        else c[k] = v end
    end
    return c
end

local usedGroups, containers = {}, {}
for _, entry in ipairs(D8PalletsBlocks) do
    local block, groups, sound = entry[1], entry[2], entry[3]
    local on = not keep[block]
    for _, g in ipairs(groups) do if off[kindOf(g) or ''] then on = false end end
    if on then
        PatchXml('blocks.xml', 'append', "/blocks/block[@name='" .. block .. "']", {
            { 'property', name = 'Class', value = 'CompositeTileEntity' },
            { 'property', class = 'CompositeFeatures',
                { 'property', class = 'TEFeatureStorage',
                    { 'property', name = 'LootList', value = block },
                },
            },
        })
        local c = { 'lootcontainer', name = block, count = '1', size = '2,2',
            sound_open = 'UseActions/open_' .. sound, sound_close = 'UseActions/close_' .. sound,
            loot_quality_template = 'qualBaseTemplate', destroy_on_close = Config.DestroyWhenEmpty == true and 'empty' or 'false' }
        for _, g in ipairs(groups) do
            c[#c + 1] = { 'item', group = g }
            usedGroups[g] = true
        end
        containers[#containers + 1] = c
    end
end

if #containers == 0 then return end
-- A group can roll another group (the mixed bags): keep those too.
local byName = {}
for _, g in ipairs(D8PalletsGroups) do byName[g.name] = g end
local changed = true
while changed do
    changed = false
    for name, _ in pairs(usedGroups) do
        for _, e in ipairs(byName[name] or {}) do
            if type(e) == 'table' and e.group and not usedGroups[e.group] then usedGroups[e.group] = true; changed = true end
        end
    end
end
local list = {}
for _, g in ipairs(D8PalletsGroups) do
    if usedGroups[g.name] then list[#list + 1] = copy(g) end
end
for _, c in ipairs(containers) do list[#list + 1] = c end
PatchXml('loot.xml', 'append', '/lootcontainers', list)
