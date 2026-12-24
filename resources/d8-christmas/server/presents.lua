-- d8-christmas server: presents that lie around in the open, near where players are. The server picks the place, puts the
-- present there and gives it to who opens it first. The player's game only hears where the bells are.
local MODEL = 'data/d8christmas.unity3d?Present_%s'
local KINDS = { 'A', 'B', 'C' }

local presents = {}      -- id -> { id, handle, x, y, z, untilAt, for = source or nil }
local count, serial = 0, 0
local nextFor = {}       -- source -> when the next one may come

function Xmas.presentCount() return count end

local function dist2(ax, az, bx, bz) return (ax - bx) ^ 2 + (az - bz) ^ 2 end

local function airAt(x, y, z)
    local b = GetBlock(math.floor(x), math.floor(y), math.floor(z))
    return b ~= nil and (b.name == 'air' or b.name == '')
end

-- A free place on the ground under the open sky, in the middle of a block: x, y, z, or nil.
local function placeAt(x, z)
    x, z = math.floor(x) + 0.5, math.floor(z) + 0.5
    local y = GetTerrainHeight(x, z)
    if not y or y <= 1 then return nil end
    local below = GetBlock(math.floor(x), math.floor(y), math.floor(z))
    if not below or tostring(below.name):lower():find('water', 1, true) then return nil end
    local top = math.floor(y) + 1
    if not airAt(x, top, z) or not airAt(x, top + 1, z) then return nil end
    if IsUnderRoof(x, top + 0.5, z) then return nil end
    return x, y, z
end
Xmas.placeAt = placeAt

function Xmas.removePresent(id)
    local p = presents[id]
    if not p then return end
    presents[id] = nil
    count = count - 1
    pcall(DeleteObject, p.handle)
    RemoveInteraction('present' .. id)
    TriggerClientEvent('d8-christmas:presentGone', -1, id)
end

-- Tells a player's game where bells ring.
local function announce(p, src)
    local range = tonumber(Config.Presents and Config.Presents.BellRange) or 0
    if range > 0 then TriggerClientEvent('d8-christmas:present', src, p.id, p.x, p.y, p.z, range) end
end

-- Puts a present on the ground. opts: minutes, owner (the first minute only this player can open it), from (it falls from there).
function Xmas.addPresent(x, y, z, opts)
    opts = opts or {}
    if count >= (tonumber(Config.Presents and Config.Presents.MaxOnServer) or 60) then return nil end
    serial = serial + 1
    local id = serial
    local model = MODEL:format(KINDS[math.random(#KINDS)])
    local from, move = opts.from, Xmas.native('MoveObject')
    local fall = from and move ~= nil
    local start = fall and from or { x = x, y = y, z = z }
    local ok, handle = pcall(CreateObject, model, vector3(start.x, start.y, start.z), math.random(0, 359), { range = 110 })
    if not ok or not handle then
        Xmas.once('present', 'a present could not be shown: ' .. tostring(handle))
        return nil
    end
    local p = { id = id, handle = handle, x = x, y = y, z = z, untilAt = GetGameTimer() + (tonumber(opts.minutes) or 25) * 60000, owner = opts.owner, ownerUntil = GetGameTimer() + 60000 }
    presents[id] = p
    count = count + 1
    local function land()
        if not presents[id] then return end
        AddInteraction('present' .. id, { pos = { x = x, y = y, z = z }, radius = 1.9, text = 'Press {key} to pick up the present', holdMs = 500, marker = false })
    end
    if fall then
        local ms = math.floor(math.max(1.2, (start.y - y) / 6) * 1000)
        pcall(move, handle, vector3(x, y, z), nil, ms, { ease = 'linear' })
        SetTimeout(ms, land)
    else
        land()
    end
    for _, src in ipairs(GetPlayers()) do
        local pl = GetPlayer(src)
        if pl and pl.position and dist2(pl.position.x, pl.position.z, x, z) < 160 * 160 then announce(p, src) end
    end
    return id
end

-- Looks for a place near a player; true when a present was put there.
local function tryNear(src, least, most, minutes)
    local pl = GetPlayer(src)
    if not pl or not pl.position then return false end
    for _ = 1, 6 do
        local a, d = math.random() * math.pi * 2, least + math.random() * (most - least)
        local x, y, z = placeAt(pl.position.x + math.cos(a) * d, pl.position.z + math.sin(a) * d)
        if x and math.abs(y - pl.position.y) < 30 then
            return Xmas.addPresent(x, y, z, { minutes = minutes }) ~= nil
        end
    end
    return false
end

local function near(pos, radius)
    local n = 0
    for _, p in pairs(presents) do if dist2(pos.x, pos.z, p.x, p.z) < radius * radius then n = n + 1 end end
    return n
end

local function round()
    local cfg, now = Config.Presents or {}, GetGameTimer()
    local old = {}
    for id, p in pairs(presents) do if now >= p.untilAt then old[#old + 1] = id end end
    for _, id in ipairs(old) do Xmas.removePresent(id) end
    if not Xmas.on('presents') then return end
    local every = math.max(1, tonumber(cfg.EveryMinutes) or 7) * 60000
    for _, src in ipairs(GetPlayers()) do
        local at = nextFor[src]
        if at == nil then
            nextFor[src] = now + math.floor(every * (0.15 + math.random() * 0.4))      -- the first one comes soon
        elseif now >= at then
            local pl = GetPlayer(src)
            if pl and pl.position and near(pl.position, 130) < (tonumber(cfg.NearEach) or 2)
                and tryNear(src, tonumber(cfg.MinDistance) or 18, tonumber(cfg.MaxDistance) or 55, cfg.StayMinutes) then
                nextFor[src] = now + math.floor(every * (0.7 + math.random() * 0.6))
            else
                nextFor[src] = now + 45000
            end
            Wait(250)          -- one player at a time, never all in one tick
        end
    end
end

AddEventHandler('interactionPressed', function(player, key)
    local id = tonumber(tostring(key):match('^present(%d+)$'))
    local p = id and presents[id]
    if not p then return end
    local src = type(player) == 'table' and player.source or player
    if p.owner and p.owner ~= src and GetGameTimer() < p.ownerUntil and GetPlayer(p.owner) then
        Notify(src, 'This one is for ' .. (GetPlayerName(p.owner) or 'somebody else') .. '. Give them a minute.', { type = 'info' })
        return
    end
    Xmas.removePresent(id)
    GiveItem(src, 'd8xmasPresent', 1)
    if Config.Jingles and Config.Jingles.Found ~= false then Xmas.jingle(src, 'present_open') end
    TriggerEvent('d8-christmas:presentFound', src, p.x, p.y, p.z)
end)

AddEventHandler('playerDropped', function(player)
    nextFor[type(player) == 'table' and player.source or player] = nil
end)

-- A game that just joined, or a restarted page, asks which bells ring near it.
RegisterNetEvent('d8-christmas:hello', { rate = 1, burst = 3 }, function()
    local src = source
    local pl = GetPlayer(src)
    if not pl or not pl.position then return end
    for _, p in pairs(presents) do
        if dist2(pl.position.x, pl.position.z, p.x, p.z) < 300 * 300 then announce(p, src) end
    end
end)

local function clear()
    local all = {}
    for id in pairs(presents) do all[#all + 1] = id end
    for _, id in ipairs(all) do Xmas.removePresent(id) end
end

Xmas.part('presents', {
    start = function() nextFor = {} end,
    stop = clear,
    try = function(src)
        if not tryNear(src, 4, 9, 5) then Notify(src, 'No open spot near you. Try it outside.', { type = 'error' }) end
    end,
})

CreateThread(function()
    while true do
        Wait(15000)
        local ok, err = pcall(round)
        if not ok then Xmas.once('round', 'presents: ' .. tostring(err)) end
    end
end)
