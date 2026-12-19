-- d8-concrete cure math: progress over in-game time with rain, stage damage and
-- the compact form entries are saved in. Pure Lua (no natives).

D8ConcreteCure = {}

--- Minutes since day 1, 00:00 from GetWorldTime()'s day, hour, minute.
function D8ConcreteCure.WorldMinutes(day, hour, minute)
    return ((tonumber(day) or 1) - 1) * 1440 + (tonumber(hour) or 0) * 60 + (tonumber(minute) or 0)
end

--- Adds the cure time since the entry was last looked at.
--- rainCounter: the biome's rain minutes counter now; exposed: open to the sky;
--- rate: cure speed while it rains (0..1). Returns the progress (0..1).
function D8ConcreteCure.Advance(e, now, rainCounter, exposed, rate)
    local elapsed = now - (e.last or now)
    if elapsed < 0 then elapsed = 0 end   -- time was set back: no cure, start counting again
    local rain = 0
    if exposed and rainCounter and e.r0 then
        rain = rainCounter - e.r0
        if rain < 0 then rain = 0 end
        if rain > elapsed then rain = elapsed end
    end
    local r = D8Concrete.Clamp(rate or 1, 0, 1)
    local effective = elapsed - rain * (1 - r)
    e.done = math.min(e.need, (e.done or 0) + effective)
    e.last = now
    if rainCounter then e.r0 = rainCounter end
    return D8ConcreteCure.Progress(e)
end

function D8ConcreteCure.Progress(e)
    if not e.need or e.need <= 0 then return 1 end
    return D8Concrete.Clamp((e.done or 0) / e.need, 0, 1)
end

--- In-game minute at which the entry should be looked at again: the next stage
--- at the current speed (slower while it rains on it), at least one minute ahead.
function D8ConcreteCure.NextDue(e, now, slowedRate)
    local idx = D8Concrete.StageIndex(D8ConcreteCure.Progress(e))
    local nextAt = D8Concrete.NextStageAt(idx) or 1
    local remaining = nextAt * e.need - (e.done or 0)
    if remaining < 0 then remaining = 0 end
    local wall = remaining
    if slowedRate ~= nil then
        if slowedRate <= 0.001 then
            wall = math.max(remaining, 60)   -- curing stopped: look again in an hour
        else
            wall = remaining / slowedRate
        end
    end
    return now + math.max(1, math.ceil(wall))
end

--- Minutes left until cured at the current speed.
function D8ConcreteCure.Remaining(e, slowedRate)
    local left = math.max(0, (e.need or 0) - (e.done or 0))
    if slowedRate ~= nil then
        if slowedRate <= 0.001 then return nil end
        left = left / slowedRate
    end
    return left
end

--- The damage that leaves a block with `strength` of its hit points.
function D8ConcreteCure.DamageFor(maxDamage, strength)
    local max = tonumber(maxDamage) or 0
    if max <= 0 then return 0 end
    local d = math.floor(max * (1 - D8Concrete.Clamp(strength, 0, 1)) + 0.5)
    if d > max - 1 then d = max - 1 end
    if d < 0 then d = 0 end
    return d
end

--- Damage to set at a stage change: the stage's weakness plus what hits did
--- since the last change (repairs in between do not skip the cure).
--- Returns the damage to set and the weakness part to remember.
function D8ConcreteCure.StageDamage(current, appliedBefore, maxDamage, strength)
    local weakness = D8ConcreteCure.DamageFor(maxDamage, strength)
    local hits = math.max(0, (tonumber(current) or 0) - (tonumber(appliedBefore) or 0))
    local d = weakness + hits
    local max = tonumber(maxDamage) or 0
    if max > 0 and d > max - 1 then d = max - 1 end
    return d, weakness
end

-- Saved form: x|y|z|mode|name|wet|need|done|last|r0|biome|stage|wd|fin
local function num(v) return tostring(math.floor((tonumber(v) or 0) * 10 + 0.5) / 10) end

function D8ConcreteCure.Encode(e)
    return table.concat({
        math.floor(e.x), math.floor(e.y), math.floor(e.z),
        e.mode == 'standin' and 's' or 'd',
        e.name or '', e.wet or '',
        num(e.need), num(e.done), num(e.last), num(e.r0),
        e.biome or '', tostring(e.stage or 1), tostring(math.floor(e.wd or 0)),
        e.fin and '1' or '0',
    }, '|')
end

function D8ConcreteCure.Decode(s)
    if type(s) ~= 'string' then return nil end
    local f = {}
    for part in (s .. '|'):gmatch('([^|]*)|') do f[#f + 1] = part end
    if #f < 14 then return nil end
    local e = {
        x = tonumber(f[1]), y = tonumber(f[2]), z = tonumber(f[3]),
        mode = f[4] == 's' and 'standin' or 'damage',
        name = f[5], wet = f[6] ~= '' and f[6] or nil,
        need = tonumber(f[7]), done = tonumber(f[8]), last = tonumber(f[9]), r0 = tonumber(f[10]),
        biome = f[11] ~= '' and f[11] or nil,
        stage = tonumber(f[12]) or 1, wd = tonumber(f[13]) or 0,
        fin = f[14] == '1',
    }
    if not (e.x and e.y and e.z and e.need and e.done and e.last) or e.name == '' then return nil end
    return e
end

--- Region key for saving: 16x16x16 blocks.
function D8ConcreteCure.RegionKey(x, y, z)
    return 'r:' .. math.floor(x / 16) .. ':' .. math.floor(y / 16) .. ':' .. math.floor(z / 16)
end
