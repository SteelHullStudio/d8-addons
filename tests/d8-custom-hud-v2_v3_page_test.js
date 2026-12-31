// Automated Node test for d8-custom-hud-v2 and d8-custom-hud-v3 NUI pages.
const assert = require('assert');
const path = require('path');

function runPageTest(resName, extraCheck) {
  const elements = Object.create(null);
  function makeEl(id) {
    const classes = new Set();
    const children = [];
    const node = {
      id, textContent: '', innerHTML: '', src: '', alt: '', offsetWidth: 10, dataset: {},
      style: { props: Object.create(null), setProperty(k, v) { this.props[k] = v; } },
      classList: {
        add(...cs) { cs.forEach((c) => classes.add(c)); },
        remove(...cs) { cs.forEach((c) => classes.delete(c)); },
        toggle(c, f) { if (f === undefined) { if (classes.has(c)) classes.delete(c); else classes.add(c); } else if (f) classes.add(c); else classes.delete(c); },
        contains(c) { return classes.has(c); },
      },
      appendChild(child) { children.push(child); return child; },
      querySelector(sel) { const k = id + ' ' + sel; if (!elements[k]) elements[k] = makeEl(k); return elements[k]; },
      get children() { return children; },
      get childElementCount() { return children.length; },
    };
    return node;
  }

  global.document = {
    documentElement: makeEl(':root'),
    body: makeEl('body'),
    getElementById(id) { if (!elements[id]) elements[id] = makeEl(id); return elements[id]; },
    createElement(tag) { return makeEl(tag); },
    createDocumentFragment() { return makeEl('#frag'); },
  };
  global.window = { location: { search: '' }, addEventListener() {} };
  global.fetch = () => Promise.resolve({ json: () => Promise.resolve({ icons: {} }) });

  const modPath = path.resolve(__dirname, `../resources/${resName}/html/app.js`);
  delete require.cache[modPath];
  const hud = require(modPath);

  assert.strictEqual(hud.formatTime(9, 5, 24), '09:05');
  assert.strictEqual(hud.formatTime(15, 30, 12), '3:30 PM');
  assert.strictEqual(hud.formatTemp(68, 'C'), '20°C');
  assert.strictEqual(hud.formatTemp(68, 'F'), '68°F');

  hud.handleMessage({ type: 'visibility', visible: true });
  assert.strictEqual(document.getElementById('hud').classList.contains('hidden'), false);
  hud.handleMessage({
    type: 'day8:stats',
    stats: { health: 75, maxHealth: 100, stamina: 60, maxStamina: 100, food: 80, maxFood: 100, water: 70, maxWater: 100, temperature: 59, stealth: 40, level: 10, xp: 500, xpToNextLevel: 1000, lootStage: 15, zombieKills: 22, bloodMoonProgress: 0 },
  });
  hud.handleMessage({
    type: 'day8:location',
    location: { pos: { x: 100, y: 60, z: -200 }, heading: 90, biome: 'desert', poi: 'Outpost 7', day: 5, hour: 12, minute: 15 },
  });
  hud.handleMessage({
    type: 'activeItem',
    item: { name: 'gunPistol', label: 'Pistol', kind: 'gun', quality: 3, loadedAmmo: 10, magazineSize: 15, reserveAmmo: 90, durability: 200, maxDurability: 300 },
  });
  extraCheck(hud, document);
}

runPageTest('d8-custom-hud-v2', (_hud, doc) => {
  assert.strictEqual(doc.getElementById('hp-val').textContent, '75 / 100');
  assert.strictEqual(doc.getElementById('compass-deg').textContent, '90°');
  assert.strictEqual(doc.getElementById('weapon-loaded').textContent, '10');
});

runPageTest('d8-custom-hud-v3', (hud, doc) => {
  assert.strictEqual(hud.cardinalOf(90), 'E');
  assert.strictEqual(doc.getElementById('bearing-box').textContent, '90° E');
  assert.strictEqual(doc.getElementById('hp-segs').childElementCount, 12);
  assert.strictEqual(doc.getElementById('bullet-pips').childElementCount, 15);
});

console.log('d8-custom-hud-v2_v3_page_test: all assertions passed');
process.exit(0);
