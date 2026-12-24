-- d8-christmas server: Santa comes over, low and slow, with bells, and drops presents for who is there. By himself on
-- Christmas Eve, or when an admin calls him. The air drop itself (content/airdrop.lua) is something else: that one comes
-- at the game's own times.
local MODEL = 'data/d8christmas.unity3d?SleighTeam'
local flying = false
local nextAt = nil

local function heading(dx, dz) return math.deg(math.atan2(dx, dz)) % 360 end

-- Players who are close to each other are one group: { x, z, y, list }.
function Xmas.groups(reach)
    local groups = {}
    for _, src in ipairs(GetPlayers()) do
        local pl = GetPlayer(src)
        local pos = pl and pl.position
        if pos then
            local home = nil
            for _, g in ipairs(groups) do
                if (g.x - pos.x) ^ 2 + (g.z - pos.z) ^ 2 < reach * reach then home = g break end
            end
            if home then
                home.list[#home.list + 1] = src
            else
                groups[#groups + 1] = { x = pos.x, y = pos.y, z = pos.z, list = { src } }
            end
        end
    end
    return groups
end

-- One flight over a group. Runs in its own thread until the sleigh is out of sight.
local function fly(group, each)
    local move = Xmas.native('MoveObject')
    if not move then return end
    local cfg = Config.Santa or {}
    local speed, reach = math.max(8, tonumber(cfg.Speed) or 24), 260
    local a = math.random() * math.pi * 2
    local dx, dz = math.cos(a), math.sin(a)
    -- a little beside them, so that they see him from the side and not only from below
    local ox, oz = -dz * 16, dx * 16
    local ground = group.y
    for _, d in ipairs({ -200, -120, -60, 0, 60, 120, 200 }) do
        local h = GetTerrainHeight(group.x + ox + dx * d, group.z + oz + dz * d)
        if h and h > ground then ground = h end
    end
    local y = math.min(240, ground + (tonumber(cfg.Height) or 38))
    local from = { x = group.x + ox - dx * reach, y = y + 26, z = group.z + oz - dz * reach }
    local mid = { x = group.x + ox, y = y, z = group.z + oz }
    local to = { x = group.x + ox + dx * reach, y = y + 40, z = group.z + oz + dz * reach }
    local head = heading(dx, dz)
    local ok, sleigh = pcall(CreateObject, MODEL, vector3(from.x, from.y, from.z), { x = 5, y = head, z = 0 }, { range = 420 })
    if not ok or not sleigh then
        Xmas.once('sleigh', 'the sleigh could not be shown: ' .. tostring(sleigh))
        return
    end
    TriggerClientEvent('d8-christmas:sleigh', -1, sleigh, group.x, group.z)
    local leg = math.floor(reach / speed * 1000)
    move(sleigh, vector3(mid.x, mid.y, mid.z), { x = 0, y = head, z = 0 }, leg, { ease = 'linear' })
    for _, src in ipairs(group.list) do
        if Config.Jingles and Config.Jingles.Sleigh ~= false then Xmas.jingle(src, 'door_open') end
        if not Xmas.quiet(src) then Notify(src, 'You hear bells in the sky...', { type = 'info', seconds = 6 }) end
    end
    Wait(leg)
    -- presents for everybody who is still there, each with a name on it for the first minute
    for _, src in ipairs(group.list) do
        for _ = 1, each do
            local pl = GetPlayer(src)
            if pl and pl.position and (pl.position.x - group.x) ^ 2 + (pl.position.z - group.z) ^ 2 < 200 * 200 then
                for _ = 1, 8 do
                    local b, d = math.random() * math.pi * 2, 4 + math.random() * 14
                    local x, z = pl.position.x + math.cos(b) * d, pl.position.z + math.sin(b) * d
                    local gy = Xmas.placeAt(x, z)
                    if gy then
                        Xmas.addPresent(x, gy, z, { minutes = 10, owner = src, from = { x = x, y = y - 2, z = z } })
                        break
                    end
                end
            end
            Wait(180)
        end
    end
    move(sleigh, vector3(to.x, to.y, to.z), { x = -8, y = head, z = 0 }, leg, { ease = 'linear' })
    Wait(leg)
    pcall(DeleteObject, sleigh)
end

-- Over every group, one after the other.
local function round(groups, each)
    if flying then return end
    flying = true
    CreateThread(function()
        for _, g in ipairs(groups) do
            local ok, err = pcall(fly, g, each)
            if not ok then Xmas.once('fly', 'the sleigh: ' .. tostring(err)) end
        end
        flying = false
    end)
end

Xmas.part('santa', {
    missing = function()
        if not Xmas.native('MoveObject') then return 'needs Day8Core 0.7.226 or newer' end
    end,
    stop = function() nextAt = nil end,
    try = function(src)
        local pl = GetPlayer(src)
        if flying then Notify(src, 'Santa is already in the air.', { type = 'info' }) return end
        if pl and pl.position then round({ { x = pl.position.x, y = pl.position.y, z = pl.position.z, list = { src } } }, 2) end
    end,
})

CreateThread(function()
    while true do
        Wait(30000)
        if Xmas.on('santa') and Xmas.phase == 'eve' and Xmas.now.hour >= (tonumber(Config.Santa and Config.Santa.FromHour) or 16) then
            local now = GetGameTimer()
            if nextAt == nil then
                nextAt = now + 60000
            elseif now >= nextAt then
                nextAt = now + math.max(5, tonumber(Config.Santa and Config.Santa.EveryMinutes) or 40) * 60000
                round(Xmas.groups(90), tonumber(Config.Santa and Config.Santa.Presents) or 2)
            end
        end
    end
end)
