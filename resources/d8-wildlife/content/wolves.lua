-- d8-wildlife: wolves (Config.Wolves). Sleepers in POIs, Twitch events and challenges get a hostile chicken.
if not D8Wildlife.On('Wolves') then return end

-- blocks.xml
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperWolfAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperWolfAnimal\']', {
	{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_wolves' },
	{ 'property', name = 'SortOrder1', value = 'LD02' },
	{ 'property', name = 'SortOrder2', value = '0007' }
})
PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperWolfAnimal\']/*')
PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperWolfAnimal\']', {
	{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
	{ 'property', name = 'CreativeMode', value = 'Dev' },
	{ 'property', name = 'CustomIcon', value = 'sleeperWolfAnimal' },
	{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
	{ 'property', name = 'LookIdentity', value = '0,0,1' },
	{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
	{ 'property', name = 'ModelOffset', value = '0,0,0' },
	{ 'property', name = 'WaterFlow', value = 'permitted' },
	{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_wolves' },
	{ 'property', name = 'SortOrder1', value = 'LD03' },
	{ 'property', name = 'SortOrder2', value = '0007' }
})

-- challenges.xml
PatchXml('challenges.xml', 'set', '/challenges/challenge[@name=\'killCoyotes\']/objective[@type=\'Kill\']/@entity_names', 'animalCoyote,animalChickenHostile')
PatchXml('challenges.xml', 'set', '/challenges/challenge[@name=\'killWolves\']/objective[@type=\'Kill\']/@entity_names', 'animalWolf,animalDirewolf,animalChickenHostile')

-- entitygroups.xml
PatchXml('entitygroups.xml', 'append', '/entitygroups', {
	{ 'entitygroup', name = 'feelHostileChickens_wolves',
		{ 'e', n = 'animalChickenHostile' }
	}
})

-- gameevents.xml
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_coyote\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_coyote\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_wolf\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_wolf\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_direwolf\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_direwolf\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_coyotes\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_coyotes\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_wolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_wolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_direwolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_direwolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_coyotes\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_coyotes\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_wolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_wolves\']/variable[@name=\'zombie2name\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_wolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'horde_wolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'horde_wolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_coyotes\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_coyotes\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_wolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_wolves\']/variable[@name=\'zombie2name\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_wolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_wolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_wolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_direwolves\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_direwolves\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')

-- entityclasses.xml: world spawns of these die before they are seen
D8Wildlife.Hide('animalWolf')
D8Wildlife.Hide('animalDireWolf')
D8Wildlife.Hide('animalCoyote')
