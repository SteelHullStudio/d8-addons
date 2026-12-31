-- Automated tests for d8-custom-hud-v2 (Glass-Tech Dock) and d8-custom-hud-v3 (Military Field Ops):
-- shared theme presets, XUi content patches, mutual conflict guard (v1/v2/v3), server & client lifecycles.
-- Run from the repository root:
--   luajit tests/d8-custom-hud-v2_v3_test.lua

local passed, failed = 0, 0
local function check(ok, label)
    if ok then passed = passed + 1 else failed = failed + 1; io.write('FAIL: ' .. label .. '\n') end
end

local function loadInto(env, res, path)
    local chunk = assert(loadfile('resources/' .. res .. '/' .. path))
    setfenv(chunk, env)
    return chunk()
end

local SPECS = {
    {
        res = 'd8-custom-hud-v2',
        global = 'D8CustomHudV2',
        defaultTheme = 'arctic',
        altTheme = 'emerald',
        cmd = 'hudv2',
        keyCmd = 'd8_custom_hud_v2_toggle',
        otherVer = 'd8-custom-hud-v1',
    },
    {
        res = 'd8-custom-hud-v3',
        global = 'D8CustomHudV3',
        defaultTheme = 'phosphor',
        altTheme = 'hazard',
        cmd = 'hudv3',
        keyCmd = 'd8_custom_hud_v3_toggle',
        otherVer = 'd8-custom-hud-v2',
    },
}

for _, spec in ipairs(SPECS) do
    local res = spec.res

    -- 1. Theme & config
    do
        local env = setmetatable({}, { __index = _G })
        env._G = env
        loadInto(env, res, 'shared/theme.lua')
        local T = env[spec.global]
        local names = T.GetPresetNames()
        check(#names == 6, res .. ': six presets')
        for _, n in ipairs(names) do
            local p = T.GetPreset(n)
            check(p and T.ParseColor(p.accent) ~= nil, res .. ': preset ' .. n .. ' valid')
        end
        local pal = T.ResolvePalette(spec.altTheme, { Accent = '#11ee99' }, true)
        check(pal.accent == '#11ee99', res .. ': custom hex override')
        check(not pcall(T.ResolvePalette, 'unknown_preset', nil, true), res .. ': strict rejects unknown preset')
    end

    -- 2. Content script + mutual conflict guard
    do
        local function runContent(overrides, started)
            local env = setmetatable({}, { __index = _G })
            env._G = env
            local patches, printed = {}, {}
            env.PatchXml = function(f, op, xp, v) patches[#patches + 1] = { f = f, op = op, xp = xp, v = v } end
            env.ResourceStarted = function(n) return started and started[n] == true or false end
            env.print = function(s) printed[#printed + 1] = s end
            loadInto(env, res, 'config.default.lua')
            for k, v in pairs(overrides or {}) do env.Config[k] = v end
            loadInto(env, res, 'shared/theme.lua')
            local ok, err = pcall(loadInto, env, res, 'content/theme.lua')
            return { ok = ok, err = err, patches = patches, printed = printed }
        end

        local o = runContent()
        check(o.ok and #o.patches == 19, res .. ': default emits 19 styles.xml patches (' .. #o.patches .. ')')
        local van = runContent({ Mode = 'vanilla' })
        check(van.ok and #van.patches == 25, res .. ': vanilla mode emits 25 patches')
        local clash = runContent(nil, { [spec.otherVer] = true })
        check(clash.ok and #clash.patches == 0 and #clash.printed == 1, res .. ': steps aside when ' .. spec.otherVer .. ' runs')
    end

    -- 3. Server conflict guard & exports
    do
        local env = setmetatable({}, { __index = _G })
        env._G = env
        local net, ev, sent, ex = {}, {}, {}, {}
        env.GetCurrentResourceName = function() return res end
        env.GetResourceState = function(n) return n == spec.otherVer and 'started' or 'missing' end
        env.RegisterNetEvent = function(n, fn) net[n] = fn end
        env.AddEventHandler = function(n, fn) ev[n] = fn end
        env.TriggerClientEvent = function(n, t, p) sent[#sent + 1] = { n = n, t = t, p = p } end
        env.exports = function(n, fn) ex[n] = fn end
        env.print = function() end
        loadInto(env, res, 'config.default.lua')
        loadInto(env, res, 'shared/theme.lua')
        loadInto(env, res, 'server/main.lua')
        check(ex.IsActive() == false, res .. ': server pauses when ' .. spec.otherVer .. ' runs')
        check(ex.GetTheme().id == spec.defaultTheme, res .. ': server default theme is ' .. spec.defaultTheme)
        ev.onResourceStop(spec.otherVer)
        check(ex.IsActive() == true and sent[#sent].p.active == true, res .. ': server activates after ' .. spec.otherVer .. ' stops')
    end

    -- 4. Client lifecycle, command, d8-map sync & cleanup
    do
        local env = setmetatable({}, { __index = _G })
        env._G = env
        local nui, cbs, cmds, keys, evs, nets, store, ex, triggers = {}, {}, {}, {}, {}, {}, {}, {}, {}
        local hidden, feedS, feedL = false, false, false
        env.GetCurrentResourceName = function() return res end
        env.SetHudHidden = function(h) hidden = h end
        env.SetHudComponentVisible = function() end
        env.SetNuiStats = function(on) feedS = on end
        env.SetNuiLocation = function(on) feedL = on end
        env.GetPlayerStats = function() return { health = 95, maxHealth = 100 } end
        env.GetActiveItemState = function() return nil end
        env.GetPlayerBuffs = function() return {} end
        env.GetActionTimer = function() return nil end
        env.GetClientSetting = function(k, d) if store[k] ~= nil then return store[k] end return d end
        env.SetClientSetting = function(k, v) store[k] = v end
        env.RegisterClientSettings = function() return true end
        env.SendNUIMessage = function(m) nui[#nui + 1] = m end
        env.RegisterNUICallback = function(n, fn) cbs[n] = fn end
        env.RegisterCommand = function(n, fn) cmds[n] = fn end
        env.RegisterKeyMapping = function(c, d, m, k) keys[c] = k end
        env.AddEventHandler = function(n, fn) evs[n] = fn end
        env.RegisterNetEvent = function(n, fn) nets[n] = fn end
        env.TriggerServerEvent = function() end
        env.TriggerEvent = function(n, ...) triggers[#triggers + 1] = n end
        env.IsNuiFocused = function() return false end
        env.Notify = function() end
        env.exports = function(n, fn) ex[n] = fn end
        loadInto(env, res, 'config.default.lua')
        loadInto(env, res, 'shared/theme.lua')
        loadInto(env, res, 'client/main.lua')

        check(hidden == true, res .. ': hides vanilla HUD on start')
        check(keys[spec.keyCmd] == 'F6', res .. ': registers F6 keybind')
        cbs.ready({}, function() end)
        check(feedS and feedL, res .. ': activates NUI feeds on ready')
        cmds[spec.cmd](0, { spec.altTheme })
        check(ex.GetActiveTheme().id == spec.altTheme, res .. ': /' .. spec.cmd .. ' ' .. spec.altTheme .. ' switches theme')
        evs['d8-map:opened']()
        check(nui[#nui].type == 'visibility' and nui[#nui].visible == false, res .. ': hides when d8-map opens')
        evs['d8-map:closed']()
        check(nui[#nui].type == 'visibility' and nui[#nui].visible == true, res .. ': restores when d8-map closes')
        evs.onClientResourceStop(res)
        check(hidden == false and not feedS and not feedL, res .. ': restores vanilla HUD on stop')
    end
end

io.write(string.format('d8-custom-hud-v2_v3_test: %d passed, %d failed\n', passed, failed))
if failed > 0 then os.exit(1) end
