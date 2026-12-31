-- Automated tests for d8-custom-hud: shared theme resolver, content XUi patches,
-- server conflict guard and client HUD lifecycle.
-- Run from the repository root:
--   luajit tests/d8-custom-hud_test.lua

local R = 'resources/d8-custom-hud-v1/'
local passed, failed = 0, 0

local function check(ok, label)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        io.write('FAIL: ' .. label .. '\n')
    end
end

local function loadInto(env, path)
    local chunk = assert(loadfile(R .. path))
    setfenv(chunk, env)
    return chunk()
end

-- ---- 1. Shared theme presets, colour parser & config resolution ----
do
    local env = setmetatable({}, { __index = _G })
    loadInto(env, 'shared/theme.lua')
    local T = env.D8CustomHud

    local names = T.GetPresetNames()
    check(#names == 6, 'six built-in colour presets')
    for _, n in ipairs(names) do
        local p = T.GetPreset(n)
        check(p and p.id == n and T.ParseColor(p.accent) ~= nil, 'preset ' .. n .. ' has valid accent')
        check(T.ParseColor(p.health) ~= nil and T.ParseColor(p.stamina) ~= nil, 'preset ' .. n .. ' has health & stamina')
    end

    local r, g, b = T.ParseColor('#ff8800')
    check(r == 255 and g == 136 and b == 0, 'parse 6-digit hex')
    r, g, b = T.ParseColor('#0f8')
    check(r == 0 and g == 255 and b == 136, 'parse 3-digit hex')
    r, g, b = T.ParseColor('12, 34, 56')
    check(r == 12 and g == 34 and b == 56, 'parse R,G,B string')
    check(T.ParseColor('not-a-color') == nil, 'reject invalid colour')
    check(T.ParseColor('300,0,0') == nil, 'reject out-of-range RGB')
    check(T.ToRgbaString('#d98a2b', 200) == '217,138,43,200', 'format XUi RGBA string')

    -- Custom accent auto-derives bright/dim/border when not explicitly overridden
    local pal = T.ResolvePalette('steel', { Accent = '#00cc88' }, true)
    check(pal.accent == '#00cc88', 'override Accent applied')
    check(pal.accentBright ~= T.GetPreset('steel').accentBright, 'AccentBright derived from Accent')
    check(pal.border ~= T.GetPreset('steel').border, 'Border derived from Accent')

    -- Strict mode rejects unknown theme and bad hex
    local okBadTheme = pcall(T.ResolvePalette, 'neon_invalid', nil, true)
    check(not okBadTheme, 'strict mode rejects unknown Theme')
    local okBadHex = pcall(T.ResolvePalette, 'amber', { Health = 'nope' }, true)
    check(not okBadHex, 'strict mode rejects invalid hex override')

    -- Config resolution clamps values and drops vanilla toolbelt when custom toolbelt is on
    local resolved = T.ResolveConfig({
        Mode = 'hud',
        Theme = 'blood-red',
        Scale = 9.0,
        Opacity = 0.1,
        ClockFormat = 12,
        TemperatureUnit = 'f',
        Widgets = { Toolbelt = true },
        KeepVanilla = { 'toolbelt', 'questTracker' },
    }, true)
    check(resolved.theme == 'blood_red', 'normalizes blood-red -> blood_red')
    check(resolved.scale == 1.40, 'clamps Scale upper bound')
    check(resolved.opacity == 0.40, 'clamps Opacity lower bound')
    check(resolved.clockFormat == 12 and resolved.temperatureUnit == 'F', 'clock 12h and Fahrenheit')
    check(#resolved.keepVanilla == 1 and resolved.keepVanilla[1] == 'questTracker', 'removes vanilla toolbelt when custom Toolbelt enabled')
end

-- ---- 2. Content script (XUi PatchXml & conflict guard) ----
local function runContent(overrides, started)
    local env = setmetatable({}, { __index = _G })
    local patches, printed = {}, {}
    env.PatchXml = function(file, op, xpath, value)
        patches[#patches + 1] = { file = file, op = op, xpath = xpath, value = value }
    end
    env.ResourceStarted = function(name) return started and started[name] == true or false end
    env.print = function(s) printed[#printed + 1] = s end
    loadInto(env, 'config.default.lua')
    for k, v in pairs(overrides or {}) do env.Config[k] = v end
    loadInto(env, 'shared/theme.lua')
    local ok, err = pcall(loadInto, env, 'content/theme.lua')
    return { ok = ok, err = err, patches = patches, printed = printed }
end

do
    local out = runContent()
    check(out.ok, 'content/theme.lua runs with default config: ' .. tostring(out.err))
    check(#out.patches == 19, 'default hud+ThemeMenus emits 19 XUi_Common/styles.xml patches (' .. #out.patches .. ')')
    local stylesCount, winCount = 0, 0
    for _, p in ipairs(out.patches) do
        if p.file == 'XUi_Common/styles.xml' then stylesCount = stylesCount + 1 end
        if p.file == 'XUi_InGame/windows.xml' then winCount = winCount + 1 end
    end
    check(stylesCount == 19 and winCount == 0, 'hud mode only patches XUi_Common/styles.xml')

    local van = runContent({ Mode = 'vanilla', Theme = 'violet' })
    check(van.ok and #van.patches == 25, 'vanilla mode patches styles.xml + 6 HUD bars/compass in windows.xml (' .. #van.patches .. ')')

    local noMenu = runContent({ ThemeMenus = false })
    check(noMenu.ok and #noMenu.patches == 0, 'ThemeMenus = false emits zero XML patches in hud mode')

    local conflict = runContent(nil, { ['d8-hud'] = true })
    check(conflict.ok and #conflict.patches == 0 and #conflict.printed == 1, 'steps aside when d8-hud is started')

    local forced = runContent({ SkipWhenOtherHudRuns = false }, { ['d8-hud'] = true })
    check(forced.ok and #forced.patches == 19, 'SkipWhenOtherHudRuns = false overrides conflict guard')
end

-- ---- 3. Server conflict guard & exports ----
do
    local function runServer(states, overrides)
        local env = setmetatable({}, { __index = _G })
        env._G = env
        local netHandlers, evHandlers, sent, exported, printed = {}, {}, {}, {}, {}
        env.GetCurrentResourceName = function() return 'd8-custom-hud-v1' end
        env.GetResourceState = function(n) return (states and states[n]) or 'missing' end
        env.RegisterNetEvent = function(n, fn) netHandlers[n] = fn end
        env.AddEventHandler = function(n, fn) evHandlers[n] = fn end
        env.TriggerClientEvent = function(n, target, payload) sent[#sent + 1] = { name = n, target = target, payload = payload } end
        env.exports = function(n, fn) exported[n] = fn end
        env.print = function(s) printed[#printed + 1] = s end
        loadInto(env, 'config.default.lua')
        for k, v in pairs(overrides or {}) do env.Config[k] = v end
        loadInto(env, 'shared/theme.lua')
        loadInto(env, 'server/main.lua')
        return { env = env, net = netHandlers, ev = evHandlers, sent = sent, exports = exported, printed = printed }
    end

    local s1 = runServer({})
    check(s1.exports.IsActive() == true, 'server active when no other HUD runs')
    check(s1.exports.GetTheme().id == 'amber', 'server GetTheme returns amber by default')
    s1.env.source = 7
    s1.net['d8-custom-hud-v1:hello']()
    check(#s1.sent == 1 and s1.sent[1].target == 7 and s1.sent[1].payload.active == true, 'server sends active=true on hello')

    local s2 = runServer({ ['d8-hud'] = 'started' })
    check(s2.exports.IsActive() == false and #s2.printed == 1, 'server pauses when d8-hud is started')
    s2.ev.onResourceStop('d8-hud')
    check(s2.exports.IsActive() == true and s2.sent[#s2.sent].payload.active == true, 'server activates when d8-hud stops')
end

-- ---- 4. Client lifecycle, feeds, settings, commands & cleanup ----
do
    local function runClient(opts)
        opts = opts or {}
        local env = setmetatable({}, { __index = _G })
        env._G = env
        local nuiMsgs, nuiCbs, cmds, keymaps, evs, netEvs, hudParts, settingsStore, exported, notifies =
            {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
        local hudHidden, statsFeed, locFeed, registeredSettings = false, false, false, nil

        env.GetCurrentResourceName = function() return 'd8-custom-hud-v1' end
        env.SetHudHidden = function(h) hudHidden = h end
        env.SetHudComponentVisible = function(p, v) hudParts[p] = v end
        if opts.modernFeeds ~= false then
            env.SetNuiStats = function(on) statsFeed = on end
            env.SetNuiLocation = function(on) locFeed = on end
        end
        env.GetPlayerStats = function() return { health = 90, maxHealth = 100 } end
        env.GetActiveItemState = function() return { name = 'gunPistol', kind = 'gun', loadedAmmo = 12, magazineSize = 15, reserveAmmo = 60 } end
        env.GetPlayerBuffs = function() return {} end
        env.GetActionTimer = function() return nil end
        env.GetClientSetting = function(k, def) if settingsStore[k] ~= nil then return settingsStore[k] end return def end
        env.SetClientSetting = function(k, v) settingsStore[k] = v end
        env.RegisterClientSettings = function(schema) registeredSettings = schema return true end
        env.SendNUIMessage = function(m) nuiMsgs[#nuiMsgs + 1] = m end
        env.RegisterNUICallback = function(n, fn) nuiCbs[n] = fn end
        env.RegisterCommand = function(n, fn) cmds[n] = fn end
        env.RegisterKeyMapping = function(cmd, desc, mapper, key) keymaps[cmd] = { desc = desc, mapper = mapper, key = key } end
        env.AddEventHandler = function(n, fn) evs[n] = fn end
        env.RegisterNetEvent = function(n, fn) netEvs[n] = fn end
        env.TriggerServerEvent = function() end
        env.TriggerEvent = function(n, ...) end
        env.IsNuiFocused = function() return false end
        env.Notify = function(msg) notifies[#notifies + 1] = msg end
        env.exports = function(n, fn) exported[n] = fn end

        loadInto(env, 'config.default.lua')
        for k, v in pairs(opts.config or {}) do env.Config[k] = v end
        loadInto(env, 'shared/theme.lua')
        loadInto(env, 'client/main.lua')

        return {
            nuiMsgs = nuiMsgs, nuiCbs = nuiCbs, cmds = cmds, keymaps = keymaps,
            evs = evs, netEvs = netEvs, hudParts = hudParts, settingsStore = settingsStore,
            exports = exported, notifies = notifies,
            isHudHidden = function() return hudHidden end,
            isStatsFeed = function() return statsFeed end,
            isLocFeed = function() return locFeed end,
            registeredSettings = function() return registeredSettings end,
        }
    end

    local c = runClient()
    check(c.isHudHidden() == true, 'hides vanilla HUD on start')
    check(c.hudParts.toolbelt == false and c.hudParts.interactionPrompt == false and c.hudParts.notifications == false and c.hudParts.chat == false and c.hudParts.version == false and c.hudParts.questTracker == true and c.hudParts.party == true, 'replaces all HUD screens and keeps configured vanilla parts')
    check(c.registeredSettings() ~= nil, 'registers pause-menu client settings page')
    check(c.keymaps.d8_custom_hud_v1_toggle and c.keymaps.d8_custom_hud_v1_toggle.key == 'F6', 'registers F6 toggle keybind')

    local readyReply = nil
    c.nuiCbs.ready({}, function(r) readyReply = r end)
    check(readyReply and readyReply.ok == true, 'ready NUI callback replies ok')
    check(c.isStatsFeed() == true and c.isLocFeed() == true, 'enables SetNuiStats and SetNuiLocation on modern Day8Core')

    -- /hudv1 steel switches theme live
    c.cmds.hudv1(0, { 'steel' })
    check(c.settingsStore.theme == 'steel', '/hudv1 steel saves client preset')
    check(c.exports.GetActiveTheme().id == 'steel', 'GetActiveTheme reflects steel preset')

    -- /hudv1 #00ff88 sets custom accent
    c.cmds.hudv1(0, { '#00ff88' })
    check(c.exports.GetActiveTheme().accent == '#00ff88', '/hudv1 #00ff88 applies custom accent')

    -- /hudv1 reset restores server default
    c.cmds.hudv1(0, { 'reset' })
    check(c.exports.GetActiveTheme().id == 'amber', '/hudv1 reset restores server theme')

    -- d8-map coordination: opening d8-map hides HUD, closing restores it
    c.evs['d8-map:opened']()
    check(c.nuiMsgs[#c.nuiMsgs].type == 'visibility' and c.nuiMsgs[#c.nuiMsgs].visible == false, 'd8-map:opened hides HUD cleanly')
    c.evs['d8-map:closed']()
    check(c.nuiMsgs[#c.nuiMsgs].type == 'visibility' and c.nuiMsgs[#c.nuiMsgs].visible == true, 'd8-map:closed restores HUD cleanly')

    -- Server conflict pauses client HUD and restores vanilla HUD
    c.netEvs['d8-custom-hud-v1:init']({ active = false, conflict = 'd8-custom-hud-v2' })
    check(c.isHudHidden() == false and c.isStatsFeed() == false, 'server conflict restores vanilla HUD and stops feeds')

    -- Resource stop restores vanilla HUD
    c.netEvs['d8-custom-hud-v1:init']({ active = true })
    check(c.isHudHidden() == true, 're-enables HUD when conflict clears')
    c.evs.onClientResourceStop('d8-custom-hud-v1')
    check(c.isHudHidden() == false and c.isStatsFeed() == false, 'onClientResourceStop restores vanilla HUD and stops feeds')

    -- Older Day8Core (0.7.214 without SetNuiStats/SetNuiLocation) falls back to events
    local old = runClient({ modernFeeds = false })
    check(type(old.evs.playerStatsChanged) == 'function' and type(old.evs.playerLocationChanged) == 'function',
        'falls back to playerStatsChanged/playerLocationChanged on 0.7.214')

    -- Locked server config blocks player overrides
    local locked = runClient({ config = { AllowPlayerOverrides = false } })
    check(locked.registeredSettings() == nil, 'AllowPlayerOverrides=false skips RegisterClientSettings')
    locked.cmds.hudv1(0, { 'violet' })
    check(locked.exports.GetActiveTheme().id == 'amber' and #locked.notifies == 1, 'locked server rejects /hudv1 preset switch')
end

io.write(string.format('d8-custom-hud_test: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
