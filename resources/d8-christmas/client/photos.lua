-- d8-christmas client: the sets for pictures. d8-showcase asks for one by name when it takes a photo; it is only there in
-- the game of who takes it, and it goes when the photo is done. No player ever gets this by himself.
local BUNDLE = 'data/d8christmas.unity3d?'
local out = {}

-- The ground at a place for pictures is level. model, x and z from the middle in metres, heading, and y above the ground (nothing: on it)
D8Xmas = D8Xmas or {}
D8Xmas.PhotoSets = {
    square = {
        { 'Deco_TreeLargeLit', 0, 0, 20 }, { 'Deco_Snowman', -2.7, -1.6, 205 }, { 'Deco_Presents', 1.4, -1.5, 190 }, { 'Deco_Presents', -0.7, -1.9, 160 },
        { 'Deco_CandyCane', -3.9, -0.6, 170 }, { 'Deco_CandyCane', 3.2, -0.9, 190 }, { 'Deco_TreeSmall', 5.2, 1.2, 70 }, { 'Deco_TreeSmall', -6.2, 1.6, 200 },
        { 'Deco_Lantern', 2.4, -2.1, 180 }, { 'Deco_Lantern', -1.7, -2.6, 200 },
    },
    santa = {
        { 'Sleigh', 0, 0, 215 }, { 'Deco_TreeSmall', 3.4, 2.2, 0 }, { 'Deco_TreeLargeLit', -5.5, 5.5, 40 }, { 'Deco_Presents', 2.4, -1.4, 170 },
        { 'Deco_Lantern', 1.5, -2.2, 180 }, { 'Deco_Snowman', 5.0, 0.2, 200 },
    },
    flight = { { 'SleighTeam', 0, 0, 250, 17 } },
    presents = {
        { 'Present_A', -0.55, 0, 20 }, { 'Present_B', 0.05, 0.12, 200 }, { 'Present_C', 0.62, -0.02, 0 }, { 'Deco_Lantern', 1.25, 0.25, 170 },
        { 'Deco_TreeSmall', -1.7, 1.3, 50 }, { 'Deco_Presents', 0.4, 1.25, 180 }, { 'Deco_CandyCane', 2.1, 1.0, 185 },
    },
}

local function clear()
    for _, h in ipairs(out) do pcall(DeleteObject, h) end
    out = {}
end

RegisterNetEvent('d8-christmas:photo', function(name, at)
    clear()
    local set = D8Xmas.PhotoSets[tostring(name)]
    if not set or type(at) ~= 'table' or not tonumber(at.x) or not tonumber(at.y) or not tonumber(at.z) then return end
    for _, p in ipairs(set) do
        local x, z = at.x + 0.5 + p[2], at.z + 0.5 + p[3]
        local y = at.y + (p[5] or 0)
        local ok, h = pcall(CreateObject, BUNDLE .. p[1], vector3(x, y, z), p[4])
        if ok and h then out[#out + 1] = h end
    end
end)

RegisterNetEvent('d8-christmas:photoGone', clear)
AddEventHandler('onClientResourceStop', function(name) if name == GetCurrentResourceName() then clear() end end)
