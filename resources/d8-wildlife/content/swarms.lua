-- d8-wildlife: insect swarms (Config.InsectSwarms) and bee swarms (Config.BeeSwarms).
-- Rancher zombies still spit, but nothing comes out; honey from stumps and apiaries no longer brings bees.
if D8Wildlife.On('InsectSwarms') then D8Wildlife.Hide('animalInsectSwarm') end
if D8Wildlife.On('BeeSwarms') then D8Wildlife.Hide('animalBeeSwarm') end
