-- d8-christmas content: Christmas Decorations, one block that can become many things. Built as the game's own blocks with
-- variants: hold it, hold R, choose, put it down. Every choice is a real block, so the game saves it, land claims count
-- for it, and picking it up gives the decoration back. All of it stays defined the whole year, so no world breaks.
--
-- A choice of light is a small holder; the light itself is drawn by the players' games (client/decorations.lua).
local ITEM = D8Xmas.DecorationItem
local GROUP = 'Decor/Miscellaneous'

local LANGS = { 'en', 'nl', 'de', 'fr', 'es', 'it', 'pt', 'pl', 'ru', 'tr', 'ja', 'ko', 'zh', 'zh-tw' }
local function text(...)
    local t = {}
    for i, words in ipairs({ ... }) do t[LANGS[i]] = words end
    return t
end

local NAMES = {
    d8xmasDecoStar = text('Star of Light', 'Lichtster', 'Leuchtstern', 'Étoile lumineuse', 'Estrella luminosa', 'Stella luminosa', 'Estrela de Luz', 'Świetlna gwiazda', 'Светящаяся звезда', 'Işıklı Yıldız', '光の星', '빛나는 별', '灯光星星', '燈光星星'),
    d8xmasDecoComet = text('Comet of Light', 'Lichtkomeet', 'Leuchtkomet', 'Comète lumineuse', 'Cometa luminoso', 'Cometa luminosa', 'Cometa de Luz', 'Świetlna kometa', 'Светящаяся комета', 'Işıklı Kuyruklu Yıldız', '光の彗星', '빛나는 혜성', '灯光彗星', '燈光彗星'),
    d8xmasDecoSnowflake = text('Snowflake of Light', 'Lichtsneeuwvlok', 'Leuchtschneeflocke', 'Flocon lumineux', 'Copo de nieve luminoso', 'Fiocco di neve luminoso', 'Floco de Neve de Luz', 'Świetlna śnieżynka', 'Светящаяся снежинка', 'Işıklı Kar Tanesi', '光の雪の結晶', '빛나는 눈송이', '灯光雪花', '燈光雪花'),
    d8xmasDecoBell = text('Bell of Light', 'Lichtklok', 'Leuchtglocke', 'Cloche lumineuse', 'Campana luminosa', 'Campana luminosa', 'Sino de Luz', 'Świetlny dzwonek', 'Светящийся колокольчик', 'Işıklı Çan', '光のベル', '빛나는 종', '灯光铃铛', '燈光鈴鐺'),
    d8xmasDecoSleigh = text('Sleigh of Light', 'Lichtslee', 'Leuchtschlitten', 'Traîneau lumineux', 'Trineo luminoso', 'Slitta luminosa', 'Trenó de Luz', 'Świetlne sanie', 'Светящиеся сани', 'Işıklı Kızak', '光のそり', '빛나는 썰매', '灯光雪橇', '燈光雪橇'),
    d8xmasDecoTree = text('Christmas Tree of Light', 'Lichtkerstboom', 'Leuchtender Weihnachtsbaum', 'Sapin lumineux', 'Árbol de Navidad luminoso', 'Albero di Natale luminoso', 'Árvore de Natal de Luz', 'Świetlna choinka', 'Светящаяся ёлка', 'Işıklı Noel Ağacı', '光のクリスマスツリー', '빛나는 크리스마스트리', '灯光圣诞树', '燈光聖誕樹'),
    d8xmasDecoSnowman = text('Snowman of Light', 'Lichtsneeuwpop', 'Leuchtschneemann', 'Bonhomme de neige lumineux', 'Muñeco de nieve luminoso', 'Pupazzo di neve luminoso', 'Boneco de Neve de Luz', 'Świetlny bałwan', 'Светящийся снеговик', 'Işıklı Kardan Adam', '光の雪だるま', '빛나는 눈사람', '灯光雪人', '燈光雪人'),
    d8xmasDecoPresent = text('Present of Light', 'Lichtcadeau', 'Leuchtgeschenk', 'Cadeau lumineux', 'Regalo luminoso', 'Regalo luminoso', 'Presente de Luz', 'Świetlny prezent', 'Светящийся подарок', 'Işıklı Hediye', '光のプレゼント', '빛나는 선물', '灯光礼物', '燈光禮物'),
    d8xmasDecoIcicles = text('Icicles of Light (3 blocks wide)', 'Lichtijspegels (3 blokken breed)', 'Leuchteiszapfen (3 Blöcke breit)', 'Stalactites lumineuses (3 blocs de large)', 'Carámbanos luminosos (3 bloques de ancho)', 'Ghiaccioli luminosi (larghi 3 blocchi)', 'Pingentes de Luz (3 blocos de largura)', 'Świetlne sople (szerokość 3 bloków)', 'Светящиеся сосульки (3 блока в ширину)', 'Işıklı Buz Sarkıtları (3 blok genişlik)', '光のつらら（幅3ブロック）', '빛나는 고드름 (너비 3블록)', '灯光冰柱（宽3格）', '燈光冰柱（寬3格）'),
    d8xmasDecoHook = text('Hook for a String of Lights', 'Haak voor een lichtsnoer', 'Haken für eine Lichterkette', 'Crochet pour guirlande lumineuse', 'Gancho para guirnalda de luces', 'Gancio per catena di luci', 'Gancho para Cordão de Luzes', 'Hak na sznur lampek', 'Крючок для гирлянды', 'Işık Zinciri Kancası', '電飾用フック', '전구 줄 고리', '灯串挂钩', '燈串掛鉤'),
}

local ABOUT = text(
    'Hold it and hold R to choose what it becomes. Lights fit on a floor, a wall and a ceiling. Two hooks within 16 blocks of each other get a string of lights between them.',
    'Houd het vast en houd R ingedrukt om te kiezen wat het wordt. De lichten passen op een vloer, een muur en een plafond. Tussen twee haken binnen 16 blokken van elkaar komt een lichtsnoer.',
    'Nimm es in die Hand und halte R, um zu wählen, was daraus wird. Die Lichter passen auf Boden, Wand und Decke. Zwischen zwei Haken im Abstand von höchstens 16 Blöcken hängt eine Lichterkette.',
    'Tenez-le en main et maintenez R pour choisir ce qu\'il devient. Les lumières se posent au sol, au mur et au plafond. Deux crochets à 16 blocs ou moins l\'un de l\'autre sont reliés par une guirlande.',
    'Sostenlo y mantén pulsada R para elegir en qué se convierte. Las luces van en el suelo, la pared y el techo. Entre dos ganchos a 16 bloques o menos cuelga una guirnalda de luces.')

local function variant(name, icon)
    return { extends = 'd8xmasDecoStar', name = NAMES[name], icon = 'icons/' .. icon .. '.png' }
end

local first = D8Xmas.Decorations[1].block
for i, d in ipairs(D8Xmas.Decorations) do
    if i == 1 then
        -- The first one carries what all of them have.
        Block(first, {
            name = NAMES[first],
            icon = 'icons/' .. first .. '.png',
            properties = {
                CreativeMode = 'Player', Material = 'Mmetal_weak', Shape = 'ModelEntity',
                Model = '@:Entities/Electrical/relayPrefab.prefab',
                ImposterDontBlock = true, WaterFlow = 'permitted', HandleFace = 'Bottom',
                Collide = 'movement,melee,bullet,arrow,rocket', StabilitySupport = false,
                MaxDamage = 60, Stacknumber = 100, EconomicValue = 20, SellableToTrader = false,
                SoundPickup = 'relay_grab', SoundPlace = 'relay_place',
                DescriptionKey = ITEM .. 'Desc', Group = GROUP, FilterTags = 'MC_playerBlocks,SC_decor',
                SortOrder1 = 'U210', SortOrder2 = '0001',
                RepairItems = { resourceScrapIron = 1 },
            },
            raw = {
                -- Whatever it became, you get the decoration itself back: by picking it up, by breaking it, and when it falls.
                { 'property', name = 'CanPickup', value = 'true', param1 = ITEM },
                { 'drop', event = 'Harvest', name = 'terrStone', count = '0', tool_category = 'Disassemble' },
                { 'drop', event = 'Destroy', name = ITEM, count = '1' },
                { 'drop', event = 'Fall', name = ITEM, count = '1', prob = '1', stick_chance = '0' },
            },
        })
    else
        Block(d.block, variant(d.block, d.block))
    end
end

Block(ITEM, {
    extends = first,
    name = text('Christmas Decorations', 'Kerstversiering', 'Weihnachtsdekoration', 'Décorations de Noël', 'Adornos de Navidad', 'Decorazioni natalizie', 'Decorações de Natal', 'Ozdoby świąteczne', 'Рождественские украшения', 'Noel Süsleri', 'クリスマスの飾り', '크리스마스 장식', '圣诞装饰', '聖誕裝飾'),
    description = ABOUT,
    icon = 'icons/' .. ITEM .. '.png',
    properties = {
        ItemTypeIcon = 'all_blocks', SelectAlternates = true, PlaceAltBlockValue = table.concat(D8Xmas.DecorationBlocks, ','),
        FilterTags = 'MC_playerBlocks,SC_decor,SC_playerHelpers', SortOrder1 = 'U200', SortOrder2 = '0000',
    },
})

-- Making it yourself: Config.Decorations.Craft is true, false, or a recipe of your own.
local craft = (Config.Decorations or {}).Craft
if craft ~= false then
    local own = type(craft) == 'table' and craft or {}
    Recipe(ITEM, {
        count = own.count or 2, craft_time = own.craft_time or 5, craft_area = own.craft_area,
        ingredients = own.ingredients or { { 'resourceScrapIron', 2 }, { 'resourceScrapPolymers', 2 } },
    })
end
