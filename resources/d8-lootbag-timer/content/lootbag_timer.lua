-- d8-lootbag-timer: extends TimeStayAfterDeath on zombie loot bag entity classes.

local secs = math.floor(tonumber(Config.StaySeconds) or 10800)
if secs < 60 or secs > 86400 then
    error('d8-lootbag-timer: Config.StaySeconds must be between 60 and 86400 seconds')
end

local val = tostring(secs)
for _, cls in ipairs(Config.Classes or {}) do
    PatchXml('entityclasses.xml', 'set', "/entity_classes/entity_class[@name='" .. cls .. "']/property[@name='TimeStayAfterDeath']/@value", val)
end
