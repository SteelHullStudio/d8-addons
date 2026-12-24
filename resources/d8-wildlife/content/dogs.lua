-- d8-wildlife: dogs (Config.Dogs). Sleepers in POIs, Twitch events and challenges get a hostile chicken.
if not D8Wildlife.On('Dogs') then return end

-- blocks.xml
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperZombieDogAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperZombieDogAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_dogs' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0016' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperZombieDogAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperZombieDogAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperZombieDogAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_dogs' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0014' }
})

-- entitygroups.xml
PatchXml('entitygroups.xml', 'append', '/entitygroups', {
	{ 'entitygroup', name = 'feelHostileChickens_dogs',
		{ 'e', n = 'animalChickenHostile' }
	}
})

-- gameevents.xml
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_dog\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_dog\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_dogs\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_dogs\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_dogs\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_dogs\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_dogs\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_dogs\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_dogs\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_dogs\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')

-- entityclasses.xml: world spawns of these die before they are seen
D8Wildlife.Hide('animalZombieDog')
