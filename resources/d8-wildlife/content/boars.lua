-- d8-wildlife: boars (Config.Boars). Sleepers in POIs, Twitch events and challenges get a hostile chicken.
if not D8Wildlife.On('Boars') then return end

-- blocks.xml
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperBoarAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperBoarAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_boars' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0009' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperZombieBoarAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperZombieBoarAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_boars' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0010' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperGraceAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperGraceAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_boars' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0011' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperBoarAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperBoarAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperBoarAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_boars' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0009' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperZombieBoarAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperZombieBoarAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperZombieBoarAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_boars' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0010' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperGraceAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperGraceAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperGraceAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_boars' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0011' }
})

-- challenges.xml
PatchXml('challenges.xml', 'set', '/challenges/challenge[@name=\'killBoars\']/objective[@type=\'Kill\']/@entity_names', 'animalBoar,animalBossGrace,animalChickenHostile')

-- entitygroups.xml
PatchXml('entitygroups.xml', 'append', '/entitygroups', {
	{ 'entitygroup', name = 'feelHostileChickens_boars',
		{ 'e', n = 'animalChickenHostile' }
	}
})

-- gameevents.xml
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_boar\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_boar\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_grace\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_grace\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_boars\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_boars\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_boars\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_boars\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_grace\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_grace\']/variable[@name=\'zombie2name\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_grace\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'horde_boars\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'horde_boars\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_boars\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_boars\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_boars\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_boars\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')

-- entityclasses.xml: world spawns of these die before they are seen
D8Wildlife.Hide('animalBoar')
D8Wildlife.Hide('animalZombieBoar')
D8Wildlife.Hide('animalBossGrace')
