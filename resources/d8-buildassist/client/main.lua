-- d8-buildassist client: selection corners, the picked block, the panel and
-- the ghost preview (outline boxes). It only describes what the player wants;
-- the server plans, checks, charges and builds.

local st = {
    buildMode = false,
    panelOpen = false,
    mode = 'line',
    length = 4,
    both = false,
    dir = 'auto',
    turns = 1,
    a = nil,
    b = nil,
    template = nil,       -- { x, y, z }
    templateName = nil,
    templateFace = nil,   -- outward direction of the face you looked at when picking
    preview = nil,
    canUndo = false,
    available = true,
    creative = false,
}
local previewAt = nil
local boxesWarned = false

local function localNotify(text, kind)
    local fn = rawget(_G, 'Notify')
    if type(fn) == 'function' then fn(text, { type = kind or 'info', seconds = 3 }) end
end

local function boxes()
    if type(rawget(_G, 'AddOutlineBox')) == 'function' then return true end
    if not boxesWarned then
        boxesWarned = true
        print('[d8-buildassist] The ghost preview needs Day8Core with AddOutlineBox (Wave 3B); building still works.')
    end
    return false
end

local function color(name, fallback)
    local c = Config and Config.Colors and Config.Colors[name]
    return type(c) == 'table' and c or fallback
end

--- The action as the server expects it.
local function currentAction()
    if st.mode == 'line' then
        local dir = st.dir == 'auto' and st.templateFace or D8BA.Dirs[st.dir]
        return { mode = 'line', origin = st.template, dir = dir, length = st.length, both = st.both }
    elseif st.mode == 'fill' then
        return { mode = 'fill', a = st.a, b = st.b, template = st.template }
    elseif st.mode == 'rotate' then
        return { mode = 'rotate', a = st.a, b = st.b, turns = st.turns }
    end
    return { mode = 'upgrade', a = st.a, b = st.b }
end

local function drawPreview()
    if not boxes() then return end
    pcall(ClearOutlineBoxes)
    if not st.buildMode then return end
    local sel = color('Selection', { r = 227, g = 86, b = 26, a = 230 })
    local ghost = color('Ghost', { r = 143, g = 207, b = 60, a = 220 })
    local tpl = color('Template', { r = 245, g = 235, b = 226, a = 230 })

    if st.template and (st.mode == 'line' or st.mode == 'fill') then
        AddOutlineBox('template', { block = st.template, color = tpl, width = 0.04 })
    end
    if st.mode == 'line' then
        local act = D8BA.ParseAction(currentAction())
        if act then
            for i, c in ipairs(D8BA.ActionCells(act)) do
                AddOutlineBox('ghost' .. i, { block = c, color = ghost, fill = 50, width = 0.02 })
            end
        end
        return
    end
    if st.a and st.b then
        local min, max = D8BA.Box(st.a, st.b)
        AddOutlineBox('selection', {
            min = min,
            max = { x = max.x + 1, y = max.y + 1, z = max.z + 1 },
            color = st.mode == 'fill' and ghost or sel,
            fill = st.mode == 'fill' and 45 or 18,
        })
    elseif st.a or st.b then
        AddOutlineBox('corner', { block = st.a or st.b, color = sel, fill = 30 })
    end
end

local function keyHints()
    return {
        panel = (Config and Config.PanelKey) or 'K',
        a = (Config and Config.CornerAKey) or '[',
        b = (Config and Config.CornerBKey) or ']',
        pick = (Config and Config.PickKey) or 'P',
        apply = (Config and Config.ApplyKey) or '',
        undo = (Config and Config.UndoKey) or '',
    }
end

local function limits()
    return {
        maxLine = (Config and Config.MaxLine) or 16,
        maxFill = (Config and Config.MaxFill) or { x = 8, y = 6, z = 8 },
        maxSelection = (Config and Config.MaxSelection) or { x = 16, y = 8, z = 16 },
        modes = (Config and Config.Modes) or {},
    }
end

local function sendState(reset)
    local size = nil
    if st.a and st.b then
        local _, _, s = D8BA.Box(st.a, st.b)
        size = s
    end
    local act, err = D8BA.ParseAction(currentAction())
    SendNUIMessage({
        type = 'state',
        reset = reset == true,
        buildMode = st.buildMode,
        panelOpen = st.panelOpen,
        mode = st.mode,
        length = st.length,
        both = st.both,
        dir = st.dir,
        autoDir = st.templateFace and D8BA.DirName(st.templateFace) or nil,
        turns = st.turns,
        a = st.a,
        b = st.b,
        size = size,
        template = st.templateName and D8BA.PrettyName(st.templateName) or nil,
        problem = (not act) and err or nil,
        canUndo = st.canUndo,
        available = st.available,
        creative = st.creative,
        keys = keyHints(),
        limits = limits(),
    })
end

local function changed()
    st.preview = nil
    drawPreview()
    sendState(true)
    previewAt = GetGameTimer() + 350
end

local function aim()
    local aimFn = rawget(_G, 'GetAimTarget')
    if type(aimFn) ~= 'function' then return nil end
    local ok, hit = pcall(aimFn, tonumber(Config and Config.AimDistance) or 8.0)
    if not ok or type(hit) ~= 'table' or hit.kind ~= 'block' then return nil end
    local bp = hit.blockPos or hit.pos
    if not bp then return nil end
    local pos = { x = math.floor(bp.x), y = math.floor(bp.y), z = math.floor(bp.z) }
    return pos, hit.name or hit.block, D8BA.FaceDir(hit.pos, pos)
end

-- =============================================================================
-- Actions
-- =============================================================================
local function setBuildMode(on)
    st.buildMode = on == true
    changed()
end

local function setCorner(which)
    local pos = aim()
    if not pos then
        localNotify('Look at a block.', 'info')
        return
    end
    st.buildMode = true
    st[which] = pos
    localNotify(('Corner %s: %d, %d, %d'):format(which == 'a' and 'A' or 'B', pos.x, pos.y, pos.z), 'info')
    changed()
end

local function pick()
    local pos, name, face = aim()
    if not pos then
        localNotify('Look at a block.', 'info')
        return
    end
    st.buildMode = true
    st.template = pos
    st.templateName = name
    st.templateFace = face
    localNotify(('Picked %s (%s face)'):format(D8BA.PrettyName(name), D8BA.DirName(face)), 'info')
    changed()
end

local function apply()
    local raw = currentAction()
    local act, err = D8BA.ParseAction(raw)
    if not act then
        localNotify('Cannot build: ' .. tostring(err), 'error')
        return
    end
    TriggerServerEvent('d8-buildassist:apply', raw)
end

local function undo()
    TriggerServerEvent('d8-buildassist:undo')
end

local function openPanel()
    st.panelOpen = true
    st.buildMode = true
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'open' })
    changed()
end

local function closePanel()
    if not st.panelOpen then return end
    st.panelOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'close' })
    sendState()
end

-- A restart while the panel is open must not leave the cursor stuck on screen.
AddEventHandler('onClientResourceStop', function(name)
    if name == GetCurrentResourceName() and st.panelOpen then
        st.panelOpen = false
        SetNuiFocus(false, false)
    end
end)

-- Another page took the cursor (a phone opened with the same key, then closed): without the cursor nobody can click
-- this panel's ESC any more, so it closes itself instead of staying on screen.
CreateThread(function()
    local lost = 0
    while true do
        Wait(250)
        if st.panelOpen and not IsNuiFocused() then
            lost = lost + 1
            if lost >= 2 then lost = 0; closePanel() end
        else
            lost = 0
        end
    end
end)

local function togglePanel()
    if st.panelOpen then closePanel() else openPanel() end
end

-- =============================================================================
-- Server answers
-- =============================================================================
RegisterNetEvent('d8-buildassist:preview', function(data)
    if type(data) ~= 'table' then return end
    st.preview = data
    SendNUIMessage({ type = 'preview', data = data })
end)

RegisterNetEvent('d8-buildassist:result', function(data)
    if type(data) ~= 'table' then return end
    st.canUndo = data.canUndo == true
    sendState()
    previewAt = GetGameTimer() + 250
end)

RegisterNetEvent('d8-buildassist:hello', function(data)
    if type(data) ~= 'table' then return end
    st.available = data.available ~= false
    st.creative = data.creative == true
    sendState()
end)

CreateThread(function()
    while true do
        Wait(100)
        if previewAt and GetGameTimer() >= previewAt then
            previewAt = nil
            if st.buildMode then
                local raw = currentAction()
                local act, err = D8BA.ParseAction(raw)
                if act then
                    TriggerServerEvent('d8-buildassist:preview', raw)
                else
                    SendNUIMessage({ type = 'preview', data = { ok = false, reason = err } })
                end
            end
        end
    end
end)

-- =============================================================================
-- Panel callbacks
-- =============================================================================
RegisterNUICallback('set', function(data, cb)
    cb({ ok = true })
    if type(data) ~= 'table' then return end
    if type(data.mode) == 'string' then
        for _, m in ipairs(D8BA.Modes) do
            if m == data.mode then st.mode = m end
        end
    end
    if data.length ~= nil then
        st.length = math.floor(D8BA.Clamp(data.length, 1, tonumber(Config and Config.MaxLine) or 16))
    end
    if data.both ~= nil then st.both = data.both == true end
    if type(data.dir) == 'string' and (data.dir == 'auto' or D8BA.Dirs[data.dir]) then st.dir = data.dir end
    if data.turns ~= nil then st.turns = math.floor(D8BA.Clamp(data.turns, 1, 3)) end
    changed()
end)

RegisterNUICallback('apply', function(_, cb)
    cb({ ok = true })
    apply()
end)

RegisterNUICallback('undo', function(_, cb)
    cb({ ok = true })
    undo()
end)

RegisterNUICallback('clear', function(_, cb)
    cb({ ok = true })
    st.a, st.b, st.template, st.templateName, st.templateFace = nil, nil, nil, nil, nil
    changed()
end)

RegisterNUICallback('buildMode', function(data, cb)
    cb({ ok = true })
    setBuildMode(type(data) == 'table' and data.on == true)
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
    closePanel()
end)

-- =============================================================================
-- Commands and keys
-- =============================================================================
local cmd = (Config and Config.Command) or 'build'

RegisterCommand(cmd, function(_, args)
    local sub = args and args[1] and args[1]:lower() or ''
    if sub == 'off' then
        closePanel()
        setBuildMode(false)
        localNotify('Build mode off.', 'info')
    elseif sub == 'on' then
        setBuildMode(true)
    else
        togglePanel()
    end
end, false)

RegisterCommand(cmd .. 'apply', function() apply() end, false)
RegisterCommand(cmd .. 'undo', function() undo() end, false)
RegisterCommand(cmd .. 'pick', function() pick() end, false)
RegisterCommand(cmd .. 'corner1', function() setCorner('a') end, false)
RegisterCommand(cmd .. 'corner2', function() setCorner('b') end, false)

RegisterCommand('+d8_build_panel', function() togglePanel() end, false)
-- Corner and pick keys only do something in build mode (P and the brackets are free for other resources otherwise).
RegisterCommand('+d8_build_a', function() if st.buildMode and not IsNuiFocused() then setCorner('a') end end, false)
RegisterCommand('+d8_build_b', function() if st.buildMode and not IsNuiFocused() then setCorner('b') end end, false)
RegisterCommand('+d8_build_pick', function() if st.buildMode and not IsNuiFocused() then pick() end end, false)
RegisterCommand('+d8_build_apply', function() if st.buildMode then apply() end end, false)
RegisterCommand('+d8_build_undo', function() undo() end, false)

local function mapKey(command, label, key)
    if type(key) == 'string' and key ~= '' then
        RegisterKeyMapping(command, label, 'keyboard', key)
    end
end

mapKey('+d8_build_panel', 'Build assist: panel', (Config and Config.PanelKey) or 'K')
mapKey('+d8_build_a', 'Build assist: selection corner A', (Config and Config.CornerAKey) or '[')
mapKey('+d8_build_b', 'Build assist: selection corner B', (Config and Config.CornerBKey) or ']')
mapKey('+d8_build_pick', 'Build assist: pick the block to repeat or fill with', (Config and Config.PickKey) or 'P')
mapKey('+d8_build_apply', 'Build assist: apply', Config and Config.ApplyKey)
mapKey('+d8_build_undo', 'Build assist: undo', Config and Config.UndoKey)

CreateThread(function()
    Wait(1500)
    boxes()
    TriggerServerEvent('d8-buildassist:hello')
    sendState()
end)

exports('GetSelection', function()
    return { a = st.a, b = st.b, template = st.template, mode = st.mode }
end)

-- For films and showcases (d8-tour): SetSpotlight({ place = 'center' | 'lift' | 'frame', scale = 2,
-- safe = { top = 0.12, bottom = 0.12, side = 0.04 }, by = 'd8-tour' }) shows this screen in the middle of the picture
-- and larger (center), above the bottom of the safe frame (lift), or a full-screen page inside it (frame); the parts are
-- of the screen. SetSpotlight(nil) puts it back. Nothing is saved, and it ends by itself when the resource `by` stops.
local spotlightBy = nil
exports('SetSpotlight', function(opts)
    if type(opts) ~= 'table' then opts = nil end
    spotlightBy = opts and opts.by or nil
    SendNUIMessage({ type = 'spotlight', opts = opts or false })
end)
AddEventHandler('onClientResourceStop', function(name)
    if spotlightBy ~= nil and name == spotlightBy then
        spotlightBy = nil
        SendNUIMessage({ type = 'spotlight', opts = false })
    end
end)
