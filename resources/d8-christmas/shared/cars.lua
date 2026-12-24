-- d8-christmas, Christmas cars: the looks a vehicle can wear and where the lights go on each kind of vehicle. Shared by
-- the server and the players' games. A look is a pattern of our own laid over the body (drawn by
-- tools/christmas/car_patterns.py, seamless), strings of lights along the sills and the roof, a wreath of light on the
-- front and a small tree on the roof.
D8Xmas = D8Xmas or {}

-- In the order of /christmas car: each time the next one. Only add at the end: a vehicle keeps its look by the id.
-- tile = metres per repeat of the pattern, gloss 0..1, wear = how much of the game's own dirt and scratches shows.
D8Xmas.CarLooks = {
    { id = 'snowflakes', title = 'Snowflakes on red', tile = 1.6, gloss = 0.6, wear = 0.35, lights = { '#fff3dc', '#ff3a28' }, pattern = 'twinkle' },
    { id = 'candy', title = 'Candy stripes', tile = 1.2, gloss = 0.85, wear = 0.2, lights = { '#ff3a28', '#fff3dc' }, pattern = 'chase' },
    { id = 'jumper', title = 'Knitted jumper', tile = 1.4, gloss = 0.1, wear = 0.3, lights = { '#ffd99a' }, pattern = 'steady' },
    { id = 'gingerbread', title = 'Gingerbread', tile = 1.8, gloss = 0.35, wear = 0.3, lights = { '#ffd99a', '#36d957', '#ff3a28' }, pattern = 'wave' },
    { id = 'giftpaper', title = 'Gift paper with a ribbon', tile = 4.6, gloss = 0.7, wear = 0.15, lights = { '#ffd24a', '#ff3a28', '#4a9dff', '#36d957' }, pattern = 'twinkle' },
    { id = 'frost', title = 'Frost', tile = 1.8, gloss = 0.95, wear = 0.55, lights = { '#bfe6ff', '#ffffff' }, pattern = 'fade', icicles = 0.14 },
}

function D8Xmas.CarLookOf(id)
    for i, l in ipairs(D8Xmas.CarLooks) do if l.id == id then return l, i end end
end
function D8Xmas.CarTexture(id) return 'xmas_car_' .. id end
function D8Xmas.CarFile(id) return 'data/cars/' .. id .. '.png' end
-- The look a vehicle wears, from the name of its pattern (so it is found again on a vehicle taken out of a garage).
function D8Xmas.CarLookOfTexture(name)
    local id = type(name) == 'string' and name:match('^xmas_car_(.+)$')
    return id and D8Xmas.CarLookOf(id) or nil
end

-- The small tree on the roof: the model once it is in data/d8christmas.unity3d (then ready = true), until then a tree
-- of lights.
D8Xmas.CarTree = { model = 'data/d8christmas.unity3d?Deco_TreeSmall', ready = false, scale = 0.6 }

-- Where things go, from the vehicle's own middle at the ground: x to the right, y up, z to the front, in metres.
-- side = half the width at the sills (0: one string down the middle, on two wheels), sill = their height, back and
-- front = where they run; roof = { y, back, front, side }; wreath = { y, z, scale }; tree = { y, z, scale }.
-- Set by eye, not measured in the game: put them right in config.lua (Cars.Shapes) where they are off.
D8Xmas.CarShapes = {
    vehicle4x4Truck = { title = '4x4', side = 1.08, sill = 0.78, back = -2.5, front = 2.45, roof = { y = 2.08, back = -0.35, front = 1.0, side = 0.78 },
        wreath = { y = 1.15, z = 2.62, scale = 0.42 }, tree = { y = 2.1, z = 0.3, scale = 0.42 } },
    vehicleMotorcycle = { title = 'motorcycle', side = 0, sill = 0.62, back = -1.0, front = 0.95, wreath = { y = 0.95, z = 1.05, scale = 0.2 } },
    vehicleMinibike = { title = 'minibike', side = 0, sill = 0.55, back = -0.7, front = 0.65, wreath = { y = 0.8, z = 0.75, scale = 0.16 } },
    vehicleBicycle = { title = 'bicycle', side = 0, sill = 0.55, back = -0.75, front = 0.7, wreath = { y = 0.95, z = 0.6, scale = 0.14 } },
    vehicleGyrocopter = { title = 'gyrocopter', side = 0.45, sill = 0.55, back = -1.9, front = 1.2, wreath = { y = 0.9, z = 1.35, scale = 0.22 } },
    default = { title = 'vehicle', side = 1.0, sill = 0.7, back = -2.0, front = 2.0, roof = { y = 1.8, back = -0.8, front = 0.8, side = 0.75 },
        wreath = { y = 1.0, z = 2.15, scale = 0.35 }, tree = { y = 1.82, z = 0, scale = 0.35 } },
}

function D8Xmas.CarShapeOf(class, own)
    own = type(own) == 'table' and own or {}
    return own[class] or D8Xmas.CarShapes[class] or own.default or D8Xmas.CarShapes.default
end

-- The lights of a look on a shape, as AddLightString and AddLightFigure take them (attach comes on top):
-- a list of { key, kind = 'string' | 'figure', options }.
function D8Xmas.CarLights(look, shape, real)
    local list = {}
    local function str(key, from, to, more)
        local o = { from = from, to = to, sag = 0, spacing = 0.22, bulb = 0.05, colors = look.lights, pattern = look.pattern, light = real == true }
        for k, v in pairs(more or {}) do o[k] = v end
        list[#list + 1] = { key = key, kind = 'string', options = o }
    end
    local s = shape
    if (s.side or 0) > 0 then
        str('l', { x = -s.side, y = s.sill, z = s.back }, { x = -s.side, y = s.sill, z = s.front })
        str('r', { x = s.side, y = s.sill, z = s.back }, { x = s.side, y = s.sill, z = s.front })
    else
        str('m', { x = 0, y = s.sill, z = s.back }, { x = 0, y = s.sill, z = s.front }, { spacing = 0.16, bulb = 0.04 })
    end
    if s.roof then
        local r = s.roof
        local drop = look.icicles and { drop = look.icicles } or nil
        str('rl', { x = -r.side, y = r.y, z = r.back }, { x = -r.side, y = r.y, z = r.front }, drop)
        str('rr', { x = r.side, y = r.y, z = r.back }, { x = r.side, y = r.y, z = r.front }, drop)
        str('rf', { x = -r.side, y = r.y, z = r.front }, { x = r.side, y = r.y, z = r.front }, drop)
    end
    if s.wreath then
        list[#list + 1] = { key = 'w', kind = 'figure', options = { figure = 'wreath', pos = { x = 0, y = s.wreath.y, z = s.wreath.z }, heading = 0, scale = s.wreath.scale } }
    end
    return list
end
