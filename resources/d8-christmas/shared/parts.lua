-- d8-christmas: the parts of Christmas, in the order of the admin page. Each can be switched off by itself, in config.lua
-- (Parts) or on the page /christmas. A part that needs something this server does not have stays off and says so. A fixed
-- part is read by the game when the server starts, so it is set in config.lua only.
D8Xmas = D8Xmas or {}

D8Xmas.Parts = {
    { id = 'welcome', title = 'Welcome', text = 'A greeting on the screen for everybody who joins.', try = 'Greet me' },
    { id = 'chat', title = 'Chat lines', text = 'A friendly line in the chat now and then, never during a fight.', try = 'Say one now' },
    { id = 'jingles', title = 'Jingles', text = 'Short tunes: on joining, when a present is found, when the sleigh is near, on the hour.', try = 'Play one' },
    { id = 'presents', title = 'Presents to find', text = 'Presents lie around in the open, near where players are. Listen for the bells.', try = 'Put one near me' },
    { id = 'loot', title = 'Presents in containers', text = 'Now and then there is a present between the loot.' },
    { id = 'airdrop', title = 'Air drop by sleigh', text = 'Santa\'s sleigh brings the air drop instead of the plane, and the crate is a big present. See it now with spawnairdrop in the console (F1).', fixed = true },
    { id = 'santa', title = 'Santa flies over', text = 'On Christmas Eve Santa comes low over every group of players and drops presents.', try = 'Call Santa' },
    { id = 'lights', title = 'Lights in the streets', text = 'Garlands over the streets of the towns, with stars, bells and snowflakes on the lamp posts, from dusk to dawn.' },
    { id = 'decorations', title = 'Decorations', text = 'A block to decorate with: hold it, hold R, and choose a star, a snowman, a string of lights and more. /christmas give all, or the button.', try = 'Give to all' },
    { id = 'squares', title = 'Trees in town', text = 'A tall lit tree with a snowman and presents beside every trader and in the parks.' },
    { id = 'hats', title = 'Zombies in Santa hats', text = 'About one zombie in three wears a Santa hat. Only a picture: nothing about them changes.' },
    { id = 'snow', title = 'Snow', text = 'Snowfall and snow on the ground everywhere, by d8-weather.' },
    { id = 'cars', title = 'Christmas cars', text = 'Players dress their vehicle with /christmas car: a pattern over the body, lights along the sills and the roof, a wreath on the front and a small tree on the roof. Admins dress them all with /christmas cars.', try = 'Dress my vehicle' },
    { id = 'music', title = 'Carols', text = 'Our own carols from the speakers in the world, by d8-radio.' },
}

function D8Xmas.PartOf(id)
    for _, p in ipairs(D8Xmas.Parts) do if p.id == id then return p end end
end
