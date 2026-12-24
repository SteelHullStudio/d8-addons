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
    local scale = tonumber(prop.scale)
    if not scale or scale <= 0 or scale > 10 then scale = 1 end
    return {
        model = prop.model,
        bone = bone,
        offset = normalizeVec3(prop.offset),
        rotation = normalizeVec3(prop.rotation),
        scale = scale,
    }
end

-- sounds: { { at = seconds, files = { 'audio/a.wav', ... } } or { at = seconds, game = 'vomit' }, ... }
-- files = sounds of this resource (one is picked at random); game = a sound of the game's own player voice
function D8Emotes.NormalizeSounds(raw)
    if type(raw) ~= 'table' then return nil end
    local out = {}
    for _, s in ipairs(raw) do
        if type(s) == 'table' and #out < 8 then
            local files = {}
            for _, f in ipairs(type(s.files) == 'table' and s.files or {}) do
                if type(f) == 'string' and f:match('^audio/[%w_%-]+%.%a+$') then files[#files + 1] = f end
            end
            local game = type(s.game) == 'string' and s.game:match('^[%w_]+$') or nil
            if #files > 0 or game then
                out[#out + 1] = { at = math.max(0, tonumber(s.at) or 0), files = #files > 0 and files or nil, game = game }
            end
        end
    end
    return #out > 0 and out or nil
end

-- screen: { effect = 'Drunk', strength = 0..1 }, a screen effect of the game that only the player doing the emote sees
function D8Emotes.NormalizeScreen(raw)
    if type(raw) ~= 'table' or type(raw.effect) ~= 'string' or not raw.effect:match('^%w+$') then return nil end
    return { effect = raw.effect, strength = math.max(0, math.min(1, tonumber(raw.strength) or 1)) }
end

local function clipId(anim)
    if type(anim) ~= 'string' or anim:find('..', 1, true) or not anim:match('^[%w_%-/%.]+%.json#[%w_%-]+$') then return nil end
    return anim
end

-- partner: { anim = clip of the other player, distance = metres between the two }, an emote for two players
-- random: clips to draw from instead, for each of the two on their own (rock paper scissors)
function D8Emotes.NormalizePartner(raw)
    local anim = type(raw) == 'table' and clipId(raw.anim)
    if not anim then return nil end
    local random = {}
    for _, a in ipairs(type(raw.random) == 'table' and raw.random or {}) do random[#random + 1] = clipId(a) end
    return { anim = anim, distance = math.max(0.5, math.min(2, tonumber(raw.distance) or 1)), random = #random > 0 and random or nil }
end

function D8Emotes.NormalizeEntry(raw)
    if type(raw) ~= 'table' then return nil end
    local name = D8Emotes.NormalizeName(raw.name)
    if not name then return nil end
    -- anim: a Day8 clip of this resource, '<file>.json#<clip>' (docs/ANIMATIONS.md in Day8Core)
    local anim = clipId(raw.anim)
    if not anim then return nil end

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
        sounds = D8Emotes.NormalizeSounds(raw.sounds),
        screen = D8Emotes.NormalizeScreen(raw.screen),
        partner = D8Emotes.NormalizePartner(raw.partner),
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
