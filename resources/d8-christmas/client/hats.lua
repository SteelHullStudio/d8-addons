-- d8-christmas client: some zombies wear a Santa hat. Only a picture in this player's game: nothing is sent, nothing about
-- the zombie changes. Which one wears a hat follows from its number, so everybody sees the same ones.
local MODEL = 'data/d8christmas.unity3d?SantaHat'
local on, share, most = false, 0, 12
local worn = {}          -- entity id -> object
local count = 0

-- How far the top of the head is above the head bone, how far forward its middle is, and how much wider it is than the hat.
-- Who already has something on the head (a helmet, a hood, a wide hat) gets none.
local USUAL = { 0.180, 0.000, 1.15 }
local HEADS = {
    zombieArlene = { 0.189, -0.006, 1.26 }, zombiePartyGirl = { 0.178, 0.015, 1.06 }, zombieNurse = { 0.169, 0.012, 1.03 },
    zombieJoe = { 0.180, -0.015, 1.19 }, zombieSteve = { 0.182, -0.016, 1.09 }, zombieTomClark = { 0.203, -0.017, 1.11 },
    zombieBusinessMan = { 0.182, -0.003, 1.10 }, zombieBurnt = { 0.186, -0.005, 1.08 }, zombieChuck = { 0.209, 0.021, 1.17 },
    zombieFrostclaw = { 0.209, 0.021, 1.17 }, zombieSpider = { 0.184, -0.001, 1.20 }, zombieBoe = { 0.161, -0.011, 1.00 },
    zombieJanitor = { 0.172, -0.026, 1.03 }, zombieInmate = { 0.172, -0.026, 1.03 }, zombieMoe = { 0.182, -0.042, 1.40 },
    zombieYo = { 0.206, 0.003, 1.10 }, zombieLumberjack = { 0.164, -0.003, 1.03 }, zombieFemaleFat = { 0.178, 0.006, 1.31 },
    zombieFatHawaiian = { 0.174, 0.001, 1.11 }, zombieBowler = { 0.174, 0.001, 1.11 }, zombieSkateboarder = { 0.202, -0.023, 1.20 },
    zombieWight = { 0.174, -0.017, 1.00 }, zombieScreamer = { 0.172, 0.020, 1.01 },
}
local NONE = {
    zombieRancher = true, zombiePlagueSpitter = true, zombieFatCop = true, zombieSoldier = true, zombieUtilityWorker = true,
    zombieMaleHazmat = true, zombieMutated = true, zombieDemolition = true, zombieSteveCrawler = true, zombieBiker = true,
    zombieMarlene = true, zombieDarlene = true, zombieLab = true,
}

function D8Xmas.HatFor(class)
    class = tostring(class or '')
    if class:sub(1, 6) ~= 'zombie' then return nil end
    for _, kind in ipairs({ 'Feral', 'Radiated', 'Charged', 'Infernal' }) do
        if #class > #kind and class:sub(-#kind) == kind then class = class:sub(1, -#kind - 1) break end
    end
    if NONE[class] then return nil end
    return HEADS[class] or USUAL
end

-- 0 to 99, the same in every game
function D8Xmas.HatLot(id) return (id * 7919 + 31) % 100 end

local function off(id)
    pcall(DeleteObject, worn[id])
    worn[id] = nil
    count = count - 1
end

local function clear()
    for id in pairs(worn) do pcall(DeleteObject, worn[id]) end
    worn, count = {}, 0
end

local function look()
    local seen = {}
    for _, e in ipairs(GetNearbyEntities(45, 'zombie')) do
        local id = e.entityId
        if e.isAlive then
            seen[id] = true
            if not worn[id] and count < most and D8Xmas.HatLot(id) < share then
                local fit = D8Xmas.HatFor(e.entityClass)
                if fit then
                    local ok, h = pcall(CreateObject, MODEL, vector3(e.x, e.y, e.z), 0, { scale = fit[3] })
                    if ok and h then
                        worn[id] = h
                        count = count + 1
                        AttachObjectToEntity(h, id, 'Head', vector3(0, fit[1], fit[2]), 0)
                    end
                end
            end
        end
    end
    for id in pairs(worn) do if not seen[id] then off(id) end end
end

RegisterNetEvent('d8-christmas:hats', function(yes, percent, many)
    on, share, most = yes == true, tonumber(percent) or 35, tonumber(many) or 12
    if not on then clear() end
end)

AddEventHandler('onClientResourceStop', function(name) if name == GetCurrentResourceName() then clear() end end)

CreateThread(function()
    Wait(4000)
    TriggerServerEvent('d8-christmas:hatsHello')
    while true do
        Wait(on and 2500 or 10000)
        if on then look() end
    end
end)
