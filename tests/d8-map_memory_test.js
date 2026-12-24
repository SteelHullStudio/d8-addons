// d8-map page: shows the choices the client kept and sends the player's choices back.
// Run from the repository root: node tests/d8-map_memory_test.js  (the client side: luajit tests/d8-map_memory_test.lua)
const fs = require('fs');
const path = require('path');
const vm = require('vm');

let passed = 0, failed = 0;
function check(ok, what) {
    if (ok) passed += 1; else { failed += 1; console.log('FAIL ' + what); }
}

function page() {
    const posts = [];
    const els = {};
    const listeners = {};
    const fakeCtx = new Proxy({}, { get: (t, k) => (k in t ? t[k] : () => fakeCtx), set: (t, k, v) => { t[k] = v; return true; } });
    const el = (id) => els[id] || (els[id] = {
        id, textContent: '', innerHTML: '', style: {}, dataset: {}, width: 800, height: 600, handlers: {},
        classList: { set: new Set(), add(c) { this.set.add(c); }, remove(c) { this.set.delete(c); }, toggle(c, on) { if (on) this.set.add(c); else this.set.delete(c); }, contains(c) { return this.set.has(c); } },
        addEventListener(n, fn) { this.handlers[n] = fn; },
        getContext: () => fakeCtx,
        getBoundingClientRect: () => ({ left: 0, top: 0, width: 800, height: 600 }),
        click() { this.handlers.click && this.handlers.click({ target: { closest: () => null }, preventDefault() {} }); },
    });
    const ctx = {
        console, Math, Number, String, Array, Set, Object, JSON, Date, Promise, Proxy,
        location: { search: '' },
        document: { getElementById: el, createElement: () => el('x' + Math.random()) },
        window: { devicePixelRatio: 1, addEventListener: (n, fn) => { listeners[n] = fn; } },
        localStorage: { getItem: () => null, setItem: () => {} },
        fetch: (url, o) => { posts.push({ name: url.split('/').pop(), body: JSON.parse(o.body) }); return Promise.resolve({ json: () => ({}) }); },
        setInterval: () => 1, clearInterval: () => {}, setTimeout: () => 1, clearTimeout: () => {},
        requestAnimationFrame: () => 1, Image: function () {},
        GetParentResourceName: () => 'd8-map',
    };
    ctx.window.document = ctx.document;
    vm.createContext(ctx);
    vm.runInContext(fs.readFileSync(path.join(__dirname, '..', 'resources', 'd8-map', 'html', 'app.js'), 'utf8'), ctx);
    return {
        posts, el,
        send: (d) => listeners.message({ data: d }),
        prefsSent: () => posts.filter((p) => p.name === 'prefs').map((p) => p.body),
    };
}
const settings = { key: 'M', hd: false, showPois: true, minTier: 0, blipRefreshMs: 2000 };

// Kept choices are shown when the map opens.
const a = page();
a.send({ action: 'open', player: { x: 0, z: 0 }, settings, prefs: { zoom: 5, showPois: false, showNames: false, hd: true, tiers: '45' } });
check(!a.el('btn-pois').classList.contains('active') && !a.el('btn-names').classList.contains('active'), 'the kept layers are used');
check(a.el('btn-hd').classList.contains('active'), 'the kept HD choice is used');
check(/data-tier="4"/.test(a.el('tiers').innerHTML) && !/seg-btn active" data-tier="1"/.test(a.el('tiers').innerHTML), 'the kept tiers are used');
check(a.prefsSent().length === 0, 'opening sends nothing');

// The place: from Day8 itself (SetNuiLocation) or, with an older Day8, from the client script.
{
    const p = page();
    p.send({ action: 'open', player: { x: 0, z: 0 }, settings });
    const start = p.el('me').textContent;
    p.send({ type: 'day8:location', location: { pos: { x: 120.5, y: 40, z: -340 }, heading: 90, day: 1, hour: 2, minute: 3 } });
    const own = p.el('me').textContent;
    p.send({ action: 'player', player: { x: 0, z: 0, heading: 0 } });
    const back = p.el('me').textContent;
    p.send({ action: 'player', player: { x: 120.5, z: -340, heading: 90 } });
    check(own !== start && back === start && p.el('me').textContent === own, 'the place of Day8 itself shows as the one of the script does');
}

// A change is sent at once, and the zoom when the map closes.
a.el('btn-blips').click();
let sent = a.prefsSent();
check(sent.length === 1 && sent[0].showBlips === false && sent[0].showPois === false && sent[0].tiers === '45' && sent[0].zoom === 5, 'a toggle sends all choices');
a.send({ action: 'close' });
sent = a.prefsSent();
check(sent.length === 2 && sent[1].zoom === 5 && sent[1].hd === true, 'the kept zoom is used, and closing sends the choices with it');

// Nothing kept, or rubbish: the defaults, as before.
const b = page();
b.send({ action: 'open', player: { x: 0, z: 0 }, settings, prefs: false });
b.send({ action: 'close' });
check(!('zoom' in b.prefsSent()[0]) && b.prefsSent()[0].showPois === true && b.prefsSent()[0].tiers === '012345', 'without kept choices the defaults apply');
const c = page();
c.send({ action: 'open', player: { x: 0, z: 0 }, settings, prefs: { zoom: 'far', showPois: 'no', tiers: 7 } });
c.send({ action: 'close' });
check(!('zoom' in c.prefsSent()[0]) && c.prefsSent()[0].showPois === true && c.prefsSent()[0].tiers === '012345', 'odd values keep the defaults');

// Opened by another resource at its own zoom: that zoom is not sent back; the player's own zoom is.
const d = page();
d.send({ action: 'open', player: { x: 0, z: 0 }, settings, zoom: 9, center: { x: 5, z: 5 }, prefs: { zoom: 2 } });
d.el('btn-names').click();
check(d.prefsSent()[0].zoom === 2, 'a zoom asked for by the opener is not kept: the player\'s own kept zoom is sent');
const f = page();
f.send({ action: 'open', player: { x: 0, z: 0 }, settings, zoom: 9, prefs: false });
f.send({ action: 'close' });
check(f.prefsSent().length === 1 && !('zoom' in f.prefsSent()[0]), 'with no zoom of the player\'s own, none is sent');
f.send({ action: 'open', player: { x: 0, z: 0 }, settings, prefs: false });
f.el('btn-zoom-in').click();
f.send({ action: 'close' });
check(f.prefsSent()[1].zoom === 13.5, 'zooming with the buttons is the player\'s own zoom');

console.log(`d8-map_memory_test (page): ${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
