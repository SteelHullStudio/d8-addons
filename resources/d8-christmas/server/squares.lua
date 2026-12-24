-- d8-christmas server: a tall lit tree with a snowman, presents and candy canes beside every trader and in the parks of the
-- towns. Nothing is written into the world: they are objects of this resource and are gone when it stops. A place is made
-- when the first player comes near, because only then the ground there can be looked at.
local BUNDLE = 'data/d8christmas.unity3d?'
local NEAR, AGAIN = 130, 120000            -- metres; and how long before a place where no room was found is tried again
local places, made = nil, 0

-- what stands around the tree: model, how far from it, at which angle, and how much of it turns with its own whim
local AROUND = {
    { 'Deco_Snowman', 3.4, 35 }, { 'Deco_Presents', 1.9, 330 }, { 'Deco_Presents', 1.8, 150 },
    { 'Deco_CandyCane', 2.9, 290 }, { 'Deco_CandyCane', 2.9, 80 },
}

-- The buildings that get one, nearest to the middle of the world first, so that a limit keeps the busiest.
function D8Xmas.SquarePlaces(pois, cfg)
    local list = {}
    local wanted = {}
    if cfg.Traders ~= false then wanted[#wanted + 1] = '^trader_' end
    if cfg.Parks ~= false then
        wanted[#wanted + 1] = '^park_%d'
        wanted[#wanted + 1] = '^park_plaza'
        wanted[#wanted + 1] = '_plaza'
    end
    for _, p in ipairs(pois or {}) do
        local name = tostring(p.name):lower()
        for _, w in ipairs(wanted) do
            if name:find(w) then
                list[#list + 1] = { name = name, x = p.x, y = p.y, z = p.z, w = p.sizeX or 40, d = p.sizeZ or 40, trader = name:find('^trader_') ~= nil }
                break
            end
        end
    end
    table.sort(list, function(a, b)
        if a.trader ~= b.trader then return a.trader end
        local da, db = a.x * a.x + a.z * a.z, b.x * b.x + b.z * b.z
        if da ~= db then return da < db end
        return a.x < b.x
    end)
    local most = math.max(0, tonumber(cfg.Most) or 40)
    while #list > most do table.remove(list) end
    return list
end

local function road(x, y, z)
    local b = GetBlock(math.floor(x), math.floor(y), math.floor(z))
    local name = b and tostring(b.name):lower() or ''
    return name:find('asphalt', 1, true) ~= nil or name:find('gravel', 1, true) ~= nil or name:find('road', 1, true) ~= nil
end

-- Room for the tree: level ground all around, open sky, not on a road.
local function room(x, z)
    local cx, cy, cz = Xmas.placeAt(x, z)
    if not cx or road(cx, cy, cz) then return nil end
    for _, h in ipairs({ 3, 4, 5 }) do
        local b = GetBlock(math.floor(cx), math.floor(cy) + h, math.floor(cz))
        if not b or (b.name ~= 'air' and b.name ~= '') then return nil end
    end
    for i = 0, 7 do
        local a = i * math.pi / 4
        local ax, ay, az = Xmas.placeAt(cx + math.cos(a) * 2, cz + math.sin(a) * 2)
        if not ax or math.abs(ay - cy) > 0.8 or road(ax, ay, az) then return nil end
    end
    return cx, cy, cz
end

local function put(place, model, x, y, z, heading)
    local ok, h = pcall(CreateObject, BUNDLE .. model, vector3(x, y, z), heading, { collision = true, range = 140 })
    if ok and h then
        place.objects[#place.objects + 1] = h
        return true
    end
    Xmas.once('squares', 'a tree could not be put down: ' .. tostring(h))
    return false
end

local function build(place)
    -- beside a trader's wall, in the middle part of a park
    for try = 1, 48 do
        local x, z
        if place.trader then
            local side, out = math.random(4), 5 + math.random() * 9
            local t = math.random() * 1.0 - 0.5
            if side <= 2 then
                x, z = place.x + t * place.w, place.z + (side == 1 and 1 or -1) * (place.d / 2 + out)
            else
                x, z = place.x + (side == 3 and 1 or -1) * (place.w / 2 + out), place.z + t * place.d
            end
        else
            x, z = place.x + (math.random() - 0.5) * place.w * 0.7, place.z + (math.random() - 0.5) * place.d * 0.7
        end
        local cx, cy, cz = room(x, z)
        if cx then
            place.objects = {}
            if not put(place, 'Deco_TreeLargeLit', cx, cy, cz, math.random(0, 359)) then return false end
            local turn = math.random(0, 359)
            for _, a in ipairs(AROUND) do
                local deg = (a[3] + turn) % 360
                local dx, dz = math.sin(math.rad(deg)), math.cos(math.rad(deg))
                local px, pz = cx + dx * a[2], cz + dz * a[2]
                local gy = GetTerrainHeight(px, pz)
                if gy and math.abs(gy - cy) < 0.8 then put(place, a[1], px, gy, pz, deg) end
            end
            made = made + 1
            return true
        end
        if try % 4 == 0 then Wait(50) end
        if not Xmas.on('squares') then return false end
    end
    return false
end

local function clear()
    for _, place in ipairs(places or {}) do
        for _, h in ipairs(place.objects or {}) do pcall(DeleteObject, h) end
        place.objects = nil
        place.again = nil
    end
    places, made = nil, 0
end

function Xmas.squares() return made end

Xmas.part('squares', {
    missing = function() if not Xmas.native('GetWorldPOIs') then return 'needs a newer Day8Core' end end,
    stop = clear,
})

CreateThread(function()
    while true do
        Wait(5000)
        if Xmas.on('squares') then
            if not places or #places == 0 then
                places = D8Xmas.SquarePlaces(GetWorldPOIs(), Config.Squares or {})
                if #places == 0 then Wait(60000) end
            end
            local now = GetGameTimer()
            for _, src in ipairs(GetPlayers()) do
                local pl = GetPlayer(src)
                local pos = pl and pl.position
                for _, place in ipairs(pos and places or {}) do
                    local reach = NEAR + math.max(place.w, place.d) / 2
                    if not place.objects and now >= (place.again or 0) and (place.x - pos.x) ^ 2 + (place.z - pos.z) ^ 2 < reach * reach then
                        if not build(place) then place.again = GetGameTimer() + AGAIN end
                        if not places then break end
                    end
                end
                if not places then break end
            end
        end
    end
end)
