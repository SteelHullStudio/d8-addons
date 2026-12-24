-- d8-christmas content: in the season Santa's sleigh brings the game's own air drop. The plane keeps its name, its way,
-- its times and its loot, only its looks and its sound change; the crate is a big present that hangs on the parachute.
--
-- The game reads this once, when the server starts. So after the season the plane is back at the first start of the
-- server, and it changes nothing in a world: take this resource away and everything is as it was.
local season = Config.Season or {}
if not Config.Parts or Config.Parts.airdrop ~= false then
    if D8Xmas.Active(season, D8Xmas.Now(season), Config.Force) then
        -- a bundle of its own (tools/bundle_copy.py): the game opens a bundle once, and the scripts use the one in data/
        local bundle = Asset('content/d8xmasworld.unity3d', 'Resources/d8xmasworld.unity3d')
        local function mesh(class, prefab)
            PatchXml('entityclasses.xml', 'set', "/entity_classes/entity_class[@name='" .. class .. "']/property[@name='Mesh']/@value", bundle .. '?' .. prefab)
        end
        mesh('supplyPlane', 'SleighTeamDrop')
        mesh('sc_General', 'PresentCrate')
        PatchXml('sounds.xml', 'set', "/Sounds/SoundDataNode[@name='Supply_Crate_Plane_lp']/AudioClip/@ClipName", bundle .. '?SleighBells')
    end
end
