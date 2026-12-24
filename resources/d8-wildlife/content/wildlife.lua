-- d8-wildlife: the switches and the helpers the animal files use. Runs first (resource.lua lists the order).
--
-- How an animal goes away (the same as the classic remove mods, so a world can switch without losing anything):
--   world spawns:   its entity class gets size 0, no death sound and no health, so it dies the moment it spawns;
--   POI sleepers:   the sleeper block of that animal spawns a hostile chicken (the same block names);
--   Twitch events:  the spawn actions spawn a hostile chicken with a chicken sound;
--   challenges:     "kill N bears" also counts hostile chickens, so it can still be finished.

D8Wildlife = {}

-- The older remove mods: a folder in Mods (its ModInfo name) or its Day8 resource. When one runs, that animal is
-- left to it, so nothing is patched twice.
local OLDER = {
    All = { 'Feel_Remove_All', 'feel-remove_all' },
    Bears = { 'Feel_Remove_Bears', 'feel-remove_bears' },
    Boars = { 'Feel_Remove_Boars', 'feel-remove_boars' },
    Dogs = { 'Feel_Remove_Dogs', 'feel-remove_dogs' },
    Snakes = { 'Feel_Remove_Snakes', 'feel-remove_snakes' },
    Vultures = { 'Feel_Remove_Zombie_Vultures', 'Feel_Remove_Radiated_Vultures', 'feel-remove_vultures' },
    Wolves = { 'Feel_Remove_Wolves', 'feel-remove_wolves' },
    InsectSwarms = { 'Feel_Remove_Swarms', 'feel-remove_swarms' },
    BeeSwarms = { 'Feel_Remove_Swarms', 'feel-remove_swarms' },
}
D8Wildlife.Older = OLDER

local function olderFor(key)
    if Config.SkipWhenOlderModRuns == false then return nil end
    for _, group in ipairs({ OLDER.All, OLDER[key] or {} }) do
        for _, name in ipairs(group) do
            if ResourceStarted(name) then return name end
        end
    end
    return nil
end

local told = {}
-- True when d8-wildlife removes this animal: switched on in config.lua and no older mod does it already.
function D8Wildlife.On(key)
    if Config[key] ~= true then return false end
    local older = olderFor(key)
    if older then
        if not told[older] then
            told[older] = true
            print('[d8-wildlife] ' .. older .. ' runs on this server: d8-wildlife leaves what it removes to it. Remove one of the two.')
        end
        return false
    end
    return true
end

-- The entity class change of the classic mods: dies when it spawns, unseen and unheard.
function D8Wildlife.Hide(class)
    PatchXml('entityclasses.xml', 'append', "/entity_classes/entity_class[@name='" .. class .. "']", {
        { 'property', name = 'SizeScale', value = '0' },
        { 'property', name = 'SoundDeath', value = '' },
        { 'effect_group', name = 'Base Effects',
            { 'passive_effect', name = 'HealthMax', operation = 'base_set', value = '-1' },
        },
    })
end

-- The group name the all-in-one mod gave its sleepers: there too, so a world that ran it keeps a valid group.
local any = false
for _, key in ipairs({ 'Bears', 'Boars', 'Dogs', 'Snakes', 'Vultures', 'Wolves' }) do
    if Config[key] == true then any = true end
end
if any and olderFor('All') == nil then
    PatchXml('entitygroups.xml', 'append', '/entitygroups', {
        { 'entitygroup', name = 'feelHostileChickens_all', { 'e', n = 'animalChickenHostile' } },
    })
end
