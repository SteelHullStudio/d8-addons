-- d8-lootbags: LootDropProb of the zombie classes, from Config.LootBagPercent.
-- Only classes that already have a LootDropProb change, so animals and players keep theirs.

local OLDER = { 'feel-more_loot_bags', 'feel-more_loot_bags_10', 'feel-more_loot_bags_15', 'feel-more_loot_bags_50' }
if Config.SkipWhenOlderModRuns ~= false then
    for _, name in ipairs(OLDER) do
        if ResourceStarted(name) then
            print('[d8-lootbags] ' .. name .. ' runs on this server: it sets the loot bag chance, d8-lootbags changes nothing. Remove one of the two.')
            return
        end
    end
end

local percent = tonumber(Config.LootBagPercent)
if percent == nil or percent < 0 or percent > 100 then error('d8-lootbags: Config.LootBagPercent must be a number from 0 to 100') end
local chance = tostring(math.floor(percent * 100 + 0.5) / 10000)

local function set(match)
    PatchXml('entityclasses.xml', 'set', '/entity_classes/entity_class[' .. match .. "]/property[@name='LootDropProb']/@value", chance)
end
for _, part in ipairs(Config.NameContains or {}) do set("contains(@name, '" .. part .. "')") end
for _, name in ipairs(Config.Extra or {}) do set("@name='" .. name .. "'") end
