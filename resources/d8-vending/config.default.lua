-- d8-vending settings.
-- Day8 copies this file to config.lua on the first start: change config.lua, not this file. An update
-- replaces this one and keeps yours; settings your file does not have yet come from here.
-- A top-level setting can also be set in day8.cfg, for example:  d8-vending.RestockDays 2
-- The machines are built when the server starts: restart the server after a change.

Config = {
    -- In-game days until a machine is filled again.
    RestockDays = 1,

    -- Price as a multiple of the item's value: 3 = three times what it is worth.
    PriceMarkup = 3,

    -- What each kind of machine sells.
    --   id     the trader id of that stock (the game keeps 256; 60 - 62 are free in the game's own files).
    --          Keep it once a world runs: placed machines remember it.
    --   blocks the game's machine blocks that get this stock. The snack machines keep the game's own food
    --          stock, which already fits; player machines (cntVendingMachine) are never touched.
    --   stock  how many different items it offers at once ('min,max' or one number).
    --   items  { item name, how many of it ('min,max' or one number) }. Any item of the game works.
    Machines = {
        JuiceTea = {
            id = 60,
            blocks = { 'cntVendingMachine2' },
            stock = '4,6',
            items = {
                { 'drinkJarYuccaJuice', '1,3' },
                { 'drinkYuccaJuiceSmoothie', '1,2' },
                { 'drinkJarGoldenRodTea', '1,3' },
                { 'drinkJarRedTea', '1,3' },
                { 'drinkJarHoneyTea', '1,2' },
                { 'drinkJarCoffee', '1,2' },
            },
        },
        Energy = {
            id = 61,
            blocks = { 'cntVendingMachineEnergy', 'cntVendingMachineEnergyBroken' },
            stock = '2,3',
            items = {
                { 'drinkCanMegaCrush', '2,5' },
                { 'drinkJarCoffee', '1,3' },
                { 'drinkJarBlackStrapCoffee', '1,2' },
            },
        },
        Water = {
            id = 62,
            blocks = { 'cntVendingMachineWater', 'cntVendingMachineWaterBroken' },
            stock = '2',
            items = {
                { 'drinkJarBoiledWater', '3,8' },
                { 'drinkJarPureMineralWater', '1,3' },
            },
        },
    },

    -- When the older themed vending mod already runs on this server (in its Mods folder or as a resource),
    -- d8-vending changes nothing. false = d8-vending always sets the machines.
    SkipWhenOlderModRuns = true,
}
