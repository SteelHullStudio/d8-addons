-- d8-wildlife: snakes (Config.Snakes). Sleepers in POIs, Twitch events and challenges get a hostile chicken.
if not D8Wildlife.On('Snakes') then return end

-- blocks.xml
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperSnakeAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperSnakeAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_snakes' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0015' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperSnakeAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperSnakeAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperSnakeAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_snakes' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0013' }
})

-- challenges.xml
PatchXml('challenges.xml', 'set', '/challenges/challenge[@name=\'killSnakes\']/objective[@type=\'Kill\']/@entity_names', 'animalSnake,animalChickenHostile')

-- entitygroups.xml
PatchXml('entitygroups.xml', 'append', '/entitygroups', {
	{ 'entitygroup', name = 'feelHostileChickens_snakes',
		{ 'e', n = 'animalChickenHostile' }
	}
})

-- gameevents.xml
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_snake\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_snake\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_snakes\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_snakes\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_snakes\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_snakes\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_snakes\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_snakes\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')

-- entityclasses.xml: world spawns of these die before they are seen
D8Wildlife.Hide('animalSnake')
