-- d8-wildlife: bears (Config.Bears). Sleepers in POIs, Twitch events and challenges get a hostile chicken.
if not D8Wildlife.On('Bears') then return end

-- blocks.xml
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperBearAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperBearAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'MultiBlockDim', value = '1,2,1' },
	{ 'property', name = 'DisplayType', value = 'blockMulti' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_bears' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0008' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperZombieBearAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperZombieBearAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'MultiBlockDim', value = '1,2,1' },
	{ 'property', name = 'DisplayType', value = 'blockMulti' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_bears' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0017' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperBearAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperBearAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperBearAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'MultiBlockDim', value = '1,2,1' },
	{ 'property', name = 'DisplayType', value = 'blockMulti' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_bears' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0008' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperZombieBearAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperZombieBearAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperZombieBearAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'MultiBlockDim', value = '1,2,1' },
	{ 'property', name = 'DisplayType', value = 'blockMulti' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_bears' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0015' }
})

-- challenges.xml
PatchXml('challenges.xml', 'set', '/challenges/challenge[@name=\'killBears\']/objective[@type=\'Kill\']/@entity_names', 'animalBear,animalBearSmall,animalZombieBear,animalChickenHostile')

-- entitygroups.xml
PatchXml('entitygroups.xml', 'append', '/entitygroups', {
	{ 'entitygroup', name = 'feelHostileChickens_bears',
		{ 'e', n = 'animalChickenHostile' }
	}
})

-- gameevents.xml
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_bear\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_bear\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_zombiebear\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_zombiebear\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_bear_box\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_bear_box\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_bears\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_bears\']/variable[@name=\'zombie2name\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_bears\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'horde_bears\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'horde_bears\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_bears\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_bears\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_zbears\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_zbears\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')

-- entityclasses.xml: world spawns of these die before they are seen
D8Wildlife.Hide('animalBear')
D8Wildlife.Hide('animalBearSmall')
D8Wildlife.Hide('animalZombieBear')
