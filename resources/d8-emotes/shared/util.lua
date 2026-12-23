-- Shared helpers for normalizing emote definitions and player favourites.

D8Emotes = D8Emotes or {}

D8Emotes.MAX_SLOTS = 6

function D8Emotes.NormalizeName(name)
    if type(name) ~= 'string' then return nil end
    local trimmed = name:match('^%s*(.-)%s*$'):lower()
    if trimmed == '' or #trimmed > 64 then return nil end
    if not trimmed:match('^[a-z0-9_%-]+$') then return nil end
    return trimmed
end

local function normalizeVec3(v)
    if type(v) ~= 'table' then return { 0, 0, 0 } end
    return {
        tonumber(v[1] or v.x) or 0,
        tonumber(v[2] or v.y) or 0,
        tonumber(v[3] or v.z) or 0,
    }
end

function D8Emotes.NormalizeProp(prop)
    if type(prop) ~= 'table' then return nil end
    if type(prop.model) ~= 'string' or prop.model == '' then return nil end
    local bone = (type(prop.bone) == 'string' and prop.bone ~= '') and prop.bone or 'RightHand'
    return {
        model = prop.model,
        bone = bone,
        offset = normalizeVec3(prop.offset),
        rotation = normalizeVec3(prop.rotation),
    }
end

function D8Emotes.NormalizeEntry(raw)
    if type(raw) ~= 'table' then return nil end
    local name = D8Emotes.NormalizeName(raw.name)
    if not name then return nil end
    -- anim: a Day8 clip of this resource, '<file>.json#<clip>' (docs/ANIMATIONS.md in Day8Core)
    local anim = raw.anim
    if type(anim) ~= 'string' or anim:find('..', 1, true) or not anim:match('^[%w_%-/%.]+%.json#[%w_%-]+$') then return nil end

    local label = (type(raw.label) == 'string' and raw.label ~= '') and raw.label or name
    local category = (type(raw.category) == 'string' and raw.category ~= '') and raw.category or 'General'
    local length = tonumber(raw.length) or 0
    if length < 0 then length = 0 end

    return {
        name = name,
        label = label,
        category = category,
        anim = anim,
        length = length,
        loop = raw.loop == true,
        upperBody = raw.upperBody == true,
        prop = D8Emotes.NormalizeProp(raw.prop),
    }
end

-- What PlayAnimation gets, the same on both sides. blendIn and blendOut only when they are configured: a Day8Core before
-- 0.7.214 refuses the whole clip when one of them is in the table without a value.
function D8Emotes.PlayOptions(emote)
    local options = { loop = emote.loop == true, upperBody = emote.upperBody == true }
    local blendIn, blendOut = Config and tonumber(Config.DefaultBlendIn), Config and tonumber(Config.DefaultBlendOut)
    if blendIn then options.blendIn = blendIn end
    if blendOut then options.blendOut = blendOut end
    return options
end

function D8Emotes.EmptyFavourites(maxSlots)
    local count = math.max(1, math.min(D8Emotes.MAX_SLOTS, tonumber(maxSlots) or D8Emotes.MAX_SLOTS))
    local slots = {}
    for i = 1, count do
        slots[i] = false
    end
    return {
        slots = slots,
        starred = {},
    }
end
