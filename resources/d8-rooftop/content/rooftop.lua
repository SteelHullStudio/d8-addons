-- d8-rooftop: workbench recipes for the game's chimney and satellite dish blocks (same names as the game).

local PARTS = {
    { key = 'Chimneys', older = 'feel-chimneys', blocks = { 'capChimney', 'capChimneyLarge', 'capChimneyLargeSmoke' } },
    { key = 'Satellites', older = 'feel-satellites', blocks = { 'satelliteUnitLarge', 'satelliteUnitSmallWall', 'satelliteUnitSmallFloor' } },
}

local area = Config.CraftArea
if area ~= nil and type(area) ~= 'string' then error('d8-rooftop: Config.CraftArea must be text') end

for _, part in ipairs(PARTS) do
    if Config[part.key] == true then
        if Config.SkipWhenOlderModRuns ~= false and ResourceStarted(part.older) then
            print('[d8-rooftop] ' .. part.older .. ' runs on this server: it adds those recipes, d8-rooftop leaves them to it. Remove one of the two.')
        else
            for _, block in ipairs(part.blocks) do
                local cost = (Config.Recipes or {})[block]
                if type(cost) ~= 'table' or #cost == 0 then error('d8-rooftop: Config.Recipes.' .. block .. ' needs at least one { item, count }') end
                local def = { count = 1, ingredients = cost }
                if area ~= nil and area ~= '' then def.craft_area = area end
                Recipe(block, def)
            end
        end
    end
end
