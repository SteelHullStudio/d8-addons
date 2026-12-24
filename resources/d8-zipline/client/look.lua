-- d8-zipline client: what you see and hear. The cable, the trolley, the sounds. Nothing here decides anything.
Look = {}

local C = Config
-- (AddLightFigure draws a cable of any shape in one go; a Day8Core without it shows small beads)

-- ---- the cable ---------------------------------------------------------------------------------------------------------

local shown = {} -- [id] = true (a figure) or a list of objects

function Look.HideCable(id)
    local had = shown[id]
    if not had then return end
    shown[id] = nil
    if had == true then if RemoveLights then RemoveLights('cable' .. id) end return end
    for _, o in ipairs(had) do DeleteObject(o) end
end

function Look.ShowCable(id, c)
    if shown[id] then return end
    local points, middle = Cable.Points(c, C.Cable.Step)
    if AddLightFigure then
        -- in a figure that looks north, x runs to the west
        for _, p in ipairs(points) do p.x = -p.x end
        AddLightFigure('cable' .. id, {
            pos = middle, light = false,
            figure = { colors = { C.Cable.Color }, strokes = { { kind = 'wire', color = 1, width = C.Cable.Width, points = points } } },
        })
        shown[id] = true
        return
    end
    local list, n = {}, math.min(80, math.ceil(c.len / 0.75))
    for i = 0, n do
        local x, y, z = Cable.At(c, c.len * i / n)
        list[#list + 1] = CreateObject('primitive:sphere', vector3(x, y, z), 0, { scale = C.Cable.Width * 2 })
    end
    shown[id] = list
end

function Look.IsShown(id) return shown[id] ~= nil end

-- ---- the trolley and the place where the feet are ------------------------------------------------------------------------

local TINY = 0.05 -- the trolley is drawn around a small block; the figure is made larger again by the same factor

local function trolleyFigure()
    local T = C.Look.Trolley
    local function wheel(z)
        local p = {}
        for i = 0, 12 do local a = i / 12 * 2 * math.pi p[i + 1] = { x = 0, y = 0.03 + math.sin(a) * 0.055, z = z + math.cos(a) * 0.055 } end
        return { kind = 'wire', color = 2, width = 0.03, points = p }
    end
    local function rod(color, width, ...) return { kind = 'wire', color = color, width = width, points = { ... } } end
    return {
        colors = { T.Color, T.Metal },
        strokes = {
            wheel(0.13), wheel(-0.13),
            rod(1, 0.05, { x = 0, y = 0.03, z = -0.16 }, { x = 0, y = 0.03, z = 0.16 }),
            rod(1, 0.035, { x = 0, y = 0.02, z = -0.13 }, { x = 0, y = -0.14, z = 0 }, { x = 0, y = 0.02, z = 0.13 }),
            rod(1, 0.035, { x = 0, y = -0.14, z = 0 }, { x = 0, y = -0.29, z = 0.03 }),
            rod(2, 0.034, { x = -0.3, y = -0.29, z = 0.03 }, { x = 0.3, y = -0.29, z = 0.03 }),
        },
    }
end

local n = 0

-- One rider's things: where the feet are (the player hangs on that) and the trolley on the cable.
function Look.NewTrolley(x, y, z, top, heading)
    n = n + 1
    local t = { name = 'trolley' .. n }
    t.feet = CreateObject('primitive:sphere', vector3(x, y, z), heading, { scale = 0.02 })
    t.block = CreateObject('primitive:cube', vector3(x, top, z), heading, { scale = AddLightFigure and TINY or 0.12 })
    if AddLightFigure then
        AddLightFigure(t.name, { attach = { object = t.block }, pos = { x = 0, y = 0, z = 0 }, scale = 1 / TINY, light = false, figure = trolleyFigure() })
    end
    return t
end

local rot = { x = 0, y = 0, z = 0 } -- used again every frame
local trolleyRot = { x = 0, y = 0, z = 0 }
local at, trolleyAt = { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 }

-- pitch: how steep the cable is there, degrees (above 0: the nose up). lean: the body swings forward. tx, tz: where the
-- trolley is when that is not above the feet.
function Look.MoveTrolley(t, x, feet, z, top, heading, pitch, lean, tx, tz)
    rot.x, rot.y = lean, heading
    trolleyRot.x, trolleyRot.y = -pitch, heading
    at.x, at.y, at.z = x, feet, z
    trolleyAt.x, trolleyAt.y, trolleyAt.z = tx or x, top, tz or z
    SetObjectPosition(t.feet, at, rot)
    SetObjectPosition(t.block, trolleyAt, trolleyRot)
end

function Look.DropTrolley(t)
    if RemoveLights then RemoveLights(t.name) end
    DeleteObject(t.block)
    DeleteObject(t.feet)
end

-- ---- sounds --------------------------------------------------------------------------------------------------------------
-- slide: the wheels on the cable, louder with speed. fast: the high whine above it. winch: the cable drawn along.

local LOOPS = { slide = 'audio/slide.ogg', fast = 'audio/fast.ogg', winch = 'audio/winch.ogg' }

local function clamp(x) return x < 0 and 0 or x > 1 and 1 or x end

-- h = { name =, ent = } keeps what plays for one rider.
function Look.Sound(h, speed, mode)
    local V = C.Sound.Volume
    if V <= 0 then return end
    local want = h.want or {}
    h.want = want
    speed = math.abs(speed)
    want.slide = clamp((speed - 0.15) / 7) ^ 0.7 * V
    want.fast = clamp((speed - 6) / 12) * V
    want.winch = (mode == Ride.WINCH_A or mode == Ride.WINCH_B) and speed > 0.05 and 0.6 * V or 0
    h.has = h.has or {}
    for k, url in pairs(LOOPS) do
        local id, v, had = h.name .. k, want[k], h.has[k]
        if had then
            if math.abs(had - v) > 0.03 or (v == 0 and had > 0) then SetAudioStreamVolume(id, v) h.has[k] = v end
        elseif v > 0.02 then
            CreateAudioStream(id, { url = url, entity = h.ent, volume = v, range = C.Sound.Range, loop = true, channel = 'ambient' })
            h.has[k] = v
        end
    end
end

function Look.Silence(h)
    for k in pairs(h.has or {}) do DestroyAudioStream(h.name .. k) end
    h.has = nil
end

local once = 0
function Look.Once(what, ent, x, y, z)
    if C.Sound.Volume <= 0 then return end
    once = once % 8 + 1
    CreateAudioStream('once' .. once, { url = 'audio/' .. what .. '.ogg', pos = { x = x, y = y, z = z }, volume = C.Sound.Volume, range = C.Sound.Range, channel = 'ambient' })
end

-- Degrees the body swings back when it speeds up (m/s2, forward).
function Look.Lean(speedUp)
    local most = C.Look.Lean
    return math.max(-most, math.min(most, -speedUp * 1.6))
end
