-- d8-christmas server: now and then a present between the loot. It listens to containers being filled, by the game or by
-- a loot resource, and adds a present to a free slot. It never changes a loot table and takes nothing over.
local RES = GetCurrentResourceName()
local chances = nil      -- loot list -> percent, looked up once per list

-- The chance for a loot list: its own, the longest pattern ending in * that fits, or the default.
local function chanceOf(list)
    local cfg = Config.Loot or {}
    local kinds = cfg.Kinds or {}
    if kinds[list] then return tonumber(kinds[list]) or 0 end
    local best, size = nil, -1
    for name, chance in pairs(kinds) do
        local start = name:match('^(.*)%*$')
        if start and #start > size and list:sub(1, #start):lower() == start:lower() then best, size = chance, #start end
    end
    return tonumber(best or cfg.Default) or 0
end
Xmas.chanceOf = chanceOf

local function filled(container, items, by)
    if by == RES or not chances or type(container) ~= 'table' or container.playerStorage then return end
    local list = tostring(container.lootList or '')
    local chance = chances[list]
    if chance == nil then
        chance = chanceOf(list)
        chances[list] = chance
    end
    if chance <= 0 or math.random() * 100 >= chance then return end
    -- a full container gets none
    if container.slots and items and #items >= container.slots then return end
    local target = container.entityId or container.position
    if not target then return end
    local count = list:lower() == 'airdrop' and (tonumber(Config.Loot.AirDropCount) or 3) or 1
    FillLootContainer(target, { { name = 'd8xmasPresent', count = count } }, { append = true })
end

Xmas.part('loot', {
    missing = function()
        if not Xmas.native('FillLootContainer') then return 'needs a newer Day8Core' end
    end,
    start = function() chances = {} end,
    stop = function() chances = nil end,
})

AddEventHandler('lootContainerFilled', filled)
