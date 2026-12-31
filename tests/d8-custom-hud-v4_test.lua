-- Unit tests for d8-custom-hud-v4 (shared theme, quality colours, content XML patches, server conflict guard, client screens).

local root = arg[0]:match('^(.*)/tests/') or '.'
local resDir = root .. '/resources/d8-custom-hud-v4'

local passed, failed = 0, 0
local function check(cond, name)
    if cond then
        passed = passed + 1
    else
        failed = failed + 1
        io.stderr:write('FAIL: ' .. name .. '\n')
    end
end

local function makeEnv(extra)
    local env = {
        pairs = pairs, ipairs = ipairs, type = type, tonumber = tonumber, tostring = tostring,
        string = string, table = table, math = math, pcall = pcall, error = error,
        rawget = rawget, rawset = rawset, print = function() end,
    }
    if extra then
        for k, v in pairs(extra) do env[k] = v end
    end
    env._G = env
    return env
end

local function loadIn(path, env)
    local fn, err = loadfile(path)
    if not fn then error(err) end
    setfenv(fn, env)
    return fn()
end

-- 1. Shared theme, quality colours and config resolver
do
    local env = makeEnv()
    loadIn(resDir .. '/shared/theme.lua', env)
    loadIn(resDir .. '/config.default.lua', env)

    local names = env.D8CustomHudV4.GetPresetNames()
    check(#names == 6, 'has 6 built-in v4 presets')
    check(names[1] == 'horizon', 'default v4 preset is horizon')

    local cfg = env.D8CustomHudV4.ResolveConfig(env.Config, true)
    check(cfg.theme == 'horizon', 'resolves default horizon theme')
    check(cfg.animations == true, 'animations enabled by default')
    check(cfg.themeQualityColors == true, 'quality tier theming enabled by default')
    check(cfg.qualityColors[1] == '#f0f2f5' and cfg.qualityColors[6] == '#ff2a3c', 'resolves crisp v4 quality colours')
    check(cfg.widgets.Toolbelt == true, 'custom toolbelt enabled by default')
    check(cfg.widgets.VehicleHud == true, 'vehicle HUD enabled by default')
    check(cfg.widgets.InteractionPrompt == true, 'custom interaction prompt enabled by default')
    check(cfg.widgets.Notifications == true, 'custom notifications enabled by default')
    check(cfg.widgets.CustomChat == true, 'custom chat enabled by default')
    check(cfg.hideVersion == true, 'hides vanilla version stamp by default')

    local hasV1, hasV2, hasV3 = false, false, false
    for _, o in ipairs(cfg.otherHudResources) do
        if o == 'd8-custom-hud-v1' then hasV1 = true end
        if o == 'd8-custom-hud-v2' then hasV2 = true end
        if o == 'd8-custom-hud-v3' then hasV3 = true end
    end
    check(hasV1 and hasV2 and hasV3, 'conflict list protects against v1, v2 and v3')

    local custom = env.D8CustomHudV4.ResolveConfig({
        Theme = 'crimson',
        Colors = { Accent = '#00e5ff' },
        SpeedUnit = 'mph',
        Animations = false,
        QualityColors = { [2] = '#11ff22' },
    }, true)
    check(custom.palette.accent == '#00e5ff', 'hex override applies')
    check(custom.speedUnit == 'mph', 'speed unit override works')
    check(custom.animations == false, 'animations toggle works')
    check(custom.qualityColors[2] == '#11ff22', 'custom quality colour override works')
end

-- 2. Content XML patches (styles.xml + qualityinfo.xml) and conflict skip
do
    local patches = {}
    local env = makeEnv({
        ResourceStarted = function() return false end,
        PatchXml = function(file, op, xpath, val)
            patches[#patches + 1] = { file = file, op = op, xpath = xpath, val = val }
        end,
    })
    loadIn(resDir .. '/shared/theme.lua', env)
    loadIn(resDir .. '/config.default.lua', env)
    loadIn(resDir .. '/content/theme.lua', env)

    local stylesCount, qualCount = 0, 0
    for _, p in ipairs(patches) do
        if p.file == 'XUi_Common/styles.xml' then stylesCount = stylesCount + 1 end
        if p.file == 'qualityinfo.xml' then qualCount = qualCount + 1 end
    end
    check(stylesCount >= 15, 'patches vanilla XUi_Common/styles.xml')
    check(qualCount == 7, 'patches all 7 qualityinfo.xml tiers (0..6)')

    local skipped = {}
    local envConflict = makeEnv({
        ResourceStarted = function(name) return name == 'd8-custom-hud-v1' end,
        PatchXml = function(file) skipped[#skipped + 1] = file end,
    })
    loadIn(resDir .. '/shared/theme.lua', envConflict)
    loadIn(resDir .. '/config.default.lua', envConflict)
    loadIn(resDir .. '/content/theme.lua', envConflict)
    check(#skipped == 0, 'skips XML patches when another HUD version is started')
end

-- 3. Server conflict guard
do
    local sent = {}
    local netHandlers, expMap = {}, {}
    local running = { ['d8-custom-hud-v2'] = 'started' }
    local env = makeEnv({
        GetCurrentResourceName = function() return 'd8-custom-hud-v4' end,
        GetResourceState = function(n) return running[n] or 'stopped' end,
        RegisterNetEvent = function(n, fn) netHandlers[n] = fn end,
        AddEventHandler = function() end,
        TriggerClientEvent = function(ev, target, payload) sent[#sent + 1] = { ev = ev, target = target, payload = payload } end,
        exports = function(n, fn) expMap[n] = fn end,
    })
    loadIn(resDir .. '/shared/theme.lua', env)
    loadIn(resDir .. '/config.default.lua', env)
    loadIn(resDir .. '/server/main.lua', env)

    check(expMap.IsActive() == false, 'server IsActive false when v2 runs')
    env.source = 7
    netHandlers['d8-custom-hud-v4:hello']()
    check(#sent == 1 and sent[1].payload.active == false and sent[1].payload.conflict == 'd8-custom-hud-v2', 'sends inactive conflict init')
end

-- 4. Client full-screen replacement & d8-chat / d8-map coordination
do
    local hiddenAll = nil
    local compState = {}
    local nuiMsgs = {}
    local handlers, cbs, cmds, focusState = {}, {}, {}, { false, false }
    local env = makeEnv({
        GetCurrentResourceName = function() return 'd8-custom-hud-v4' end,
        GetResourceState = function(n) return n == 'd8-chat' and 'stopped' or 'stopped' end,
        SetHudHidden = function(h) hiddenAll = h end,
        SetHudComponentVisible = function(c, v) compState[c] = v end,
        SetNuiStats = function() end,
        SetNuiLocation = function() end,
        SetNuiFocus = function(f, c) focusState = { f, c } end,
        SendNUIMessage = function(m) nuiMsgs[#nuiMsgs + 1] = m end,
        SendChatLine = function(t) nuiMsgs[#nuiMsgs + 1] = { type = '__chatSent', text = t } end,
        RegisterNUICallback = function(n, fn) cbs[n] = fn end,
        RegisterNetEvent = function(n, fn) handlers[n] = fn end,
        AddEventHandler = function(n, fn) handlers[n] = fn end,
        TriggerEvent = function() end,
        TriggerServerEvent = function() end,
        RegisterCommand = function(n, fn) cmds[n] = fn end,
        RegisterKeyMapping = function() end,
        RegisterClientSettings = function() end,
        GetClientSetting = function(_, def) return def end,
        GetActiveItemState = function() return nil end,
        GetToolbelt = function() return { size = 10, selected = 1, slots = {} } end,
        GetPlayerBuffs = function() return {} end,
        GetActionTimer = function() return nil end,
        GetShownInteractions = function() return {} end,
        GetVoiceState = function() return { available = true, talking = false } end,
        GetPlayerVehicle = function() return { speed = 5.5, maxSpeed = 14, fuel = 90, maxFuel = 100, health = 800, maxHealth = 1000, headlightsOn = true } end,
        GetItemInfo = function() return { label = 'Wood', icon = 'resourceWood' } end,
        PlayerPedId = function() return 42 end,
        CreateThread = function() end,
        exports = function() end,
    })
    loadIn(resDir .. '/shared/theme.lua', env)
    loadIn(resDir .. '/config.default.lua', env)
    loadIn(resDir .. '/client/main.lua', env)

    check(hiddenAll == true, 'client hides vanilla HUD on start')
    check(compState.toolbelt == false, 'client hides vanilla toolbelt')
    check(compState.interactionPrompt == false, 'client hides vanilla interactionPrompt')
    check(compState.notifications == false, 'client hides vanilla notifications')
    check(compState.chat == false, 'client hides vanilla chat when d8-chat is not running')
    check(compState.version == false, 'client hides vanilla version stamp')

    cbs.ready({}, function() end)
    handlers.interactionShown('test:1', 'Hold [E] to interact', 800)
    handlers.notifyReceived('Supply drop inbound', { title = 'Alert', type = 'warning', seconds = 5 })
    handlers.itemPickedUp('resourceWood', 25, 0)
    handlers.localPlayerHit({ entityId = 9, entityClass = 'zombieBikerFeral', damage = 64, headshot = true, killed = false })

    local seen = {}
    for _, m in ipairs(nuiMsgs) do seen[m.type] = true end
    check(seen.config and seen.vehicle and seen.interactionShown and seen.notify and seen.pickup and seen.hitmarker, 'dispatches config, vehicle, prompt, toast, pickup and combat hit to NUI')

    cmds.d8_custom_hud_v4_chat()
    check(focusState[1] == true, 'chat keybind opens NUI focus')
    cbs.chatSubmit({ text = 'hello survivors' }, function() end)
    check(focusState[1] == false, 'chat submit releases NUI focus')

    handlers.onClientResourceStop('d8-custom-hud-v4')
    check(hiddenAll == false and compState.interactionPrompt == true and compState.notifications == true and compState.chat == true, 'restores all vanilla HUD parts on stop')
end

print(string.format('d8-custom-hud-v4_test: %d passed, %d failed', passed, failed))
if failed > 0 then os.exit(1) end
