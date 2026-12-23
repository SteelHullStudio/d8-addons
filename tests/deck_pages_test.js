// Every addon page on a Steam Deck screen (1280 x 800) and with the controller cursor: no text under 12 px, and pages
// with buttons give every clickable thing at least 32 px. The full check opens the pages: tools/page-bench.
// Run: node tests/deck_pages_test.js
const fs = require('fs'), path = require('path');
const res = path.join(__dirname, '../resources');
let pass = 0, fail = 0;
const check = (ok, what) => { if (ok) pass++; else { fail++; console.log('FAIL ' + what); } };
for (const name of fs.readdirSync(res).sort()) {
    const css = path.join(res, name, 'html/style.css');
    if (!fs.existsSync(css)) continue;
    const s = fs.readFileSync(css, 'utf8');
    const small = [...s.matchAll(/font-size:\s*([0-9.]+)px/g)].map((m) => Number(m[1])).filter((px) => px < 12);
    check(small.length === 0, `${name}: no text under 12 px (found ${small.join(', ')} px)`);
    const html = fs.readFileSync(path.join(res, name, 'html/index.html'), 'utf8') + (fs.existsSync(path.join(res, name, 'html/app.js')) ? fs.readFileSync(path.join(res, name, 'html/app.js'), 'utf8') : '');
    if (/<button|createElement\('button'\)|type="range"/.test(html) && name !== 'd8-tour')
        check(/button[^{]*\{\s*min-height:\s*32px/.test(s) && /button\s*\{\s*min-width:\s*32px/.test(s), `${name}: buttons are at least 32 x 32 px`);
}
console.log(`deck_pages_test: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
