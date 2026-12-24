-- d8-no-demolishers: removes zombieDemolition from spawn groups or zeroes its explosion damage.

local mode = string.lower(tostring(Config.Mode or 'remove'))

if mode == 'no_blast' then
    PatchXml('entityclasses.xml', 'set', "/entity_classes/entity_class[@name='zombieDemolition']/property[@name='Explosion.BlockDamage']/@value", '0')
    if Config.ZeroEntityDamage == true then
        PatchXml('entityclasses.xml', 'set', "/entity_classes/entity_class[@name='zombieDemolition']/property[@name='Explosion.EntityDamage']/@value", '0')
    end
else
    PatchXml('entitygroups.xml', 'remove', "/entitygroups/entitygroup/entity[@name='zombieDemolition']")
    PatchXml('entitygroups.xml', 'remove', "/entitygroups/entitygroup/e[@n='zombieDemolition']")
end
