// d8-minimap and d8-radar: the colours of GetRadarVoxels cells and GetMapBlips blips.
// Run from the repository root: node tests/d8-mapcolors_test.js
const fs = require('fs');
const path = require('path');

let passed = 0, failed = 0;
function check(ok, what) {
    if (ok) passed += 1; else { failed += 1; console.log('FAIL ' + what); }
}
const res = (r, f) => path.join(__dirname, '..', 'resources', r, f);

// Day8Core's GetRadarVoxels cells (Wave1RadarHelper): 0 air, 1 solid, 2 door, 3 water, 4 foliage/crop, 5 container
const AIR = 0, SOLID = 1, DOOR = 2, WATER = 3, FOLIAGE = 4, CONTAINER = 5;

// ---- d8-minimap ----
const M = require(res('d8-minimap', 'html/colors.js'));
check(M.voxelColor(AIR) === null, 'minimap: air is not drawn');
check(M.voxelColor(WATER) === '#2c4c63', 'minimap: water (3) is drawn blue');
check(M.voxelColor(CONTAINER) === '#8fcf3c', 'minimap: containers (5) are drawn bright green');
check(M.voxelColor(FOLIAGE) === '#2f4426', 'minimap: grass and crops (4) are drawn dark green');
check(M.voxelColor(FOLIAGE) !== M.voxelColor(WATER), 'minimap: grass no longer looks like water');
check(M.voxelColor(WATER) !== M.voxelColor(CONTAINER), 'minimap: water no longer looks like a container');
check(M.voxelColor(SOLID) === '#3b322b' && M.voxelColor(DOOR) === '#e3561a', 'minimap: walls and doors keep their colours');
check(M.voxelColor('water') === M.voxelColor(WATER) && M.voxelColor('container') === M.voxelColor(CONTAINER)
    && M.voxelColor('foliage') === M.voxelColor(FOLIAGE), 'minimap: cells by name match the numbers');
check(M.voxelColor(9) === '#26201b', 'minimap: an unknown cell is drawn dark');
check(M.blipColor([0.2, 0.5, 1], '#fff') === 'rgb(51,128,255)', 'minimap: a blip colour in 0..1 becomes rgb()');
check(M.blipColor([255, 64, 0], '#fff') === 'rgb(255,64,0)', 'minimap: a blip colour in 0..255 becomes rgb()');
check(M.blipColor(null, '#f5ebe2') === '#f5ebe2' && M.blipColor(undefined, '#f5ebe2') === '#f5ebe2', 'minimap: a blip without a colour gets the default');
check(M.blipColor('#123456', '#fff') === '#123456', 'minimap: a CSS colour passes through');
check(M.blipColor([1, 'x', 0], '#fff') === '#fff', 'minimap: a broken colour gets the default');

// ---- d8-radar ----
const R = require(res('d8-radar', 'html/colors.js'));
check(R.voxelKind(AIR) === null, 'radar: air is not drawn');
check(R.voxelKind(SOLID) === 'wall' && R.voxelKind(DOOR) === 'door', 'radar: walls and doors');
check(R.voxelKind(WATER) === 'water', 'radar: water (3) is water');
check(R.voxelKind(FOLIAGE) === 'foliage', 'radar: grass and crops (4) are foliage');
check(R.voxelKind(CONTAINER) === 'container', 'radar: containers (5) are containers');
check(R.voxelKind(7) === 'wall' && R.voxelKind('rock') === 'wall', 'radar: anything unknown draws as a wall');
check(R.voxelKind('water') === 'water' && R.voxelKind('c') === 'container' && R.voxelKind('crop') === 'foliage', 'radar: cells by name');
const NEEDS = ['bg', 'grid', 'ring', 'below', 'above', 'wall', 'door', 'water', 'foliage', 'container', 'sweep', 'sweepLine',
    'zombie', 'animal', 'player', 'vehicle', 'self'];
for (const [name, t] of Object.entries(R.THEMES)) {
    check(NEEDS.every((k) => typeof t[k] === 'string' && t[k] !== ''), `radar: theme ${name} has every colour`);
    check(new Set([t.wall, t.water, t.foliage, t.container, t.door]).size === 5, `radar: theme ${name} tells walls, water, plants, containers and doors apart`);
}
check(['dark', 'amber', 'emerald', 'ice'].every((n) => R.THEMES[n]), 'radar: the four themes of the settings drawer');

// ---- both pages load colors.js before app.js, and the manifest sends it to players ----
for (const r of ['d8-minimap', 'd8-radar']) {
    const html = fs.readFileSync(res(r, 'html/index.html'), 'utf8');
    const a = html.indexOf('src="colors.js"'), b = html.indexOf('src="app.js"');
    check(a >= 0 && b > a, `${r}: index.html loads colors.js before app.js`);
    const manifest = fs.readFileSync(res(r, 'resource.lua'), 'utf8');
    check(manifest.includes("'html/colors.js'"), `${r}: resource.lua lists html/colors.js`);
    const app = fs.readFileSync(res(r, 'html/app.js'), 'utf8');
    check(!/===\s*3\)\s*return\s*'#8fcf3c'/.test(app) && !/kind === 4 \? theme\.water/.test(app), `${r}: app.js has no old cell mapping left`);
}

console.log(`d8-mapcolors_test: ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
