// node tests/d8-blocks_test.js: the page keeps the blocks around the player from what changed (html/blocks.js)
'use strict';
const path = require('path'), fs = require('fs');
let passed = 0, failed = 0;
const check = (ok, what) => { if (ok) passed++; else { failed++; console.log('FAIL ' + what); } };
const file = (r) => path.join(__dirname, '../resources', r, 'html/blocks.js');
const Blocks = require(file('d8-radar'));
const mod = (a, n) => ((a % n) + n) % n;
// the world, and what GetRadarChanges gives of it
const built = new Map();
const code = (x, y, z) => built.get(x + ',' + y + ',' + z) ?? mod(x * 7 + z * 13 + y * 5 + (x * z) % 11, 6);
function script(radius, levels) {
    const size = radius * 2 + 1; let given = null;
    return (x, y, z, full) => {
        const now = new Array(size * size * levels), low = y - Math.floor(levels / 2);
        for (let b = low; b < low + levels; b++) for (let c = z - radius; c <= z + radius; c++) for (let a = x - radius; a <= x + radius; a++)
            now[(mod(b, levels) * size + mod(c, size)) * size + mod(a, size)] = code(a, b, c);
        const runs = [];
        if (full || !given) runs.push('0:' + now.join(''));
        else for (let i = 0; i < now.length; i++) if (now[i] !== given[i]) runs.push(i + ':' + now[i]);
        const d = { cx: x, cy: y, cz: z, radius, size, heightLevels: levels, full: full || !given || undefined, changes: runs.join(',') || undefined };
        given = now;
        return d;
    };
}
function shows(v, x, y, z, radius, levels) {
    const size = radius * 2 + 1;
    if (!v || v.levels.length !== levels) return false;
    for (let l = 0; l < levels; l++) for (let r = 0; r < size; r++) for (let c = 0; c < size; c++)
        if (v.levels[l][r * size + c] !== code(x - radius + c, y - Math.floor(levels / 2) + l, z - radius + r)) return false;
    return true;
}
for (const [radius, levels] of [[4, 3], [6, 1]]) {
    let asked = 0; const page = Blocks.create(() => asked++), look = script(radius, levels);
    let x = -3, y = 60, z = 2, n = 0, bad = 0;
    for (let i = 0; i < 400; i++) {
        x += (i % 3) - 1; z += i % 2; if (i % 11 === 0) y += i % 2 ? 1 : -1; if (i % 50 === 49) { x -= 777; z += 31; }
        if (i % 13 === 0) built.set([x + 1, y, z].join(','), i % 6);
        if (!shows(page.take(look(x, y, z), ++n), x, y, z, radius, levels)) bad++;
    }
    check(bad === 0 && asked === 0, `${levels} level(s): 400 steps show the world as it is (${bad} wrong)`);
    look(++x, y, z); n++;                                            // this one is lost
    check(page.take(look(++x, y, z), ++n) === null && asked === 1, 'a lost message: the next one is not used and everything is asked for');
    page.check(n); page.check(n);
    check(asked === 1, 'asked once, not with every message');
    page.check(n); page.check(n);
    check(asked === 2, 'no answer: asked again');
    check(shows(page.take(look(x, y, z, true), ++n), x, y, z, radius, levels), 'everything: right again');
    page.check(n);
    check(asked === 2, 'and nothing more to ask');
    look(++x, y, z); n++;
    page.check(n);
    check(asked === 3, 'a lost message is also seen by one that has no changes');
}
{
    let asked = 0; const page = Blocks.create(() => asked++);
    page.check(undefined);
    check(asked === 0, 'an older Day8Core counts nothing: nothing is asked');
    check(page.take({ cx: 0, cy: 0, cz: 0, radius: 1, size: 3, heightLevels: 1, changes: '4:1' }, 7) === null && asked === 1, 'a page that opened late asks for everything');
    const v = page.take({ cx: 0, cy: 0, cz: 0, radius: 1, size: 3, heightLevels: 1, full: true, changes: '0:000010000', entities: [{ x: 1 }] }, 8);
    check(v && v.entities.length === 1 && page.take({ cx: 1, cy: 0, cz: 0, radius: 1, size: 3, heightLevels: 1 }, 9).entities.length === 1, 'players and animals stay until a new list comes');
}
check(fs.readFileSync(file('d8-radar'), 'utf8') === fs.readFileSync(file('d8-minimap'), 'utf8'), 'd8-radar and d8-minimap have the same blocks.js');
console.log(`d8-blocks_test: ${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
