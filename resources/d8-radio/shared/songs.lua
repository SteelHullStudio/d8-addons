-- d8-radio: the carols made by tools/carols (free melodies, our own arrangements: a music box alone for the first
-- verse, then a soft choir, bass and sleigh bells). Added to the music of shared/music.lua.
D8Radio = D8Radio or {}
D8Radio.Music = D8Radio.Music or { carols = {}, jingles = {} }
D8Radio.Music.carols = D8Radio.Music.carols or {}
for _, t in ipairs({
    { id = 'silent-night', title = 'Silent Night', file = 'audio/carol-silent-night.ogg', seconds = 104.37 },
    { id = 'jingle-bells', title = 'Jingle Bells', file = 'audio/carol-jingle-bells.ogg', seconds = 92.64 },
    { id = 'deck-the-halls', title = 'Deck the Halls', file = 'audio/carol-deck-the-halls.ogg', seconds = 52.07 },
    { id = 'o-tannenbaum', title = 'O Tannenbaum', file = 'audio/carol-o-tannenbaum.ogg', seconds = 65.83 },
    { id = 'we-wish-you', title = 'We Wish You a Merry Christmas', file = 'audio/carol-we-wish-you.ogg', seconds = 56.44 },
    { id = 'god-rest-ye', title = 'God Rest Ye Merry, Gentlemen', file = 'audio/carol-god-rest-ye.ogg', seconds = 74.93 },
    { id = 'joy-to-the-world', title = 'Joy to the World', file = 'audio/carol-joy-to-the-world.ogg', seconds = 78.29 },
    { id = 'auld-lang-syne', title = 'Auld Lang Syne', file = 'audio/carol-auld-lang-syne.ogg', seconds = 89.93 },
}) do
    table.insert(D8Radio.Music.carols, t)
end
