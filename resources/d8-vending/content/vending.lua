-- d8-vending: one trader stock per kind of town vending machine (traders.xml), and the machine blocks pointed at it.
-- The stock groups keep the names of the classic themed vending mod (feelVending<Kind>), so a world keeps them.

if Config.SkipWhenOlderModRuns ~= false and ResourceStarted('feel-themed_vending') then
    print('[d8-vending] feel-themed_vending runs on this server: it sets the machines, d8-vending changes nothing. Remove one of the two.')
    return
end

local function amount(v, what)
    if type(v) == 'number' and v >= 1 and v % 1 == 0 then return tostring(v) end
    if type(v) == 'string' and (v:match('^%d+$') or v:match('^%d+,%d+$')) then return v end
    error('d8-vending: ' .. what .. ' must be a whole number or \'min,max\'')
end

local days = tonumber(Config.RestockDays)
if days == nil or days < 1 or days % 1 ~= 0 then error('d8-vending: Config.RestockDays must be a whole number of 1 or more') end
local markup = tonumber(Config.PriceMarkup)
if markup == nil or markup <= 0 then error('d8-vending: Config.PriceMarkup must be a number above 0') end

-- In a fixed order, so the game data is the same at every start.
local kinds = {}
for kind, _ in pairs(Config.Machines or {}) do kinds[#kinds + 1] = kind end
table.sort(kinds)

local groups, traders, used = {}, {}, {}
for _, kind in ipairs(kinds) do
    local m = Config.Machines[kind]
    if m ~= false then
        local id = tonumber(m.id)
        if id == nil or id < 0 or id > 255 or id % 1 ~= 0 then error('d8-vending: Config.Machines.' .. kind .. '.id must be a whole number from 0 to 255') end
        if used[id] then error('d8-vending: Config.Machines.' .. kind .. '.id ' .. id .. ' is used twice') end
        used[id] = true
        local group = { 'trader_item_group', name = 'feelVending' .. kind }
        for i, e in ipairs(m.items or {}) do
            group[#group + 1] = { 'item', name = e[1], count = amount(e[2] or 1, 'Config.Machines.' .. kind .. '.items[' .. i .. ']') }
        end
        if #group == 1 then error('d8-vending: Config.Machines.' .. kind .. '.items needs at least one item') end
        groups[#groups + 1] = group
        traders[#traders + 1] = { 'trader_info', id = tostring(id), reset_interval = tostring(days), override_buy_markup = tostring(markup),
            allow_sell = 'false', is_vending = 'true',
            { 'trader_items', { 'item', group = 'feelVending' .. kind, count = amount(m.stock or 1, 'Config.Machines.' .. kind .. '.stock') } },
        }
        for _, block in ipairs(m.blocks or {}) do
            PatchXml('blocks.xml', 'set', "/blocks/block[@name='" .. block .. "']/property[@name='TraderID']/@value", tostring(id))
        end
    end
end

if #groups > 0 then
    PatchXml('traders.xml', 'append', '/traders/trader_item_groups', groups)
    PatchXml('traders.xml', 'append', '/traders', traders)
end
