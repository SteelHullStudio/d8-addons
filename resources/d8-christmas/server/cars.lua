-- d8-christmas server: Christmas cars. /christmas car dresses the vehicle you sit in or look at (yours, or unlocked for
-- you) in the next look, /christmas car <look> in that one, /christmas car off takes it off. Admins: /christmas cars
-- dresses every vehicle in the world now (one look after the other, or /christmas cars <look>), /christmas cars off takes
-- it all off. A look is a pattern laid over the body (SetVehicleWrap, Day8Core 0.7.236), strings of lights along the
-- sills and the roof with a wreath on the front (AddLightString and AddLightFigure on a vehicle, Day8Core 0.7.235) and a
-- small tree on the roof. What this Day8Core does not have is left out, and the page and the chat say so.
-- It stays on: which vehicle wears which look is kept (kvp 'cars'). The pattern stays with the vehicle by itself, also
-- over a restart and when it is stored and taken out again; the lights follow: every few seconds the vehicles that are
-- here are looked at, and a vehicle that wears one of our patterns gets its lights.
local LOOK_MS, QUIET_MS = 4000, 30000
local dressed, taken = {}, {}     -- entity id -> look id; ids of which our pattern could not come off yet
local lit, litCount = {}, 0       -- entity id -> { look, ids, tree }: the vehicles with their lights on now
local loaded, registered = false, false
local asking = {}                 -- source -> what they asked for, while their game says which vehicle they look at
local warned = {}

local function conf() return Config.Cars or {} end
local function native(n) return type(rawget(_G, n)) == 'function' end
local function canWrap() return native('SetVehicleWrap') and native('GetVehicleWrap') and native('RegisterTexture') end
local function canLight() return conf().Lights ~= false and native('AddLightString') and native('AddLightFigure') and native('RemoveLights') end
local function canTree() return D8Xmas.CarTree.ready == true and native('CreateObject') and native('AttachObjectToEntity') end
local function say(src, text) if src == 0 then Xmas.log('cars: ' .. text) else SendChatMessage(src, text) end end

-- What this server cannot do, as a sentence for the page and the chat ('' when it can do all).
local function lacking()
    if not canWrap() and not native('AddLightFigure') then return '' end
    if not canWrap() then return ' No patterns on this server: they need Day8Core 0.7.236.' end
    if not native('AddLightFigure') then return ' No lights on this server: they need Day8Core 0.7.235.' end
    return ''
end

do
    local part = D8Xmas.PartOf and D8Xmas.PartOf('cars')
    if part then part.text = part.text .. lacking() end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Kept
-- ---------------------------------------------------------------------------------------------------------------
local function save()
    local d, t = {}, {}
    for id, look in pairs(dressed) do d[#d + 1] = { id, look } end
    for id in pairs(taken) do t[#t + 1] = id end
    table.sort(d, function(a, b) return a[1] < b[1] end)
    table.sort(t)
    SetResourceKvp('cars', { dressed = d, taken = t })
end

local function ensure()
    if loaded then return end
    loaded = true
    local k = GetResourceKvp('cars')
    if type(k) ~= 'table' then return end
    for _, e in ipairs(type(k.dressed) == 'table' and k.dressed or {}) do
        local id = type(e) == 'table' and tonumber(e[1])
        if id and D8Xmas.CarLookOf(e[2]) then dressed[id] = e[2] end
    end
    for _, id in ipairs(type(k.taken) == 'table' and k.taken or {}) do
        if tonumber(id) then taken[tonumber(id)] = true end
    end
end

-- ---------------------------------------------------------------------------------------------------------------
-- The pattern and the lights on one vehicle
-- ---------------------------------------------------------------------------------------------------------------
local function register()
    if registered or not canWrap() then return end
    registered = true
    for _, l in ipairs(D8Xmas.CarLooks) do
        local ok, done, why = pcall(RegisterTexture, D8Xmas.CarTexture(l.id), { file = D8Xmas.CarFile(l.id) })
        if not ok or done == false then Xmas.log('cars: pattern ' .. l.id .. ': ' .. tostring(ok and why or done)) end
    end
end

-- The look its pattern is (ours), and the wrap it wears at all.
local function wearing(id)
    if not canWrap() then return nil, nil end
    local ok, w = pcall(GetVehicleWrap, id)
    if not ok or type(w) ~= 'table' then return nil, nil end
    return D8Xmas.CarLookOfTexture(w.texture), w
end

local function wrapOn(id, look)
    if not canWrap() then return end
    register()
    pcall(SetVehicleWrap, id, { texture = D8Xmas.CarTexture(look.id), tile = look.tile, gloss = look.gloss, wear = look.wear })
end

-- Our pattern off; true when it is off (an older Day8Core cannot take it off a vehicle far away: then later).
local function wrapOff(id)
    if not wearing(id) then taken[id] = nil return true end
    local ok, done = pcall(SetVehicleWrap, id, nil)
    if ok and done ~= false and not wearing(id) then taken[id] = nil return true end
    taken[id] = true
    return false
end

local function lightsOff(id)
    local l = lit[id]
    if not l then return end
    for _, lid in ipairs(l.ids) do pcall(RemoveLights, lid) end
    if l.tree then pcall(DeleteObject, l.tree) end
    lit[id] = nil
    litCount = litCount - 1
end

local function lightsOn(id, v, look)
    if lit[id] then
        if lit[id].look == look.id then return end
        lightsOff(id)
    end
    if not canLight() then return end
    local most = tonumber(conf().MaxLit) or 120
    if litCount >= most then
        if not warned.most then warned.most = true; Xmas.log(('cars: more than %d dressed vehicles are here: the others wear their pattern without lights (Cars.MaxLit)'):format(most)) end
        return
    end
    local shape = D8Xmas.CarShapeOf(v.class, conf().Shapes)
    local l = { look = look.id, ids = {} }
    for _, p in ipairs(D8Xmas.CarLights(look, shape, conf().RealLight == true)) do
        local lid = 'car' .. id .. p.key
        p.options.attach = { entity = id }
        local ok, err = pcall(p.kind == 'figure' and AddLightFigure or AddLightString, lid, p.options)
        if ok then l.ids[#l.ids + 1] = lid
        elseif not warned.light then warned.light = true; Xmas.log('cars: lights: ' .. tostring(err)) end
    end
    if shape.tree and conf().Tree ~= false then
        local t = shape.tree
        if canTree() then
            local ok, h = pcall(CreateObject, D8Xmas.CarTree.model, v.position or { x = 0, y = 0, z = 0 }, 0, { collision = false, scale = D8Xmas.CarTree.scale })
            if ok and type(h) == 'number' then
                pcall(AttachObjectToEntity, h, id, nil, { x = 0, y = t.y, z = t.z }, 0)
                l.tree = h
            end
        else
            local lid = 'car' .. id .. 't'
            if pcall(AddLightFigure, lid, { figure = 'tree', attach = { entity = id }, pos = { x = 0, y = t.y, z = t.z }, heading = 0, scale = t.scale, pattern = look.pattern }) then
                l.ids[#l.ids + 1] = lid
            end
        end
    end
    lit[id] = l
    litCount = litCount + 1
end

local function put(id, v, look)
    dressed[id] = look.id
    taken[id] = nil
    wrapOn(id, look)
    lightsOn(id, v, look)
end

local function strip(id)
    dressed[id] = nil
    wrapOff(id)
    lightsOff(id)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Every few seconds: the vehicles that are here
-- ---------------------------------------------------------------------------------------------------------------
local function shown()
    if Xmas.on('cars') then return true end
    return conf().AfterSeason == 'stay' and not Xmas.active and Xmas.wanted('cars') and Xmas.missing('cars') == nil
end

function Xmas.carsTick()
    ensure()
    local show = shown()
    if not canWrap() and next(dressed) == nil and next(lit) == nil then return end
    local ok, list = pcall(GetVehicles)
    if not ok or type(list) ~= 'table' then return end
    local here, changed = {}, false
    for _, v in ipairs(list) do
        local id = v.entityId
        here[id] = true
        local ours, w = wearing(id)
        if show then
            if not dressed[id] and ours and not taken[id] then dressed[id] = ours.id; changed = true end   -- taken out of a garage: a new id
            if dressed[id] and w and not ours then dressed[id] = nil; lightsOff(id); changed = true end        -- another script gave it its own pattern
            local look = dressed[id] and D8Xmas.CarLookOf(dressed[id])
            if look then
                if canWrap() and (not ours or ours.id ~= look.id) then wrapOn(id, look) end
                lightsOn(id, v, look)
            elseif ours and taken[id] then
                wrapOff(id); changed = true
            end
        else
            if ours then wrapOff(id); changed = true end
            lightsOff(id)
        end
    end
    for id in pairs(lit) do if not here[id] then lightsOff(id) end end                                       -- gone: far away, or stored
    if not show and not Xmas.active and conf().AfterSeason ~= 'stay' and next(dressed) ~= nil then
        -- the season is over: every look goes (also from vehicles far away, as far as this Day8Core can)
        for id in pairs(dressed) do dressed[id] = nil; wrapOff(id) end
        changed = true
    end
    if changed then save() end
end

CreateThread(function()
    while true do
        Wait(shown() and LOOK_MS or QUIET_MS)
        local ok, err = pcall(Xmas.carsTick)
        if not ok and not warned.tick then warned.tick = true; Xmas.log('cars: ' .. tostring(err)) end
    end
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Who may, and what it costs
-- ---------------------------------------------------------------------------------------------------------------
local function steam64(src)
    local p = GetPlayer(src)
    local s = p and p.steamId
    return s and tostring(s):gsub('^Steam_', '') or nil
end

local function mayDress(src)
    local who = conf().Who or 'everyone'
    if who == 'everyone' or Xmas.allowed(src) then return true end
    if who == 'admins' then return false end
    local ok, res = pcall(IsPlayerAceAllowed, src, who)
    return ok and res == true
end

-- Yours, or unlocked for you (not locked, or you have a key).
local function mayTouch(src, v)
    if Xmas.allowed(src) or not v.locked then return true end
    local me = steam64(src)
    if me and tostring(v.owner or '') == me then return true end
    for _, k in ipairs(type(v.allowed) == 'table' and v.allowed or {}) do
        if me and tostring(k):gsub('^Steam_', '') == me then return true end
    end
    return false
end

local function pay(src, done)
    local cost = conf().Cost
    if type(cost) ~= 'table' or not cost.item or (tonumber(cost.count) or 0) <= 0 or Xmas.allowed(src) then return done(true) end
    if not native('TakeItem') then return done(false, 'A Christmas look costs something here, but this server cannot take it.') end
    local ok, err = pcall(TakeItem, src, cost.item, math.floor(tonumber(cost.count)), function(taken_, why)
        if taken_ then done(true) else done(false, ('A Christmas look costs %d %s: %s'):format(math.floor(tonumber(cost.count)), cost.item, tostring(why or 'not enough'))) end
    end)
    if not ok then done(false, tostring(err)) end
end

-- ---------------------------------------------------------------------------------------------------------------
-- /christmas car and /christmas cars
-- ---------------------------------------------------------------------------------------------------------------
local function looks()
    local want, list = conf().Looks, {}
    for _, l in ipairs(D8Xmas.CarLooks) do
        local ok = type(want) ~= 'table'
        if not ok then for _, id in ipairs(want) do if id == l.id then ok = true break end end end
        if ok then list[#list + 1] = l end
    end
    return list
end

local function find(list, word)
    local n = tonumber(word)
    if n then return list[math.floor(n)] end
    for _, l in ipairs(list) do if l.id == word or l.title:lower() == word then return l end end
    for _, l in ipairs(list) do if l.title:lower():find(word, 1, true) == 1 then return l end end
end

local function names(list)
    local t = {}
    for _, l in ipairs(list) do t[#t + 1] = l.id end
    return 'Looks: ' .. table.concat(t, ', ') .. '.'
end

local function title(v) return D8Xmas.CarShapeOf(v.class, conf().Shapes).title or 'vehicle' end

local function notOn(src)
    local why = Xmas.missing('cars')
    say(src, why and ('Christmas cars cannot be on here: ' .. why .. '.') or 'Christmas cars are not on now.')
end

local function choose(src, v, what)
    ensure()
    local id = v.entityId
    if not mayTouch(src, v) then return say(src, 'This ' .. title(v) .. ' is not yours, and it is locked for you.') end
    local list = looks()
    if #list == 0 then return say(src, 'No Christmas looks are switched on in this server\'s settings.') end
    local look
    if what == 'off' or what == 'none' then
        if not dressed[id] and not wearing(id) then return say(src, 'This ' .. title(v) .. ' wears no Christmas look.') end
        strip(id)
        save()
        return say(src, 'Its Christmas look is off. /christmas car puts one on again.')
    elseif what and what ~= '' and what ~= 'next' then
        look = find(list, what)
        if not look then return say(src, 'There is no look called ' .. what .. '. ' .. names(list)) end
    else
        local at = 0
        for k, l in ipairs(list) do if l.id == dressed[id] then at = k end end
        if at >= #list then
            strip(id)
            save()
            return say(src, 'Its Christmas look is off. /christmas car again for the first one.')
        end
        look = list[at + 1]
    end
    pay(src, function(ok, why)
        if not ok then return say(src, why) end
        put(id, v, look)
        save()
        local at = 0
        for k, l in ipairs(list) do if l == look then at = k end end
        say(src, ('Your %s: %s (%d of %d). /christmas car again for the next one, /christmas car off to take it off.%s')
            :format(title(v), look.title, at, #list, lacking()))
    end)
end

local function oneCar(src, what)
    if src == 0 then return say(0, '/christmas car is for a player in the game; /christmas cars dresses every vehicle') end
    if not Xmas.on('cars') then return notOn(src) end
    if not mayDress(src) then return say(src, 'Only admins dress vehicles for Christmas here.') end
    local ok, v = pcall(GetPlayerVehicle, src)
    if ok and type(v) == 'table' and v.entityId then return choose(src, v, what) end
    asking[src] = what or false
    TriggerClientEvent('d8-christmas:carAim', src)
end

RegisterNetEvent('d8-christmas:carAim', { rate = 2, burst = 4, args = { { type = 'number' } } }, function(id)
    local src = source
    local what = asking[src]
    if what == nil then return end
    asking[src] = nil
    local v = type(id) == 'number' and id > 0 and GetVehicle(id) or nil
    if not v then return say(src, 'Sit in a vehicle, or look at one close by, and say /christmas car again.') end
    choose(src, v, what or nil)
end)

AddEventHandler('playerDropped', function(player)
    asking[type(player) == 'table' and player.source or player] = nil
end)

local function allCars(src, what)
    ensure()
    if src ~= 0 and not Xmas.allowed(src) then return say(src, 'Only admins dress every vehicle at once.') end
    if not Xmas.on('cars') then return notOn(src) end
    local ok, list = pcall(GetVehicles)
    if not ok or type(list) ~= 'table' then list = {} end
    if what == 'off' or what == 'none' then
        local n = 0
        for id in pairs(dressed) do strip(id); n = n + 1 end
        for _, v in ipairs(list) do if wearing(v.entityId) then strip(v.entityId); n = n + 1 end end
        save()
        return say(src, ('Every Christmas look is off (%d vehicles).'):format(n))
    end
    local ls = looks()
    if #ls == 0 then return say(src, 'No Christmas looks are switched on in this server\'s settings.') end
    local one = what and what ~= '' and find(ls, what) or nil
    if what and what ~= '' and not one then return say(src, 'There is no look called ' .. what .. '. ' .. names(ls)) end
    for i, v in ipairs(list) do put(v.entityId, v, one or ls[(i - 1) % #ls + 1]) end
    save()
    say(src, ('%d vehicles in the world are dressed for Christmas%s. /christmas cars off takes it all off.%s')
        :format(#list, one and (' as ' .. one.title) or '', lacking()))
end

function Xmas.carCommand(src, args)
    local word = tostring(args[1] or ''):lower()
    local what = args[2] and tostring(args[2]):lower() or nil
    if word == 'cars' then return allCars(src, what) end
    return oneCar(src, what)
end

-- ---------------------------------------------------------------------------------------------------------------
-- The part on the page /christmas
-- ---------------------------------------------------------------------------------------------------------------
Xmas.part('cars', {
    missing = function()
        if not canWrap() and not native('AddLightFigure') then return 'needs Day8Core 0.7.235 (lights) or 0.7.236 (patterns)' end
    end,
    start = function()
        ensure()
        register()
        Xmas.carsTick()
    end,
    stop = function()
        -- the resource stops (a restart): the patterns stay with the vehicles and the lights go by themselves
        if Xmas.active and Xmas.wanted('cars') then lit, litCount = {}, 0 return end
        for id in pairs(lit) do lightsOff(id) end
        Xmas.carsTick()
    end,
    try = function(src)
        local ok, v = pcall(GetPlayerVehicle, src)
        if not (ok and type(v) == 'table' and v.entityId) then
            local p, best, far = GetPlayer(src), nil, 15
            local okl, list = pcall(GetVehicles)
            for _, c in ipairs(p and okl and type(list) == 'table' and list or {}) do
                local d = math.sqrt((c.position.x - p.position.x) ^ 2 + (c.position.z - p.position.z) ^ 2)
                if d < far then best, far = c, d end
            end
            v = best
        end
        if not v then return say(src, 'Stand next to a vehicle (or sit in one) to try it.') end
        choose(src, v, nil)
    end,
})
