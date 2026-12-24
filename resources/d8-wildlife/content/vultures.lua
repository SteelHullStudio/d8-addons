-- d8-wildlife: zombie vultures (Config.Vultures); Config.RadiatedVulturesOnly keeps the normal ones.
if not D8Wildlife.On('Vultures') then return end

-- blocks
if not Config.RadiatedVulturesOnly then
	PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'sleeperVultureAnimal\']/*')
	PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'sleeperVultureAnimal\']', {
		{ 'property', name = 'Extends', value = 'sleeperSit', param1 = 'MultiBlockDim' },
		{ 'property', name = 'CreativeMode', value = 'Dev' },
		{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
		{ 'property', name = 'LookIdentity', value = '0,0,1' },
		{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
		{ 'property', name = 'ModelOffset', value = '0,0,0' },
		{ 'property', name = 'WaterFlow', value = 'permitted' },
		{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_vultures' },
		{ 'property', name = 'SortOrder1', value = 'LD02' },
		{ 'property', name = 'SortOrder2', value = '0014' }
	})
	PatchXml('blocks.xml', 'remove', '/blocks/block[@name=\'infestedSleeperVultureAnimal\']/*')
	PatchXml('blocks.xml', 'append', '/blocks/block[@name=\'infestedSleeperVultureAnimal\']', {
		{ 'property', name = 'Extends', value = 'infestedSleeperSit', param1 = 'MultiBlockDim' },
		{ 'property', name = 'CreativeMode', value = 'Dev' },
		{ 'property', name = 'CustomIcon', value = 'sleeperVultureAnimal' },
		{ 'property', name = 'DescriptionKey', value = 'sleeperAnimalDesc' },
		{ 'property', name = 'LookIdentity', value = '0,0,1' },
		{ 'property', name = 'Model', value = '@:Entities/Animals/CHICKEN/sleeperPose/idleSleepChickenPrefab.prefab' },
		{ 'property', name = 'ModelOffset', value = '0,0,0' },
		{ 'property', name = 'WaterFlow', value = 'permitted' },
		{ 'property', name = 'SpawnGroup', value = 'feelHostileChickens_vultures' },
		{ 'property', name = 'SortOrder1', value = 'LD03' },
		{ 'property', name = 'SortOrder2', value = '0012' }
	})
end

-- challenges
if not Config.RadiatedVulturesOnly then
	PatchXml('challenges.xml', 'set', '/challenges/challenge[@name=\'killVultures\']/objective[@type=\'Kill\']/@entity_names', 'animalZombieVulture,animalZombieVultureRadiated,animalChickenHostile')
end

-- entitygroups
if not Config.RadiatedVulturesOnly then
	PatchXml('entitygroups.xml', 'append', '/entitygroups', {
		{ 'entitygroup', name = 'feelHostileChickens_vultures',
			{ 'e', n = 'animalChickenHostile' }
		}
	})
end

-- gameevents
if not Config.RadiatedVulturesOnly then
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_vulture\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_vulture\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_radvulture\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_radvulture\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_vulture_box\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_vulture_box\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_vultures\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'trio_vultures\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_vultures\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'group_vultures\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_vultures\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'event_vultures\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_vultures\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'vote_minor_vultures\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
end

-- radiated_only
if Config.RadiatedVulturesOnly then
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_radvulture\']/variable[@name=\'zombiename\']/@value', 'animalChickenHostile')
	PatchXml('gameevents.xml', 'set', '/gameevents/action_sequence[@name=\'spawn_radvulture\']/variable[@name=\'alertsound\']/@value', 'Animals/Chicken/chickenpain')
end

-- entityclasses.xml
if not Config.RadiatedVulturesOnly then D8Wildlife.Hide('animalZombieVulture') end
D8Wildlife.Hide('animalZombieVultureRadiated')
