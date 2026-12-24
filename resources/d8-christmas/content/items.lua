-- d8-christmas content: the present, what is in it, and things to eat and drink. Always there, also outside the season, so
-- that nothing a player kept in a box breaks.

Item('d8xmasPresent', {
    extends = 'questRewardBundleMaster',
    name = { en = 'Christmas Present', nl = 'Kerstcadeau', de = 'Weihnachtsgeschenk', fr = 'Cadeau de Noël', es = 'Regalo de Navidad', it = 'Regalo di Natale', pt = 'Presente de Natal', pl = 'Prezent świąteczny', ru = 'Рождественский подарок', tr = 'Noel Hediyesi', ja = 'クリスマスプレゼント', ko = '크리스마스 선물', zh = '圣诞礼物', ['zh-tw'] = '聖誕禮物' },
    description = { en = 'Somebody wrapped this with care. Use it to see what is inside.', nl = 'Iemand heeft dit met zorg ingepakt. Gebruik het om te zien wat erin zit.', de = 'Jemand hat das mit Liebe eingepackt. Benutze es, um zu sehen, was drin ist.', fr = 'Quelqu\'un l\'a emballé avec soin. Utilisez-le pour voir ce qu\'il contient.', es = 'Alguien lo envolvió con cariño. Úsalo para ver qué hay dentro.', it = 'Qualcuno lo ha incartato con cura. Usalo per vedere cosa c\'è dentro.', pt = 'Alguém embrulhou isto com carinho. Use para ver o que há dentro.', pl = 'Ktoś zapakował to z sercem. Użyj, aby zobaczyć, co jest w środku.', ru = 'Кто-то упаковал это с любовью. Используйте, чтобы узнать, что внутри.' },
    icon = 'icons/d8xmasPresent.png',
    properties = {
        CreativeMode = 'Player', Stacknumber = 20, EconomicValue = 250, ItemTypeIcon = 'bundle',
        Action0 = { Class = 'OpenLootBundle', Delay = 0, Sound_start = 'close_garbage', LootList = 'd8xmasPresent' },
    },
})

-- What is in it comes from Config.Gifts. Rolls different things come out of one present.
local gifts = Config.Gifts or {}
local items = {}
for _, g in ipairs(gifts) do
    if type(g) == 'table' and g.item then
        items[#items + 1] = { item = g.item, count = g.count or 1, prob = math.max(0.001, (tonumber(g.chance) or 10) / 100) }
    end
end
if #items == 0 then items[1] = { item = 'd8xmasCandyCane', count = 3 } end
local rolls = math.max(1, math.min(6, math.floor(tonumber(gifts.Rolls) or 2)))
LootContainer('d8xmasPresent', {
    size = '6,1', count = rolls, sound_open = 'UseActions/open_garbage', sound_close = 'silencefiller',
    loot_quality_template = 'qualBaseTemplate', destroy_on_close = 'empty', unique_items = true, ignore_loot_abundance = true,
    items = items,
})

-- ---------------------------------------------------------------------------------------------------------------
-- Food and drink. Small and warm: they help a little against the cold, no more than that.
-- ---------------------------------------------------------------------------------------------------------------
local END = 'onSelfPrimaryActionEnd'
local function add(cvar, value) return { 'triggered_effect', trigger = END, action = 'ModifyCVar', cvar = cvar, operation = 'add', value = value } end

-- What eating or drinking does, built like the game's own food: food, health, stamina, water, and seconds of Christmas spirit.
local function effects(e)
    local g = { 'effect_group', tiered = 'false' }
    if e.food then g[#g + 1] = add('$foodAmountAdd', e.food) end
    if e.health then g[#g + 1] = add('foodHealthAmount', e.health) end
    if e.stamina then g[#g + 1] = add('.foodStaminaBonusAdd', e.stamina) end
    if e.water then g[#g + 1] = add('$waterAmountAdd', e.water) end
    g[#g + 1] = { 'triggered_effect', trigger = END, action = 'AddBuff', buff = 'buffProcessConsumables' }
    g[#g + 1] = { 'triggered_effect', trigger = END, action = 'AddBuff', buff = 'buffD8XmasSpirit' }
    return { g }
end

Item('d8xmasCocoa', {
    tags = 'drinks,foodSkill,fitness',
    name = { en = 'Hot Chocolate', nl = 'Warme Chocolademelk', de = 'Heiße Schokolade', fr = 'Chocolat chaud', es = 'Chocolate caliente', it = 'Cioccolata calda', pt = 'Chocolate Quente', pl = 'Gorąca czekolada', ru = 'Горячий шоколад', tr = 'Sıcak Çikolata', ja = 'ホットチョコレート', ko = '핫초코', zh = '热巧克力', ['zh-tw'] = '熱巧克力' },
    description = { en = 'Warm hands, warm heart. Keeps the cold out for a while.', nl = 'Warme handen, warm hart. Houdt de kou een poosje buiten.', de = 'Warme Hände, warmes Herz. Hält die Kälte eine Weile fern.', fr = 'Mains chaudes, cœur chaud. Tient le froid à distance un moment.', es = 'Manos calientes, corazón contento. Aleja el frío un rato.' },
    icon = 'icons/d8xmasCocoa.png',
    properties = {
        HoldType = 3, DisplayType = 'waterCoffee', Meshfile = '@:Other/Items/Food/masonJarCoffeePrefab.prefab',
        DropMeshfile = '@:Other/Items/Misc/sack_droppedPrefab.prefab', Material = 'Mglass', Stacknumber = 10, EconomicValue = 60,
        SoundPickup = 'jars_grab', SoundPlace = 'jars_place', Group = 'Food/Cooking,CFDrink/Cooking',
        Action0 = { Class = 'Eat', Delay = 4, Sound_start = 'player_drinking', Create_item = 'drinkJarEmpty', Use_jar_refund = true },
    },
    effects = effects({ water = 22, food = 4, stamina = 10 }),
})
Recipe('d8xmasCocoa', { count = 1, craft_area = 'campfire', craft_tool = 'toolCookingPot', craft_time = 8, tags = 'perkMasterChef,cookingPotFood', ingredients = { { 'drinkJarBoiledWater', 1 }, { 'foodCornMeal', 1 }, { 'foodHoney', 1 } } })

Item('d8xmasGingerbread', {
    tags = 'food,foodSkill,fitness',
    name = { en = 'Gingerbread', nl = 'Peperkoek', de = 'Lebkuchen', fr = 'Pain d\'épices', es = 'Pan de jengibre', it = 'Pan di zenzero', pt = 'Biscoito de Gengibre', pl = 'Piernik', ru = 'Имбирный пряник', tr = 'Zencefilli Kurabiye', ja = 'ジンジャーブレッド', ko = '진저브레드', zh = '姜饼', ['zh-tw'] = '薑餅' },
    description = { en = 'A little man of gingerbread. He looks happier than anyone out here.', nl = 'Een mannetje van peperkoek. Hij kijkt vrolijker dan wie dan ook hier.', de = 'Ein kleiner Lebkuchenmann. Er sieht fröhlicher aus als alle hier draußen.', fr = 'Un petit bonhomme en pain d\'épices. Il a l\'air plus heureux que n\'importe qui ici.', es = 'Un hombrecito de jengibre. Parece más feliz que nadie por aquí.' },
    icon = 'icons/d8xmasGingerbread.png',
    properties = {
        HoldType = 31, DisplayType = 'food', Meshfile = '@:Other/Items/Food/parcelGenericPrefab.prefab',
        DropMeshfile = '@:Other/Items/Misc/sack_droppedPrefab.prefab', Material = 'Morganic', Stacknumber = 10, EconomicValue = 60,
        SoundPickup = 'cornbread_grab', SoundPlace = 'cornbread_place', Group = 'Food/Cooking,CFFood/Cooking',
        Action0 = { Class = 'Eat', Delay = 1, Sound_start = 'player_eating' },
    },
    effects = effects({ food = 18, health = 8, stamina = 10 }),
})
Recipe('d8xmasGingerbread', { count = 2, craft_area = 'campfire', craft_tool = 'toolCookingGrill', craft_time = 12, tags = 'perkMasterChef', ingredients = { { 'foodCornMeal', 2 }, { 'foodHoney', 1 }, { 'foodEgg', 1 } } })

Item('d8xmasCandyCane', {
    tags = 'food,foodSkill,fitness',
    name = { en = 'Candy Cane', nl = 'Zuurstok', de = 'Zuckerstange', fr = 'Sucre d\'orge', es = 'Bastón de caramelo', it = 'Bastoncino di zucchero', pt = 'Bengala Doce', pl = 'Cukrowa laska', ru = 'Карамельная трость', tr = 'Baston Şeker', ja = 'キャンディケイン', ko = '지팡이 사탕', zh = '拐杖糖', ['zh-tw'] = '拐杖糖' },
    description = { en = 'Peppermint. Still sweet after all these years.', nl = 'Pepermunt. Na al die jaren nog steeds zoet.', de = 'Pfefferminz. Nach all den Jahren immer noch süß.', fr = 'À la menthe. Toujours aussi sucré après toutes ces années.', es = 'Menta. Sigue dulce después de tantos años.' },
    icon = 'icons/d8xmasCandyCane.png',
    properties = {
        HoldType = 31, DisplayType = 'food', Meshfile = '@:Other/Items/Food/parcelGenericPrefab.prefab',
        DropMeshfile = '@:Other/Items/Misc/sack_droppedPrefab.prefab', Material = 'Morganic', Stacknumber = 20, EconomicValue = 20,
        SoundPickup = 'cornbread_grab', SoundPlace = 'cornbread_place', Group = 'Food/Cooking,CFFood/Cooking',
        Action0 = { Class = 'Eat', Delay = 1, Sound_start = 'player_eating' },
    },
    effects = effects({ food = 4, stamina = 15 }),
})

-- ---------------------------------------------------------------------------------------------------------------
-- Christmas spirit: a little warmer and a little more stamina, for four minutes. Eating again starts it anew.
-- ---------------------------------------------------------------------------------------------------------------
Text('buffD8XmasSpirit', { en = 'Christmas Spirit', nl = 'Kerstgevoel', de = 'Weihnachtsstimmung', fr = 'Esprit de Noël', es = 'Espíritu navideño', it = 'Spirito natalizio', pt = 'Espírito Natalino', pl = 'Duch Świąt', ru = 'Рождественское настроение', tr = 'Noel Ruhu', ja = 'クリスマス気分', ko = '크리스마스 분위기', zh = '圣诞气氛', ['zh-tw'] = '聖誕氣氛' })
Text('buffD8XmasSpiritDesc', { en = 'You feel warm inside. The cold bites less and you tire a little slower.', nl = 'Je voelt je warm vanbinnen. De kou bijt minder en je wordt iets minder snel moe.', de = 'Dir ist warm ums Herz. Die Kälte beißt weniger und du wirst etwas langsamer müde.', fr = 'Vous avez chaud au cœur. Le froid mord moins et vous vous fatiguez un peu moins vite.', es = 'Sientes calor por dentro. El frío muerde menos y te cansas un poco menos.' })
PatchXml('buffs.xml', 'append', '/buffs', {
    'buff', name = 'buffD8XmasSpirit', name_key = 'buffD8XmasSpirit', description_key = 'buffD8XmasSpiritDesc',
    icon = 'ui_game_symbol_campfire', icon_color = '242,193,78', remove_on_death = 'true',
    { 'stack_type', value = 'replace' },
    { 'duration', value = 240 },
    { 'effect_group',
        { 'passive_effect', name = 'HypothermalResist', operation = 'base_add', value = 12 },
        { 'passive_effect', name = 'StaminaChangeOT', operation = 'perc_add', value = 0.08 },
    },
})
