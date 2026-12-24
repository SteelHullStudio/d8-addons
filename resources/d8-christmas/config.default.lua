Config = {
    -- When it is Christmas, as month-day. Both days count, and it comes round every year by itself.
    -- Hours: add or take off hours when the server stands in another time zone than its players.
    Season = { From = '12-01', To = '01-06', Hours = 0 },

    -- 'auto' = by the dates above, 'on' = always, 'off' = never. Admins can also switch it in the game with /christmas.
    Force = 'auto',

    -- Who may open the page /christmas: admins always, and players with this ace.
    AdminAce = 'd8christmas.admin',

    -- Every part can be switched off by itself (also on the page /christmas).
    Parts = {
        welcome = true,    -- a greeting on the screen for who joins
        chat = true,       -- a friendly line in the chat now and then
        jingles = true,    -- short tunes
        presents = true,   -- presents lying around in the open
        loot = true,       -- presents in the game's containers
        airdrop = true,    -- Santa's sleigh instead of the plane, a big present instead of the crate (after a restart)
        santa = true,      -- Santa flies over on Christmas Eve
        lights = true,     -- garlands and figures on the lamp posts of the towns (needs Day8Core 0.7.235)
        decorations = true, -- the block to decorate with (needs Day8Core 0.7.235)
        squares = true,    -- a tree with a snowman beside every trader and in the parks
        hats = true,       -- some zombies wear a Santa hat
        cars = true,       -- /christmas car: a look for your vehicle (see Cars below; needs Day8Core 0.7.235 or 0.7.236)
        snow = true,       -- needs d8-weather
        music = true,      -- needs d8-radio 0.2.0
    },

    -- {name} the player, {days} days until Christmas. One text for each kind of day.
    Welcome = {
        Seconds = 9,
        Top = 22,          -- how far from the top of the screen, in percent; never higher than just under the weather badge
        Title = {
            advent = 'Welcome, {name}!',
            eve = 'Merry Christmas Eve, {name}!',
            christmas = 'Merry Christmas, {name}!',
            holidays = 'Happy holidays, {name}!',
            lastday = 'Happy New Year\'s Eve, {name}!',
            newyear = 'Happy New Year, {name}!',
            after = 'Welcome, {name}!',
        },
        Text = {
            advent = '{days} days until Christmas. Presents are hidden all over the world: listen for the bells.',
            eve = 'Santa is on his way. Keep an eye on the sky tonight.',
            christmas = 'Presents are hidden all over the world. Stay warm, and share your loot.',
            holidays = 'The lights are still on. There are presents left to find.',
            lastday = 'One more night this year. Stay in one piece.',
            newyear = 'A new year, the same old zombies. Good luck out there.',
            after = 'The last days of Christmas: find the presents that are left.',
        },
    },

    -- A line in the chat, every so many minutes (somewhere between the two). A player who does not want them types
    -- /christmas quiet. Nobody gets one within FightSeconds of being hit, and nobody during a blood moon.
    Chat = {
        MinMinutes = 14,
        MaxMinutes = 24,
        FightSeconds = 45,
        Color = 'f2c14e',
        Lines = {
            any = {
                'If you hear small bells, there is a present close by.',
                'A present under a tree is worth two in the hands of a zombie.',
                'Remember to put out the campfire before you go to sleep. Santa uses the chimney.',
                'Share your dinner tonight. Even canned food tastes better together.',
                'A warm coat, a full belly and a locked door: that is Christmas out here.',
                'Somebody left a present in a mailbox. Nobody knows who still delivers.',
                'Be nice to each other. The zombies already do the rest.',
                'It is quiet tonight. Almost too quiet. Merry Christmas anyway.',
                'Hang up a light. Somebody out there may see it and find the way home.',
                'Look up when you hear bells in the air: that is not the plane.',
            },
            advent = {
                '{days} days until Christmas.',
                'Only {days} more nights. Have you been nice this year?',
            },
            eve = {
                'It is Christmas Eve. Listen for bells in the sky.',
                'Santa has a long list and a fast sleigh. Stay outside if you want to see him.',
            },
            christmas = {
                'Merry Christmas, survivors!',
                'Merry Christmas! Find a friend and open a present.',
            },
            lastday = { 'The last day of the year. We are still here.' },
            newyear = { 'Happy New Year! May your walls hold.' },
        },
    },

    -- Short tunes. Volume 0 to 1; Hour: church bells when a real hour begins.
    Jingles = { Volume = 0.55, Join = true, Found = true, Sleigh = true, Hour = true },

    -- Presents that lie around in the open air, near where players are.
    Presents = {
        EveryMinutes = 7,       -- a new one for a player about this often
        NearEach = 2,           -- at most this many waiting near one player
        MaxOnServer = 60,
        MinDistance = 18,       -- metres from the player
        MaxDistance = 55,
        StayMinutes = 25,       -- then it is gone again
        BellRange = 26,         -- the bells of a present can be heard this far; 0 = silent
    },

    -- Presents in the game's own containers: the chance in percent when a container is filled. This works together with
    -- every loot resource: it only adds a present to what is already in there. A name ending in * counts for all that start so.
    Loot = {
        Default = 2,
        Kinds = {
            airDrop = 100,
            mailbox = 12, PObox = 12,
            ['zPack*'] = 5,
            coffins = 10, caskets = 10,
            woodenChest = 10, oldWestChest = 10, hiddenStash = 20, buriedTreasure = 30,
            ['reinforcedChest*'] = 20, ['hardenedChest*'] = 30,
            smallSafes = 10, gunSafe = 10,
            luggage = 6, purse = 6, cardboardBox = 5, shoppingCart = 5, shoppingBasket = 5,
            garbage = 1, trashShelves = 1, birdNest = 1,
        },
        AirDropCount = 3,       -- presents in an air drop
    },

    -- What can be in a present. chance is a weight: 20 comes up twice as often as 10. A present holds Rolls different things.
    Gifts = {
        Rolls = 2,
        { item = 'd8xmasGingerbread', count = { 1, 3 }, chance = 30 },
        { item = 'd8xmasCocoa', count = { 1, 2 }, chance = 30 },
        { item = 'd8xmasCandyCane', count = { 1, 4 }, chance = 24 },
        { item = 'casinoCoin', count = { 40, 160 }, chance = 20 },
        { item = 'medicalFirstAidBandage', count = { 2, 4 }, chance = 16 },
        { item = 'ammo9mmBulletBall', count = { 20, 60 }, chance = 16 },
        { item = 'ammoShotgunShell', count = { 8, 24 }, chance = 12 },
        { item = 'resourceRepairKit', count = { 1, 2 }, chance = 12 },
        { item = 'resourceSnowBall', count = { 6, 20 }, chance = 10 },
        { item = 'foodCanChicken', count = { 1, 2 }, chance = 10 },
        { item = 'drinkJarCoffee', count = { 1, 2 }, chance = 10 },
        { item = 'armorSantaHatHelmet', count = 1, chance = 5 },
        { item = 'meleeWpnClubT1CandyClub', count = 1, chance = 4 },
        { item = 'meleeWpnBladeT1CandyKnife', count = 1, chance = 4 },
        { item = 'medicalFirstAidKit', count = 1, chance = 4 },
        { item = 'resourceCoal', count = { 3, 10 }, chance = 4 },     -- somebody was naughty
    },

    -- Carols from the speakers in the world, by d8-radio 0.2.0 or newer. List: 'christmas' (our own carols), 'radio'
    -- (Christmas stations on the internet, and our own carols when none answers), 'carols' (all of them, with the song of
    -- New Year's Eve), or a list of your own. From and To: hours of the day in the game, e.g. From = 17, To = 2.
    Music = { List = 'christmas', NewYear = 'newyear', Volume = 0.5, Shuffle = true, From = nil, To = nil },

    -- Snow in every biome, by d8-weather. For the falling snow and the northern lights it must be 0.1.13 or newer.
    Snow = {
        Amount = 1,             -- snow on the ground: 0 to 1
        Melt = 120,             -- seconds for it to come and to go
        Falling = true,         -- snowfall in waves; false: only snow on the ground
        Heavy = 0.6,            -- how hard it snows: 0 to 1
        NorthernLights = true,  -- at night on Christmas Eve and New Year's Eve
    },

    -- Zombies in Santa hats: how many of a hundred wear one, and how many hats a player's game shows at the same time.
    Hats = { Percent = 35, Most = 12 },

    -- The trees in town. They are not part of the world: switched off, they are gone.
    Squares = {
        Traders = true,         -- beside every trader
        Parks = true,           -- in the parks and plazas of the towns
        Most = 40,              -- places at the most, traders first
    },

    -- Santa on Christmas Eve (24 December): from this hour of the server's clock, every so many minutes, over every group
    -- of players. Needs Day8Core 0.7.226 or newer.
    Santa = {
        FromHour = 16,
        EveryMinutes = 40,
        Height = 38,            -- metres above the ground
        Speed = 24,             -- metres a second
        Presents = 2,           -- presents he drops for each player there
    },

    -- Lights in the streets: garlands between the lamp posts of the towns, and a figure on a post here and there. One kind per
    -- street; from 18 to 26 December there are more of them. Every game draws them itself, nothing is sent and no block changes.
    Lights = {
        From = 20,              -- they go on at this hour of the game's clock, one after the other along the street
        To = 6,                 -- and off at this hour
        Always = false,         -- true = on all day
        Distance = 100,         -- how far away a player sees them, in metres (30 to 200)
        Most = 90,              -- never more than so many strings and figures around one player
        RealLight = true,       -- the nearest ones light up the street (false = they only glow)
    },

    -- Christmas Decorations: one block that players put down as a star, a tree, a snowman, icicles or a string of lights.
    -- Give them out with the button on the page /christmas, or with /christmas give all [amount] and
    -- /christmas give <player> [amount] (also in the console). Other resources: exports['d8-christmas']:GiveDecorations('all', 10)
    Decorations = {
        Amount = 10,            -- how many a player gets when no amount is given
        AlsoLater = true,       -- after "give all": who joins later in this season gets them too, once
        Craft = true,           -- players can make them. false = no, or your own recipe:
                                -- { count = 2, craft_time = 5, craft_area = 'workbench', ingredients = { { 'resourceScrapIron', 2 } } }
                                -- (a change here counts after the next start of the server)
        AfterSeason = 'dark',   -- 'stay' = they keep shining, 'dark' = they stay without light, 'gone' = they are taken away
        -- The string of lights between two hooks (at most 16 metres apart).
        String = { Colors = { '#ffd99a', '#ff3b2a', '#ffd99a', '#2fd45a', '#ffd99a', '#4aa8ff' }, Pattern = 'steady', Spacing = 0.3, Bulb = 0.06, Sag = 0.07 },
    },

    -- Christmas cars: /christmas car dresses the vehicle you sit in or look at (yours, or unlocked for you), each time in
    -- the next look; /christmas car off takes it off. Admins: /christmas cars dresses every vehicle, /christmas cars off
    -- takes it all off. A pattern needs Day8Core 0.7.236, the lights 0.7.235; what is not there is left out.
    Cars = {
        Who = 'everyone',       -- who may dress their vehicle: 'everyone', 'admins', or an ace such as 'd8christmas.cars'
        Looks = nil,            -- nil = all; or a list: { 'snowflakes', 'candy', 'jumper', 'gingerbread', 'giftpaper', 'frost' }
        Cost = nil,             -- nil = free; or { item = 'casinoCoin', count = 25 } (admins never pay)
        Lights = true,          -- strings of lights along the sills and the roof, a wreath of light on the front
        Tree = true,            -- the small tree on the roof
        RealLight = false,      -- true: the lamps also light up what is around them (more work for the graphics card)
        MaxLit = 120,           -- at most this many vehicles with lights at once; the others wear only their pattern
        AfterSeason = 'gone',   -- 'gone' = every look comes off when the season is over, 'stay' = they keep it
        Shapes = {},            -- your own places for the lights per vehicle class, as D8Xmas.CarShapes in shared/cars.lua
    },
}
