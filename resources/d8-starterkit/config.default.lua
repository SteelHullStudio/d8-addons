-- d8-starterkit settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-starterkit.GiveOnNewCharacter false
-- The kits are built when the server starts: restart the server after a change.
--
-- How it works for a player: a new character gets "Choose Your Class" next to the game's own start items. In the
-- crafting menu that item crafts into one class pack; opening the pack gives its items.

Config = {
    -- New characters get "Choose Your Class" (in every survival game mode). false = only from an admin or a trader.
    GiveOnNewCharacter = true,

    -- The icon of "Choose Your Class": a game item icon, and a tint ('rrggbb', '' = none).
    ChooserIcon = 'bookArmoredUp',
    ChooserTint = '',

    -- The classes, in the order the crafting menu shows them.
    --   key    the pack's item is FeelCharacter<key> (the classic mod's names, so a world keeps its packs)
    --   icon   a game item icon for the pack, tint its colour ('rrggbb')
    --   items  { item, count } in the pack. Any item of the game works.
    --   name, description   its texts: one text, or { en = ..., nl = ..., de = ... }. The 15 below have theirs in the
    --                       game's 14 languages (content/texts.lua); set these to replace them.
    -- Every pack of the 15 is worth about 5000 Dukes, so no class starts ahead. Remove a class to leave it out.
    Classes = {
        { key = 'Hunter', icon = 'gunRifleT1HuntingRifle', tint = '789646',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunRifleT1HuntingRifle', 1 }, { 'ammo762mmBulletBall', 40 }, { 'gunBowT1WoodenBow', 1 }, { 'ammoArrowStone', 30 }, { 'meleeWpnBladeT1HuntingKnife', 1 }, { 'armorRangerHelmet', 1 }, { 'riflesSkillMagazine', 2 }, { 'bowsSkillMagazine', 2 }, { 'bookHuntingJournalDeer', 1 }, { 'bookHuntingJournalSelfDefense', 1 }, { 'resourceLeather', 10 }, { 'resourceFeather', 20 } } },
        { key = 'Builder', icon = 'meleeToolRepairT1ClawHammer', tint = 'd7a03c',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 90 }, { 'meleeToolRepairT1ClawHammer', 1 }, { 'meleeToolShovelT1IronShovel', 1 }, { 'meleeWpnClubT1BaseballBat', 1 }, { 'armorLumberjackOutfit', 1 }, { 'resourceNail', 50 }, { 'resourceForgedIron', 20 }, { 'workstationSkillMagazine', 2 }, { 'repairToolsSkillMagazine', 2 } } },
        { key = 'Rifleman', icon = 'gunRifleT1HuntingRifle', tint = '5a7896',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunRifleT1HuntingRifle', 1 }, { 'ammo762mmBulletBall', 60 }, { 'gunHandgunT0PipePistol', 1 }, { 'ammo9mmBulletBall', 15 }, { 'meleeWpnClubT1BaseballBat', 1 }, { 'armorEnforcerHelmet', 1 }, { 'armorNomadBoots', 1 }, { 'riflesSkillMagazine', 3 }, { 'bookSniperControlledBreathing', 1 }, { 'drugPainkillers', 3 } } },
        { key = 'Veteran', icon = 'meleeWpnSledgeT1IronSledgehammer', tint = '966e46',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'meleeWpnSledgeT1IronSledgehammer', 1 }, { 'armorEnforcerOutfit', 1 }, { 'armorEnforcerHelmet', 1 }, { 'gunShotgunT0PipeShotgun', 1 }, { 'ammoShotgunShell', 20 }, { 'sledgehammersSkillMagazine', 3 }, { 'armorSkillMagazine', 2 }, { 'bookSledgeSagaKnockdown', 1 }, { 'medicalFirstAidKit', 2 }, { 'drugPainkillers', 3 }, { 'foodCanSham', 4 }, { 'resourceDuctTape', 4 } } },
        { key = 'Thief', icon = 'meleeWpnBladeT1HuntingKnife', tint = '6e5a96',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'meleeWpnBladeT1HuntingKnife', 1 }, { 'gunBowT1WoodenBow', 1 }, { 'ammoArrowStone', 40 }, { 'armorRogueOutfit', 1 }, { 'resourceLockPick', 5 }, { 'casinoCoin', 150 }, { 'bladesSkillMagazine', 2 }, { 'bookGreatHeistSafes', 1 }, { 'bookNightStalkerSlumberParty', 1 } } },
        { key = 'Gunman', icon = 'gunHandgunT1Pistol', tint = 'aa463c',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunHandgunT1Pistol', 1 }, { 'ammo9mmBulletBall', 80 }, { 'meleeWpnKnucklesT1IronKnuckles', 1 }, { 'armorBikerOutfit', 1 }, { 'armorBikerBoots', 1 }, { 'handgunsSkillMagazine', 3 }, { 'bookPistolPeteTakeAim', 1 }, { 'bookPistolPeteSteadyHand', 1 } } },
        { key = 'Miner', icon = 'meleeToolPickT1IronPickaxe', tint = 'a0825a',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 6 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'meleeToolPickT1IronPickaxe', 1 }, { 'meleeToolShovelT1IronShovel', 1 }, { 'armorMinerHelmet', 1 }, { 'harvestingToolsSkillMagazine', 3 }, { 'bookArtOfMiningLuckyStrike', 1 }, { 'bookArtOfMiningDamage', 1 }, { 'thrownDynamite', 3 }, { 'drinkJarCoffee', 3 }, { 'armorMinerBoots', 1 } } },
        { key = 'Survivor', icon = 'meleeWpnSpearT1IronSpear', tint = '648c6e',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 8 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunShotgunT0PipeShotgun', 1 }, { 'ammoShotgunShell', 20 }, { 'meleeWpnSpearT1IronSpear', 1 }, { 'armorNomadOutfit', 1 }, { 'armorNomadBoots', 1 }, { 'medicalFirstAidKit', 3 }, { 'drugAntibiotics', 2 }, { 'foodCanBeef', 6 }, { 'resourceCloth', 20 }, { 'resourceDuctTape', 6 }, { 'toolCookingPot', 1 } } },
        { key = 'Medic', icon = 'medicalFirstAidKit', tint = 'c83c3c',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'medicalFirstAidKit', 5 }, { 'drugAntibiotics', 3 }, { 'drugPainkillers', 5 }, { 'drugVitamins', 3 }, { 'medicalSplint', 3 }, { 'medicalBloodBag', 4 }, { 'medicalAloeCream', 5 }, { 'plantedAloe1', 4 }, { 'medicalSkillMagazine', 3 }, { 'bookLuckyLooterMedical', 1 }, { 'meleeWpnClubT1BaseballBat', 1 }, { 'armorPreacherOutfit', 1 } } },
        { key = 'Mechanic', icon = 'meleeToolSalvageT1Wrench', tint = '5a6e82',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'vehicleBicyclePlaceable', 1 }, { 'meleeToolSalvageT1Wrench', 1 }, { 'salvageToolsSkillMagazine', 3 }, { 'vehiclesSkillMagazine', 3 }, { 'resourceDuctTape', 6 }, { 'resourceForgedIron', 30 }, { 'armorNerdOutfit', 1 } } },
        { key = 'Engineer', icon = 'gunBotT1JunkSledge', tint = 'dcbe3c',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunBotT1JunkSledge', 1 }, { 'meleeToolWireTool', 1 }, { 'meleeWpnBatonT0PipeBaton', 1 }, { 'armorNerdHelmet', 1 }, { 'electricianSkillMagazine', 3 }, { 'trapsSkillMagazine', 2 }, { 'roboticsSkillMagazine', 2 }, { 'bookTechJunkie1Damage', 1 }, { 'resourceElectricParts', 15 }, { 'resourceMechanicalParts', 10 }, { 'resourceForgedIron', 20 }, { 'meleeToolRepairT1ClawHammer', 1 } } },
        { key = 'Farmer', icon = 'meleeToolShovelT1IronShovel', tint = '82aa46',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'plantedCorn1', 6 }, { 'plantedPotato1', 6 }, { 'plantedBlueberry1', 4 }, { 'plantedPumpkin1', 4 }, { 'seedSkillMagazine', 3 }, { 'foodSkillMagazine', 2 }, { 'toolCookingPot', 1 }, { 'toolCookingGrill', 1 }, { 'meleeToolShovelT1IronShovel', 1 }, { 'meleeWpnSpearT1IronSpear', 1 }, { 'armorFarmerOutfit', 1 }, { 'armorFarmerHelmet', 1 }, { 'foodBaconAndEggs', 5 }, { 'drinkJarRedTea', 5 } } },
        { key = 'Terrorist', icon = 'thrownDynamite', tint = 'e66e28',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'thrownAmmoPipeBomb', 6 }, { 'thrownAmmoMolotovCocktail', 4 }, { 'thrownDynamite', 2 }, { 'resourceGunPowder', 40 }, { 'resourcePotassiumNitratePowder', 40 }, { 'explosivesSkillMagazine', 3 }, { 'bookFiremansAlmanacMolotov', 1 }, { 'meleeWpnSledgeT0StoneSledgehammer', 1 }, { 'gunHandgunT0PipePistol', 1 }, { 'ammo9mmBulletBall', 30 }, { 'armorEnforcerHelmet', 1 }, { 'armorBikerOutfit', 1 } } },
        { key = 'MachineGunner', icon = 'gunMGT1AK47', tint = '6e7850',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunMGT1AK47', 1 }, { 'ammo762mmBulletBall', 90 }, { 'machineGunsSkillMagazine', 3 }, { 'bookAutoWeaponsRecoil', 1 }, { 'armorEnforcerOutfit', 1 }, { 'armorEnforcerBoots', 1 }, { 'resourceGunPowder', 30 }, { 'meleeWpnClubT0WoodenClub', 1 }, { 'drugPainkillers', 3 } } },
        { key = 'Assassin', icon = 'gunBowT1IronCrossbow', tint = '464650',
          items = { { 'keystoneBlock', 1 }, { 'bedroll', 1 }, { 'meleeToolRepairT0StoneAxe', 1 }, { 'drinkJarBoiledWater', 2 }, { 'foodCanChili', 2 }, { 'medicalFirstAidBandage', 2 }, { 'resourceWood', 30 }, { 'gunBowT1IronCrossbow', 1 }, { 'ammoCrossbowBoltStone', 20 }, { 'meleeWpnBladeT1HuntingKnife', 1 }, { 'bladesSkillMagazine', 2 }, { 'bowsSkillMagazine', 2 }, { 'bookNightStalkerStealthDamage', 1 }, { 'bookNightStalkerSilentNight', 1 }, { 'armorAssassinHelmet', 1 } } },
    },

    -- Any other text by its key, one text or { en = ..., nl = ... }, for example the chooser after you remove classes:
    -- Texts = { FeelChooseCharacterDesc = { en = 'Craft one of the 5 class packs from this.' } }
    Texts = {},

    -- When the older starter kit mod already runs on this server (in its Mods folder or as a resource),
    -- d8-starterkit changes nothing. false = d8-starterkit always adds the kits.
    SkipWhenOlderModRuns = true,
}
