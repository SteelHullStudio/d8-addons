// Automated Node test for d8-custom-hud/html/app.js formatting helpers and DOM updates.
// Run from the repository root:
//   node tests/d8-custom-hud_page_test.js

const assert = require('assert');
const path = require('path');

// Minimal DOM stub sufficient to load and drive html/app.js in Node without external packages.
const elements = Object.create(null);
function makeEl(id) {
  const classes = new Set();
  const children = [];
  const node = {
    id,
    textContent: '',
    innerHTML: '',
    src: '',
    alt: '',
    offsetWidth: 10,
    dataset: {},
    style: {
      props: Object.create(null),
      setProperty(k, v) { this.props[k] = v; },
    },
    classList: {
      add(...cs) { cs.forEach((c) => classes.add(c)); },
      remove(...cs) { cs.forEach((c) => classes.delete(c)); },
      toggle(c, force) {
        if (force === undefined) {
          if (classes.has(c)) classes.delete(c); else classes.add(c);
        } else if (force) classes.add(c); else classes.delete(c);
      },
      contains(c) { return classes.has(c); },
    },
    appendChild(child) { children.push(child); return child; },
    querySelector(sel) {
      const key = id + ' ' + sel;
      if (!elements[key]) elements[key] = makeEl(key);
      return elements[key];
    },
    _children: children,
  };
  return node;
}

global.document = {
  documentElement: makeEl(':root'),
  body: makeEl('body'),
  getElementById(id) {
    if (!elements[id]) elements[id] = makeEl(id);
    return elements[id];
  },
  createElement(tag) { return makeEl(tag); },
  createDocumentFragment() { return makeEl('#frag'); },
};
global.window = {
  location: { search: '' },
  addEventListener() {},
};
global.fetch = () => Promise.resolve({ json: () => Promise.resolve({ icons: {} }) });

const hud = require(path.resolve(__dirname, '../resources/d8-custom-hud-v1/html/app.js'));

// 1. Pure formatting helpers
assert.strictEqual(hud.formatTime(7, 5, 24), '07:05');
assert.strictEqual(hud.formatTime(19, 42, 24), '19:42');
assert.strictEqual(hud.formatTime(0, 9, 12), '12:09 AM');
assert.strictEqual(hud.formatTime(14, 5, 12), '2:05 PM');
assert.strictEqual(hud.formatTemp(68, 'F'), '68°F');
assert.strictEqual(hud.formatTemp(68, 'C'), '20°C');
assert.strictEqual(hud.formatDuration(45), '45s');
assert.strictEqual(hud.formatDuration(125), '2:05');
assert.strictEqual(hud.formatBiome('pine_forest'), 'Pine Forest');
assert.strictEqual(hud.formatBiome('burnt_forest'), 'Burnt Forest');

// 2. Config message updates CSS custom properties & layout mode
hud.handleMessage({
  type: 'config',
  config: {
    palette: {
      accent: '#c82829',
      accentBright: '#f05152',
      accentDim: '#6e1718',
      border: '#8c2426',
      panel: '#140e0e',
      panelAlt: '#1f1515',
      text: '#f4eaea',
      muted: '#a88e8e',
      health: '#e02f2f',
      stamina: '#3b82d6',
      food: '#d98938',
      water: '#42a8dc',
      stealth: '#80c276',
      xp: '#e04c4c',
      warning: '#ff2e2e',
    },
    vitalsStyle: 'bars',
    foodWaterStyle: 'compact',
    scale: 1.1,
    opacity: 0.85,
    clockFormat: 12,
    temperatureUnit: 'F',
    lowVitalThreshold: 0.25,
    widgets: {
      Vitals: true, Stealth: true, StageBadges: true, Compass: true,
      DayTime: true, Location: true, ActiveWeapon: true, XpBar: true,
      Buffs: true, Toolbelt: true, Hitmarker: true, ActionTimer: true, Coords: true,
    },
  },
});

assert.strictEqual(document.documentElement.style.props['--hud-accent'], '#c82829');
assert.strictEqual(document.documentElement.style.props['--hud-scale'], '1.1');
assert.strictEqual(document.getElementById('hud').dataset.vitals, 'bars');
assert.strictEqual(document.getElementById('vitals-ring-box').classList.contains('hidden'), true);
assert.strictEqual(document.getElementById('vitals-bars-box').classList.contains('hidden'), false);

// 3. Stats & Location & Weapon & Buffs messages
hud.handleMessage({ type: 'visibility', visible: true });
assert.strictEqual(document.getElementById('hud').classList.contains('hidden'), false);

hud.handleMessage({
  type: 'day8:stats',
  stats: {
    health: 20, maxHealth: 100, stamina: 80, maxStamina: 100,
    food: 90, maxFood: 100, water: 75, maxWater: 100,
    temperature: 72, stealth: 42, level: 9, xp: 450, xpToNextLevel: 1000,
    lootStage: 18, zombieKills: 33, bloodMoonProgress: 0.5,
  },
});
assert.strictEqual(document.getElementById('bar-hp-val').textContent, '20/100');
assert.strictEqual(document.getElementById('bar-hp-row').classList.contains('low-vital'), true);
assert.strictEqual(document.getElementById('loot-stage-val').textContent, '18');
assert.strictEqual(document.getElementById('temp-label').textContent, '72°F');
assert.strictEqual(document.getElementById('day-label').classList.contains('bloodmoon'), true);

hud.handleMessage({
  type: 'day8:location',
  location: { pos: { x: 120, y: 61, z: -45 }, heading: 90, biome: 'desert', poi: 'Trader Bob', day: 14, hour: 21, minute: 30 },
});
assert.strictEqual(document.getElementById('day-label').textContent, 'DAY 14');
assert.strictEqual(document.getElementById('time-label').textContent, '9:30 PM');
assert.strictEqual(document.getElementById('location-poi').textContent, 'Trader Bob');
assert.strictEqual(document.getElementById('location-biome').textContent, 'Desert');
assert.strictEqual(document.getElementById('coords-row').textContent, '120 E · 45 S · +61m');

hud.handleMessage({
  type: 'activeItem',
  item: { name: 'gunPistol', label: 'Pistol', kind: 'gun', quality: 4, loadedAmmo: 3, magazineSize: 15, reserveAmmo: 90 },
});
assert.strictEqual(document.getElementById('weapon-name').textContent, 'Pistol');
assert.strictEqual(document.getElementById('weapon-loaded').textContent, '3');
assert.strictEqual(document.getElementById('weapon-loaded').classList.contains('low'), true);
assert.strictEqual(document.getElementById('weapon-quality').textContent, 'Q4');

hud.handleMessage({
  type: 'actionTimer',
  timer: { active: true, label: 'Lockpicking', progress: 0.65 },
});
assert.strictEqual(document.getElementById('action-timer').classList.contains('hidden'), false);
assert.strictEqual(document.getElementById('action-timer-pct').textContent, '65%');

console.log('d8-custom-hud_page_test: all assertions passed');
process.exit(0);
