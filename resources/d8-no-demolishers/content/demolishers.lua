-- d8-no-demolishers: removes zombieDemolition from spawn groups or zeroes its explosion damage.

local mode = string.lower(tostring(Config.Mode or 'remove'))

if mode == 'no_blast' then
    PatchXml('entityclasses.xml', 'set', "/entity_classes/entity_class[@name='zombieDemolition']/property[@class='Explosion']/property[@name='BlockDamage']/@value", '0')
    if Config.ZeroEntityDamage == true then
        PatchXml('entityclasses.xml', 'set', "/entity_classes/entity_class[@name='zombieDemolition']/property[@class='Explosion']/property[@name='EntityDamage']/@value", '0')
    end
else
    PatchXml('entitygroups.xml', 'remove', "/entitygroups/entitygroup[@name!='zombieDemolition']/e[@n='zombieDemolition']")
    -- its own group may not be empty: gamestages.xml spawns from it
    PatchXml('entitygroups.xml', 'set', "/entitygroups/entitygroup[@name='zombieDemolition']/e[@n='zombieDemolition']/@n", 'zombieSoldier')
end
