'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');
const assert = require('assert');

const root = path.resolve(__dirname, '..');
const htmlDir = path.join(root, 'resources', 'd8-custom-hud-v4', 'html');
const html = fs.readFileSync(path.join(htmlDir, 'index.html'), 'utf8');
const js = fs.readFileSync(path.join(htmlDir, 'app.js'), 'utf8');

function makeClassList(initial = []) {
  const set = new Set(initial);
  return {
    add(...c) { c.forEach((x) => set.add(x)); },
    remove(...c) { c.forEach((x) => set.delete(x)); },
    toggle(c, force) {
      if (force === undefined) { if (set.has(c)) set.delete(c); else set.add(c); }
      else if (force) set.add(c); else set.delete(c);
    },
    contains(c) { return set.has(c); },
    toString() { return Array.from(set).join(' '); },
  };
}

function makeEl(id) {
  const el = {
    id,
    textContent: '',
    value: '',
    children: [],
    style: {
      setProperty(k, v) { this[k] = v; },
    },
    classList: makeClassList(id === 'hud' ? ['hud', 'hidden'] : []),
    parentElement: null,
    listeners: {},
    set className(v) { this.classList = makeClassList(String(v).split(/\s+/).filter(Boolean)); },
    get className() { return this.classList.toString(); },
    set innerHTML(v) { this._html = v; this.children = []; },
    get innerHTML() { return this._html || ''; },
    appendChild(child) {
      if (child && child._isFrag) {
        child.children.forEach((c) => { c.parentElement = this; this.children.push(c); });
      } else if (child) {
        child.parentElement = this;
        this.children.push(child);
      }
      return child;
    },
    removeChild(child) {
      const idx = this.children.indexOf(child);
      if (idx >= 0) this.children.splice(idx, 1);
    },
    remove() { if (this.parentElement) this.parentElement.removeChild(this); },
    querySelector() { return makeEl('q'); },
    addEventListener(ev, fn) { this.listeners[ev] = fn; },
    focus() {},
    get offsetWidth() { return 100; },
  };
  return el;
}

const byId = new Map();
const idRe = /id="([^"]+)"/g;
let m;
while ((m = idRe.exec(html)) !== null) {
  const el = makeEl(m[1]);
  el.parentElement = makeEl(m[1] + '-parent');
  byId.set(m[1], el);
}

const listeners = {};
const fetched = [];
const sandbox = {
  console,
  Math, Number, String, Array, Object, Set, Map, Date, JSON,
  performance: { now: () => 0 },
  setTimeout: () => 1,
  clearTimeout: () => {},
  setInterval: () => 1,
  clearInterval: () => {},
  requestAnimationFrame: () => 1,
  cancelAnimationFrame: () => {},
  GetParentResourceName: () => 'd8-custom-hud-v4',
  fetch: (url, opts) => {
    fetched.push({ url, opts });
    return Promise.resolve({ ok: true, json: () => Promise.resolve({ icons: {} }) });
  },
  document: {
    getElementById: (id) => byId.get(id) || null,
    createElement: (tag) => makeEl(tag),
    createDocumentFragment: () => ({ _isFrag: true, children: [], appendChild(c) { this.children.push(c); } }),
    documentElement: { style: { setProperty(k, v) { this[k] = v; } } },
    body: { classList: makeClassList() },
  },
  window: {
    addEventListener: (ev, fn) => { listeners[ev] = fn; },
  },
};
sandbox.window.window = sandbox.window;
vm.runInNewContext(js, sandbox);

assert(typeof listeners.message === 'function', 'registers window message listener');
assert(fetched.some((f) => f.url.endsWith('/ready')), 'posts /ready handshake');

const send = (data) => listeners.message({ data });

send({ type: 'visibility', visible: true });
assert(!byId.get('hud').classList.contains('hidden'), 'shows hud when visible');

send({
  type: 'config',
  config: {
    palette: { accent: '#e59a2e', health: '#d9363e', stamina: '#24b85e' },
    animations: false,
    speedUnit: 'mph',
    scale: 1.1,
    opacity: 0.9,
    clockFormat: 24,
    temperatureUnit: 'C',
    widgets: { Coords: true, CustomChat: true, Toolbelt: true, VehicleHud: true, TargetBar: true, InteractionPrompt: true, Notifications: true, PickupFeed: true },
  },
});
assert(sandbox.document.body.classList.contains('no-anim'), 'toggles no-anim when Animations = false');
assert.strictEqual(sandbox.document.documentElement.style['--accent'], '#e59a2e');

send({
  type: 'day8:stats',
  stats: { health: 108, maxHealth: 136, stamina: 119, maxStamina: 146, food: 80, maxFood: 136, water: 95, maxWater: 136, level: 36, xp: 400, xpToNextLevel: 600, lootStage: 48, bagUsedSlots: 20, bagSize: 45, carryCapacity: 30, temperature: 70, zombieKills: 56, currentLife: 427, itemsCrafted: 14, travelled: 4.2, elevation: 61 },
});
assert.strictEqual(byId.get('val-health').textContent, '108/136');
assert.strictEqual(byId.get('val-stamina').textContent, '119/146');
assert.strictEqual(byId.get('val-level').textContent, '36');
assert.strictEqual(byId.get('val-kills').textContent, '56');
assert.strictEqual(byId.get('val-life').textContent, '7h 7m');

send({ type: 'day8:location', location: { heading: 270, day: 5, hour: 8, minute: 48, biome: 'pine_forest', poi: 'Ranger Station Beta', pos: { x: 120, y: 61, z: -45 } } });
assert.strictEqual(byId.get('val-day').textContent, '5');
assert.strictEqual(byId.get('val-time').textContent, '08:48');
assert.strictEqual(byId.get('val-biome').textContent, 'Pine Forest');
assert.strictEqual(byId.get('val-poi').textContent, 'Ranger Station Beta');

send({ type: 'toolbelt', toolbelt: { size: 10, selected: 6, slots: { '1': { name: 'meleeWpnBladeT1HuntingKnife', quality: 5 }, '6': { name: 'gunHandgunT1Pistol', quality: 2 } } } });
assert.strictEqual(byId.get('toolbelt-wrap').children.length, 10, 'renders 10 toolbelt slots');

send({ type: 'activeItem', item: { slot: 6, name: 'gunRifleT3SniperRifle', label: 'Sniper Rifle', loadedAmmo: 22, magazineSize: 22, reserveAmmo: 501, durability: 0.9, maxDurability: 1800 } });
assert.strictEqual(byId.get('weapon-mag').textContent, '22');
assert.strictEqual(byId.get('weapon-res').textContent, '/ 501');
assert.strictEqual(byId.get('weapon-name').textContent, 'Sniper Rifle');

send({ type: 'vehicle', vehicle: { speed: 8.5, maxSpeed: 14, fuel: 90, maxFuel: 100, health: 815, maxHealth: 1500, headlightsOn: true, turboOn: false } });
assert(!byId.get('vehicle-panel').classList.contains('hidden'), 'shows vehicle dashboard');
assert(byId.get('weapon-panel').classList.contains('hidden'), 'hides weapon panel while driving');
assert.strictEqual(byId.get('veh-lights').textContent, 'ON');

send({ type: 'hitmarker', entityClass: 'zombieBikerFeral', damage: 82, headshot: true, killed: false });
assert(!byId.get('target-wrap').classList.contains('hidden'), 'shows combat target banner on hit');
assert.strictEqual(byId.get('target-name').textContent, 'Biker Feral');

send({ type: 'interactionShown', id: 'p1', text: 'Hold [E] to interact with Bicycle', holdMs: 800 });
assert(!byId.get('prompt-wrap').classList.contains('hidden'), 'shows custom interaction prompt');

send({ type: 'notify', title: 'Air Drop', text: 'Crate dropped nearby', kind: 'warning', seconds: 4 });
assert.strictEqual(byId.get('toast-stack').children.length, 1, 'renders animated toast');

send({ type: 'pickup', name: 'ammo9mmBulletBall', label: '9mm Ammo', count: 24, quality: 0 });
assert.strictEqual(byId.get('pickup-feed').children.length, 1, 'renders loot pickup pill');

send({ type: 'chatLine', author: 'Mia', text: 'Meet at Trader Rekt', channel: 'global' });
assert.strictEqual(byId.get('chat-feed').children.length, 1, 'renders custom chat line');

console.log('d8-custom-hud-v4_page_test: all assertions passed');
