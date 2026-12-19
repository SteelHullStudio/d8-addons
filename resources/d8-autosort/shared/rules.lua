-- Shared item category and exclusion helpers for d8-autosort.

D8AutoSort = D8AutoSort or {}

local DEFAULT_CATEGORIES = {
    ammo = { label = 'Ammo', prefixes = { 'ammo' } },
    medical = { label = 'Medical', prefixes = { 'medical', 'drug' } },
    food = { label = 'Food & Drink', prefixes = { 'food', 'drink' } },
    resources = { label = 'Resources', prefixes = { 'resource', 'terr', 'wood', 'scrap' } },
    tools = { label = 'Tools & Weapons', prefixes = { 'melee', 'gun', 'tool', 'thrown' } },
    mods = { label = 'Mods & Books', prefixes = { 'mod', 'book', 'schematic' } },
}

function D8AutoSort.GetCategories()
    return (Config and Config.CategoryRules) or DEFAULT_CATEGORIES
end

function D8AutoSort.GetItemCategory(itemName)
    if type(itemName) ~= 'string' or itemName == '' then return nil end
    local lower = itemName:lower()
    local cats = D8AutoSort.GetCategories()
    for catId, def in pairs(cats) do
        if type(def) == 'table' and type(def.prefixes) == 'table' then
            for _, pref in ipairs(def.prefixes) do
                if type(pref) == 'string' and pref ~= '' then
                    local pl = pref:lower()
                    if lower:sub(1, #pl) == pl then
                        return catId
                    end
                end
            end
        end
    end
    return nil
end

function D8AutoSort.IsExcluded(itemName, extraExcludes)
    if type(itemName) ~= 'string' or itemName == '' then return true end
    local lower = itemName:lower()

    local cfgEx = (Config and Config.ExcludeItems) or {}
    for _, ex in ipairs(cfgEx) do
        if type(ex) == 'string' and ex ~= '' and lower == ex:lower() then
            return true
        end
    end

    if type(extraExcludes) == 'table' then
        for _, ex in ipairs(extraExcludes) do
            if type(ex) == 'string' and ex ~= '' and lower == ex:lower() then
                return true
            end
        end
    end
    return false
end
