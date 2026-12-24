-- d8-alwaysnight server: holds the world at night and darkens every player's sky. Nothing runs on a timer: the sky is
-- set at the start, on a command or an export, and when d8-sleep starts. The core sends it to players who join and
-- takes it away when this resource stops.
--
-- Held night (SetAtmosphereOverrides allTime, Day8Core 0.7.241+): the game's own all-night switch. Zombies move, sense
-- and spawn as at night; the sun and moon stay at midnight. The clock runs on, so days count, traders open and close,
-- quests and timers go on, and the blood moon comes on its day (and still shows red).

local T = Config.Texts or {}
local KVP_ON, KVP_LEVEL = 'on', 'level'

local on = Config.Enabled ~= false
local level = Config.Level or 'night'
local held = false      -- the core holds the night (it knows allTime)
local probed = false
local warned = false

do
    local saved = GetResourceKvp(KVP_ON)
    if saved == 'yes' then on = true elseif saved == 'no' then on = false end
    local lv = GetResourceKvp(KVP_LEVEL)
    if lv and Config.Darkness and Config.Darkness[lv] then level = lv end
end

local function text(key, values) return D8Night.Fill(T[key] or key, values) end

local function reply(src, msg, kind)
    if src and src > 0 then Notify(src, msg, { type = kind or 'info', seconds = 5 }) else print('[d8-alwaysnight] ' .. msg) end
end

local function callSleep(fn, ...)
    local name = Config.SleepResource or 'd8-sleep'
    if GetResourceState(name) ~= 'started' then return false end
    local e = exports[name]
    return pcall(e[fn], e, ...)
end

local function tellSleep()
    if on and Config.BlockSleep ~= false then
        callSleep('BlockSkip', 'd8-alwaysnight', text('NoSkip'))
    else
        callSleep('UnblockSkip', 'd8-alwaysnight')
    end
end

local function apply()
    if not on then
        ClearAtmosphereOverrides()
        return
    end
    local hold = Config.HoldNight ~= false
    if hold and not probed then
        -- allTime alone is refused (false) by a core that does not know it.
        probed = true
        held = SetAtmosphereOverrides({ allTime = 'night' }) == true
    end
    if hold and not held and not warned then
        warned = true
        print(text('OldCore'))
    end
    local opts = D8Night.Atmosphere(Config.Darkness and Config.Darkness[level], hold and held)
    if next(opts) then SetAtmosphereOverrides(opts) else ClearAtmosphereOverrides() end
end

local function changed()
    apply()
    tellSleep()
    TriggerEvent('d8-alwaysnight:changed', on, level, on and held)
end

local function setOn(v)
    v = v and true or false
    if v == on then return false end
    on = v
    SetResourceKvp(KVP_ON, on and 'yes' or 'no')
    changed()
    return true
end

local function setLevel(name)
    if not (Config.Darkness and Config.Darkness[name]) then return false end
    level = name
    SetResourceKvp(KVP_LEVEL, name)
    changed()
    return true
end

AddEventHandler('onResourceStart', function(name)
    if name == (Config.SleepResource or 'd8-sleep') then tellSleep() end
end)

if Config.Command then
    RegisterCommand(Config.Command, function(src, args)
        if src > 0 and not IsPlayerAceAllowed(src, Config.Ace or 'd8alwaysnight.admin') then
            return reply(src, text('NoAce'), 'error')
        end
        local a = args and args[1] and tostring(args[1]):lower() or ''
        if a == 'on' then
            setOn(true); reply(src, text('On', { level = level }))
        elseif a == 'off' then
            setOn(false); reply(src, text('Off'))
        elseif a ~= '' and Config.Darkness and Config.Darkness[a] then
            setLevel(a); reply(src, on and text('On', { level = a }) or text('Level', { level = a }))
        elseif a ~= '' then
            reply(src, text('UnknownLevel', { level = a }), 'error')
        else
            reply(src, text('Usage', { command = Config.Command, levels = table.concat(D8Night.Levels(Config.Darkness), ' | ') }))
        end
    end, { help = 'Always night: on, off or a darkness level' })
end

exports('IsActive', function() return on end)
exports('IsNightHeld', function() return on and held end)
exports('Enable', function(v) return setOn(v ~= false) end)
exports('SetLevel', function(name) return setLevel(tostring(name)) end)
exports('GetLevel', function() return level end)
exports('GetLevels', function() return D8Night.Levels(Config.Darkness) end)

apply()
tellSleep()
