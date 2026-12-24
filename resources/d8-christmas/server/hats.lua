-- d8-christmas server: tells the players' games whether zombies wear Santa hats, and how many. The rest is in client/hats.lua.
local function tell(src)
    local c = Config.Hats or {}
    TriggerClientEvent('d8-christmas:hats', src, Xmas.on('hats'), tonumber(c.Percent) or 35, tonumber(c.Most) or 12)
end

RegisterNetEvent('d8-christmas:hatsHello', { rate = 1, burst = 3 }, function() tell(source) end)

Xmas.part('hats', { start = function() tell(-1) end, stop = function() tell(-1) end })
