-- d8-skillpoints: the level values of progression.xml, from Config.

local OLDER = { 'feel-skill_points', 'feel-skill_points_2', 'feel-skill_points_4', 'feel-skill_points_5', 'feel-more_skill_points' }
if Config.SkipWhenOlderModRuns ~= false then
    for _, name in ipairs(OLDER) do
        if ResourceStarted(name) then
            print('[d8-skillpoints] ' .. name .. ' runs on this server: it sets the skill points, d8-skillpoints changes nothing. Remove one of the two.')
            return
        end
    end
end

local function whole(key, min)
    local v = Config[key]
    if v == nil then return nil end
    v = tonumber(v)
    if v == nil or v < min or v % 1 ~= 0 then error('d8-skillpoints: Config.' .. key .. ' must be a whole number of ' .. min .. ' or more') end
    return tostring(v)
end

local points = whole('SkillPointsPerLevel', 0)
if points then PatchXml('progression.xml', 'set', '/progression/level/@skill_points_per_level', points) end
local max = whole('MaxLevel', 1)
if max then PatchXml('progression.xml', 'set', '/progression/level/@max_level', max) end
