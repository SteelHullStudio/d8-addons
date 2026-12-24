local prefixes = {}
for _, p in ipairs(Config.BlockPrefixes or {}) do
    prefixes[#prefixes + 1] = string.lower(tostring(p))
end

local function isMiningBlock(name)
    if not name or name == '' then return false end
    local lower = string.lower(name)
    for i = 1, #prefixes do
        local pre = prefixes[i]
        if string.sub(lower, 1, #pre) == pre then
            return true
        end
    end
    return false
end

AddEventHandler('blockDestroyed', function(source, block)
    local src = source
    if not src or src <= 0 or not block or not block.name then return end
    if not isMiningBlock(block.name) then return end

    local chance = tonumber(Config.ChancePercent) or 5
    if chance <= 0 then return end
    if math.random() * 100.0 >= chance then return end

    local minA = math.max(1, math.floor(tonumber(Config.MinAmount) or 5))
    local maxA = math.max(minA, math.floor(tonumber(Config.MaxAmount) or 25))
    local amount = math.random(minA, maxA)
    local item = tostring(Config.RewardItem or 'casinoCoin')

    GiveItem(src, item, amount)
    if Config.ShowNotification ~= false then
        Notify(src, item == 'casinoCoin' and ('You uncovered ' .. amount .. ' Dukes while mining!') or ('You found something extra while mining: ' .. amount .. ' x ' .. item), { type = 'success', duration = 3 })
    end
end)
