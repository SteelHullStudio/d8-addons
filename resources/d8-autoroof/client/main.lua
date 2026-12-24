-- d8-autoroof client: the key or /roof on a wall opens the menu; every change asks the server for a preview, which
-- is drawn as outline boxes (green: built, red: left out, orange: would fall). Nothing runs while the menu is shut.

local T = Config.Texts or {}
local menu = nil          -- what the server offers
local aim = nil           -- { x, y, z } of the wall pointed at
local choice = {}         -- the menu's current choices
local open = false
local pending, waiting = false, false

local function color(name, fallback)
    local c = (menu and menu.colors and menu.colors[name]) or (Config.Colors or {})[name] or fallback
    return { c.r or c[1], c.g or c[2], c.b or c[3], c.a or c[4] or 230 }
end

local function clearBoxes() pcall(ClearOutlineBoxes) end

local function draw(boxes)
    clearBoxes()
    if type(boxes) ~= 'table' then return end
    local n = 0
    local function add(list, col, fill)
        for _, b in ipairs(list or {}) do
            n = n + 1
            AddOutlineBox('r' .. n, { min = { b.min[1], b.min[2], b.min[3] }, max = { b.max[1], b.max[2], b.max[3] },
                color = col, fill = fill, width = 0.03 })
        end
    end
    add(boxes.build, color('Build', { r = 120, g = 210, b = 90 }), 40)
    add(boxes.blocked, color('Blocked', { r = 230, g = 70, b = 60 }), 60)
    add(boxes.falls, color('Falls', { r = 245, g = 160, b = 40 }), 70)
end

local function request()
    if not (open and aim) then return end
    if waiting then pending = true; return end
    waiting = true
    local req = { x = aim.x, y = aim.y, z = aim.z }
    for k, v in pairs(choice) do req[k] = v end
    TriggerServerEvent('d8-autoroof:preview', req)
    -- the server answers each preview; a change in the meantime is sent after the answer
    SetTimeout(tonumber(Config.PreviewCooldownMs) or 300, function()
        waiting = false
        if pending then pending = false; request() end
    end)
end

local function close()
    if not open then return end
    open = false
    clearBoxes()
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
end

local function openMenu()
    if open then return close() end
    if not menu then TriggerServerEvent('d8-autoroof:hello'); return Notify(T.NoBuildAssist or 'Not ready yet.', { type = 'info', seconds = 3 }) end
    if not menu.available then return Notify(T.NoBuildAssist, { type = 'error', seconds = 5 }) end
    if not menu.allowed then return Notify(T.NoAce, { type = 'error', seconds = 4 }) end
    local hit = GetAimTarget(Config.MaxDistance or 8)
    if not (hit and hit.kind == 'block' and hit.blockPos) then return Notify(T.LookAtWall, { type = 'info', seconds = 3 }) end
    aim = { x = math.floor(hit.blockPos.x), y = math.floor(hit.blockPos.y), z = math.floor(hit.blockPos.z) }
    open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'open', menu = menu, choice = choice })
    request()
end

RegisterCommand('+d8_roof', openMenu, false)
RegisterCommand('-d8_roof', function() end, false)
if Config.Key then RegisterKeyMapping('+d8_roof', T.KeyLabel or 'Roof', 'keyboard', Config.Key) end
if Config.Command then RegisterCommand(Config.Command, openMenu, false) end

RegisterNetEvent('d8-autoroof:menu', function(m)
    menu = m
    for k, v in pairs(m.defaults or {}) do if choice[k] == nil then choice[k] = v end end
end)

RegisterNetEvent('d8-autoroof:preview', function(s)
    if not open then return end
    draw(s and s.ok and s.boxes or nil)
    if s then s.boxes = nil end
    SendNUIMessage({ type = 'preview', data = s })
end)

RegisterNetEvent('d8-autoroof:done', function(ok) if ok then close() end end)
RegisterNetEvent('d8-autoroof:built', function() end)

RegisterNUICallback('change', function(data, cb)
    if type(data) == 'table' then for k, v in pairs(data) do choice[k] = v end end
    request()
    cb({ ok = true })
end)
RegisterNUICallback('build', function(_, cb)
    if aim then
        local req = { x = aim.x, y = aim.y, z = aim.z }
        for k, v in pairs(choice) do req[k] = v end
        TriggerServerEvent('d8-autoroof:build', req)
    end
    cb({ ok = true })
end)
RegisterNUICallback('undo', function(_, cb) TriggerServerEvent('d8-autoroof:undo'); cb({ ok = true }) end)
RegisterNUICallback('close', function(_, cb) close(); cb({ ok = true }) end)

AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() and open then SetNuiFocus(false, false) end
end)

TriggerServerEvent('d8-autoroof:hello')
