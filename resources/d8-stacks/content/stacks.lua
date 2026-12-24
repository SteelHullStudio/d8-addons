-- d8-stacks: sets Stacknumber of every item and block in content/game_stacks.lua from Config.
-- Names are the game's own, so a world keeps everything when it switches from an older stack mod to this.

local GAME_MAX = 65535

-- The older stack mods: the classic folder in Mods (one per multiplier) and its Day8 resource.
local OLDER = { 'feel-better_stacks' }
for _, x in ipairs({ 10, 100, 200, 1000, 10000, 25000, 30000, 50000 }) do
    OLDER[#OLDER + 1] = 'feel-betterstacks_multiply_' .. x
end

local function olderRuns()
    if Config.SkipWhenOlderModRuns == false then return nil end
    for _, name in ipairs(OLDER) do
        if ResourceStarted(name) then return name end
    end
    return nil
end

local older = olderRuns()
if older then
    print('[d8-stacks] ' .. older .. ' runs on this server: it sets the stacks, d8-stacks changes nothing. Remove one of the two.')
    return
end

local multiplier = tonumber(Config.Multiplier)
if multiplier == nil or multiplier <= 0 then error('d8-stacks: Config.Multiplier must be a number above 0') end
local max = tonumber(Config.Max) or GAME_MAX
if max < 1 then error('d8-stacks: Config.Max must be 1 or more') end
if max > GAME_MAX then max = GAME_MAX end

local function whole(n, top)
    n = math.floor(n + 0.5)
    if n < 1 then return 1 end
    if n > top then return top end
    return n
end

local keep = {}
for _, name in ipairs(Config.Keep or {}) do keep[name] = true end

local function apply(list, exact, edit)
    local listed = {}
    for _, e in ipairs(list) do
        local name, own = e[1], e[2]
        listed[name] = true
        if not keep[name] then
            local n = exact[name]
            if n ~= nil then n = whole(tonumber(n) or own, GAME_MAX) else n = whole(own * multiplier, max) end
            if n ~= own then edit(name, { properties = { Stacknumber = n } }) end
        end
    end
    -- Names the list does not have (a modded item, a newer game's item), in a fixed order.
    local extra = {}
    for name, _ in pairs(exact) do
        if not listed[name] and not keep[name] then extra[#extra + 1] = name end
    end
    table.sort(extra)
    for _, name in ipairs(extra) do
        edit(name, { properties = { Stacknumber = whole(tonumber(exact[name]) or 1, GAME_MAX) } })
    end
end

apply(D8StacksGameItems, Config.Items or {}, EditItem)
apply(D8StacksGameBlocks, Config.Blocks or {}, EditBlock)
