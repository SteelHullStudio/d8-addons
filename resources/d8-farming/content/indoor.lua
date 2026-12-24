-- d8-farming content: the game only lets a seed be placed, and grow, where the sun light one block above it is at
-- least LightLevelGrow (8 for most crops). For the growing stages of every crop in Config.Crops it becomes 0, so a
-- seed can be planted in a closed room; d8-farming then decides how fast it grows (lamps, water, food, warmth).
-- A block the game does not have (a crop of a block pack that is not installed) only gives a line in the server
-- log: the patch finds nothing, the rest loads. LightLevelStay is 0 already, so a plant is never removed for darkness.

if not Config or Config.PlantInDark == false then return end

local done = {}
for _, crop in pairs(Config.Crops or {}) do
    local stages = type(crop) == 'table' and crop.stages or nil
    if type(stages) == 'table' then
        -- the last stage is the ripe plant: it does not grow and is not planted
        for i = 1, #stages - 1 do
            local name = stages[i]
            if type(name) == 'string' and name:match('^[%w_%-]+$') and not done[name] then
                done[name] = true
                -- the game reads the last LightLevelGrow of the block, so appending one overrides an earlier one
                PatchXml('blocks.xml', 'append', "/blocks/block[@name='" .. name .. "']/property[@class='PlantGrowing']",
                    { 'property', name = 'LightLevelGrow', value = '0' })
            end
        end
    end
end
